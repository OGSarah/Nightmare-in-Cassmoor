-- HollowAir: fog and damp, cold air in Frostbite Hollow, on each client.
-- RitualAtmosphere already darkens the sky and thickens the haze; this adds:
--   * ground fog: big, slow, pale banks of mist rolling low between the trees,
--   * damp air: a fine, cold mist of tiny droplets drifting down around you,
--   * breath: every player in the hollow puffs out a cloud of frosty breath.
-- All three fade in from where the creepy trees start, are thickest deep in the
-- hollow, and stop at the lair door (the lair has its own air).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FADE_START_Z = 1680 -- just past the archway, where the fog starts creeping in
local FULL_Z = 2150 -- full fog from here
local LAIR_DOOR_Z = 2790 -- none inside the lair
local HALF_WIDTH = 260

local FOG_RATE = 26 -- fog puffs a second at full strength
local DAMP_RATE = 90 -- droplets a second at full strength
local BREATH_GAP = { 2.6, 4 } -- seconds between breaths
local BREATH_RADIUS = 120 -- show breath for players this close to the camera

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local player = Players.LocalPlayer
local random = Random.new()

local function strengthAt(position: Vector3): number
	if math.abs(position.X) > HALF_WIDTH or position.Z > LAIR_DOOR_Z then
		return 0
	end
	return math.clamp((position.Z - FADE_START_Z) / (FULL_Z - FADE_START_Z), 0, 1)
end

-- An invisible box that follows the camera; particles spawn anywhere inside it
-- and stay where they are in the world.
local function makeVolume(name: string, size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.Parent = workspace
	return part
end

local fogVolume = makeVolume("HollowFogVolume", Vector3.new(170, 4, 170))
local fog = Instance.new("ParticleEmitter")
fog.Name = "GroundFog"
fog.Texture = SMOKE
fog.Shape = Enum.ParticleEmitterShape.Box
fog.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
fog.Color = ColorSequence.new(Color3.fromRGB(176, 186, 200))
fog.LightInfluence = 1
fog.LightEmission = 0
fog.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(1, 30) })
fog.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.8),
	NumberSequenceKeypoint.new(0.7, 0.83),
	NumberSequenceKeypoint.new(1, 1),
})
fog.Lifetime = NumberRange.new(10, 16)
fog.Speed = NumberRange.new(0.4, 1.4)
fog.SpreadAngle = Vector2.new(180, 10)
fog.RotSpeed = NumberRange.new(-6, 6)
fog.Rotation = NumberRange.new(0, 360)
fog.Acceleration = Vector3.new(0.6, 0, 0.2) -- drifts with the wind
fog.Rate = 0
fog.Parent = fogVolume

local dampVolume = makeVolume("HollowDampVolume", Vector3.new(60, 22, 60))
local damp = Instance.new("ParticleEmitter")
damp.Name = "DampAir"
damp.Texture = SPARKLE
damp.Shape = Enum.ParticleEmitterShape.Box
damp.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
damp.Color = ColorSequence.new(Color3.fromRGB(205, 220, 235))
damp.LightInfluence = 0.8
damp.LightEmission = 0.2
damp.Size = NumberSequence.new(0.09)
damp.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.45),
	NumberSequenceKeypoint.new(0.8, 0.5),
	NumberSequenceKeypoint.new(1, 1),
})
damp.Lifetime = NumberRange.new(5, 8)
damp.Speed = NumberRange.new(0.2, 0.6)
damp.SpreadAngle = Vector2.new(180, 180)
damp.Acceleration = Vector3.new(0.5, -0.6, 0.15)
damp.Rate = 0
damp.Parent = dampVolume

---------------------------------------------------------------------------
-- Breath
---------------------------------------------------------------------------

type Breather = { emitter: ParticleEmitter, nextAt: number }
local breathers: { [Model]: Breather } = {}

local function makeBreath(head: BasePart): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Name = "BreathAttachment"
	attachment.Position = Vector3.new(0, -0.25, -0.55) -- in front of the mouth
	attachment.Parent = head
	local breath = Instance.new("ParticleEmitter")
	breath.Name = "FrostyBreath"
	breath.Texture = SMOKE
	breath.EmissionDirection = Enum.NormalId.Front
	breath.Color = ColorSequence.new(Color3.fromRGB(235, 240, 248))
	breath.LightInfluence = 0.7
	breath.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.6) })
	breath.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	breath.Lifetime = NumberRange.new(1.1, 1.7)
	breath.Speed = NumberRange.new(1.2, 2.2)
	breath.SpreadAngle = Vector2.new(18, 18)
	breath.Acceleration = Vector3.new(0.4, 0.5, 0)
	breath.Drag = 1.5
	breath.Rate = 0
	breath.Parent = attachment
	return breath
end

local function updateBreath(now: number, focus: Vector3)
	local seen = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			seen[character] = true
			local near = (head.Position - focus).Magnitude < BREATH_RADIUS
			if near and strengthAt(head.Position) > 0.3 then
				local breather = breathers[character]
				if not breather or not breather.emitter.Parent then
					breather = { emitter = makeBreath(head), nextAt = now + random:NextNumber(0, 1.5) }
					breathers[character] = breather
				end
				if now >= breather.nextAt then
					breather.nextAt = now + random:NextNumber(BREATH_GAP[1], BREATH_GAP[2])
					breather.emitter:Emit(random:NextInteger(5, 8))
				end
			end
		end
	end
	for character in breathers do
		if not seen[character] then
			breathers[character] = nil
		end
	end
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

local breathCheckAt = 0

RunService.PreRender:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.CFrame.Position
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local where = if root and root:IsA("BasePart") then root.Position else focus
	local strength = strengthAt(where)

	fog.Rate = FOG_RATE * strength
	damp.Rate = DAMP_RATE * strength
	if strength > 0 then
		-- keep the fog low on the ground around you, and the droplets in the air
		fogVolume.CFrame = CFrame.new(focus.X, where.Y - 1, focus.Z)
		dampVolume.CFrame = CFrame.new(focus.X, focus.Y + 4, focus.Z)
	end

	local now = os.clock()
	if now >= breathCheckAt then
		breathCheckAt = now + 0.25
		updateBreath(now, focus)
	end
end)
