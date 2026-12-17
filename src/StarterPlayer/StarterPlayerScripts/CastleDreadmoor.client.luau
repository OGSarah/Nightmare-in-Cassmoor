-- CastleDreadmoor (client): the moving and spooky bits of Castle Dreadmoor, the
-- castle on the hill at the end of Wraithwood Road (see CastleDreadmoor.luau).
--   * Swings the spiked logs over Boulder Run (models tagged CastlePendulum),
--     from the server's clock so everyone sees the same swing and the server
--     knows where they are. Each swing whooshes past.
--   * Creepy music, a playlist that fades in once you're inside the castle walls
--     (or in the gate passage) and fades out when you leave.
--   * Around the castle and up the ramp: a howling wind, ravens cawing from the
--     ravens on the battlements (tagged CastleRaven), and now and then a flash
--     of lightning and a roll of thunder.
--   * Five wraiths (models tagged CastleWraith) fly round the castle, weaving
--     in over the courtyard and out past the walls, each on its own route
--     (attributes Radius, RadiusSwing, Height, HeightSwing, Speed, Weave, Phase)
--     worked out from the server's clock so everyone sees them in the same
--     place. Fly close to one and it turns to stare at you and wails. They
--     can't hurt anyone.
--   * The Magic Wand on its pedestal in the Creek Spring gazebo (tagged FloatingWand) bobs
--     and turns slowly. Once someone picks it up (workspace attribute
--     CastleSpellBroken) the logs swing down to a stop and hang still.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local CENTER = Vector3.new(-700, 48, -1560)
local WALL_INSIDE = 76 -- the courtyard reaches this far from the centre (square)
local GATE_OUTER = 97 -- the outer end of the gate passage, east of the centre
local GATE_HALF_WIDTH = 10
local SPOOKY_RADIUS = 270 -- wind, ravens and lightning this close to the centre...
local RAMP_X = { -520, -240 } -- ...and all the way down Boulder Run
local RAMP_HALF_WIDTH = 45

local MUSIC_VOLUME = 0.5
local MUSIC_FADE = 2.5
local PLAYLIST = {
	"rbxassetid://1840777445", -- "Worlds Of Darkness" (APM)
	"rbxassetid://1837040224", -- "Deep Mystery" (APM)
	"rbxassetid://1836979943", -- "Dark Secret" (APM)
}
local SOUNDS = {
	wind = "rbxassetid://78611515604605", -- "Midnight Wind Through Woodland"
	whoosh = "rbxassetid://9119466852", -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"
	ravens = {
		"rbxassetid://9118066001", -- "Raven 4 (SFX)"
		"rbxassetid://9118066003", -- "Raven 5 (SFX)"
		"rbxassetid://9118066014", -- "Raven 3 (SFX)"
	},
	thunder = {
		"rbxassetid://9120016037", -- "Thunder Cracks Big Rumbling Blasts Booming 1 (SFX)"
		"rbxassetid://9120016241", -- "... Booming 4 (SFX)"
		"rbxassetid://9120016256", -- "... Booming 3 (SFX)"
	},
}
local WIND_VOLUME = 0.55
local RAVEN_EVERY = { 6, 14 } -- seconds between caws
local LIGHTNING_EVERY = { 18, 40 }

local random = Random.new()
local player = Players.LocalPlayer

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = source
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function insideWalls(p: Vector3): boolean
	if p.Y < CENTER.Y - 8 or p.Y > CENTER.Y + 90 then
		return false
	end
	local u, v = p.X - CENTER.X, p.Z - CENTER.Z
	if math.abs(u) < WALL_INSIDE and math.abs(v) < WALL_INSIDE then
		return true
	end
	return u > 0 and u < GATE_OUTER and math.abs(v) < GATE_HALF_WIDTH
end

local function nearCastle(p: Vector3): boolean
	local flat = Vector3.new(p.X - CENTER.X, 0, p.Z - CENTER.Z)
	if flat.Magnitude < SPOOKY_RADIUS then
		return true
	end
	return p.X > RAMP_X[1] and p.X < RAMP_X[2] and math.abs(p.Z - CENTER.Z) < RAMP_HALF_WIDTH
end

-- 2D sounds (music, wind and thunder) go through the shared mix (AudioMix)
local function flatSound(name: string, asset: string, looping: boolean, category: AudioMix.Category): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Name = name
	audio.Asset = asset
	audio.Looping = looping
	audio.Volume = 0
	audio.Parent = SoundService
	connect(audio, AudioMix.Output(category))
	return audio
end

