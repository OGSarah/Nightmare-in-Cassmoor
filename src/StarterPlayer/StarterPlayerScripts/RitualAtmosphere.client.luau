-- RitualAtmosphere: makes the world darker and eerier as the local player
-- gets close to the ritual site. Runs on each client, so only players near the
-- site see the darkness.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RITUAL_CENTER = Vector3.new(157, 0, -1277)
local FULL_DARK_RADIUS = 75 -- fully dark inside this distance (the moat is 50)
local FADE_START_RADIUS = 190 -- starts getting darker at this distance
local FADE_SPEED = 1.5 -- how quickly the effect follows the player

local DARK = {
	ClockTime = 24, -- midnight; lerped forward from the normal time so dusk falls first
	-- tuned in a playtest: dark and purple, but players can still see the path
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
}

local player = Players.LocalPlayer
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

local normal = {
	ClockTime = Lighting.ClockTime,
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ExposureCompensation = Lighting.ExposureCompensation,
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

local function apply(t: number)
	local clock = lerp(normal.ClockTime, DARK.ClockTime, t)
	Lighting.ClockTime = clock % 24
	Lighting.Brightness = lerp(normal.Brightness, DARK.Brightness, t)
	Lighting.Ambient = normal.Ambient:Lerp(DARK.Ambient, t)
	Lighting.OutdoorAmbient = normal.OutdoorAmbient:Lerp(DARK.OutdoorAmbient, t)
	Lighting.ExposureCompensation = lerp(normal.ExposureCompensation, DARK.ExposureCompensation, t)

	if atmosphere then
		atmosphere.Density = lerp(normal.AtmosphereDensity, DARK.AtmosphereDensity, t)
		atmosphere.Color = normal.AtmosphereColor:Lerp(DARK.AtmosphereColor, t)
		atmosphere.Decay = normal.AtmosphereDecay:Lerp(DARK.AtmosphereDecay, t)
		atmosphere.Haze = lerp(normal.AtmosphereHaze, DARK.AtmosphereHaze, t)
	end

	colorCorrection.Enabled = t > 0
	colorCorrection.Saturation = DARK.Saturation * t
	colorCorrection.Contrast = DARK.Contrast * t
	colorCorrection.TintColor = Color3.new(1, 1, 1):Lerp(DARK.Tint, t)
end

local current = 0

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target = 0
	if root then
		local offset = root.Position - RITUAL_CENTER
		local distance = Vector2.new(offset.X, offset.Z).Magnitude
		target = math.clamp((FADE_START_RADIUS - distance) / (FADE_START_RADIUS - FULL_DARK_RADIUS), 0, 1)
	end

	local nextValue = current + (target - current) * math.min(dt * FADE_SPEED, 1)
	if math.abs(nextValue - target) < 0.001 then
		nextValue = target
	end
	if nextValue ~= current then
		current = nextValue
		apply(current)
	end
end)
