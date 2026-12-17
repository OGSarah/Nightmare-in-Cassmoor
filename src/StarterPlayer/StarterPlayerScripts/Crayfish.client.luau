-- Crayfish: little crayfish living in Cassmoor Creek, in the town park, plus the
-- sound of the creek.
-- The creek's centre line is the "Creek_Path" model in Town_Park (invisible
-- points, built in Studio, always streamed in). Each player's client makes its own
-- crayfish on the creek bed, so they cost the server nothing. They creep about
-- near home, waving their claws and feelers. When a player moves close to them
-- they flick their tails and shoot off backwards, the way real crayfish do, then
-- sit still for a while before creeping out again.
-- Catching one: stand still in or by the creek and the curious ones creep up to
-- you. Press E on one to grab it. Moving makes it get away, and even standing
-- still it sometimes slips out of your hand. The server (CrayfishCatch.luau)
-- then puts it in your hand. Let it go (or drop it) by the creek and it comes
-- back here and swims off. Drop it with Backspace, the controller's B button or
-- the on-screen Drop button on a phone or tablet. A caught crayfish's place in the creek is taken by a new one after
-- a while.
-- The creek's babbling plays from the point on the creek closest to the player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local CrayfishModel = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CrayfishModel"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Crayfish")

local COUNT = 16
local DRAW_DISTANCE = 140 -- crayfish further than this are not animated
local CREEK_HALF_WIDTH = 3.2 -- they stay on the deep part of the bed
local CRAWL_SPEED = 1.3
local DART_SPEED = 14
local DART_DISTANCE = 6
local SCARE_DISTANCE = 9
local STILL_SPEED = 3 -- players moving slower than this don't scare them
local CURIOUS_DISTANCE = 14 -- a crayfish this close to a still player may creep up to them
local HIDE_TIME = { 5, 9 }
local SIZE = 1.25 -- body length is about 1.4 times this

local CATCH_DISTANCE = 8
local CATCH_CHANCE = 0.7 -- standing still; moving always lets it get away
local REPLACE_AFTER = 45 -- seconds before a new crayfish turns up in a caught one's place
local MAX_RELEASED = 6 -- extra crayfish let go into the creek, kept at once

local CREEK_SOUND = "rbxassetid://71529789940414" -- "Relaxing water sounds from the creek"
local CREEK_HEARING = 70
local SPLASH = "rbxassetid://9117947974" -- "Puddle Stomps Small Water Splashes 18 (SFX)"

local player = Players.LocalPlayer
local random = Random.new()

local park = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Town_Park")
local pathModel = park:WaitForChild("Creek_Path")

-- the creek's centre line, in order
local points: { Vector3 } = {}
do
	local parts = pathModel:GetChildren()
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	for _, part in parts do
		if part:IsA("BasePart") then
			table.insert(points, part.Position)
		end
	end
end
if #points < 2 then
	return
end

local function closestOnCreek(position: Vector3): (Vector3, number)
	local best, bestDistance = points[1], math.huge
	local flat = position * Vector3.new(1, 0, 1)
	for i = 1, #points - 1 do
		local a, b = points[i] * Vector3.new(1, 0, 1), points[i + 1] * Vector3.new(1, 0, 1)
		local ab = b - a
		local t = math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local point = a + ab * t
		local distance = (point - flat).Magnitude
		if distance < bestDistance then
			best, bestDistance = point, distance
		end
	end
	return best, bestDistance
end

-- keeps a crayfish on the creek bed
local function keepInCreek(position: Vector3): Vector3
	local centre, distance = closestOnCreek(position)
	if distance > CREEK_HALF_WIDTH then
		local flat = position * Vector3.new(1, 0, 1)
		local pulled = centre + (flat - centre).Unit * CREEK_HALF_WIDTH
		return Vector3.new(pulled.X, position.Y, pulled.Z)
	end
	return position
end

local bedParams = RaycastParams.new()
bedParams.FilterType = Enum.RaycastFilterType.Include
bedParams.FilterDescendantsInstances = { workspace.Terrain }
bedParams.IgnoreWater = true

local function bedHeight(position: Vector3): number
	local hit = workspace:Raycast(Vector3.new(position.X, 4, position.Z), Vector3.new(0, -14, 0), bedParams)
	return if hit then hit.Position.Y else -4
end

---------------------------------------------------------------------------
-- The crayfish (built from parts; moved as one with BulkMoveTo)
---------------------------------------------------------------------------

