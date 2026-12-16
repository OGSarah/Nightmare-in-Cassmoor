-- CreekSounds: the sound of Cassmoor Creek running through town (out of the
-- moat, behind the Main House backyard, the Modern House and the Log Cabin,
-- into the pond, under the 4-way stop and down the gorge through Frostbite
-- Hollow). The creek itself is terrain built in Studio; CreekLines remembers
-- where it runs. The babbling plays from the point on the creek closest to the
-- player, and the pond waterfall (into the tunnel) and the park waterfall (into
-- the gorge) roar when you're near them. The creek in the Town Park has its own
-- sound in Crayfish.client.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CreekLines = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CreekLines"))

local CREEK_SOUND = "rbxassetid://71529789940414" -- "Relaxing water sounds from the creek"
local CREEK_HEARING = 60
local WATERFALL_SOUND = "rbxassetid://9116496316" -- "Medium Size Waterfall 1 (SFX)"
local WATERFALL_HEARING = 90
local CHECK_EVERY = 0.25

local folder = Instance.new("Folder")
folder.Name = "CreekSounds"
folder.Parent = workspace

-- A hidden part that plays a looping sound around itself, fading out by `hearing` studs.
local function makeSpeaker(name: string, asset: string, volume: number, hearing: number)
	local speaker = Instance.new("Part")
	speaker.Name = name
	speaker.Anchored = true
	speaker.CanCollide = false
	speaker.CanQuery = false
	speaker.CanTouch = false
	speaker.Transparency = 1
	speaker.Size = Vector3.new(1, 1, 1)
	speaker.Parent = folder

	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.8, [hearing / 2] = 0.35, [hearing] = 0 })
	emitter.Parent = speaker
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Looping = true
	player.Volume = volume
	player.Parent = speaker
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = player

	local playing = false
	return speaker, function(shouldPlay: boolean)
		if shouldPlay and not playing then
			playing = true
			player:Play()
		elseif not shouldPlay and playing then
			playing = false
			player:Stop()
		end
	end
end

local creekSpeaker, setCreekPlaying = makeSpeaker("CreekSpeaker", CREEK_SOUND, 0.7, CREEK_HEARING)

local waterfalls = {}
for i, position in CreekLines.waterfalls do
	local speaker, setPlaying = makeSpeaker("WaterfallSpeaker" .. i, WATERFALL_SOUND, 1, WATERFALL_HEARING)
	speaker.Position = position
	table.insert(waterfalls, { position = position, setPlaying = setPlaying })
end

local nextCheck = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextCheck then
		return
	end
	nextCheck = now + CHECK_EVERY
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.Focus.Position

	local point, distance = CreekLines.closest(focus)
	creekSpeaker.Position = point + Vector3.new(0, 2, 0)
	setCreekPlaying(distance < CREEK_HEARING + 10)

	for _, waterfall in waterfalls do
		waterfall.setPlaying((waterfall.position - focus).Magnitude < WATERFALL_HEARING + 10)
	end
end)
