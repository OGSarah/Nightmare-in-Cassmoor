-- Underworld: the life of the Underworld, on each client (built in Studio under
-- Workspace.Underworld; the gate, ferry and hazards run on the server, see
-- Underworld.luau).
--   * Cerberus's three heads turn to watch you, breathe, and growl when you come
--     close. Pet him and he gives a happy bark.
--   * The shades of the dead drift slowly round the Asphodel Meadows, and the ones
--     queuing for Charon's ferry sway where they stand.
--   * The water is dark and murky down here (terrain water colour is the same
--     everywhere, so each client changes it while its player is underground).
--   * A low, cold drone hangs in the cavern, except in the Elysian Fields.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local player = Players.LocalPlayer
local terrain = workspace.Terrain

local GROWL = "rbxassetid://9114628818" -- "Goliath Vocal Deep Growling Voice 22 (SFX)"
local DRONE = "rbxassetid://9119390925" -- "Space Pod Exterior Constant Rizzy Buzz 4 (SFX)"

local HEAD_TURN = math.rad(40) -- how far each head can turn
local WATCH_DISTANCE = 90
local GROWL_DISTANCE = 45
local DRONE_VOLUME = 0.35

local UNDER_WATER_COLOR = Color3.fromRGB(22, 44, 50)
local UNDER_WATER_TRANSPARENCY = 0.55

local function inUnderworld(position: Vector3): boolean
	if position.Z >= 3880 then
		return math.abs(position.X) < 240 and position.Y < 230
	end
	return position.Z > 3296 and position.X > 50 and position.Y < 112
end

local function inElysium(position: Vector3): boolean
	return position.Z >= 4842 and position.X >= 0
end

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end

local random = Random.new()

---------------------------------------------------------------------------
-- Cerberus
---------------------------------------------------------------------------

type Head = { model: Model, base: CFrame, phase: number, yaw: number }
local heads: { Head } = {}
local cerberus: Model? = nil
local growl: AudioPlayer? = nil
local nextGrowl = 0

local function findCerberus()
	local underworld = workspace:FindFirstChild("Underworld")
	local gate = underworld and underworld:FindFirstChild("Cerberus_Gate")
	local dog = gate and gate:FindFirstChild("Cerberus")
	local headFolder = dog and dog:FindFirstChild("Heads")
	if not (dog and headFolder) or dog == cerberus then
		return
	end
	cerberus = dog :: Model
	heads = {}
	for index, head in headFolder:GetChildren() do
		if head:IsA("Model") and head.PrimaryPart then
			table.insert(heads, { model = head, base = head:GetPivot(), phase = index * 1.3, yaw = 0 })
		end
	end
	local body = dog:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.6, [120] = 0 })
		emitter.Parent = body
		local audio = Instance.new("AudioPlayer")
		audio.Asset = GROWL
		audio.Volume = 1.6
		audio.Parent = body
		connect(audio, emitter)
		growl = audio
	end
	dog:GetAttributeChangedSignal("PettedAt"):Connect(function()
		if growl then
			growl.PlaybackSpeed = 1.6 -- a happy yip
			growl.TimePosition = 0
			growl:Play()
		end
	end)
end

local function updateCerberus(dt: number, myPosition: Vector3?)
	if not (cerberus and cerberus.Parent) then
		return
	end
	local now = os.clock()
	for _, head in heads do
		if not head.model.Parent then
			continue
		end
		local wanted = 0
		if myPosition and (myPosition - head.base.Position).Magnitude < WATCH_DISTANCE then
			local here = head.base:PointToObjectSpace(myPosition)
			wanted = math.clamp(math.atan2(-here.X, -here.Z), -HEAD_TURN, HEAD_TURN)
		else
			wanted = math.sin(now * 0.4 + head.phase) * HEAD_TURN * 0.5 -- sniffing about
		end
		head.yaw += (wanted - head.yaw) * math.min(dt * 3, 1)
		local breathe = math.sin(now * 1.6 + head.phase) * 0.25
		head.model:PivotTo(head.base * CFrame.new(0, breathe, 0) * CFrame.Angles(0, head.yaw, 0) * CFrame.Angles(math.sin(now * 0.9 + head.phase) * 0.05, 0, 0))
	end
	if growl and myPosition and now >= nextGrowl then
		local distance = (myPosition - cerberus:GetPivot().Position).Magnitude
		if distance < GROWL_DISTANCE then
			nextGrowl = now + random:NextNumber(5, 9)
			growl.PlaybackSpeed = random:NextNumber(0.6, 0.8)
			growl.TimePosition = 0
			growl:Play()
		end
	end
