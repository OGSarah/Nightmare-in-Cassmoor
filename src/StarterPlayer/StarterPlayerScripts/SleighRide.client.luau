-- SleighRide (client): brings the Christmas lights sleigh ride to life for
-- everyone (SleighRide.luau runs the ride itself):
--   * the two horses walk (a four-beat walk, legs, head and tail), toss their
--     heads and swish their tails while they wait;
--   * sleigh bells jingle as it goes, hooves clop on each step, the horses
--     whinny as they set off and snort now and then while waiting.
-- And for whoever is riding (player attribute OnSleigh), a panel with where the
-- sleigh is ("Now passing: Holly Berry Lane") and a Get off button (also X, or B
-- on a gamepad; jumping gets you off too).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SleighRide") :: RemoteEvent

local TAG = "SleighRide"
local STRIDE = 6.5 -- studs the sleigh moves in one full walk cycle
local HIP_SWING = math.rad(24)
local KNEE_LIFT = math.rad(55)
local HEAR_FROM = 140 -- no work for sleighs further away than this

local SOUNDS = {
	bells = "rbxassetid://6974173557",
	hooves = {
		"rbxassetid://362849486",
		"rbxassetid://362849611",
		"rbxassetid://362849666",
		"rbxassetid://362849763",
	},
	whinny = "rbxassetid://178645076",
	snort = "rbxassetid://100730189063836",
}

local FONT = Enum.Font.FredokaOne
local CREAM = Color3.fromRGB(255, 246, 228)
local RED = Color3.fromRGB(160, 26, 34)
local GREEN = Color3.fromRGB(24, 92, 52)
local GOLD = Color3.fromRGB(240, 196, 92)

---------------------------------------------------------------------------
-- Horses and sounds
---------------------------------------------------------------------------

type Horse = {
	joints: { [string]: Motor6D },
	phase: number, -- each horse a little out of step with the other
	toss: number, -- seconds left of a head toss
	tossLength: number,
	swish: number,
	swishLength: number,
}

type Sleigh = {
	model: Model,
	root: BasePart,
	horses: { Horse },
	cycle: number,
	lastPosition: Vector3,
	speed: number,
	bells: AudioPlayer?,
	hooves: { AudioPlayer },
	nextHoof: number,
	whinny: AudioPlayer?,
	snort: AudioPlayer?,
	nextSnort: number,
	state: string?,
}

local sleighs: { [Model]: Sleigh } = {}

local LEGS = { -- where each leg is in the walk cycle: left hind, left fore, right hind, right fore
	BL = 0,
	FL = 0.25,
	BR = 0.5,
	FR = 0.75,
}

local function emitter(part: BasePart, near: number, far: number): AudioEmitter
	local newEmitter = Instance.new("AudioEmitter")
	newEmitter:SetDistanceAttenuation({ [0] = 1, [near] = 0.6, [far] = 0 })
	newEmitter.Parent = part
	return newEmitter
end

local function sound(target: AudioEmitter, asset: string, volume: number, looping: boolean): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.Looping = looping
	audio.Parent = target
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = target
	wire.Parent = audio
	return audio
end

