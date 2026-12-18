-- RitualAtmosphere: makes the world darker and eerier in the creepy parts of
-- the map. Runs on each client, so only the players who are there see it.
--   * Ritual site (in the courtyard of Castle Dreadmoor): dark and purple near
--     the stone circle, but only while the ritual is being performed (workspace
--     attribute RitualPerforming, set by RitualSystem).
--   * Castle Dreadmoor: a grey, stormy, greenish gloom on the hill and up
--     Boulder Run, thickest inside the walls (CastleDreadmoor.client.luau adds
--     the lightning).
--   * Frostbite Hollow: cold, foggy and dark the deeper you follow the dirt path
--     from the gravel clearing toward Santa and Rudolph's lair.
--   * The Underworld (behind the gate at the end of the creek): ghostly teal on
--     the Acheron and the Styx, grey in the Asphodel Meadows, red by the fire
--     river and Tartarus, dim purple in the Palace of Hades, and bright, warm
--     golden daylight in the Elysian Fields.
--   * The North Pole (Santa's Village): not creepy at all, a cosy pink-and-gold
--     winter dusk so the Christmas lights glow, from the edge of its forest in.
--   * Night: once the black book has been found (workspace attribute
--     NightmareStarted), the whole town fades over about ten seconds from the
--     afternoon to a cold, dark blue night, and every place above is blended
--     from that night instead of from the day.
--   * Christmas morning: once Christmas morning comes (workspace attribute
--     ChristmasMorning, set by Homecoming while the screen is white), the town
--     is a bright, sunny, snowy morning, straight away.
-- Moving between places blends smoothly from one look to the next.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FADE_SPEED = 1.5 -- how quickly the effect follows the player

local RITUAL_CENTER = Vector3.new(-700, 48, -1560)
local RITUAL_FULL_DARK_RADIUS = 75 -- fully dark inside this distance (the whole courtyard)
local RITUAL_FADE_START_RADIUS = 190 -- starts getting darker at this distance

local CASTLE_CENTER = Vector3.new(-700, 48, -1560)
local CASTLE_FULL_RADIUS = 200 -- the whole hilltop
local CASTLE_FADE_START_RADIUS = 470 -- the foot of Boulder Run

local NORTH_POLE_CENTER = Vector3.new(570, 0, -1420)
local NORTH_POLE_FULL_RADIUS = 230 -- the whole island, the moat and most of the forest
local NORTH_POLE_FADE_START_RADIUS = 330 -- the start of the candy-cane path

local FOREST_FADE_START_Z = 2125 -- the archway, where the sky starts to darken
local FOREST_FULL_DARK_Z = 2460 -- fully cold, foggy and dark from here to the lair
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

-- Inside the Underworld: the Acheron tunnel behind the gate, or the great cavern.
local function inUnderworld(position: Vector3): boolean
	if position.Z >= 3880 then
		return math.abs(position.X) < 240 and position.Y < 230
	end
	return position.Z > 3296 and position.X > 50 and position.Y < 112
end

local function underworldZone(test: (position: Vector3) -> boolean): (position: Vector3) -> number
	return function(position)
		return if inUnderworld(position) and test(position) then 1 else 0
	end
end

local function palette(clock: number, brightness: number, ambient: Color3, outdoor: Color3, exposure: number, density: number, color: Color3, decay: Color3, haze: number, saturation: number, contrast: number, tint: Color3): Palette
	return {
		ClockTime = clock,
		Brightness = brightness,
		Ambient = ambient,
		OutdoorAmbient = outdoor,
		ExposureCompensation = exposure,
		AtmosphereDensity = density,
		AtmosphereColor = color,
		AtmosphereDecay = decay,
		AtmosphereHaze = haze,
		Saturation = saturation,
		Contrast = contrast,
		Tint = tint,
	}
end
local rgb = Color3.fromRGB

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
			if not workspace:GetAttribute("RitualPerforming") then
				return 0
			end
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
		name = "Castle",
		-- listed after the ritual so the ritual's own look wins while it's performed
		palette = palette(16.8, 1.6, rgb(112, 120, 118), rgb(128, 136, 132), 0.15, 0.42, rgb(150, 158, 154), rgb(84, 96, 92), 2, -0.3, 0.1, rgb(214, 226, 218)),
		strength = function(position)
			local offset = position - CASTLE_CENTER
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			return math.clamp(
				(CASTLE_FADE_START_RADIUS - distance) / (CASTLE_FADE_START_RADIUS - CASTLE_FULL_RADIUS),
				0,
				1
			)
		end,
	},
	{
		name = "NorthPole",
		palette = palette(17.8, 2, rgb(120, 108, 128), rgb(156, 140, 170), 0.1, 0.3, rgb(214, 206, 236), rgb(150, 110, 160), 1, 0.15, 0.05, rgb(255, 244, 240)),
		strength = function(position)
			local offset = position - NORTH_POLE_CENTER
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			return math.clamp(
				(NORTH_POLE_FADE_START_RADIUS - distance) / (NORTH_POLE_FADE_START_RADIUS - NORTH_POLE_FULL_RADIUS),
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
			if math.abs(position.X) > FOREST_HALF_WIDTH or inUnderworld(position) then
				return 0
			end
			return math.clamp((position.Z - FOREST_FADE_START_Z) / (FOREST_FULL_DARK_Z - FOREST_FADE_START_Z), 0, 1)
		end,
	},
	{
		name = "Styx",
		-- the Acheron tunnel and the River Styx: ghostly teal gloom
		palette = palette(24, 0.3, rgb(46, 66, 76), rgb(30, 46, 56), 0, 0.55, rgb(40, 62, 72), rgb(10, 22, 32), 2, -0.3, 0.15, rgb(190, 228, 235)),
		strength = underworldZone(function(position)
			return position.Z < 4200
		end),
	},
	{
		name = "Asphodel",
		-- grey, dim and still
		palette = palette(24, 0.4, rgb(84, 84, 90), rgb(70, 70, 76), 0, 0.5, rgb(120, 120, 126), rgb(60, 60, 66), 3, -0.75, 0.05, rgb(226, 226, 232)),
		strength = underworldZone(function(position)
			return position.Z >= 4200 and position.Z < 4560
		end),
	},
	{
		name = "Fire",
		-- Phlegethon and Tartarus: red firelight and smoke
		palette = palette(24, 0.4, rgb(96, 44, 32), rgb(70, 30, 20), 0, 0.45, rgb(120, 50, 30), rgb(60, 15, 5), 2, 0.1, 0.25, rgb(255, 212, 190)),
		strength = underworldZone(function(position)
			return (position.Z >= 4560 and position.Z < 4644) or (position.Z >= 4644 and position.X < 0)
		end),
	},
	{
		name = "Palace",
		-- the Palace of Hades: dim, rich purple
		palette = palette(24, 0.4, rgb(76, 64, 84), rgb(56, 48, 64), 0, 0.4, rgb(70, 56, 80), rgb(30, 20, 40), 1.5, -0.15, 0.15, rgb(240, 226, 236)),
		strength = underworldZone(function(position)
			return position.Z >= 4644 and position.Z < 4842 and position.X >= 0
		end),
	},
	{
		name = "Elysium",
		-- the Elysian Fields: warm golden daylight
		palette = palette(14, 3, rgb(160, 148, 118), rgb(190, 178, 146), 0.3, 0.3, rgb(255, 240, 200), rgb(255, 220, 160), 1.5, 0.2, 0.05, rgb(255, 246, 228)),
		strength = underworldZone(function(position)
			return position.Z >= 4842 and position.X >= 0
		end),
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

local NUMBERS = { "ClockTime", "Brightness", "ExposureCompensation", "AtmosphereDensity", "AtmosphereHaze", "Saturation", "Contrast" }
local COLORS = { "Ambient", "OutdoorAmbient", "AtmosphereColor", "AtmosphereDecay", "Tint" }

-- The normal look as a palette (no colour correction).
local base: Palette = {
	ClockTime = normal.ClockTime,
	Brightness = normal.Brightness,
	Ambient = normal.Ambient,
	OutdoorAmbient = normal.OutdoorAmbient,
	ExposureCompensation = normal.ExposureCompensation,
	AtmosphereDensity = normal.AtmosphereDensity,
	AtmosphereColor = normal.AtmosphereColor,
	AtmosphereDecay = normal.AtmosphereDecay,
	AtmosphereHaze = normal.AtmosphereHaze,
	Saturation = 0,
	Contrast = 0,
	Tint = Color3.new(1, 1, 1),
}

local function blend(from: Palette, to: Palette, t: number): Palette
	local result = table.clone(from)
	for _, key in NUMBERS do
		result[key] = lerp(from[key], to[key], t)
	end
	for _, key in COLORS do
		result[key] = from[key]:Lerp(to[key], t)
	end
	return result
end

-- A zone's palette, with the clock moved forward from the normal time (so dusk
-- falls first on the way to midnight instead of running the clock backwards).
local function forward(zonePalette: Palette): Palette
	local target = table.clone(zonePalette)
	while target.ClockTime < normal.ClockTime do
		target.ClockTime += 24
	end
	return target
end

local function apply(look: Palette)
	Lighting.ClockTime = look.ClockTime % 24
	Lighting.Brightness = look.Brightness
	Lighting.Ambient = look.Ambient
	Lighting.OutdoorAmbient = look.OutdoorAmbient
	Lighting.ExposureCompensation = look.ExposureCompensation
	if atmosphere then
		atmosphere.Density = look.AtmosphereDensity
		atmosphere.Color = look.AtmosphereColor
		atmosphere.Decay = look.AtmosphereDecay
		atmosphere.Haze = look.AtmosphereHaze
	end
	local changed = math.abs(look.Saturation) > 0.001 or math.abs(look.Contrast) > 0.001 or look.Tint ~= Color3.new(1, 1, 1)
	colorCorrection.Enabled = changed
	colorCorrection.Saturation = look.Saturation
	colorCorrection.Contrast = look.Contrast
	colorCorrection.TintColor = look.Tint
end

-- Night after the black book is found: cold and dark blue, but light enough to
-- find your way, with the Christmas lights glowing.
local NIGHT_FADE_SECONDS = 10
local day: Palette = base
local night: Palette = {
	ClockTime = 21.6,
	Brightness = 1.3,
	Ambient = rgb(52, 58, 84),
	OutdoorAmbient = rgb(92, 102, 140),
	ExposureCompensation = 0.15,
	AtmosphereDensity = 0.36,
	AtmosphereColor = rgb(58, 68, 98),
	AtmosphereDecay = rgb(26, 32, 58),
	AtmosphereHaze = 1.2,
	Saturation = -0.15,
	Contrast = 0.08,
	Tint = rgb(215, 222, 255),
}
local nightAmount = if workspace:GetAttribute("NightmareStarted") then 1 else 0
if nightAmount > 0 then
	base = blend(day, forward(night), nightAmount)
end

-- Christmas morning: bright sun on the snow, a clear blue sky.
local morning: Palette = {
	ClockTime = 9,
	Brightness = 3,
	Ambient = rgb(130, 130, 140),
	OutdoorAmbient = rgb(165, 170, 185),
	ExposureCompensation = 0.15,
	AtmosphereDensity = 0.28,
	AtmosphereColor = rgb(205, 220, 240),
	AtmosphereDecay = rgb(140, 165, 205),
	AtmosphereHaze = 0.6,
	Saturation = 0.12,
	Contrast = 0.05,
	Tint = rgb(255, 250, 242),
}
local isMorning = workspace:GetAttribute("ChristmasMorning") == true
if isMorning then
	base = morning
end

-- The Christmas lights sleigh ride (SleighRide.luau): night falls for whoever's
-- riding (player attribute OnSleigh), clear and dark so the lights stand out,
-- whatever the time of day, and lifts again when they get off.
local TOUR_FADE_SECONDS = 4
local tourNight: Palette = {
	ClockTime = 22,
	Brightness = 1.1,
	Ambient = rgb(44, 50, 78),
	OutdoorAmbient = rgb(78, 88, 128),
	ExposureCompensation = 0.25,
	AtmosphereDensity = 0.3,
	AtmosphereColor = rgb(50, 60, 92),
	AtmosphereDecay = rgb(22, 28, 54),
	AtmosphereHaze = 0.8,
	Saturation = 0.05,
	Contrast = 0.1,
	Tint = rgb(225, 230, 255),
}
local tourAmount = if player:GetAttribute("OnSleigh") then 1 else 0

local current: Palette = table.clone(base)
local settled = true
local snap = false

RunService.RenderStepped:Connect(function(dt)
	if not isMorning and workspace:GetAttribute("ChristmasMorning") then
		isMorning = true
		base = morning
		snap = true -- the screen is white: change straight away
	end
	local wantNight = if workspace:GetAttribute("NightmareStarted") then 1 else 0
	if not isMorning and nightAmount ~= wantNight then
		local step = dt / NIGHT_FADE_SECONDS
		nightAmount = if wantNight > nightAmount then math.min(nightAmount + step, wantNight) else math.max(nightAmount - step, wantNight)
		base = blend(day, forward(night), nightAmount)
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	local wantTour = if player:GetAttribute("OnSleigh") then 1 else 0
	if tourAmount ~= wantTour then
		local step = dt / TOUR_FADE_SECONDS
		tourAmount = if wantTour > tourAmount then math.min(tourAmount + step, wantTour) else math.max(tourAmount - step, wantTour)
	end

	local target = if tourAmount > 0 then blend(base, forward(tourNight), tourAmount) else base
	if root then
		local bestZone, bestStrength = nil, 0
		for _, zone in ZONES do
			local strength = zone.strength(root.Position)
			if strength > bestStrength then
				bestZone, bestStrength = zone, strength
			end
		end
		if bestZone then
			target = blend(target, forward(bestZone.palette), bestStrength)
		end
	end

	if snap then
		snap = false
		current = table.clone(target)
		apply(current)
		settled = true
		return
	end

	-- follow the target smoothly, and stop working once it's reached
	local t = math.min(dt * FADE_SPEED, 1)
	local difference = 0
	for _, key in NUMBERS do
		difference += math.abs(current[key] - target[key])
	end
	for _, key in COLORS do
		local a, b = current[key], target[key]
		difference += math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
	end
	if difference < 0.002 then
		if not settled then
			current = table.clone(target)
			apply(current)
			settled = true
		end
		return
	end
	settled = false
	current = blend(current, target, t)
	apply(current)
end)
