-- GiantChase: what you hear and see when giant Santa and Rudolph hunt you (client).
-- The hunt itself runs on the server (LairGiants); this script follows each
-- giant's GiantState and LastCatch attributes:
--   * Waking: a huge roar as they burst out of red smoke. Santa shouts "Get them,
--     Rudolph!"
--   * Chasing / Returning / Patrolling (prowling the town at night): heavy stomps
--     that shake your camera when they're close,
--     and Rudolph's collar bell jingling slowly. Santa taunts you as he hunts.
--   * Catching someone: Santa shouts "Naughty!" or Rudolph growls.
--   * Lured (following the Pillow): stomps and bells, and Santa mumbles about
--     the Pillow instead of taunting.
--   * Saved (good again, at the ritual site): Rudolph's bells jingle merrily and
--     Santa thanks everyone and wishes them a merry Christmas.
-- If you are caught (the server sets your CaughtBy attribute), the screen fades to
-- black with "Santa caught you!" (or whoever caught you: a shadow reindeer too,
-- see EnemyAI/Catch) until you respawn.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SantaVoice = require(ReplicatedStorage.Modules.SantaVoice)

local player = Players.LocalPlayer

local TAG = "LairGiant"
local SHAKE_RADIUS = 55 -- stomps shake your camera within this distance
local TAUNT_RADIUS = 120

local ASSETS = {
	roar = "rbxassetid://9113980319", -- "Creature Mix Giant Crab Monster Roar Growl 1 (SFX)", Pro Sound Effects
	stomp = "rbxassetid://9125879362", -- "Rock Scrape Deep Clunky Slides Rumbling Thunks 14 (SFX)", Pro Sound Effects
	bells = "rbxassetid://6974173557", -- "Sleigh Bells" (CC0)
	growl = "rbxassetid://9114628818", -- "Goliath Vocal Deep Growling Voice 22 (SFX)", Pro Sound Effects
}

local SETTINGS = {
	Santa = { body = "Torso", stride = 6, stompSpeed = { 0.5, 0.62 }, roarSpeed = 0.75 },
	Rudolph = { body = "Body", stride = 4.5, stompSpeed = { 0.7, 0.85 }, roarSpeed = 1.05 },
}

local TAUNTS = { "ComeBack", "CantHide", "ISeeYou" }
SantaVoice.AddLine("GetThem", "Get them, Rudolph!", -10, 0.8)
SantaVoice.AddLine("ComeBack", "Come back here!", -10, 0.8)
SantaVoice.AddLine("CantHide", "You cannot hide from me!", -10, 0.75)
SantaVoice.AddLine("ISeeYou", "I see you...", -11, 0.7)
SantaVoice.AddLine("Naughty", "Naughty!", -10, 0.75)

local LURED_LINES = { "SoSoft", "WaitForMe", "MyPillow" }
SantaVoice.AddLine("APillow", "Is that... a pillow?", -9, 0.8)
SantaVoice.AddLine("SoSoft", "So soft... so sleepy...", -9, 0.7)
SantaVoice.AddLine("WaitForMe", "Wait for me! I want that pillow!", -9, 0.85)
SantaVoice.AddLine("MyPillow", "Just one little nap...", -9, 0.75)

local JOLLY_LINES = { "Jolly", "MerryChristmas", "Presents" }
SantaVoice.AddLine("ThankYou", "Thank you! You saved me! Merry Christmas, everyone!", -3, 1)
SantaVoice.AddLine("Jolly", "I feel so jolly!", -3, 1)
SantaVoice.AddLine("MerryChristmas", "Merry Christmas!", -3, 1)
SantaVoice.AddLine("Presents", "There will be presents for everyone this year!", -3, 1)

local random = Random.new()

---------------------------------------------------------------------------
-- Sounds on each giant
---------------------------------------------------------------------------