local function addSleigh(model: Instance)
	if not model:IsA("Model") or sleighs[model] then
		return
	end
	local root = model.PrimaryPart or model:WaitForChild("Root", 10)
	if not (root and root:IsA("BasePart")) then
		return
	end
	local sleigh: Sleigh = {
		model = model,
		root = root,
		horses = {},
		cycle = 0,
		lastPosition = root.Position,
		speed = 0,
		hooves = {},
		nextHoof = 1,
		nextSnort = os.clock() + 6,
	}
	for index, name in { "Horse_Left", "Horse_Right" } do
		local horseModel = model:WaitForChild(name, 10)
		if horseModel then
			local horse: Horse = { joints = {}, phase = (index - 1) * 0.13, toss = 0, tossLength = 1, swish = 0, swishLength = 1 }
			for _, joint in horseModel:GetDescendants() do
				if joint:IsA("Motor6D") then
					horse.joints[joint.Name] = joint
				end
			end
			table.insert(sleigh.horses, horse)
		end
	end

	-- the bells on the sleigh, the hooves up front with the horses
	local bellPart = model:FindFirstChild("Medallion") or root
	local bellEmitter = emitter(bellPart :: BasePart, 25, 110)
	sleigh.bells = sound(bellEmitter, SOUNDS.bells, 0, true)
	local front = model:FindFirstChild("Pole_Tip") or root
	local hoofEmitter = emitter(front :: BasePart, 20, 90)
	for _, asset in SOUNDS.hooves do
		table.insert(sleigh.hooves, sound(hoofEmitter, asset, 0.55, false))
	end
	sleigh.whinny = sound(hoofEmitter, SOUNDS.whinny, 0.8, false)
	sleigh.snort = sound(hoofEmitter, SOUNDS.snort, 0.6, false)
	sleighs[model] = sleigh
end

local function hoof(sleigh: Sleigh)
	local audio = sleigh.hooves[sleigh.nextHoof]
	sleigh.nextHoof = sleigh.nextHoof % #sleigh.hooves + 1
	if audio then
		audio.PlaybackSpeed = 0.9 + math.random() * 0.2
		audio.Volume = 0.35 + math.random() * 0.25
		audio.TimePosition = 0
		audio:Play()
	end
end

local function play(audio: AudioPlayer?, speed: number?)
	if audio then
		audio.PlaybackSpeed = speed or 1
		audio.TimePosition = 0
		audio:Play()
	end
end

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function animate(sleigh: Sleigh, dt: number, now: number)
	local position = sleigh.root.Position
	local moved = ((position - sleigh.lastPosition) * Vector3.new(1, 0, 1)).Magnitude
	sleigh.lastPosition = position
	local measured = if dt > 0 then math.min(moved / dt, 40) else 0
	sleigh.speed += (measured - sleigh.speed) * math.min(dt * 4, 1)
	local speed = sleigh.speed
	local walking = math.clamp(speed / 3, 0, 1) -- 0 standing, 1 walking

	local before = sleigh.cycle
	sleigh.cycle = (sleigh.cycle + speed * dt / STRIDE) % 1

	-- a hoof comes down as each leg reaches the front of its swing
	if walking > 0.2 then
		for _, offset in LEGS do
			local strike = (0.25 - offset) % 1
			local from, to = before, sleigh.cycle
			if (to >= from and strike > from and strike <= to) or (to < from and (strike > from or strike <= to)) then
				hoof(sleigh)
			end
		end
	end

	local state = sleigh.model:GetAttribute("State")
	if state ~= sleigh.state then
		if state == "Touring" then
			play(sleigh.whinny, 0.95 + math.random() * 0.1)
		end
		sleigh.state = state
	end
	if sleigh.bells then
		local wanted = walking * 0.7
		sleigh.bells.Volume += (wanted - sleigh.bells.Volume) * math.min(dt * 2, 1)
		if sleigh.bells.Volume > 0.02 and not sleigh.bells.IsPlaying then
			sleigh.bells:Play()
		elseif sleigh.bells.Volume <= 0.02 and sleigh.bells.IsPlaying then
			sleigh.bells:Stop()
		end
	end

	for _, horse in sleigh.horses do
		local cycle = (sleigh.cycle + horse.phase) % 1
		local joints = horse.joints

		-- standing about: a toss of the head and a swish of the tail now and then
		if walking < 0.3 then
			if horse.toss <= 0 and math.random() < dt / 5 then
				horse.toss, horse.tossLength = 1.2, 1.2
			end
			if horse.swish <= 0 and math.random() < dt / 3 then
				horse.swish, horse.swishLength = 1.6, 1.6
			end
			if now > sleigh.nextSnort then
				sleigh.nextSnort = now + 8 + math.random() * 10
				play(sleigh.snort, 0.9 + math.random() * 0.2)
			end
		end
		horse.toss = math.max(horse.toss - dt, 0)
		horse.swish = math.max(horse.swish - dt, 0)

		for leg, offset in LEGS do
			local t = (cycle + offset) % 1
			local angle = math.sin(t * 2 * math.pi)
			local swinging = math.cos(t * 2 * math.pi) -- > 0 while the leg moves forward
			local hip = joints["Hip_" .. leg]
			local knee = joints["Knee_" .. leg]
			if hip then
				hip.Transform = CFrame.Angles(angle * HIP_SWING * walking, 0, 0)
			end
			if knee then
				local bend = math.max(swinging, 0) ^ 1.5 * KNEE_LIFT * walking
				knee.Transform = CFrame.Angles(-bend, 0, 0)
			end
		end

		local neck = joints.Neck
		if neck then
			local bob = math.sin(cycle * 4 * math.pi) * math.rad(4) * walking
			local toss = 0
			if horse.toss > 0 then
				local t = 1 - horse.toss / horse.tossLength
				toss = math.sin(t * math.pi) * math.rad(-14) + math.sin(t * math.pi * 3) * math.rad(4)
			end
			local graze = math.rad(3) * (1 - walking) * math.sin(now * 0.4 + horse.phase * 10)
			neck.Transform = CFrame.Angles(bob + toss + graze, 0, 0)
		end

		local tail = joints.Tail
		if tail then
			local sway = math.sin(now * 2.2 + horse.phase * 7) * math.rad(6) * (0.4 + walking * 0.6)
			if horse.swish > 0 then
				local t = 1 - horse.swish / horse.swishLength
				sway += math.sin(t * math.pi * 4) * math.rad(28) * smoothstep(1 - t)
			end
			tail.Transform = CFrame.Angles(math.rad(12) * walking, 0, sway)
		end
	end
