-- CrayfishCatch: catching a crayfish in the park creek, carrying it, dropping it
-- and letting it go again.
-- The crayfish in the creek belong to each player's own client
-- (Crayfish.client.luau). When a player grabs one there, their client asks here
-- with the Crayfish remote ("Catch", where it was). If the player really is at
-- the creek and isn't already holding one, they get a "Crayfish" Tool in their
-- hand.
-- Holding it:
--   * a click makes it snap its claws,
--   * a click by the creek lets it go: it splashes back into the water and the
--     player's client puts it back in the creek ("Released", where),
--   * Backspace (or the controller's B button, or the on-screen Drop button on
--     a phone or tablet, which send "Drop" here) drops it. Dropped by the creek, it goes back in the water the same
--     way. Anywhere else it sits on the ground with a "Pick up" prompt (E) that
--     anyone can use, until it scurries off after a while.
-- Messages from the client: "Catch" (where) and "Drop".
-- Messages to the client: "Caught", "Missed", "Full" (already holding one),
-- "Released", "Dropped" and "PickedUp".

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrayfishModel = require(ReplicatedStorage.Modules.CrayfishModel)

local CrayfishCatch = {}

local TOOL_NAME = "Crayfish"
local HELD_SIZE = 1.5
local REACH = 16 -- how far from the crayfish the player can be
local CREEK_WIDTH = 7 -- how far from the creek's centre line a crayfish can be
local RELEASE_DISTANCE = 12 -- how close to the creek you have to be to let one go
local CATCH_COOLDOWN = 1
local SNAP_COOLDOWN = 0.35
local DROPPED_FOR = 90 -- seconds a dropped crayfish waits on the ground before it scurries off
local SCURRY_DISTANCE = 8

local SPLASH = "rbxassetid://9119293555" -- "Small Splash Shallow Water Fountain Pool 1 (SFX)"
local SNAP = "rbxassetid://9119055965" -- "Shark Bite Smaller Teeth Snaps 5 (SFX)", pitched up into a claw click

local remote = ReplicatedStorage.Remotes.Crayfish

local creek: { Vector3 } = {}
local lastCatch: { [Player]: number } = {}

local function loadCreek()
	local park = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Town_Park")
	local parts = park:WaitForChild("Creek_Path"):GetChildren()
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	for _, part in parts do
		if part:IsA("BasePart") then
			table.insert(creek, part.Position * Vector3.new(1, 0, 1))
		end
	end
end

-- The closest point on the creek's centre line (flat), and how far away it is.
local function closestOnCreek(position: Vector3): (Vector3?, number)
	local flat = position * Vector3.new(1, 0, 1)
	local best, bestDistance = nil, math.huge
	for i = 1, #creek - 1 do
		local a, b = creek[i], creek[i + 1]
		local ab = b - a
		local point = a + ab * math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local distance = (point - flat).Magnitude
		if distance < bestDistance then
			best, bestDistance = point, distance
		end
	end
	return best, bestDistance
end

local function holding(player: Player): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	return (backpack ~= nil and backpack:FindFirstChild(TOOL_NAME) ~= nil)
		or (player.Character ~= nil and player.Character:FindFirstChild(TOOL_NAME) ~= nil)
end

local function playAt(parent: Instance, asset: string, volume: number, speed: number, hearing: number): AudioPlayer
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [hearing / 2] = 0.4, [hearing] = 0 })
	emitter.Parent = parent
	local sound = Instance.new("AudioPlayer")
	sound.Asset = asset
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = emitter
	wire.Parent = sound
	return sound
end

local function splashAt(position: Vector3)
	local spot = Instance.new("Part")
	spot.Name = "CrayfishSplash"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(0.2, 0.2, 0.2)
	spot.Position = position
	spot.Parent = workspace
	local sound = playAt(spot, SPLASH, 0.9, 1, 50)
	task.delay(0.2, function()
		sound:Play()
	end)
	Debris:AddItem(spot, 4)
end

-- Back into the creek near `position`, telling `player`'s client to put it in
-- their creek.
local function releaseIntoCreek(player: Player, position: Vector3): boolean
	local point, distance = closestOnCreek(position)
	if not point or distance >= RELEASE_DISTANCE then
		return false
	end
	local drop = Vector3.new(point.X, -2, point.Z)
	splashAt(drop)
	remote:FireClient(player, "Released", drop)
	return true
end

local giveCrayfish: (player: Player) -> ()