local function makeSound(emitter: AudioEmitter, asset: string, volume: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.Parent = emitter
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	return audio
end

local function playFromStart(audio: AudioPlayer)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

type Giant = {
	name: string,
	model: Model,
	body: BasePart,
	settings: typeof(SETTINGS.Santa),
	roar: AudioPlayer,
	growl: AudioPlayer,
	stomps: { AudioPlayer },
	nextStomp: number,
	bells: AudioPlayer?,
	lastPosition: Vector3,
	walked: number,
	state: string,
}

local giants: { [Model]: Giant } = {}
local shake = 0

-- walking about: stomping, and Rudolph's bell jingling
local function isHunting(giant: Giant): boolean
	return giant.state == "Chasing" or giant.state == "Returning" or giant.state == "Lured" or giant.state == "Patrolling"
end

local function onStateChanged(giant: Giant)
	local previous = giant.state
	giant.state = giant.model:GetAttribute("GiantState") or "Home"
	if giant.state == "Waking" and previous == "Home" then
		giant.roar.PlaybackSpeed = giant.settings.roarSpeed
		playFromStart(giant.roar)
		shake = math.max(shake, 0.4)
		if giant.name == "Santa" then
			task.delay(2.4, SantaVoice.Say, "GetThem")
		else
			task.delay(1.2, playFromStart, giant.growl)
		end
	end
	if giant.state == "Lured" and previous ~= "Lured" and giant.name == "Santa" then
		task.delay(if previous == "Waking" then 2.4 else 0.3, SantaVoice.Say, "APillow")
	end
	if giant.state == "Saved" and previous ~= "Saved" and giant.name == "Santa" then
		task.delay(2, SantaVoice.Say, "ThankYou")
	end
	if giant.bells then
		local merry = giant.state == "Saved" or giant.state == "Leaving"
		giant.bells.PlaybackSpeed = if merry then 1.1 else 0.7
		giant.bells.Volume = if merry then 0.6 else 0.9
		if (isHunting(giant) or merry) and not giant.bells.IsPlaying then
			giant.bells:Play()
		elseif not (isHunting(giant) or merry) then
			giant.bells:Stop()
		end
	end
	giant.lastPosition = giant.body.Position
	giant.walked = 0
end

local function onCatch(giant: Giant)
	if giant.name == "Santa" then
		SantaVoice.Say("Naughty")
	else
		playFromStart(giant.growl)
	end
end

local function addGiant(model: Instance)
	if not model:IsA("Model") or giants[model] then
		return
	end
	local name = model:GetAttribute("GiantName")
	local settings = SETTINGS[name]
	local body = settings and model:WaitForChild(settings.body, 10)
	if not body or not body:IsA("BasePart") then
		return
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "GiantChaseEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [60] = 0.6, [220] = 0 })
	emitter.Parent = body

	local giant: Giant = {
		name = name,
		model = model,
		body = body,
		settings = settings,
		roar = makeSound(emitter, ASSETS.roar, 2),
		growl = makeSound(emitter, ASSETS.growl, 1.8),
		stomps = { makeSound(emitter, ASSETS.stomp, 1.6), makeSound(emitter, ASSETS.stomp, 1.6) },
		nextStomp = 1,
		bells = nil,
		lastPosition = body.Position,
		walked = 0,
		state = model:GetAttribute("GiantState") or "Home",
	}
	giant.growl.PlaybackSpeed = 0.8
	if name == "Rudolph" then
		local bells = makeSound(emitter, ASSETS.bells, 0.9)
		bells.Looping = true
		bells.PlaybackSpeed = 0.7 -- slow and creepy
		giant.bells = bells
	end
	giants[model] = giant
	model:GetAttributeChangedSignal("GiantState"):Connect(function()
		onStateChanged(giant)
	end)
	model:GetAttributeChangedSignal("LastCatch"):Connect(function()
		onCatch(giant)
	end)
	onStateChanged(giant)
end

for _, model in CollectionService:GetTagged(TAG) do
	task.spawn(addGiant, model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addGiant)

---------------------------------------------------------------------------
-- Stomps, camera shake and taunts
---------------------------------------------------------------------------

local nextTaunt = os.clock() + 8

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local myPosition = root and root.Position
	for _, giant in giants do
		if isHunting(giant) then
			local position = giant.body.Position
			giant.walked += ((position - giant.lastPosition) * Vector3.new(1, 0, 1)).Magnitude
			giant.lastPosition = position
			if giant.walked >= giant.settings.stride then
				giant.walked = 0
				local stomp = giant.stomps[giant.nextStomp]
				giant.nextStomp = giant.nextStomp % #giant.stomps + 1
				stomp.PlaybackSpeed = random:NextNumber(giant.settings.stompSpeed[1], giant.settings.stompSpeed[2])
				playFromStart(stomp)
				if myPosition then
					local distance = (myPosition - position).Magnitude
					if distance < SHAKE_RADIUS then
						shake = math.max(shake, (1 - distance / SHAKE_RADIUS) * 0.45)
					end
				end
			end
			if giant.name == "Santa" and myPosition and os.clock() >= nextTaunt and (giant.state == "Chasing" or giant.state == "Lured") then
				nextTaunt = os.clock() + random:NextNumber(10, 18)
				if (myPosition - position).Magnitude < TAUNT_RADIUS then
					local lines = if giant.state == "Lured" then LURED_LINES else TAUNTS
					SantaVoice.Say(lines[random:NextInteger(1, #lines)])
				end
			end
		elseif giant.state == "Saved" and giant.name == "Santa" and myPosition and os.clock() >= nextTaunt then
			nextTaunt = os.clock() + random:NextNumber(16, 26)
			if (myPosition - giant.body.Position).Magnitude < 70 then
				SantaVoice.Say(JOLLY_LINES[random:NextInteger(1, #JOLLY_LINES)])
			end
		end
	end
end)

RunService:BindToRenderStep("GiantStompShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if shake > 0.001 then
		local camera = workspace.CurrentCamera
		camera.CFrame *= CFrame.new(random:NextNumber(-shake, shake), random:NextNumber(-shake, shake), 0)
		shake *= math.max(1 - dt * 7, 0)
	end
end)

---------------------------------------------------------------------------
-- Caught: fade to black until you respawn
---------------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "CaughtScreen"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = 50
screen.Enabled = false
screen.Parent = player:WaitForChild("PlayerGui")

local blackout = Instance.new("Frame")
blackout.Size = UDim2.fromScale(1, 1)
blackout.BackgroundColor3 = Color3.new(0, 0, 0)
blackout.BackgroundTransparency = 1
blackout.BorderSizePixel = 0
blackout.Parent = screen

local message = Instance.new("TextLabel")
message.Size = UDim2.fromScale(1, 0.2)
message.Position = UDim2.fromScale(0, 0.4)
message.BackgroundTransparency = 1
message.Font = Enum.Font.Creepster
message.TextColor3 = Color3.fromRGB(200, 20, 20)
message.TextSize = 72
message.TextTransparency = 1
message.Parent = blackout

local function onCaughtChanged()
	local caughtBy = player:GetAttribute("CaughtBy")
	local fade = TweenInfo.new(if caughtBy then 0.8 else 1.4)
	if caughtBy then
		message.Text = caughtBy .. " caught you!"
		screen.Enabled = true
	end
	TweenService:Create(blackout, fade, { BackgroundTransparency = if caughtBy then 0 else 1 }):Play()
	local textTween = TweenService:Create(message, fade, { TextTransparency = if caughtBy then 0 else 1 })
	textTween:Play()
	if not caughtBy then
		textTween.Completed:Once(function()
			if not player:GetAttribute("CaughtBy") then
				screen.Enabled = false
			end
		end)
	end
end

player:GetAttributeChangedSignal("CaughtBy"):Connect(onCaughtChanged)