end

for _, model in CollectionService:GetTagged(TAG) do
	task.spawn(addSleigh, model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addSleigh)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
	sleighs[model :: Model] = nil
end)

RunService.PreAnimation:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	for model, sleigh in sleighs do
		if not model.Parent then
			sleighs[model] = nil
		elseif (sleigh.root.Position - camera.CFrame.Position).Magnitude < HEAR_FROM then
			animate(sleigh, math.min(dt, 0.1), now)
		else
			sleigh.lastPosition = sleigh.root.Position
			if sleigh.bells and sleigh.bells.IsPlaying then
				sleigh.bells:Stop()
				sleigh.bells.Volume = 0
			end
		end
	end
end)

---------------------------------------------------------------------------
-- The rider's panel
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SleighRideGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 5
gui.Enabled = false

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -24)
panel.Size = UDim2.fromOffset(360, 112)
panel.BackgroundColor3 = RED
panel.BackgroundTransparency = 0.08
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 16)
corner.Parent = panel
local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 3
stroke.Parent = panel
local scale = Instance.new("UIScale")
scale.Parent = panel

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 8)
title.Size = UDim2.new(1, -32, 0, 28)
title.Font = FONT
title.TextSize = 24
title.TextColor3 = GOLD
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Christmas Lights Sleigh Ride"
title.Parent = panel

local where = Instance.new("TextLabel")
where.Name = "Where"
where.BackgroundTransparency = 1
where.Position = UDim2.fromOffset(16, 38)
where.Size = UDim2.new(1, -150, 0, 60)
where.Font = FONT
where.TextSize = 19
where.TextWrapped = true
where.TextColor3 = CREAM
where.TextXAlignment = Enum.TextXAlignment.Left
where.TextYAlignment = Enum.TextYAlignment.Top
where.Text = ""
where.Parent = panel

