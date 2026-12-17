-- AudioMix (client): the one place every sound in the game ends up, so the
-- menu's volume settings work.
--
--   Music fader ----\
--   Ambience fader --+--> Master fader --> AudioDeviceOutput (your speakers)
--   Effects fader --/
--        ^
--        '-- AudioListener on the camera (hears every 3D AudioEmitter)
--
-- 2D sounds (music, wind, stings) wire their AudioPlayer to AudioMix.Output(category).
-- 3D sounds need nothing: their AudioEmitters are heard by the camera's
-- AudioListener, which goes through the Effects fader. (SoundService's
-- DefaultListenerLocation is None in the place, so this is the only listener.)
--
-- Older Sound objects (a few on cows, pets and pickups, and any built in
-- Studio) don't go through wires, so every one is put in the "LegacySounds"
-- SoundGroup here, whose volume follows Master x Effects.
--
-- Volumes come from the player attributes MasterVolume, MusicVolume,
-- EffectsVolume and AmbienceVolume (0 to 1), set by the menu's settings page.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

export type Category = "Music" | "Ambience" | "Effects"

local AudioMix = {}

local CATEGORIES = { "Music", "Ambience", "Effects" }
local ATTRIBUTES = {
	Master = "MasterVolume",
	Music = "MusicVolume",
	Ambience = "AmbienceVolume",
	Effects = "EffectsVolume",
}

local player = Players.LocalPlayer
local faders: { [string]: AudioFader } = {}

local function wire(source: Instance, target: Instance, parent: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = parent
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "AudioMix"

	local output = Instance.new("AudioDeviceOutput")
	output.Name = "Speakers"
	output.Parent = folder

	local master = Instance.new("AudioFader")
	master.Name = "Master"
	master.Parent = folder
	wire(master, output, master)
	faders.Master = master

	for _, category in CATEGORIES do
		local fader = Instance.new("AudioFader")
		fader.Name = category
		fader.Parent = folder
		wire(fader, master, fader)
		faders[category] = fader
	end

	-- the camera's ears, for every 3D sound in the world
	local listener = Instance.new("AudioListener")
	listener.Name = "CameraListener"
	local function placeListener()
		listener.Parent = workspace.CurrentCamera
	end
	placeListener()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placeListener)
	wire(listener, faders.Effects, folder)

	folder.Parent = SoundService

	-- older Sound objects
	local legacy = Instance.new("SoundGroup")
	legacy.Name = "LegacySounds"
	legacy.Parent = SoundService
	local function adopt(sound: Instance)
		if sound:IsA("Sound") then
			sound.SoundGroup = legacy
		end
	end
	for _, container in { workspace, SoundService, game:GetService("ReplicatedStorage"), player:WaitForChild("PlayerGui") } do
		for _, d in container:GetDescendants() do
			adopt(d)
		end
		container.DescendantAdded:Connect(adopt)
	end

	-- follow the menu's settings
	local function level(attribute: string): number
		local value = player:GetAttribute(attribute)
		return if typeof(value) == "number" then math.clamp(value, 0, 1) else 1
	end
	for name, attribute in ATTRIBUTES do
		local function apply()
			faders[name].Volume = level(attribute)
			legacy.Volume = level(ATTRIBUTES.Master) * level(ATTRIBUTES.Effects)
		end
		apply()
		player:GetAttributeChangedSignal(attribute):Connect(apply)
	end
end

-- The fader a 2D sound in this category should be wired to.
function AudioMix.Output(category: Category): AudioFader
	return faders[category]
end

-- Wires an AudioPlayer (or anything with an Output pin) into a category.
function AudioMix.Connect(source: Instance, category: Category)
	wire(source, faders[category], source)
end

build()

return AudioMix
