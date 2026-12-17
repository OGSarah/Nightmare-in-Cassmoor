-- CreepyDolls: the old Christmas dolls in Santa's lair.
-- Each doll is a Model tagged "CreepyDoll" (built in Studio) with a "Head" part that
-- has its face, hair and hat welded to it.
--   * The dolls never move while you are looking at them. When you look away,
--     their heads turn to face you, so whenever you look back they are staring.
--   * Their little red eyes glow brighter when you get close.
--   * Now and then a doll somewhere behind you giggles (a child's giggle, slowed
--     right down), and a broken music box plays a warped tune by the toy bench.
-- This all runs on each player's own client, so each player sees the dolls
-- staring at them.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TAG = "CreepyDoll"
local WATCH_DISTANCE = 50 -- dolls this close turn to watch you
local GLOW_DISTANCE = 16
local MAX_TURN = math.rad(120) -- how far a head can turn from straight ahead
local MAX_TILT = math.rad(35)
local LAIR_Z = 3350 -- the lair door; the lair is further south (+Z)
local LAIR_HALF_WIDTH = 75
local LAIR_END_Z = 3560 -- the back of the cavern (the Underworld is further on)

local GIGGLE_ASSET = "rbxassetid://9113784466" -- "Child Giggle 1 (SFX)", Pro Sound Effects
local MUSIC_BOX_ASSET = "rbxassetid://9117044359" -- "Music Box Wind Up 1 (SFX)", Pro Sound Effects
local GIGGLE_GAP = { 16, 34 } -- seconds between giggles
local MUSIC_BOX_POSITION = Vector3.new(-44, 103, 3452) -- the broken toys bench

local player = Players.LocalPlayer
local random = Random.new()

type Doll = {
	model: Model,
	head: BasePart,
	rest: CFrame, -- the head looking straight ahead
	glows: { PointLight },
}

local dolls: { [Model]: Doll } = {}

local function addDoll(model: Instance)
	if not model:IsA("Model") or dolls[model] then
		return
	end
	local head = model:WaitForChild("Head", 10)
	if not head or not head:IsA("BasePart") then
		return
	end
	local glows = {}
	for _, light in model:GetDescendants() do
		if light:IsA("PointLight") then
			table.insert(glows, light)
		end
	end
	dolls[model] = { model = model, head = head, rest = head.CFrame, glows = glows }
end

local function removeDoll(model: Instance)
	dolls[model :: Model] = nil
end

for _, model in CollectionService:GetTagged(TAG) do
	task.spawn(addDoll, model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addDoll)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeDoll)

local function isOnScreen(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local point, inFront = camera:WorldToViewportPoint(position)
	local size = camera.ViewportSize
	return inFront and point.X > -40 and point.X < size.X + 40 and point.Y > -40 and point.Y < size.Y + 40
end

-- The head's CFrame looking at `target`, kept within how far a neck can turn.
local function lookingAt(doll: Doll, target: Vector3): CFrame
	local rest = doll.rest
	local offset = rest:PointToObjectSpace(target)
	local yaw = math.clamp(math.atan2(-offset.X, -offset.Z), -MAX_TURN, MAX_TURN)
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	local pitch = math.clamp(math.atan2(offset.Y, flat), -MAX_TILT, MAX_TILT)
	return rest * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
end

local function inLair(position: Vector3): boolean
	return position.Z > LAIR_Z and position.Z < LAIR_END_Z and math.abs(position.X) < LAIR_HALF_WIDTH
end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local soundFolder = Instance.new("Folder")
soundFolder.Name = "DollSounds"
soundFolder.Parent = workspace

local function makeSpeaker(name: string, asset: string, volume: number, speed: number, looping: boolean, hearing: number): (BasePart, AudioPlayer)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Parent = soundFolder

	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [hearing * 0.4] = 0.6, [hearing] = 0 })
	emitter.Parent = part
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed
	audio.Looping = looping
	audio.Parent = part
	-- an echo, like the rest of the lair
	local reverb = Instance.new("AudioReverb")
	reverb.DecayTime = 3.5
	reverb.WetLevel = -4
	reverb.Parent = part
	local wire1 = Instance.new("Wire")
	wire1.SourceInstance = audio
	wire1.TargetInstance = reverb
	wire1.Parent = audio
	local wire2 = Instance.new("Wire")
	wire2.SourceInstance = reverb
	wire2.TargetInstance = emitter
	wire2.Parent = reverb
	return part, audio
end

local giggleSpeaker, giggle = makeSpeaker("DollGiggle", GIGGLE_ASSET, 1.6, 0.62, false, 60)
local musicBoxSpeaker, musicBox = makeSpeaker("MusicBox", MUSIC_BOX_ASSET, 1.1, 0.72, true, 45)
musicBoxSpeaker.Position = MUSIC_BOX_POSITION

local nextGiggle = os.clock() + random:NextNumber(GIGGLE_GAP[1], GIGGLE_GAP[2])

-- A doll you can't see, somewhere near you, giggles.
local function tryGiggle(rootPosition: Vector3)
	local candidates = {}
	for _, doll in dolls do
		local distance = (doll.head.Position - rootPosition).Magnitude
		if distance < 40 and not isOnScreen(doll.head.Position) then
			table.insert(candidates, doll)
		end
	end
	if #candidates == 0 then
		return
	end
	local doll = candidates[random:NextInteger(1, #candidates)]
	giggleSpeaker.Position = doll.head.Position
	giggle.TimePosition = 0
	giggle:Play()
end

---------------------------------------------------------------------------

local nextUpdate = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextUpdate then
		return
	end
	nextUpdate = now + 0.1

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if not root or not root:IsA("BasePart") then
		return
	end
	local eyes = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 1.5, 0)

	for _, doll in dolls do
		if not doll.head.Parent then
			continue
		end
		local distance = (doll.head.Position - root.Position).Magnitude
		-- turn to stare only while nobody is looking
		if not isOnScreen(doll.head.Position) then
			if distance < WATCH_DISTANCE then
				doll.head.CFrame = lookingAt(doll, eyes)
			else
				doll.head.CFrame = doll.rest
			end
		end
		local glow = if distance < GLOW_DISTANCE then 3 else 1.2
		for _, light in doll.glows do
			light.Brightness = glow
		end
	end

	local insideLair = inLair(root.Position)
	if insideLair and not musicBox.IsPlaying then
		musicBox.TimePosition = 0
		musicBox:Play()
	elseif not insideLair and musicBox.IsPlaying then
		musicBox:Stop()
	end
	if insideLair and now >= nextGiggle then
		nextGiggle = now + random:NextNumber(GIGGLE_GAP[1], GIGGLE_GAP[2])
		tryGiggle(root.Position)
	end
end)
