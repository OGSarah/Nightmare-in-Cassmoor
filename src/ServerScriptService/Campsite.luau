-- Campsite: the things you can do at the campsite in the pine forest, the
-- backyard fire pit and the tree house.
--   * Camp gear: Models tagged "CampItem" (the lantern, flashlight, marshmallow
--     stick, canteen and water buckets) get a "Pick up" prompt. Picking one up
--     puts a Tool made from it in your backpack and hides the original. The
--     original comes back when the tool is gone: its owner leaves, or it's left
--     lying on the ground for DROPPED_FOR seconds. The model's "Handle" part is
--     where it's held, and the model is built upright with its front facing -Z.
--   * Sitting: Seats tagged "LogSeat" (on the campsite logs and the fallen logs
--     in the forest, and the farmhouse chairs, beds and rocking chairs) get a
--     "Sit" prompt. Its object text is the seat's SeatLabel attribute ("Log" if
--     it has none).
--   * Sleeping: Models tagged "SleepingBag" have a "SleepPrompt". Sleeping lays
--     you on the bag with Zzz over your head until you jump (the client sends
--     "Wake").
--   * Fires: Models tagged "Campfire" (the backyard Fire_Pit and the campfire)
--     with a "Flames" part. Their Lit attribute turns the fire, light and sparks
--     on and off (HomeLife stops the crackle). A full water bucket puts a lit
--     fire out (use the bucket, or the "Put out" prompt); "Light fire" lights it.
--   * Water bucket: using an empty bucket near water (the creek, the pond, the
--     pool, a well) fills it; its Full attribute shows the water inside.
--   * Telescope: Models tagged "Telescope" with ViewFrom and Target attributes
--     (where the view is taken from and what it looks at). The "Look" prompt
--     streams in that area for you and tells your client to look through it
--     (Campsite.client.luau). While you look, your ReplicationFocus is a hidden
--     part at ViewFrom, so that far-off area stays streamed in at full detail
--     (on its own, a stream request is soon streamed out again, leaving only
--     rough low-detail terrain); it goes back to your character when you stop.
-- Messages to the client go through Remotes.Camp: ("Say", text),
-- ("Telescope", model). From the client: "Wake", "TelescopeDone".

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local remote = ReplicatedStorage.Remotes.Camp

local Campsite = {}

local ITEM_TAG = "CampItem"
local SEAT_TAG = "LogSeat"
local BAG_TAG = "SleepingBag"
local FIRE_TAG = "Campfire"
local TELESCOPE_TAG = "Telescope"

local PICKUP_DISTANCE = 10
local DROPPED_FOR = 120 -- seconds a dropped item lies around before it goes back
local SIT_DISTANCE = 10
local SLEEP_DISTANCE = 10
local FIRE_REACH = 12 -- how close you need to be to a fire to put it out
local WATER_REACH = 7 -- how far from your feet water can be to fill the bucket
local TELESCOPE_DISTANCE = 10
local STREAM_EVERY = 8 -- keep the view streamed in while someone looks

local SPLASH = "rbxassetid://9119293555" -- "Small Splash Shallow Water Fountain Pool 1 (SFX)"
local HISS = "rbxassetid://9113044491" -- "Aerosol Spray 5 (SFX)", Pro Sound Effects

local WATER_COLOR = Color3.fromRGB(70, 120, 150)

local function say(player: Player, text: string)
	remote:FireClient(player, "Say", text)
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function playAt(position: Vector3, asset: string, volume: number, hearing: number)
	local spot = Instance.new("Part")
	spot.Name = "CampSound"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(0.2, 0.2, 0.2)
	spot.Position = position
	spot.Parent = workspace
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [hearing / 2] = 0.4, [hearing] = 0 })
	emitter.Parent = spot
	local sound = Instance.new("AudioPlayer")
	sound.Asset = asset
	sound.Volume = volume
	sound.Parent = spot
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = emitter
	wire.Parent = sound
	task.delay(0.15, function()
		sound:Play()
	end)
	Debris:AddItem(spot, 6)