---------------------------------------------------------------------------
-- The swinging logs
---------------------------------------------------------------------------

type Swing = { model: Model, rest: CFrame, length: number, amplitude: number, period: number, phase: number, lastSide: number, emitter: AudioEmitter?, whoosh: AudioPlayer?, angle: number }
local swings: { [Model]: Swing } = {}

local function addPendulum(model: Instance)
	if not model:IsA("Model") or swings[model] then
		return
	end
	local swing: Swing = {
		model = model,
		rest = model.WorldPivot,
		length = model:GetAttribute("Length") or 27,
		amplitude = model:GetAttribute("Amplitude") or 58,
		period = model:GetAttribute("Period") or 3.4,
		phase = model:GetAttribute("Phase") or 0,
		lastSide = 0,
		angle = 0,
	}
	local log = model:FindFirstChild("Spiked_Log")
	if log and log:IsA("BasePart") then
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [30] = 0.4, [90] = 0 })
		emitter.Parent = log
		local whoosh = Instance.new("AudioPlayer")
		whoosh.Asset = SOUNDS.whoosh
		whoosh.Volume = 0.7
		whoosh.PlaybackSpeed = 0.55
		whoosh.Parent = log
		connect(whoosh, emitter)
		swing.emitter = emitter
		swing.whoosh = whoosh
	end
	swings[model] = swing
end

CollectionService:GetInstanceAddedSignal("CastlePendulum"):Connect(addPendulum)
CollectionService:GetInstanceRemovedSignal("CastlePendulum"):Connect(function(model)
	swings[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("CastlePendulum") do
	addPendulum(model)
end

local SETTLE_SPEED = 1.2 -- how fast a log eases down to hanging still once the spell breaks

RunService.RenderStepped:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	local stilled = workspace:GetAttribute("CastleSpellBroken") == true
	for model, swing in swings do
		if not model.Parent then
			swings[model] = nil
			continue
		end
		local angle
		if stilled then
			-- the spell's broken: ease down to hanging straight and stay there
			if math.abs(swing.angle) < 0.002 then
				continue
			end
			angle = swing.angle * math.exp(-SETTLE_SPEED * dt)
			if math.abs(angle) < 0.002 then
				angle = 0
			end
		else
			-- same formula as the server's
			angle = math.rad(swing.amplitude) * math.sin(now / swing.period * math.pi * 2 + swing.phase)
		end
		swing.angle = angle
		model:PivotTo(swing.rest * CFrame.Angles(angle, 0, 0))
		if stilled then
			continue
		end
		local side = if angle > 0 then 1 else -1
		if side ~= swing.lastSide then
			swing.lastSide = side
			if swing.whoosh then
				swing.whoosh:Stop()
				swing.whoosh.TimePosition = 0
				swing.whoosh:Play()
			end
		end
	end
end)

---------------------------------------------------------------------------
-- The wraiths
---------------------------------------------------------------------------

local WRAITH_SOUNDS = {
	"rbxassetid://129823359634605", -- "Ghost Wail - Daily Sounds"
	"rbxassetid://9114568392", -- "Ghastly Screams 20 (SFX)"
	"rbxassetid://9114170094", -- "Dream Weirdness Constant 6 (SFX)"
}
local WRAITH_HEAR = 40 -- they wail when you're this close
local WRAITH_STARE = 28 -- and turn to stare at you this close
local WRAITH_WAIL_EVERY = { 7, 12 } -- seconds before the same wraith wails again
local WRAITH_ANY_WAIL_GAP = 2.5 -- seconds between any two wails
local WRAITH_ACTIVE = 700 -- only fly them while you're this close to the castle

type Wraith = {
	model: Model,
	radius: number,
	radiusSwing: number,
	height: number,
	heightSwing: number,
	speed: number,
	weave: number,
	phase: number,
	facing: CFrame?,
	nextWail: number,
}
local wraiths: { [Model]: Wraith } = {}
local lastWail = 0

local function addWraith(model: Instance)
	if not model:IsA("Model") or wraiths[model] then
		return
	end
	local wraith: Wraith = {
		model = model,
		radius = model:GetAttribute("Radius") or 80,
		radiusSwing = model:GetAttribute("RadiusSwing") or 40,
		height = model:GetAttribute("Height") or 80,
		heightSwing = model:GetAttribute("HeightSwing") or 12,
		speed = model:GetAttribute("Speed") or 0.1,
		weave = model:GetAttribute("Weave") or 2,
		phase = model:GetAttribute("Phase") or 0,
		nextWail = 0,
	}
	wraiths[model] = wraith
end

-- The wail lives on the wraith's Body, made the first time it's needed (with
-- streaming on, the Body can arrive after the model, or be streamed in afresh).
local function wailFor(model: Model): AudioPlayer?
	local body = model:FindFirstChild("Body")
	if not (body and body:IsA("BasePart")) then
		return nil
	end
	local wail = body:FindFirstChild("Wraith_Wail") :: AudioPlayer?
	if not wail then
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [25] = 0.5, [80] = 0 })
		emitter.Parent = body
		local newWail = Instance.new("AudioPlayer")
		newWail.Name = "Wraith_Wail"
		newWail.Volume = 0.9
		newWail.Parent = body
		connect(newWail, emitter)
		wail = newWail
	end
	return wail
