-- Spirits (client): makes the spirits look like spirits, and makes their touch
-- feel cold. The spirits themselves move on the server (EnemyAI/Spirits).
--
-- Evil spirits (tagged "EvilSpirit") can only be seen up close: fully there
-- within NEAR studs of you, fading to nothing by FAR, so they seem to come out
-- of the dark. Their glow and mist fade with them. One that has just touched
-- someone (Faded attribute) fades right out.
-- The elves' ghosts (tagged "ElfSpirit", from ElfGhosts) are seen from further
-- off, so you can get out of their way. When one is set free its tag comes off
-- and it shows as it really is again.
-- A light with a Brightness attribute (a ghost's red glow, which the server
-- flares) is faded from that brightness instead of its starting one.
--
-- When a spirit touches you (your ChilledUntil attribute), the screen turns
-- icy blue with frost creeping in from the edges, and ice crackles, for as
-- long as the chill lasts.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AudioMix = require(ReplicatedStorage.Modules.AudioMix)

local player = Players.LocalPlayer

local CHILL_SOUND = "rbxassetid://9125611419"
local FROST = Color3.fromRGB(200, 235, 255)

type Look = {
	near: number,
	far: number,
	parts: { [BasePart]: number }, -- each part and its own transparency
	lights: { [PointLight]: number },
	emitters: { ParticleEmitter },
	fade: number, -- 0..1 extra fade from Faded/Freed, eased toward its goal
}

local looks: { [Model]: Look } = {}

local function track(model: Instance, near: number, far: number)
	if not model:IsA("Model") or looks[model] then
		return
	end
	local look: Look = { near = near, far = far, parts = {}, lights = {}, emitters = {}, fade = 0 }
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			look.parts[item] = item.Transparency
		elseif item:IsA("PointLight") then
			look.lights[item] = item.Brightness
		elseif item:IsA("ParticleEmitter") then
			table.insert(look.emitters, item)
		end
	end
	looks[model] = look
end

local function untrack(model: Instance)
	local look = looks[model :: Model]
	looks[model :: Model] = nil
	if look then
		for part in look.parts do
			part.LocalTransparencyModifier = 0
		end
		for light, brightness in look.lights do
			if light.Parent then
				light.Brightness = light:GetAttribute("Brightness") or brightness
			end
		end
		for _, emitter in look.emitters do
			emitter.Enabled = true
		end
	end
end

for tag, range in { EvilSpirit = { 22, 60 }, ElfSpirit = { 50, 110 } } do
	for _, model in CollectionService:GetTagged(tag) do
		track(model, range[1], range[2])
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(model)
		-- give a streamed-in model a moment to arrive whole
		task.defer(track, model, range[1], range[2])
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
end

RunService.RenderStepped:Connect(function(dt)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position else camera.CFrame.Position
	for model, look in looks do
		local body = model.PrimaryPart
		if not body or not model.Parent then
			continue
		end
		local goalFade = if model:GetAttribute("Faded") or model:GetAttribute("Freed") then 1 else 0
		look.fade += (goalFade - look.fade) * math.min(dt * 2, 1)
		local distance = (body.Position - from).Magnitude
		local seen = 1 - math.clamp((distance - look.near) / (look.far - look.near), 0, 1)
		-- a slow shimmer so they never sit still
		local shimmer = 0.85 + 0.15 * math.sin(os.clock() * 2.3 + body.Position.X)
		local visible = seen * (1 - look.fade) * shimmer
		local hidden = 1 - visible
		for part in look.parts do
			part.LocalTransparencyModifier = hidden
		end
		for light, brightness in look.lights do
			local base = light:GetAttribute("Brightness")
			light.Brightness = (if typeof(base) == "number" then base else brightness) * visible
		end
		for _, emitter in look.emitters do
			emitter.Enabled = visible > 0.08
		end
	end
end)

---------------------------------------------------------------------------
-- The chill
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SpiritChill"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- frost creeping in from each edge
local edges = {}
for _, side in { "Top", "Bottom", "Left", "Right" } do
	local frame = Instance.new("Frame")
	frame.Name = side
	frame.BackgroundColor3 = FROST
	frame.BorderSizePixel = 0
	local vertical = side == "Top" or side == "Bottom"
	frame.Size = if vertical then UDim2.fromScale(1, 0.32) else UDim2.fromScale(0.26, 1)
	frame.Position = if side == "Bottom"
		then UDim2.fromScale(0, 0.68)
		elseif side == "Right" then UDim2.fromScale(0.74, 0)
		else UDim2.fromScale(0, 0)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = if side == "Top" then 90 elseif side == "Bottom" then 270 elseif side == "Left" then 0 else 180
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.35, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	table.insert(edges, frame)
end

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "SpiritChillTint"
tint.Enabled = false

local chillAudio = Instance.new("AudioPlayer")
chillAudio.Name = "SpiritChillSound"
chillAudio.Asset = CHILL_SOUND
chillAudio.Volume = 0.9
chillAudio.Parent = gui
AudioMix.Connect(chillAudio, "Effects")

local chillToken = 0

local function chillUntil(untilTime: number)
	local seconds = untilTime - workspace:GetServerTimeNow()
	if seconds <= 0 then
		return
	end
	chillToken += 1
	local token = chillToken
	tint.Parent = workspace.CurrentCamera
	tint.Enabled = true
	gui.Enabled = true
	chillAudio.TimePosition = 0
	chillAudio:Play()

	local inInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(tint, inInfo, {
		TintColor = Color3.fromRGB(185, 220, 255),
		Saturation = -0.45,
		Brightness = 0.05,
	}):Play()
	for _, frame in edges do
		TweenService:Create(frame, inInfo, { BackgroundTransparency = 0 }):Play()
	end

	task.delay(math.max(seconds - 1.2, 0.3), function()
		if token ~= chillToken then
			return
		end
		local outInfo = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(tint, outInfo, {
			TintColor = Color3.new(1, 1, 1),
			Saturation = 0,
			Brightness = 0,
		}):Play()
		for _, frame in edges do
			TweenService:Create(frame, outInfo, { BackgroundTransparency = 1 }):Play()
		end
		task.wait(1.25)
		if token == chillToken then
			tint.Enabled = false
			gui.Enabled = false
		end
	end)
end

player:GetAttributeChangedSignal("ChilledUntil"):Connect(function()
	local untilTime = player:GetAttribute("ChilledUntil")
	if typeof(untilTime) == "number" then
		chillUntil(untilTime)
	end
end)