end

---------------------------------------------------------------------------
-- Fires
---------------------------------------------------------------------------

local function flamesOf(model: Model): BasePart?
	local flames = model:FindFirstChild("Flames")
	return if flames and flames:IsA("BasePart") then flames else nil
end

local function showFire(model: Model)
	local lit = model:GetAttribute("Lit") ~= false
	local flames = flamesOf(model)
	if not flames then
		return
	end
	for _, effect in flames:GetChildren() do
		if effect:IsA("Fire") or effect:IsA("Light") or effect:IsA("ParticleEmitter") then
			if effect.Name ~= "DouseSmoke" then
				effect.Enabled = lit
			end
		end
	end
	local lightPrompt = flames:FindFirstChild("LightPrompt")
	if lightPrompt and lightPrompt:IsA("ProximityPrompt") then
		lightPrompt.Enabled = not lit
	end
	local dousePrompt = flames:FindFirstChild("DousePrompt")
	if dousePrompt and dousePrompt:IsA("ProximityPrompt") then
		dousePrompt.Enabled = lit
	end
end

local function puffOfSmoke(flames: BasePart)
	local smoke = Instance.new("Smoke")
	smoke.Name = "DouseSmoke"
	smoke.Color = Color3.fromRGB(200, 200, 200)
	smoke.Opacity = 0.35
	smoke.RiseVelocity = 6
	smoke.Size = 3
	smoke.Parent = flames
	task.delay(4, function()
		smoke.Enabled = false
	end)
	Debris:AddItem(smoke, 9)
	playAt(flames.Position, HISS, 1, 50)
end

local function setBucketFull(bucket: Instance, full: boolean)
	bucket:SetAttribute("Full", full)
	local water = bucket:FindFirstChild("Water", true)
	if water and water:IsA("BasePart") then
		water.Transparency = if full then 0.15 else 1
		water.Color = WATER_COLOR
	end
end

local function heldBucket(player: Player): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("Kind") == "Water_Bucket" then
		return tool
	end
	return nil
end

-- the closest lit fire within reach of `position`
local function litFireNear(position: Vector3): Model?
	local best, bestDistance = nil, FIRE_REACH
	for _, model in CollectionService:GetTagged(FIRE_TAG) do
		local flames = model:IsA("Model") and flamesOf(model)
		if flames and model:GetAttribute("Lit") ~= false then
			local distance = (flames.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best
end

local function douse(player: Player, model: Model, bucket: Tool)
	local flames = flamesOf(model)
	if not flames or model:GetAttribute("Lit") == false then
		return
	end
	setBucketFull(bucket, false)
	model:SetAttribute("Lit", false)
	puffOfSmoke(flames)
	say(player, "You put out the fire.")
end

local function addFire(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local flames = flamesOf(model)
	if not flames then
		return
	end
	if model:GetAttribute("Lit") == nil then
		model:SetAttribute("Lit", true)
	end

	local lightPrompt = Instance.new("ProximityPrompt")
	lightPrompt.Name = "LightPrompt"
	lightPrompt.ActionText = "Light fire"
	lightPrompt.ObjectText = "Fire"
	lightPrompt.HoldDuration = 1.5
	lightPrompt.MaxActivationDistance = 9
	lightPrompt.RequiresLineOfSight = false
	lightPrompt.Parent = flames

	local dousePrompt = Instance.new("ProximityPrompt")
	dousePrompt.Name = "DousePrompt"
	dousePrompt.ActionText = "Put out"
	dousePrompt.ObjectText = "Fire"
	dousePrompt.HoldDuration = 0.5
	dousePrompt.MaxActivationDistance = 9
	dousePrompt.RequiresLineOfSight = false
	dousePrompt.Parent = flames

	lightPrompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if not root or (root.Position - flames.Position).Magnitude > FIRE_REACH then
			return
		end
		if model:GetAttribute("Lit") == false then
			model:SetAttribute("Lit", true)
			say(player, "You lit the fire.")
		end
	end)

	dousePrompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if not root or (root.Position - flames.Position).Magnitude > FIRE_REACH then
			return
		end
		local bucket = heldBucket(player)
		if not bucket then
			say(player, "You need a bucket of water to put the fire out.")
		elseif bucket:GetAttribute("Full") ~= true then
			say(player, "The bucket is empty. Fill it up in the creek.")
		else
			douse(player, model, bucket)
		end
	end)

	model:GetAttributeChangedSignal("Lit"):Connect(function()
		showFire(model)
	end)
	showFire(model)