---------------------------------------------------------------------------
-- A crayfish dropped on the ground
---------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function placeOnGround(position: Vector3, facing: Vector3)
	local model = Instance.new("Model")
	model.Name = "Dropped_Crayfish"
	local pieces = CrayfishModel.build(HELD_SIZE, model)

	local exclude: { Instance } = { model }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	-- and the buddy (the other boy, following a solo player)
	local buddyFolder = workspace:FindFirstChild("Buddy")
	if buddyFolder then
		table.insert(exclude, buddyFolder)
	end
	groundParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), groundParams)
	local ground = if hit then hit.Position else position
	local flat = facing * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local frame = CFrame.lookAt(ground, ground + flat)
	for _, piece in pieces do
		piece.part.CFrame = frame * piece.offset
	end

	local body = pieces[1].part
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickUpPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = "Crayfish"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	model.Parent = workspace

	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken then
			return
		end
		if holding(player) then
			remote:FireClient(player, "Full")
			return
		end
		taken = true
		model:Destroy()
		giveCrayfish(player)
		remote:FireClient(player, "PickedUp")
	end)

	-- left alone for too long, it scurries off backwards and is gone
	task.delay(DROPPED_FOR, function()
		if taken or not model.Parent then
			return
		end
		taken = true
		prompt.Enabled = false
		local steps = 12
		for step = 1, steps do
			local moved = frame * CFrame.new(0, 0, SCURRY_DISTANCE * step / steps)
			for _, piece in pieces do
				piece.part.CFrame = moved * piece.offset
			end
			task.wait(0.08)
		end
		model:Destroy()
	end)
end

---------------------------------------------------------------------------
-- The crayfish in your hand
---------------------------------------------------------------------------

local function makeTool(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "Click to make it snap. Click by the creek to let it go."
	tool.CanBeDropped = true
	tool.RequiresHandle = true

	local pieces = CrayfishModel.build(HELD_SIZE, tool)
	local handle: BasePart
	local body: CrayfishModel.Piece
	for _, piece in pieces do
		if piece.kind == "Body" then
			handle, body = piece.part, piece
		end
	end
	handle.Name = "Handle"
	handle.Anchored = false
	handle.Massless = true

	-- hold it up by the back, claws in the air
	tool.Grip = CFrame.new(0, 0, 0.1 * HELD_SIZE) * CFrame.Angles(math.rad(-90), 0, 0)

	local pincers: { { weld: Weld, open: CFrame, side: number } } = {}
	for _, piece in pieces do
		if piece ~= body then
			local part = piece.part
			part.Anchored = false
			part.Massless = true
			local weld = Instance.new("Weld")
			weld.Part0 = handle
			weld.Part1 = part
			weld.C0 = body.offset:Inverse() * piece.offset
			weld.Parent = part
			if piece.kind == "Pincer" then
				table.insert(pincers, { weld = weld, open = weld.C0, side = piece.side })
			end
		end
	end

	local done = false -- let go, dropped or gone
	local snap = playAt(handle, SNAP, 0.7, 1.7, 40)
	local lastSnap = 0
	tool.Activated:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if done or not root then
			return
		end
		if releaseIntoCreek(player, root.Position) then
			done = true
			tool:Destroy()
			return
		end
		local now = os.clock()
		if now - lastSnap < SNAP_COOLDOWN then
			return
		end
		lastSnap = now
		snap:Play()
		for _, pincer in pincers do
			pincer.weld.C0 = pincer.open * CFrame.Angles(0, -pincer.side * math.rad(30), 0)
		end
		task.delay(0.15, function()
			for _, pincer in pincers do
				pincer.weld.C0 = pincer.open
			end
		end)
	end)

	-- Backspace puts the tool in the workspace: turn it into a crayfish on the
	-- ground (or back into the creek)
	tool.AncestryChanged:Connect(function()
		if done or tool.Parent ~= workspace then
			return
		end
		done = true
		local position = handle.Position
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local facing = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
		task.defer(function()
			tool:Destroy()
			if not releaseIntoCreek(player, position) then
				placeOnGround(position, facing)
				remote:FireClient(player, "Dropped")
			end
		end)
	end)
	return tool
end

function giveCrayfish(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local tool = makeTool(player)
	tool.Parent = backpack
	if humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(tool)
	end
end

local function onCatch(player: Player, position: Vector3)
	local now = os.clock()
	if now - (lastCatch[player] or 0) < CATCH_COOLDOWN then
		remote:FireClient(player, "Missed")
		return
	end
	lastCatch[player] = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local _, fromCreek = closestOnCreek(position)
	if not humanoid or not root or humanoid.Health <= 0 or (root.Position - position).Magnitude > REACH or fromCreek > CREEK_WIDTH then
		remote:FireClient(player, "Missed")
		return
	end
	if holding(player) then
		remote:FireClient(player, "Full")
		return
	end
	giveCrayfish(player)
	splashAt(position)
	remote:FireClient(player, "Caught")
end

function CrayfishCatch.Init()
	loadCreek()
	remote.OnServerEvent:Connect(function(player, action, position)
		if action == "Catch" and typeof(position) == "Vector3" then
			onCatch(player, position)
		elseif action == "Drop" then
			-- the same as Backspace: the tool's AncestryChanged handler does the rest
			local tool = player.Character and player.Character:FindFirstChild(TOOL_NAME)
			if tool and tool:IsA("Tool") then
				tool.Parent = workspace
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCatch[player] = nil
	end)
end

return CrayfishCatch