end
CollectionService:GetInstanceAddedSignal("CastleWraith"):Connect(addWraith)
CollectionService:GetInstanceRemovedSignal("CastleWraith"):Connect(function(model)
	wraiths[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("CastleWraith") do
	addWraith(model)
end

-- where a wraith is at time t: round the castle, swinging in and out and up and down
local function wraithPosition(w: Wraith, t: number): Vector3
	local angle = w.phase + w.speed * t
	local radius = w.radius + w.radiusSwing * math.sin(t * math.abs(w.speed) * w.weave + w.phase * 1.7)
	local y = w.height + w.heightSwing * math.sin(t * 0.35 + w.phase) + 0.6 * math.sin(t * 2.1 + w.phase)
	return Vector3.new(CENTER.X + radius * math.cos(angle), y, CENTER.Z + radius * math.sin(angle))
end

RunService.RenderStepped:Connect(function(dt)
	local me = rootPosition()
	if not me or Vector3.new(me.X - CENTER.X, 0, me.Z - CENTER.Z).Magnitude > WRAITH_ACTIVE then
		return
	end
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	local head = me + Vector3.new(0, 1.5, 0)
	for model, w in wraiths do
		if not model.Parent then
			wraiths[model] = nil
			continue
		end
		local position = wraithPosition(w, now)
		local ahead = wraithPosition(w, now + 0.2)
		local travel = Vector3.new(ahead.X - position.X, 0, ahead.Z - position.Z)
		local distance = (head - position).Magnitude
		local target: CFrame
		if distance < WRAITH_STARE then
			-- turn to stare at you
			target = CFrame.lookAt(position, Vector3.new(head.X, position.Y, head.Z))
		elseif travel.Magnitude > 0.001 then
			-- lean into the flight, swaying a little
			target = CFrame.lookAt(position, position + travel) * CFrame.Angles(math.rad(-14), 0, math.rad(6 * math.sin(now * 1.3 + w.phase)))
		else
			target = CFrame.new(position)
		end
		-- ease the turning so it doesn't snap round
		local rotation = if w.facing then w.facing.Rotation:Lerp(target.Rotation, math.min(1, dt * 4)) else target.Rotation
		w.facing = CFrame.new(position) * rotation
		model:PivotTo(w.facing :: CFrame)

		local wail = if distance < WRAITH_HEAR and clock > w.nextWail and clock - lastWail > WRAITH_ANY_WAIL_GAP then wailFor(model) else nil
		if wail then
			lastWail = clock
			w.nextWail = clock + random:NextNumber(WRAITH_WAIL_EVERY[1], WRAITH_WAIL_EVERY[2])
			wail:Stop()
			wail.Asset = WRAITH_SOUNDS[random:NextInteger(1, #WRAITH_SOUNDS)]
			wail.PlaybackSpeed = random:NextNumber(0.85, 1.05)
			wail.TimePosition = 0
			wail:Play()
		end
	end
end)

---------------------------------------------------------------------------
-- The Magic Wand floating over its pedestal
---------------------------------------------------------------------------

local floating: { [Model]: CFrame } = {}
local function addWand(model: Instance)
	if model:IsA("Model") then
		floating[model] = model:GetPivot()
	end
end
CollectionService:GetInstanceAddedSignal("FloatingWand"):Connect(addWand)
CollectionService:GetInstanceRemovedSignal("FloatingWand"):Connect(function(model)
	floating[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("FloatingWand") do
	addWand(model)
end

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for model, home in floating do
		if not model.Parent then
			floating[model] = nil
			continue
		end
		local bob = math.sin(t * 1.6) * 0.5
		model:PivotTo(CFrame.new(0, bob, 0) * CFrame.new(home.Position) * CFrame.Angles(0, t * 0.8, 0) * home.Rotation)
	end
end)

---------------------------------------------------------------------------
-- Music inside the walls
---------------------------------------------------------------------------

local music = flatSound("CastleMusic", "", false, "Music")
local track = random:NextInteger(1, #PLAYLIST)
music.Asset = PLAYLIST[track]
music.Ended:Connect(function()
	track = track % #PLAYLIST + 1
	music.Asset = PLAYLIST[track]
	music.TimePosition = 0
	if music.Volume > 0 then
		music:Play()
	end
end)

local wind = flatSound("CastleWind", SOUNDS.wind, true, "Ambience")

local function fadeTowards(audio: AudioPlayer, target: number, full: number, dt: number)
	local step = full / MUSIC_FADE * dt
	local volume = audio.Volume
	if volume < target then
		volume = math.min(target, volume + step)
	elseif volume > target then
		volume = math.max(target, volume - step)
	end
	audio.Volume = volume
	if volume > 0 and not audio.IsPlaying then
		audio:Play() -- carries on where it was paused
	elseif volume == 0 and audio.IsPlaying then
		audio:Stop() -- pauses; Play picks up from TimePosition
	end
end

local spooky = false
RunService.Heartbeat:Connect(function(dt)
	local p = rootPosition()
	local inside = p ~= nil and insideWalls(p)
	spooky = p ~= nil and nearCastle(p)
	fadeTowards(music, if inside then MUSIC_VOLUME else 0, MUSIC_VOLUME, dt)
	-- the wind drops a little inside the walls, under the music
	fadeTowards(wind, if inside then WIND_VOLUME * 0.4 elseif spooky then WIND_VOLUME else 0, WIND_VOLUME, dt)
end)

---------------------------------------------------------------------------
-- Ravens
---------------------------------------------------------------------------

local ravenAudio: { [BasePart]: AudioPlayer } = {}

local function ravenSound(body: BasePart): AudioPlayer
	local audio = ravenAudio[body]
	if audio and audio.Parent then
		return audio
	end
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.5, [160] = 0 })
	emitter.Parent = body
	local newAudio = Instance.new("AudioPlayer")
	newAudio.Volume = 1
	newAudio.Parent = body
	connect(newAudio, emitter)
	ravenAudio[body] = newAudio
	return newAudio
end

task.spawn(function()
	while true do
		task.wait(random:NextNumber(RAVEN_EVERY[1], RAVEN_EVERY[2]))
		if not spooky then
			continue
		end
		local camera = workspace.CurrentCamera
		local nearby = {}
		for _, raven in CollectionService:GetTagged("CastleRaven") do
			local body = if raven:IsA("BasePart") then raven else raven:FindFirstChild("Body")
			if body and body:IsA("BasePart") and camera and (body.Position - camera.CFrame.Position).Magnitude < 180 then
				table.insert(nearby, body)
			end
		end
		if #nearby > 0 then
			local body = nearby[random:NextInteger(1, #nearby)]
			local audio = ravenSound(body)
			audio.Asset = SOUNDS.ravens[random:NextInteger(1, #SOUNDS.ravens)]
			audio.PlaybackSpeed = random:NextNumber(0.85, 1.05)
			audio:Stop()
			audio.TimePosition = 0
			audio:Play()
		end
	end
end)

---------------------------------------------------------------------------
-- Lightning and thunder
---------------------------------------------------------------------------

local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "CastleLightning"
flash.Brightness = 0
flash.TintColor = Color3.fromRGB(225, 230, 255)
flash.Enabled = false
flash.Parent = Lighting

local thunder = flatSound("CastleThunder", "", false, "Ambience")

local function strike()
	flash.Enabled = true
	for _, strength in { 0.55, 0.25, 0.7 } do
		flash.Brightness = strength
		local fade = TweenService:Create(flash, TweenInfo.new(random:NextNumber(0.08, 0.16)), { Brightness = 0 })
		fade:Play()
		fade.Completed:Wait()
		task.wait(random:NextNumber(0.03, 0.12))
	end
	flash.Enabled = false
	task.wait(random:NextNumber(0.4, 1.8))
	thunder.Asset = SOUNDS.thunder[random:NextInteger(1, #SOUNDS.thunder)]
	thunder.Volume = random:NextNumber(0.6, 0.9)
	thunder.TimePosition = 0
	thunder:Play()
end

task.spawn(function()
	while true do
		task.wait(random:NextNumber(LIGHTNING_EVERY[1], LIGHTNING_EVERY[2]))
		if spooky then
			strike()
		end
	end
end)
