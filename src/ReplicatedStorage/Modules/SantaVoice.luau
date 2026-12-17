-- SantaVoice: giant evil Santa's spoken lines (client only).
-- Each line is text-to-speech (AudioTextToSpeech), pitched down and slowed, with a
-- big cave echo, played from Santa's head so it follows him when he hunts.
-- A speech bubble over his head shows the words.
-- Lines are generated one at a time in the background: asking for several at
-- once gets rate limited. Words the text filter blocks (like "ho") fail to
-- generate, so test new lines before adding them.
--
--   SantaVoice.AddLine("Who", "Who goes there?", -9, 0.8)
--   local seconds = SantaVoice.Say("Who") -- 0 if it isn't ready or he's already talking

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local SantaVoice = {}

local GIANT_TAG = "LairGiant"
local HOME_HEAD_POSITION = Vector3.new(0, 138.9, 3518.5) -- where his head is when he sits on his throne
local FIRST_LOAD_DELAY = 4 -- seconds; let the game's other sounds load first
local LOAD_GAP = 2.5 -- seconds between generating lines

type Line = { speech: AudioTextToSpeech, text: string, loaded: boolean }

local lines: { [string]: Line } = {}
local loadQueue: { Line } = {}
local loading = false
local speakingUntil = 0

local speaker = Instance.new("Part")
speaker.Name = "SantaVoice"
speaker.Anchored = true
speaker.CanCollide = false
speaker.CanQuery = false
speaker.CanTouch = false
speaker.Transparency = 1
speaker.Size = Vector3.new(1, 1, 1)
speaker.Position = HOME_HEAD_POSITION
speaker.Parent = workspace

local emitter = Instance.new("AudioEmitter")
emitter:SetDistanceAttenuation({ [0] = 1, [80] = 0.8, [220] = 0 })
emitter.Parent = speaker

local reverb = Instance.new("AudioReverb")
reverb.DecayTime = 2.5
reverb.WetLevel = -4
reverb.Parent = speaker

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end
connect(reverb, emitter)

-- Follow Santa's head (the giants' models are always streamed in).
local santaHead: BasePart? = nil
local function findSantaHead(): BasePart?
	if santaHead and santaHead.Parent then
		return santaHead
	end
	for _, giant in CollectionService:GetTagged(GIANT_TAG) do
		if giant:GetAttribute("GiantName") == "Santa" then
			local head = giant:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				santaHead = head
				return head
			end
		end
	end
	return nil
end

RunService.Heartbeat:Connect(function()
	local head = findSantaHead()
	if head then
		speaker.Position = head.Position
	end
end)

local function loadNext()
	if loading then
		return
	end
	loading = true
	task.spawn(function()
		task.wait(math.max(FIRST_LOAD_DELAY - time(), 0))
		while #loadQueue > 0 do
			local line = table.remove(loadQueue, 1)
			for attempt = 1, 4 do
				local ok, status = pcall(function()
					return line.speech:LoadAsync()
				end)
				if ok and status == Enum.AssetFetchStatus.Success then
					line.loaded = true
					break
				end
				task.wait(3 * attempt)
			end
			if not line.loaded then
				warn("[SantaVoice] Couldn't generate Santa's line: " .. line.text)
			end
			task.wait(LOAD_GAP)
		end
		loading = false
	end)
end

function SantaVoice.AddLine(key: string, text: string, pitch: number, speed: number)
	local speech = Instance.new("AudioTextToSpeech")
	speech.Name = key
	speech.Text = text
	speech.VoiceId = "1" -- British male, pitched down
	speech.Pitch = pitch
	speech.Speed = speed
	speech.Volume = 2.5
	speech.Parent = speaker
	connect(speech, reverb)
	local line = { speech = speech, text = text, loaded = false }
	lines[key] = line
	table.insert(loadQueue, line)
	loadNext()
end

function SantaVoice.IsSpeaking(): boolean
	return os.clock() < speakingUntil
end

-- Says a line and returns how long it lasts (0 if it couldn't be said).
function SantaVoice.Say(key: string): number
	local line = lines[key]
	if not line or not line.loaded or SantaVoice.IsSpeaking() then
		return 0
	end
	local duration = math.max(line.speech.TimeLength, 1)
	speakingUntil = os.clock() + duration + 0.3
	pcall(function()
		TextChatService:DisplayBubble(speaker, line.text)
	end)
	line.speech.TimePosition = 0
	line.speech:Play()
	return duration
end

return SantaVoice
