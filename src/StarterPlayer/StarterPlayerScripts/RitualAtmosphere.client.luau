-- RitualAtmosphere: makes the world darker and eerier in the creepy parts of
-- the map. Runs on each client, so only the players who are there see it.
--   * Ritual site: dark and purple as you get close to the stone circle.
--   * Frostbite Hollow: cold, foggy and dark the deeper you follow the dirt path
--     from the gravel clearing toward Santa and Rudolph's lair.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FADE_SPEED = 1.5 -- how quickly the effect follows the player

local RITUAL_CENTER = Vector3.new(157, 0, -1277)
local RITUAL_FULL_DARK_RADIUS = 75 -- fully dark inside this distance (the moat is 50)
local RITUAL_FADE_START_RADIUS = 190 -- starts getting darker at this distance

local FOREST_FADE_START_Z = 1565 -- the archway, where the sky starts to darken
local FOREST_FULL_DARK_Z = 1900 -- fully cold, foggy and dark from here to the lair
local FOREST_HALF_WIDTH = 260 -- the forest fills the map from side to side

type Palette = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ExposureCompensation: number,
	AtmosphereDensity: number,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	AtmosphereHaze: number,
	Saturation: number,
	Contrast: number,
	Tint: Color3,
}

type Zone = {
	name: string,
	palette: Palette,
	strength: (position: Vector3) -> number, -- 0 = normal, 1 = fully dark
}

local ZONES: { Zone } = {
	{
		name = "Ritual",
		-- tuned in a playtest: dark and purple, but players can still see the path
		palette = {
			ClockTime = 24, -- midnight; lerped forward from the normal time so dusk falls first
			Brightness = 1.2,
			Ambient = Color3.fromRGB(85, 70, 115),
			OutdoorAmbient = Color3.fromRGB(95, 80, 130),
			ExposureCompensation = 0,
			AtmosphereDensity = 0.5,
			AtmosphereColor = Color3.fromRGB(60, 45, 80),
			AtmosphereDecay = Color3.fromRGB(20, 10, 35),
			AtmosphereHaze = 2.5,
			Saturation = -0.45,
			Contrast = 0.15,
			Tint = Color3.fromRGB(205, 195, 255),
		},
		strength = function(position)
			local offset = position - RITUAL_CENTER
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			return math.clamp(
				(RITUAL_FADE_START_RADIUS - distance) / (RITUAL_FADE_START_RADIUS - RITUAL_FULL_DARK_RADIUS),
				0,
				1
			)
		end,
	},
	{
		name = "FrostbiteHollow",
		-- thick, damp, cold blue-grey fog under a dusk sky (HollowAir adds the
		-- ground fog, the damp droplets in the air and frosty breath)
		palette = {
			ClockTime = 22,
			Brightness = 0.9,
			Ambient = Color3.fromRGB(66, 75, 92),
			OutdoorAmbient = Color3.fromRGB(80, 88, 106),
			ExposureCompensation = 0,
			AtmosphereDensity = 0.68,
			AtmosphereColor = Color3.fromRGB(150, 158, 170),
			AtmosphereDecay = Color3.fromRGB(72, 78, 96),
			AtmosphereHaze = 3.8,
			Saturation = -0.4,
			Contrast = 0.12,
			Tint = Color3.fromRGB(200, 212, 238),
		},
		strength = function(position)
			if math.abs(position.X) > FOREST_HALF_WIDTH then
				return 0
			end
			return math.clamp((position.Z - FOREST_FADE_START_Z) / (FOREST_FULL_DARK_Z - FOREST_FADE_START_Z), 0, 1)
		end,
	},
}

local player = Players.LocalPlayer
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

local normal = {
	ClockTime = Lighting.ClockTime,
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ExposureCompensation = Lighting.ExposureCompensation,
	AtmosphereDensity = 0,
	AtmosphereColor = Color3.new(),
	AtmosphereDecay = Color3.new(),
	AtmosphereHaze = 0,
}
if atmosphere then
	normal.AtmosphereDensity = atmosphere.Density
	normal.AtmosphereColor = atmosphere.Color
	normal.AtmosphereDecay = atmosphere.Decay
	normal.AtmosphereHaze = atmosphere.Haze
end

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "RitualColorCorrection"
colorCorrection.Enabled = false
colorCorrection.Parent = Lighting

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function apply(dark: Palette, t: number)
	local clock = lerp(normal.ClockTime, dark.ClockTime, t)
	Lighting.ClockTime = clock % 24
	Lighting.Brightness = lerp(normal.Brightness, dark.Brightness, t)
	Lighting.Ambient = normal.Ambient:Lerp(dark.Ambient, t)
	Lighting.OutdoorAmbient = normal.OutdoorAmbient:Lerp(dark.OutdoorAmbient, t)
	Lighting.ExposureCompensation = lerp(normal.ExposureCompensation, dark.ExposureCompensation, t)

	if atmosphere then
		atmosphere.Density = lerp(normal.AtmosphereDensity, dark.AtmosphereDensity, t)
		atmosphere.Color = normal.AtmosphereColor:Lerp(dark.AtmosphereColor, t)
		atmosphere.Decay = normal.AtmosphereDecay:Lerp(dark.AtmosphereDecay, t)
		atmosphere.Haze = lerp(normal.AtmosphereHaze, dark.AtmosphereHaze, t)
	end

	colorCorrection.Enabled = t > 0
	colorCorrection.Saturation = dark.Saturation * t
	colorCorrection.Contrast = dark.Contrast * t
	colorCorrection.TintColor = Color3.new(1, 1, 1):Lerp(dark.Tint, t)
end

local current = 0
local activeZone: Zone = ZONES[1]

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	local bestZone, target = activeZone, 0
	if root then
		for _, zone in ZONES do
			local strength = zone.strength(root.Position)
			if strength > target then
				bestZone, target = zone, strength
			end
		end
	end

	-- The zones are far apart, but if the player somehow jumps from one to the
	-- other (a respawn or teleport), fade back to normal before switching colours.
	if bestZone ~= activeZone then
		if current > 0 then
			target = 0
		else
			activeZone = bestZone
		end
	end

	local nextValue = current + (target - current) * math.min(dt * FADE_SPEED, 1)
	if math.abs(nextValue - target) < 0.001 then
		nextValue = target
	end
	if nextValue ~= current then
		current = nextValue
		apply(activeZone.palette, current)
	end
end)