end

---------------------------------------------------------------------------
-- Water bucket
---------------------------------------------------------------------------

-- Is there terrain water near the player's feet, or a well (tagged "Well")
-- right beside them?
local function waterNear(root: BasePart): boolean
	for _, well in CollectionService:GetTagged("Well") do
		if well:IsA("Model") then
			local offset = well:GetBoundingBox().Position - root.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude < 6 then
				return true
			end
		end
	end
	local feet = root.Position - Vector3.new(0, 3, 0)
	local low = feet - Vector3.new(WATER_REACH, WATER_REACH, WATER_REACH)
	local high = feet + Vector3.new(WATER_REACH, 3, WATER_REACH)
	local region = Region3.new(low, high):ExpandToGrid(4)
	local materials, occupancies = workspace.Terrain:ReadVoxels(region, 4)
	for x = 1, materials.Size.X do
		for y = 1, materials.Size.Y do
			for z = 1, materials.Size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] > 0.3 then
					return true
				end
			end
		end
	end
	return false
end

local function useBucket(player: Player, tool: Tool)
	local root = rootOf(player)
	if not root or tool.Parent ~= player.Character then
		return
	end
	if tool:GetAttribute("Full") == true then
		local fire = litFireNear(root.Position)
		if fire then
			douse(player, fire, tool)
		else
			setBucketFull(tool, false)
			local handle = tool:FindFirstChild("Handle")
			playAt(if handle and handle:IsA("BasePart") then handle.Position else root.Position, SPLASH, 0.8, 40)
			say(player, "You poured the water out.")
		end
	elseif waterNear(root) then
		setBucketFull(tool, true)
		playAt(root.Position - Vector3.new(0, 2.5, 0), SPLASH, 0.9, 40)
		say(player, "You filled the bucket with water.")
	else
		say(player, "Find some water to fill the bucket, like the creek.")
	end
end

---------------------------------------------------------------------------
-- Camp gear you can pick up
---------------------------------------------------------------------------

local held = Instance.new("Folder")
held.Name = "CampItemsInUse"
held.Parent = ServerStorage

local function makeTool(model: Model): Tool?
	local handle = model:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = model:GetAttribute("ItemName") or model.Name
	tool:SetAttribute("Kind", model.Name)
	tool.CanBeDropped = true
	tool.RequiresHandle = true
	tool.Grip = CFrame.new() -- the model is built upright with its front facing -Z

	local copy = model:Clone()
	local newHandle = copy:FindFirstChild("Handle") :: BasePart
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = part ~= newHandle
			part.CanCollide = part == newHandle
			part.CanTouch = false
			part.Parent = tool
			if part ~= newHandle then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = newHandle
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	for name, value in model:GetAttributes() do
		if name ~= "ItemName" then
			tool:SetAttribute(name, value)
		end
	end
	copy:Destroy()
	return tool
end