local getOff = Instance.new("TextButton")
getOff.Name = "GetOff"
getOff.AnchorPoint = Vector2.new(1, 1)
getOff.Position = UDim2.new(1, -14, 1, -14)
getOff.Size = UDim2.fromOffset(120, 56)
getOff.BackgroundColor3 = GREEN
getOff.AutoButtonColor = true
getOff.Font = FONT
getOff.TextSize = 22
getOff.TextColor3 = CREAM
getOff.Text = "Get off"
getOff.Parent = panel
local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 12)
buttonCorner.Parent = getOff
local buttonStroke = Instance.new("UIStroke")
buttonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
buttonStroke.Color = CREAM
buttonStroke.Thickness = 2
buttonStroke.Parent = getOff

local hint = Instance.new("TextLabel")
hint.Name = "KeyHint"
hint.AnchorPoint = Vector2.new(0.5, 0.5)
hint.Position = UDim2.new(0, 0, 0, 0)
hint.Size = UDim2.fromOffset(30, 30)
hint.BackgroundColor3 = CREAM
hint.Font = FONT
hint.TextSize = 18
hint.TextColor3 = GREEN
hint.Parent = getOff
local hintCorner = Instance.new("UICorner")
hintCorner.CornerRadius = UDim.new(1, 0)
hintCorner.Parent = hint

-- Get off: the button, X on a keyboard, B on a gamepad
local context = Instance.new("InputContext")
context.Name = "SleighRideContext"
context.Enabled = false
context.Priority = 50
local getOffAction = Instance.new("InputAction")
getOffAction.Name = "GetOffSleigh"
getOffAction.Type = Enum.InputActionType.Bool
for i, props in { { KeyCode = Enum.KeyCode.X }, { KeyCode = Enum.KeyCode.ButtonB }, { UIButton = getOff } } do
	local binding = Instance.new("InputBinding")
	binding.Name = "GetOffBinding" .. i
	for key, value in props do
		(binding :: any)[key] = value
	end
	binding.Parent = getOffAction
end
getOffAction.Parent = context
context.Parent = gui

local function updateHint()
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		hint.Text = "B"
		hint.Visible = true
	elseif preferred == Enum.PreferredInput.Touch then
		hint.Visible = false
	else
		hint.Text = "X"
		hint.Visible = true
	end
	-- a little smaller on a phone
	local camera = workspace.CurrentCamera
	scale.Scale = if camera and camera.ViewportSize.X < 700 then 0.8 else 1
end
updateHint()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)

local function riding(): boolean
	return player:GetAttribute("OnSleigh") == true
end

local lastRequest = 0
local function requestLeave()
	if riding() and os.clock() - lastRequest > 0.5 then
		lastRequest = os.clock()
		remote:FireServer("Leave")
	end
end
getOffAction.Pressed:Connect(requestLeave)
UserInputService.JumpRequest:Connect(requestLeave)

local function currentSleigh(): Model?
	for model in sleighs do
		return model
	end
	return nil
end

local function updateWhere()
	local model = currentSleigh()
	local state = model and model:GetAttribute("State")
	local stop = model and model:GetAttribute("Stop")
	if state == "Boarding" then
		where.Text = "Get cosy... the horses are setting off in a moment."
	elseif state == "Stopping" then
		where.Text = "Whoa! The sleigh is pulling up."
	elseif stop then
		where.Text = "Now passing:\n" .. tostring(stop)
	else
		where.Text = "Off to see the Christmas lights!"
	end
end

local watching: { RBXScriptConnection } = {}
local function updatePanel()
	local on = riding()
	gui.Enabled = on
	context.Enabled = on
	for _, connection in watching do
		connection:Disconnect()
	end
	table.clear(watching)
	if on then
		local model = currentSleigh()
		if model then
			table.insert(watching, model:GetAttributeChangedSignal("State"):Connect(updateWhere))
			table.insert(watching, model:GetAttributeChangedSignal("Stop"):Connect(updateWhere))
		end
		updateWhere()
	end
end
player:GetAttributeChangedSignal("OnSleigh"):Connect(updatePanel)
gui.Parent = player:WaitForChild("PlayerGui")
updatePanel()