type Crayfish = {
	pieces: { CrayfishModel.Piece },
	prompt: ProximityPrompt,
	position: Vector3,
	facing: Vector3,
	home: Vector3,
	target: Vector3,
	nextWander: number,
	dartUntil: number,
	hideUntil: number,
	phase: number,
	caughtAt: number?, -- set while it's gone from the creek
	released: boolean, -- let go here by the player, on top of the usual ones
}

local folder = Instance.new("Folder")
folder.Name = "Crayfish"

local crayfish: { Crayfish } = {}
local pending: Crayfish? = nil -- the one the server is being asked about

-- the player has a crayfish in their hand (or in their backpack), or is waiting
-- to hear about one
local function holding(): boolean
	if pending then
		return true
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	return (backpack ~= nil and backpack:FindFirstChild("Crayfish") ~= nil)
		or (player.Character ~= nil and player.Character:FindFirstChild("Crayfish") ~= nil)
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}
local HIDDEN = CFrame.new(0, -500, 0)

local function pose(fish: Crayfish, now: number, darting: boolean)
	local base = CFrame.lookAt(fish.position, fish.position + fish.facing)
	local claw = math.sin(now * 2.2 + fish.phase) * 0.5 + 0.5 -- 0 shut .. 1 open
	local wave = math.sin(now * 3 + fish.phase)
	local flick = if darting then math.sin(now * 40) * 0.6 else 0
	for _, piece in fish.pieces do
		local offset = piece.offset
		if piece.kind == "Pincer" then
			offset = offset * CFrame.Angles(0, piece.side * math.rad(25 * claw), 0)
		elseif piece.kind == "Claw" or piece.kind == "Arm" then
			offset = CFrame.Angles(math.rad(-8 * claw), 0, 0) * offset
		elseif piece.kind == "Feeler" then
			offset = offset * CFrame.Angles(math.rad(6 * wave), piece.side * math.rad(10 * wave), 0)
		elseif piece.kind:sub(1, 4) == "Tail" then
			-- curl the tail under when darting
			offset = CFrame.new(0, 0.1 * SIZE, 0.2 * SIZE) * CFrame.Angles(flick, 0, 0) * CFrame.new(0, -0.1 * SIZE, -0.2 * SIZE) * offset
		elseif piece.kind == "Leg" then
			offset = offset * CFrame.Angles(0, math.rad(15 * math.sin(now * 8 + fish.phase + piece.offset.Z * 20)), 0)
		end
		table.insert(parts, piece.part)
		table.insert(cframes, base * offset)
	end
end

local function hide(fish: Crayfish)
	for _, piece in fish.pieces do
		table.insert(parts, piece.part)
		table.insert(cframes, HIDDEN)
	end
end