end

---------------------------------------------------------------------------
-- Shades
---------------------------------------------------------------------------

type Shade = { model: Model, base: CFrame, radius: number, speed: number, phase: number }
local shades: { [Model]: Shade } = {}

local function findShades()
	local underworld = workspace:FindFirstChild("Underworld")
	if not underworld then
		return
	end
	for _, folderPath in { { "Asphodel_Meadows", "Shades" }, { "Styx", "Waiting_Shades" } } do
		local zone = underworld:FindFirstChild(folderPath[1])
		local folder = zone and zone:FindFirstChild(folderPath[2])
		if folder then
			for _, shade in folder:GetChildren() do
				if shade:IsA("Model") and not shades[shade] and shade:FindFirstChildWhichIsA("BasePart") then
					local wander = shade:GetAttribute("Wander") == true
					shades[shade] = {
						model = shade,
						base = shade:GetPivot(),
						radius = if wander then random:NextNumber(6, 16) else 0,
						speed = random:NextNumber(0.05, 0.12),
						phase = random:NextNumber(0, math.pi * 2),
					}
				end
			end
		end
	end
end

local function updateShades()
	local now = os.clock()
	for model, shade in shades do
		if not model.Parent then
			shades[model] = nil
			continue
		end
		local angle = now * shade.speed + shade.phase
		local offset = Vector3.new(math.cos(angle) * shade.radius, math.sin(now * 0.8 + shade.phase) * 0.5, math.sin(angle) * shade.radius)
		local facing = if shade.radius > 0 then CFrame.Angles(0, -angle, 0) else CFrame.Angles(0, math.sin(now * 0.5 + shade.phase) * 0.2, 0)
		model:PivotTo(CFrame.new(shade.base.Position + offset) * (shade.base - shade.base.Position) * facing)
	end
end

---------------------------------------------------------------------------
-- Water colour and the drone
---------------------------------------------------------------------------

local normalWaterColor = terrain.WaterColor
local normalWaterTransparency = terrain.WaterTransparency
local underground = false

local output = AudioMix.Output("Ambience")
local drone = Instance.new("AudioPlayer")
drone.Name = "UnderworldDrone"
drone.Asset = DRONE
drone.Looping = true
drone.Volume = 0
drone.PlaybackSpeed = 0.5
drone.Parent = SoundService
connect(drone, output)

local function setUnderground(value: boolean)
	if value == underground then
		return
	end
	underground = value
	terrain.WaterColor = if value then UNDER_WATER_COLOR else normalWaterColor
	terrain.WaterTransparency = if value then UNDER_WATER_TRANSPARENCY else normalWaterTransparency
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

local nextSearch = 0
RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and (root :: BasePart).Position
	local below = position ~= nil and inUnderworld(position)
	setUnderground(below)

	local droneTarget = if below and not inElysium(position :: Vector3) then DRONE_VOLUME else 0
	if math.abs(drone.Volume - droneTarget) > 0.001 then
		drone.Volume += (droneTarget - drone.Volume) * math.min(dt * 1.5, 1)
		if drone.Volume > 0.01 and not drone.IsPlaying then
			drone:Play()
		elseif drone.Volume <= 0.01 and drone.IsPlaying then
			drone:Stop()
		end
	end

	-- only bother with the Underworld's moving things while you're down there
	if not below and not (position and position.Z > 3200) then
		return
	end
	local now = os.clock()
	if now >= nextSearch then
		nextSearch = now + 3
		findCerberus()
		findShades()
	end
	updateCerberus(dt, position)
	updateShades()
end)