local function addItem(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local handle = model:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return
	end
	local home = model.Parent
	local label = model:GetAttribute("ItemName") or model.Name

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickUpPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle

	local out = false
	prompt.Triggered:Connect(function(player)
		if out or model.Parent ~= home then
			return
		end
		local root = rootOf(player)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not root or not backpack or (root.Position - handle.Position).Magnitude > PICKUP_DISTANCE then
			return
		end
		local tool = makeTool(model)
		if not tool then
			return
		end
		out = true
		model.Parent = held
		if model:GetAttribute("Full") ~= nil then
			setBucketFull(tool, false)
		end
		tool.Parent = backpack
		say(player, "You picked up the " .. string.lower(label) .. ".")

		local function putBack()
			if not out then
				return
			end
			out = false
			if model:GetAttribute("Full") ~= nil then
				setBucketFull(model, false)
			end
			model.Parent = home
		end

		-- Lights on while it's in your hand
		local beam = tool:FindFirstChild("FlashlightBeam", true)
		tool.Equipped:Connect(function()
			if beam and beam:IsA("Light") then
				beam.Enabled = true
			end
		end)
		tool.Unequipped:Connect(function()
			if beam and beam:IsA("Light") then
				beam.Enabled = false
			end
		end)

		if tool:GetAttribute("Kind") == "Water_Bucket" then
			tool.Activated:Connect(function()
				local character = tool.Parent
				local owner = character and Players:GetPlayerFromCharacter(character)
				if owner then
					useBucket(owner, tool)
				end
			end)
		end

		-- Dropped on the ground: back to camp after a while
		local droppedAt = 0
		tool.AncestryChanged:Connect(function()
			if not tool.Parent then
				putBack()
			elseif tool.Parent == workspace then
				droppedAt += 1
				local mark = droppedAt
				task.delay(DROPPED_FOR, function()
					if mark == droppedAt and tool.Parent == workspace then
						tool:Destroy()
					end
				end)
			else
				droppedAt += 1
			end
		end)
		tool.Destroying:Connect(putBack)
	end)
end

---------------------------------------------------------------------------
-- Sitting on logs
---------------------------------------------------------------------------

local function addSeat(seat: Instance)
	if not seat:IsA("Seat") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SitPrompt"
	prompt.ActionText = "Sit"
	prompt.ObjectText = seat:GetAttribute("SeatLabel") or "Log"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	prompt.Triggered:Connect(function(player)
		local root, humanoid = rootOf(player)
		if not root or not humanoid or seat.Occupant or humanoid.Sit or player:GetAttribute("Sleeping") then
			return
		end
		if (root.Position - seat.Position).Magnitude > SIT_DISTANCE then
			return
		end
		player.Character:PivotTo(seat.CFrame * CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + 1, 0))
		seat:Sit(humanoid)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

---------------------------------------------------------------------------
-- Sleeping in a sleeping bag
---------------------------------------------------------------------------

local sleepers: { [Player]: { bag: Model, prompt: ProximityPrompt, zzz: Instance? } } = {}

local function wake(player: Player)
	local sleeper = sleepers[player]
	if not sleeper then
		return
	end
	sleepers[player] = nil
	player:SetAttribute("Sleeping", nil)
	sleeper.bag:SetAttribute("Sleeper", nil)
	sleeper.prompt.Enabled = true
	if sleeper.zzz then
		sleeper.zzz:Destroy()
	end
	local root, humanoid = rootOf(player)
	if root and humanoid then
		local bag = sleeper.bag:FindFirstChild("Bag") :: BasePart?
		root.Anchored = false
		humanoid.PlatformStand = false
		if bag then
			local side = bag.CFrame.RightVector
			local spot = bag.Position + side * 2.2 + Vector3.new(0, humanoid.HipHeight + 1.6, 0)
			player.Character:PivotTo(CFrame.lookAt(spot, spot + side))
		end
	end
end

local function makeZzz(head: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Zzz"
	gui.Size = UDim2.fromOffset(90, 50)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 60
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(220, 232, 255)
	label.TextStrokeTransparency = 0.5
	label.Text = "Z z z"
	label.Parent = gui
	gui.Parent = head
	return gui
end

local function addBag(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local bag = model:FindFirstChild("Bag")
	local prompt = bag and bag:FindFirstChild("SleepPrompt")
	if not (bag and bag:IsA("BasePart") and prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	local pillow = model:FindFirstChild("Pillow")

	prompt.Triggered:Connect(function(player)
		local root, humanoid = rootOf(player)
		if not root or not humanoid or sleepers[player] or model:GetAttribute("Sleeper") then
			return
		end
		if (root.Position - bag.Position).Magnitude > SLEEP_DISTANCE then
			return
		end
		if humanoid.SeatPart then
			humanoid.Sit = false
			task.wait(0.1)
		end

		local toHead = if pillow and pillow:IsA("BasePart")
			then (pillow.Position - bag.Position) * Vector3.new(1, 0, 1)
			else bag.CFrame.LookVector * -1
		toHead = if toHead.Magnitude > 0.01 then toHead.Unit else Vector3.zAxis
		local back = Vector3.new(0, -1, 0) -- lying face up
		local right = toHead:Cross(back)
		local position = bag.Position + Vector3.new(0, bag.Size.Y / 2 + 0.55, 0) + toHead * 0.4

		humanoid.PlatformStand = true
		root.Anchored = true
		player.Character:PivotTo(CFrame.fromMatrix(position, right, toHead, back))

		local head = player.Character:FindFirstChild("Head")
		sleepers[player] = {
			bag = model,
			prompt = prompt,
			zzz = if head and head:IsA("BasePart") then makeZzz(head) else nil,
		}
		model:SetAttribute("Sleeper", player.UserId)
		prompt.Enabled = false
		player:SetAttribute("Sleeping", true)
	end)
end

---------------------------------------------------------------------------
-- Telescope
---------------------------------------------------------------------------

local stargazing: { [Player]: boolean } = {}
local focusParts: { [Player]: BasePart } = {}

local function stopStargazing(player: Player)
	stargazing[player] = nil
	local focus = focusParts[player]
	if focus then
		focusParts[player] = nil
		if player.ReplicationFocus == focus then
			player.ReplicationFocus = nil
		end
		focus:Destroy()
	end
end

local function addTelescope(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local prompt = model:FindFirstChild("LookPrompt", true)
	local target = model:GetAttribute("ViewFrom")
	if not (prompt and prompt:IsA("ProximityPrompt")) or typeof(target) ~= "Vector3" then
		return
	end
	local scope = prompt.Parent :: BasePart
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if not root or stargazing[player] or (root.Position - scope.Position).Magnitude > TELESCOPE_DISTANCE then
			return
		end
		stargazing[player] = true
		pcall(function()
			player:RequestStreamAroundAsync(target, 10)
		end)
		if not stargazing[player] then
			return
		end
		local focus = Instance.new("Part")
		focus.Name = "Telescope_Focus_" .. player.UserId
		focus.Anchored = true
		focus.CanCollide = false
		focus.CanQuery = false
		focus.CanTouch = false
		focus.Transparency = 1
		focus.Size = Vector3.new(1, 1, 1)
		focus.Position = target
		focus.Parent = workspace
		focusParts[player] = focus
		player.ReplicationFocus = focus
		remote:FireClient(player, "Telescope", model)
		-- keep what you're looking at streamed in
		task.spawn(function()
			while stargazing[player] and player.Parent do
				task.wait(STREAM_EVERY)
				if stargazing[player] then
					pcall(function()
						player:RequestStreamAroundAsync(target, 10)
					end)
				end
			end
		end)
	end)
end

---------------------------------------------------------------------------

local function watch(tag: string, add: (Instance) -> ())
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(add, instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
end

function Campsite.Init()
	watch(FIRE_TAG, addFire)
	watch(ITEM_TAG, addItem)
	watch(SEAT_TAG, addSeat)
	watch(BAG_TAG, addBag)
	watch(TELESCOPE_TAG, addTelescope)

	remote.OnServerEvent:Connect(function(player, message)
		if message == "Wake" then
			wake(player)
		elseif message == "TelescopeDone" then
			stopStargazing(player)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterRemoving:Connect(function()
			wake(player)
			stopStargazing(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterRemoving:Connect(function()
			wake(player)
			stopStargazing(player)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		wake(player)
		stopStargazing(player)
	end)
end

return Campsite