local function dartAway(fish: Crayfish, from: Vector3, now: number)
	-- flick the tail and shoot off backwards, away from `from`
	local away = (fish.position - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.01 then away.Unit else -fish.facing
	fish.facing = -away -- crayfish swim tail first, so it faces the danger
	fish.dartUntil = now + DART_DISTANCE / DART_SPEED
	fish.hideUntil = now + random:NextNumber(HIDE_TIME[1], HIDE_TIME[2])
end

---------------------------------------------------------------------------
-- Messages and the splash when you grab at one
---------------------------------------------------------------------------

local output = AudioMix.Output("Effects")

local splash = Instance.new("AudioPlayer")
splash.Name = "CrayfishSplash"
splash.Asset = SPLASH
splash.Volume = 0.7
splash.Parent = SoundService
do
	local wire = Instance.new("Wire")
	wire.SourceInstance = splash
	wire.TargetInstance = output
	wire.Parent = splash
end

local gui = Instance.new("ScreenGui")
gui.Name = "CrayfishMessage"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local message = Instance.new("TextLabel")
message.AnchorPoint = Vector2.new(0.5, 1)
message.Position = UDim2.new(0.5, 0, 0.78, 0)
message.Size = UDim2.fromOffset(460, 40)
message.BackgroundTransparency = 1
message.Font = Enum.Font.FredokaOne
message.TextSize = 28
message.TextColor3 = Color3.fromRGB(255, 244, 220)
message.TextStrokeTransparency = 0.4
message.TextTransparency = 1
message.TextStrokeTransparency = 1
message.Parent = gui

local messageId = 0
local function say(text: string)
	messageId += 1
	local id = messageId
	message.Text = text
	message.TextTransparency = 0
	message.TextStrokeTransparency = 0.4
	task.delay(2.2, function()
		if id == messageId then
			TweenService:Create(message, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Dropping the crayfish you're holding
-- Backspace drops it on a keyboard (Roblox does that by itself). On a controller
-- the B button drops it, and on a phone or tablet a round Drop button shows up
-- while you hold it. Both use a "DropCrayfish" InputAction, switched on only
-- while the crayfish is in your hand, which asks the server to drop it. A hint
-- shows which button to press.
---------------------------------------------------------------------------

local dropGui = Instance.new("ScreenGui")
dropGui.Name = "CrayfishDrop"
dropGui.ResetOnSpawn = false
dropGui.Parent = player:WaitForChild("PlayerGui")

local dropButton = Instance.new("TextButton")
dropButton.Name = "DropButton"
dropButton.AnchorPoint = Vector2.new(1, 1)
dropButton.Position = UDim2.new(1, -110, 1, -175) -- above the jump button
dropButton.Size = UDim2.fromOffset(68, 68)
dropButton.BackgroundColor3 = Color3.fromRGB(122, 52, 32)
dropButton.BackgroundTransparency = 0.25
dropButton.Font = Enum.Font.FredokaOne
dropButton.Text = "Drop"
dropButton.TextSize = 20
dropButton.TextColor3 = Color3.fromRGB(255, 244, 220)
dropButton.AutoButtonColor = true
dropButton.Visible = false
dropButton.Parent = dropGui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dropButton
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(255, 244, 220)
	stroke.Transparency = 0.4
	stroke.Thickness = 2
	stroke.Parent = dropButton
end

-- "[key] Drop crayfish", bottom middle, for keyboards and controllers
local hint = Instance.new("Frame")
hint.Name = "DropHint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -96)
hint.Size = UDim2.fromOffset(0, 32)
hint.AutomaticSize = Enum.AutomaticSize.X
hint.BackgroundColor3 = Color3.fromRGB(20, 16, 14)
hint.BackgroundTransparency = 0.45
hint.Visible = false
hint.Parent = dropGui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = hint
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = hint
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hint
end
local hintIcon = Instance.new("ImageLabel")
hintIcon.Name = "KeyIcon"
hintIcon.LayoutOrder = 1
hintIcon.Size = UDim2.fromOffset(24, 24)
hintIcon.BackgroundTransparency = 1
hintIcon.Parent = hint
local hintKey = Instance.new("TextLabel")
hintKey.Name = "KeyName"
hintKey.LayoutOrder = 2
hintKey.Size = UDim2.fromOffset(0, 24)
hintKey.AutomaticSize = Enum.AutomaticSize.X
hintKey.BackgroundTransparency = 1
hintKey.Font = Enum.Font.FredokaOne
hintKey.TextSize = 18
hintKey.TextColor3 = Color3.fromRGB(255, 222, 90)
hintKey.Parent = hint
local hintText = Instance.new("TextLabel")
hintText.Name = "Action"
hintText.LayoutOrder = 3
hintText.Size = UDim2.fromOffset(0, 24)
hintText.AutomaticSize = Enum.AutomaticSize.X
hintText.BackgroundTransparency = 1
hintText.Font = Enum.Font.FredokaOne
hintText.TextSize = 18
hintText.TextColor3 = Color3.fromRGB(255, 244, 220)
hintText.Text = "Drop crayfish"
hintText.Parent = hint

local dropContext = Instance.new("InputContext")
dropContext.Name = "CrayfishContext"
dropContext.Enabled = false
local dropAction = Instance.new("InputAction")
dropAction.Name = "DropCrayfish"
dropAction.Type = Enum.InputActionType.Bool
dropAction.Parent = dropContext
do
	local gamepad = Instance.new("InputBinding")
	gamepad.Name = "GamepadBinding"
	gamepad.KeyCode = Enum.KeyCode.ButtonB
	gamepad.Parent = dropAction
	local touch = Instance.new("InputBinding")
	touch.Name = "TouchBinding"
	touch.UIButton = dropButton
	touch.Parent = dropAction
end
dropContext.Parent = dropGui

dropAction.Pressed:Connect(function()
	if dropContext.Enabled then
		remote:FireServer("Drop")
	end
end)

local function holdingInHand(): boolean
	local character = player.Character
	return character ~= nil and character:FindFirstChild("Crayfish") ~= nil
end

local function refreshDrop()
	local inHand = holdingInHand()
	local preferred = UserInputService.PreferredInput
	dropContext.Enabled = inHand
	dropButton.Visible = inHand and preferred == Enum.PreferredInput.Touch
	if preferred == Enum.PreferredInput.Gamepad then
		hintIcon.Image = UserInputService:GetImageForKeyCode(Enum.KeyCode.ButtonB)
		hintIcon.Visible = hintIcon.Image ~= ""
		hintKey.Text = if hintIcon.Visible then "" else UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonB)
		hintKey.Visible = not hintIcon.Visible
		hint.Visible = inHand
	elseif preferred == Enum.PreferredInput.Touch then
		hint.Visible = false
	else
		hintIcon.Visible = false
		hintKey.Visible = true
		hintKey.Text = "Backspace"
		hint.Visible = inHand
	end
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(refreshDrop)
	character.ChildRemoved:Connect(refreshDrop)
	refreshDrop()
end
if player.Character then
	watchCharacter(player.Character)
end
player.CharacterAdded:Connect(watchCharacter)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDrop)

---------------------------------------------------------------------------
-- Making crayfish
---------------------------------------------------------------------------

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function speedOf(root: BasePart): number
	return (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
end

local function tryCatch(fish: Crayfish)
	local root = rootPart()
	if not root or holding() or fish.caughtAt then
		return
	end
	local now = os.clock()
	if speedOf(root) > STILL_SPEED or random:NextNumber() > CATCH_CHANCE then
		splash:Play()
		dartAway(fish, root.Position, now)
		say(if speedOf(root) > STILL_SPEED then "It got away! Stand still and try again." else "It slipped out of your hands!")
		return
	end
	-- gone from the creek; the server puts it in the player's hand
	fish.caughtAt = now
	fish.prompt.Enabled = false
	pending = fish
	remote:FireServer("Catch", fish.position)
end

local function makeCrayfish(home: Vector3, released: boolean): Crayfish
	local pieces = CrayfishModel.build(SIZE, folder)
	local body = pieces[1].part
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CatchPrompt"
	prompt.ActionText = "Catch"
	prompt.ObjectText = "Crayfish"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = CATCH_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	local angle = random:NextNumber(0, math.pi * 2)
	local fish: Crayfish = {
		pieces = pieces,
		prompt = prompt,
		position = home,
		facing = Vector3.new(math.cos(angle), 0, math.sin(angle)),
		home = home,
		target = home,
		nextWander = 0,
		dartUntil = 0,
		hideUntil = 0,
		phase = random:NextNumber(0, 10),
		caughtAt = nil,
		released = released,
	}
	prompt.Triggered:Connect(function()
		tryCatch(fish)
	end)
	table.insert(crayfish, fish)
	return fish
end

for i = 1, COUNT do
	-- spread them along the creek, a little off the centre line
	local along = points[math.clamp(math.floor((i - 0.5) / COUNT * #points) + 1, 1, #points)]
	local home = keepInCreek(along + Vector3.new(random:NextNumber(-2.5, 2.5), 0, random:NextNumber(-2.5, 2.5)))
	makeCrayfish(Vector3.new(home.X, bedHeight(home), home.Z), false)
end

local function removeCrayfish(fish: Crayfish)
	local index = table.find(crayfish, fish)
	if index then
		table.remove(crayfish, index)
	end
	for _, piece in fish.pieces do
		piece.part:Destroy()
	end
end

remote.OnClientEvent:Connect(function(result: string, position: Vector3?)
	if result == "Caught" then
		say("You caught a crayfish!")
		pending = nil
	elseif result == "Missed" or result == "Full" then
		-- the server said no: it's back in the creek
		if pending then
			pending.caughtAt = nil
			pending = nil
		end
		if result == "Full" then
			say("You're already holding a crayfish.")
		end
	elseif result == "Dropped" then
		say("You dropped the crayfish.")
	elseif result == "PickedUp" then
		say("You picked up the crayfish.")
	elseif result == "Released" and typeof(position) == "Vector3" then
		say("You let the crayfish go.")
		-- it swims off from where it went back in
		local spot = keepInCreek(position)
		local fish = makeCrayfish(Vector3.new(spot.X, bedHeight(spot), spot.Z), true)
		local root = rootPart()
		dartAway(fish, if root then root.Position else spot + Vector3.new(1, 0, 0), os.clock())
		local count = 0
		for i = #crayfish, 1, -1 do
			if crayfish[i].released then
				count += 1
				if count > MAX_RELEASED then
					removeCrayfish(crayfish[i])
				end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- How they behave
---------------------------------------------------------------------------

-- the closest player to `position`, and how fast they're moving
local function nearestPlayer(position: Vector3): (number, Vector3?, number)
	local best, from, speed = math.huge, nil, 0
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local distance = ((root.Position - position) * Vector3.new(1, 0, 1)).Magnitude
			if distance < best then
				best, from, speed = distance, root.Position, speedOf(root)
			end
		end
	end
	return best, from, speed
end

local function update(fish: Crayfish, dt: number, now: number)
	local distance, from, speed = nearestPlayer(fish.position)
	local darting = now < fish.dartUntil
	if not darting and from and distance < SCARE_DISTANCE and speed > STILL_SPEED and now > fish.dartUntil + 1.5 then
		dartAway(fish, from, now)
		darting = true
	end

	if darting then
		local moved = keepInCreek(fish.position - fish.facing * DART_SPEED * dt)
		fish.position = Vector3.new(moved.X, bedHeight(moved) + 0.02, moved.Z)
		fish.target = fish.position
	elseif now > fish.hideUntil then
		-- creep about near home, or up to a player standing still nearby
		if now > fish.nextWander then
			fish.nextWander = now + random:NextNumber(3, 8)
			local root = rootPart()
			local wander = fish.home + Vector3.new(random:NextNumber(-4, 4), 0, random:NextNumber(-4, 4))
			if root and speedOf(root) <= STILL_SPEED and ((root.Position - fish.position) * Vector3.new(1, 0, 1)).Magnitude < CURIOUS_DISTANCE and random:NextNumber() < 0.6 then
				local angle = random:NextNumber(0, math.pi * 2)
				wander = root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(2, 4)
			end
			fish.target = keepInCreek(wander)
		end
		local toTarget = (fish.target - fish.position) * Vector3.new(1, 0, 1)
		if toTarget.Magnitude > 0.3 then
			local direction = toTarget.Unit
			fish.facing = fish.facing:Lerp(direction, math.min(dt * 2, 1)).Unit
			local moved = fish.position + fish.facing * math.min(CRAWL_SPEED * dt, toTarget.Magnitude)
			fish.position = Vector3.new(moved.X, fish.position.Y + (bedHeight(moved) - fish.position.Y) * math.min(dt * 5, 1), moved.Z)
		end
	end
	fish.prompt.Enabled = not darting and not holding()
	pose(fish, now, darting)
end

-- put every crayfish in place before showing them
for _, fish in crayfish do
	pose(fish, 0, false)
end
for i, part in parts do
	part.CFrame = cframes[i]
end
folder.Parent = workspace

---------------------------------------------------------------------------
-- The creek's sound
---------------------------------------------------------------------------

local speaker = Instance.new("Part")
speaker.Name = "CreekSpeaker"
speaker.Anchored = true
speaker.CanCollide = false
speaker.CanQuery = false
speaker.CanTouch = false
speaker.Transparency = 1
speaker.Size = Vector3.new(1, 1, 1)
speaker.Parent = folder

local emitter = Instance.new("AudioEmitter")
emitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.8, [CREEK_HEARING / 2] = 0.35, [CREEK_HEARING] = 0 })
emitter.Parent = speaker
local creekSound = Instance.new("AudioPlayer")
creekSound.Asset = CREEK_SOUND
creekSound.Looping = true
creekSound.Volume = 0.8
creekSound.Parent = speaker
local wire = Instance.new("Wire")
wire.SourceInstance = creekSound
wire.TargetInstance = emitter
wire.Parent = creekSound

local creekPlaying = false
local function updateCreekSound()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local point, distance = closestOnCreek(camera.Focus.Position)
	speaker.Position = Vector3.new(point.X, -1, point.Z)
	local shouldPlay = distance < CREEK_HEARING + 10
	if shouldPlay and not creekPlaying then
		creekPlaying = true
		creekSound:Play()
	elseif not shouldPlay and creekPlaying then
		creekPlaying = false
		creekSound:Stop()
	end
end

---------------------------------------------------------------------------

local nextSound = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	if now >= nextSound then
		nextSound = now + 0.25
		updateCreekSound()
	end

	local camera = workspace.CurrentCamera
	local eye = if camera then camera.Focus.Position else Vector3.zero
	table.clear(parts)
	table.clear(cframes)
	for _, fish in crayfish do
		if fish.caughtAt then
			if fish == pending or now - fish.caughtAt < REPLACE_AFTER then
				if fish.pieces[1].part.Position.Y > -400 then
					hide(fish)
				end
				continue
			end
			-- a new crayfish turns up where the caught one lived
			fish.caughtAt = nil
			fish.position = fish.home
			fish.hideUntil = now + 2
		end
		if (fish.position - eye).Magnitude < DRAW_DISTANCE then
			update(fish, dt, now)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
