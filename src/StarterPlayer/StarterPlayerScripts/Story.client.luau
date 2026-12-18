-- Story: the big moments of the story on your screen (client).
-- The server sends them through ReplicatedStorage.Remotes.Story (see Story.luau):
--   ("Caption", text, seconds, color)  big words across the middle of the screen
--   ("Flash", color, seconds)          the screen flashes a colour and fades
--   ("Shake", amount, seconds)         the camera shakes
--   ("Forget")                         the waters of Lethe: everything blurs, goes
--                                      grey and swims, then slowly comes back
--   ("Notice", text)                   a small note low on the screen with a soft
--                                      chime, e.g. "Checkpoint reached"
--   ("Nightmare", finderName)          the opening scene when the black book is
--                                      found (flicker, sting, bells, laugh, red flash)
--   ("Morning")                        Christmas morning, the ending: the screen goes
--                                      white (the server wakes everyone up at home
--                                      meanwhile), then fades back to a sunny morning,
--                                      with captions, Jingle Bells and the credits
--                                      rolling up the screen
-- ("OpenBook" is handled by QuestLog.client.)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local AudioMix = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("AudioMix"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Remotes:WaitForChild("Story")

local gui = Instance.new("ScreenGui")
gui.Name = "StoryScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Parent = player:WaitForChild("PlayerGui")

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Parent = gui

local caption = Instance.new("TextLabel")
caption.Name = "Caption"
caption.AnchorPoint = Vector2.new(0.5, 0.5)
caption.Position = UDim2.fromScale(0.5, 0.3)
caption.Size = UDim2.fromScale(0.8, 0.16)
caption.BackgroundTransparency = 1
caption.Font = Enum.Font.Fondamento
caption.TextScaled = true
caption.TextWrapped = true
caption.TextTransparency = 1
caption.TextStrokeTransparency = 1
caption.TextStrokeColor3 = Color3.new(0, 0, 0)
caption.Parent = gui
local sizeLimit = Instance.new("UITextSizeConstraint")
sizeLimit.MaxTextSize = 44
sizeLimit.Parent = caption

local captionToken = 0
local function showCaption(text: string, seconds: number, color: Color3)
	captionToken += 1
	local token = captionToken
	caption.Text = text
	caption.TextColor3 = color
	TweenService:Create(caption, TweenInfo.new(0.5), { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	task.delay(seconds, function()
		if captionToken == token then
			TweenService:Create(caption, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Notices: a small line of text near the bottom, with a chime
local NOTICE_CHIME = "rbxassetid://138277374585498" -- "pickup"
local notice = Instance.new("TextLabel")
notice.Name = "Notice"
notice.AnchorPoint = Vector2.new(0.5, 1)
notice.Position = UDim2.fromScale(0.5, 0.84)
notice.Size = UDim2.fromScale(0.5, 0.045)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.Fondamento
notice.TextScaled = true
notice.TextColor3 = Color3.fromRGB(240, 228, 196)
notice.TextStrokeColor3 = Color3.new(0, 0, 0)
notice.TextTransparency = 1
notice.TextStrokeTransparency = 1
notice.Parent = gui
local noticeLimit = Instance.new("UITextSizeConstraint")
noticeLimit.MaxTextSize = 28
noticeLimit.Parent = notice
local chime = Instance.new("AudioPlayer")
chime.Name = "NoticeChime"
chime.Asset = NOTICE_CHIME
chime.Volume = 0.5
chime.Parent = game:GetService("SoundService")
AudioMix.Connect(chime, "Effects")

local noticeToken = 0
local function showNotice(text: string)
	noticeToken += 1
	local token = noticeToken
	notice.Text = text
	TweenService:Create(notice, TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	chime:Stop()
	chime.TimePosition = 0
	chime:Play()
	task.delay(2.5, function()
		if noticeToken == token then
			TweenService:Create(notice, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function showFlash(color: Color3, seconds: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

local shakeAmount, shakeUntil = 0, 0
local random = Random.new()
RunService:BindToRenderStep("StoryShake", Enum.RenderPriority.Camera.Value + 1, function()
	local left = shakeUntil - os.clock()
	if left > 0 then
		local amount = shakeAmount * math.min(left, 1)
		workspace.CurrentCamera.CFrame *= CFrame.new(random:NextNumber(-amount, amount), random:NextNumber(-amount, amount), 0)
	end
end)

-- Lethe: you forget. A grey blur that swims, and your name goes missing for a moment.
local forgetting = false
local function forget()
	if forgetting then
		return
	end
	forgetting = true
	local blur = Instance.new("BlurEffect")
	blur.Name = "LetheBlur"
	blur.Size = 0
	blur.Parent = Lighting
	local grey = Instance.new("ColorCorrectionEffect")
	grey.Name = "LetheGrey"
	grey.Parent = Lighting
	TweenService:Create(blur, TweenInfo.new(1.5), { Size = 28 }):Play()
	TweenService:Create(grey, TweenInfo.new(1.5), { Saturation = -1, Brightness = 0.15, Contrast = -0.3 }):Play()
	local camera = workspace.CurrentCamera
	local started = os.clock()
	local fieldOfView = camera.FieldOfView
	local swim = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		camera.CFrame *= CFrame.Angles(0, 0, math.sin(t * 1.7) * 0.04)
		camera.FieldOfView = fieldOfView + math.sin(t * 1.1) * 6
	end)
	showCaption("You drink the water of Lethe... Who are you? Where are you? Why are you holding... whatever that is?", 6, Color3.fromRGB(200, 225, 255))
	task.wait(7)
	showCaption("...Oh, yes. " .. (player:GetAttribute("Character") or player.DisplayName) .. ". You remember now.", 4, Color3.fromRGB(200, 225, 255))
	TweenService:Create(blur, TweenInfo.new(3), { Size = 0 }):Play()
	local back = TweenService:Create(grey, TweenInfo.new(3), { Saturation = 0, Brightness = 0, Contrast = 0 })
	back:Play()
	back.Completed:Wait()
	swim:Disconnect()
	camera.FieldOfView = fieldOfView
	blur:Destroy()
	grey:Destroy()
	forgetting = false
end

-- The opening scene: the black book has been found. ----------------------------
-- About 13 seconds: a sting and flickering darkness, sleigh bells far away,
-- thunder and Evil Santa's laugh with a red flash, and the captions. Night
-- falls at the same time (RitualAtmosphere watches NightmareStarted).
local SoundService = game:GetService("SoundService")

local function flatSound(name: string, asset: string, volume: number): AudioPlayer
	local sound = Instance.new("AudioPlayer")
	sound.Name = name
	sound.Asset = asset
	sound.Volume = volume
	sound.Parent = SoundService
	AudioMix.Connect(sound, "Effects")
	return sound
end

local sting = flatSound("NightmareSting", "rbxassetid://92700004957359", 0.9) -- "Midnight Horror - Sting" (APM)
local sleighBells = flatSound("NightmareBells", "rbxassetid://6974173557", 0.35) -- "Sleigh Bells" (CC0)
local thunder = flatSound("NightmareThunder", "rbxassetid://9120016037", 0.8) -- "Thunder Cracks Big Rumbling Blasts"

-- Evil Santa's laugh, in the same deep, slow voice he has in the lair, but
-- heard everywhere. Generated in the background so it's ready in time.
local laugh = Instance.new("AudioTextToSpeech")
laugh.Name = "NightmareLaugh"
laugh.Text = "Ha! Ha! Ha! Ha! Ha! Christmas... is... MINE!"
laugh.VoiceId = "1"
laugh.Pitch = -9
laugh.Speed = 0.8
laugh.Volume = 2.5
laugh.Parent = SoundService
local laughEcho = Instance.new("AudioReverb")
laughEcho.DecayTime = 3
laughEcho.WetLevel = -4
laughEcho.Parent = laugh
local laughWire = Instance.new("Wire")
laughWire.SourceInstance = laugh
laughWire.TargetInstance = laughEcho
laughWire.Parent = laughEcho
AudioMix.Connect(laughEcho, "Effects")
local laughReady = false
task.spawn(function()
	task.wait(6) -- after the game's other sounds have started loading
	for attempt = 1, 4 do
		local ok, status = pcall(function()
			return laugh:LoadAsync()
		end)
		if ok and status == Enum.AssetFetchStatus.Success then
			laughReady = true
			return
		end
		task.wait(3 * attempt)
	end
	warn("[Story] Couldn't generate Evil Santa's laugh")
end)

local function play(sound: AudioPlayer | AudioTextToSpeech)
	sound.TimePosition = 0
	sound:Play()
end

local RED = Color3.fromRGB(255, 120, 110)
local GOLD = Color3.fromRGB(255, 230, 170)

local function nightmare(finderName: string)
	-- Flickering: the whole picture stutters dark and back, faster and darker.
	local flicker = Instance.new("ColorCorrectionEffect")
	flicker.Name = "NightmareFlicker"
	flicker.Parent = Lighting
	task.spawn(function()
		play(sting)
		local started = os.clock()
		while os.clock() - started < 3.2 do
			local t = (os.clock() - started) / 3.2
			flicker.Brightness = -0.15 - 0.55 * t
			flicker.Saturation = -0.4 * t
			task.wait(random:NextNumber(0.04, 0.14))
			flicker.Brightness = 0
			task.wait(random:NextNumber(0.05, 0.25) * (1 - t * 0.7))
		end
		flicker.Brightness = -0.35
		flicker.Saturation = -0.4
		local fade = TweenService:Create(flicker, TweenInfo.new(4), { Brightness = 0, Saturation = 0 })
		fade:Play()
		fade.Completed:Wait()
		flicker:Destroy()
	end)

	showCaption(finderName .. " opens the strange black book...", 3.5, GOLD)
	shakeAmount, shakeUntil = 0.15, os.clock() + 3

	task.wait(3.5)
	play(sleighBells)
	showCaption("Far away, sleigh bells ring in the dark...", 3, Color3.fromRGB(210, 220, 255))

	task.wait(3)
	play(thunder)
	if laughReady then
		play(laugh)
	end
	showFlash(Color3.fromRGB(150, 0, 0), 2.5)
	shakeAmount, shakeUntil = 0.5, os.clock() + 2
	showCaption("...and a laugh that isn't jolly at all.", 3, RED)

	task.wait(3.5)
	showCaption("Evil Santa is awake. Christmas in Cassmoor is his now. Night is falling...", 5, RED)
end

-- Christmas morning ---------------------------------------------------------

local MORNING_MUSIC = "rbxassetid://1846489582" -- "Jingle Bells" (APM)
local CREDITS_FALLBACK = "LOGAN & DECLAN\nStory, product ownership & playtesting\n\nSARAH\nDevelopment, scripting & world building"
local morningPlayed = false

local function creditsText(): string
	local menu = player.PlayerGui:FindFirstChild("MainMenu")
	local label = menu and menu:FindFirstChild("CreditsText", true)
	local text = if label and label:IsA("TextLabel") then label.Text else CREDITS_FALLBACK
	-- the menu's credits end with a thank-you line; keep only the names
	text = string.gsub(text, "\n*Thank you for playing.*$", "")
	return text
end

local function rollCredits(seconds: number)
	local roll = Instance.new("TextLabel")
	roll.Name = "Credits"
	roll.AnchorPoint = Vector2.new(0.5, 0)
	roll.Position = UDim2.fromScale(0.5, 1.02)
	roll.Size = UDim2.fromScale(0.7, 0)
	roll.AutomaticSize = Enum.AutomaticSize.Y
	roll.BackgroundTransparency = 1
	roll.Font = Enum.Font.Fondamento
	roll.TextSize = 30
	roll.TextWrapped = true
	roll.TextColor3 = Color3.fromRGB(255, 244, 220)
	roll.TextStrokeColor3 = Color3.fromRGB(40, 20, 10)
	roll.TextStrokeTransparency = 0.35
	roll.LineHeight = 1.15
	roll.Text = "NIGHTMARE IN CASSMOOR\n\nThe End\n\n\n" .. creditsText() .. "\n\n\nThank you for playing.\n\nMerry Christmas!"
	roll.Parent = gui
	task.wait() -- let it size itself
	local height = roll.AbsoluteSize.Y
	local tween = TweenService:Create(roll, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		Position = UDim2.new(0.5, 0, 0, -height - 20),
	})
	tween:Play()
	tween.Completed:Wait()
	roll:Destroy()
end

local function morning()
	if morningPlayed then
		return
	end
	morningPlayed = true
	local music = Instance.new("AudioPlayer")
	music.Name = "MorningMusic"
	music.Asset = MORNING_MUSIC
	music.Volume = 0
	music.Looping = true
	music.Parent = SoundService
	AudioMix.Connect(music, "Music")

	-- white, while the server wakes everyone up at home
	flash.BackgroundColor3 = Color3.fromRGB(255, 252, 240)
	TweenService:Create(flash, TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
	music:Play()
	TweenService:Create(music, TweenInfo.new(6), { Volume = 0.55 }):Play()
	task.wait(5.5)
	TweenService:Create(flash, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	task.wait(2.5)
	showCaption("Christmas morning.", 4, GOLD)
	task.wait(4.5)
	showCaption("The nightmare is over. Cassmoor is safe, and so is Christmas.", 5, GOLD)
	task.wait(5.5)
	showCaption("Santa is home, the elves are home... and there are presents under the tree!", 5, GOLD)
	task.wait(6)
	rollCredits(28)
	TweenService:Create(music, TweenInfo.new(5), { Volume = 0 }):Play()
	task.wait(5.2)
	music:Destroy()
	showNotice("Merry Christmas! Explore Cassmoor as long as you like.")
end

remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "Caption" and typeof(a) == "string" then
		showCaption(a, tonumber(b) or 4, if typeof(c) == "Color3" then c else Color3.new(1, 1, 1))
	elseif kind == "Flash" and typeof(a) == "Color3" then
		showFlash(a, tonumber(b) or 1.2)
	elseif kind == "Shake" then
		shakeAmount = tonumber(a) or 0.4
		shakeUntil = os.clock() + (tonumber(b) or 1)
	elseif kind == "Notice" and typeof(a) == "string" then
		showNotice(a)
	elseif kind == "Forget" then
		task.spawn(forget)
	elseif kind == "Nightmare" then
		task.spawn(nightmare, if typeof(a) == "string" then a else "Someone")
	elseif kind == "Morning" then
		task.spawn(morning)
	end
end)
