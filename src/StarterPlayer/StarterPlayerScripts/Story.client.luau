-- Story: the big moments of the story on your screen (client).
-- The server sends them through ReplicatedStorage.Remotes.Story (see Story.luau):
--   ("Caption", text, seconds, color)  big words across the middle of the screen
--   ("Flash", color, seconds)          the screen flashes a colour and fades
--   ("Shake", amount, seconds)         the camera shakes
--   ("Forget")                         the waters of Lethe: everything blurs, goes
--                                      grey and swims, then slowly comes back
--   ("Notice", text)                   a small note low on the screen with a soft
--                                      chime, e.g. "Checkpoint reached"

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
	end
end)
