-- TownShops (client): the player's side of TownShops.luau.
--   * Reading a book in the library: Remotes.Shop sends ("Read", title, text)
--     and the book opens on screen. Close it with the Close button, Escape,
--     the B button, or by walking away.
-- (Shop messages like "Thanks for shopping!" come through Campsite's messages.)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Remotes:WaitForChild("Shop")

local CLOSE_DISTANCE = 14 -- walk this far from where you opened it and it closes
local PAPER = Color3.fromRGB(247, 238, 214)
local INK = Color3.fromRGB(60, 42, 28)
local COVER = Color3.fromRGB(120, 36, 36)

local gui = Instance.new("ScreenGui")
gui.Name = "ShopBook"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local cover = Instance.new("Frame")
cover.Name = "Cover"
cover.AnchorPoint = Vector2.new(0.5, 0.5)
cover.Position = UDim2.fromScale(0.5, 0.5)
cover.Size = UDim2.fromScale(0.6, 0.7)
cover.BackgroundColor3 = COVER
cover.BorderSizePixel = 0
cover.Parent = gui
local size = Instance.new("UISizeConstraint")
size.MinSize = Vector2.new(300, 260)
size.MaxSize = Vector2.new(620, 520)
size.Parent = cover
local coverCorner = Instance.new("UICorner")
coverCorner.CornerRadius = UDim.new(0, 10)
coverCorner.Parent = cover

local page = Instance.new("Frame")
page.Name = "Page"
page.Position = UDim2.fromOffset(10, 10)
page.Size = UDim2.new(1, -20, 1, -20)
page.BackgroundColor3 = PAPER
page.BorderSizePixel = 0
page.Parent = cover
local pageCorner = Instance.new("UICorner")
pageCorner.CornerRadius = UDim.new(0, 6)
pageCorner.Parent = page

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Position = UDim2.fromOffset(20, 14)
title.Size = UDim2.new(1, -40, 0, 40)
title.BackgroundTransparency = 1
title.FontFace = Font.fromEnum(Enum.Font.Merriweather)
title.TextSize = 26
title.TextColor3 = INK
title.TextWrapped = true
title.Parent = page

local rule = Instance.new("Frame")
rule.Position = UDim2.fromOffset(40, 58)
rule.Size = UDim2.new(1, -80, 0, 2)
rule.BackgroundColor3 = INK
rule.BackgroundTransparency = 0.6
rule.BorderSizePixel = 0
rule.Parent = page

local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(20, 70)
scroll.Size = UDim2.new(1, -40, 1, -130)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.ScrollBarImageColor3 = INK
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.Parent = page

local body = Instance.new("TextLabel")
body.Name = "Body"
body.Size = UDim2.new(1, -10, 0, 0)
body.AutomaticSize = Enum.AutomaticSize.Y
body.BackgroundTransparency = 1
body.FontFace = Font.fromEnum(Enum.Font.Merriweather)
body.TextSize = 18
body.TextColor3 = INK
body.TextWrapped = true
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.LineHeight = 1.2
body.Parent = scroll

local close = Instance.new("TextButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(0.5, 1)
close.Position = UDim2.new(0.5, 0, 1, -12)
close.Size = UDim2.fromOffset(140, 38)
close.BackgroundColor3 = COVER
close.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
close.TextSize = 20
close.TextColor3 = PAPER
close.Text = "Close"
close.Parent = page
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = close

local openedAt: Vector3? = nil
local watch: RBXScriptConnection? = nil

local function shut()
	gui.Enabled = false
	openedAt = nil
	if watch then
		watch:Disconnect()
		watch = nil
	end
	if GuiService.SelectedObject == close then
		GuiService.SelectedObject = nil
	end
end

local function rootPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and root:IsA("BasePart") and root.Position or nil
end

local function open(bookTitle: string, text: string)
	title.Text = bookTitle
	body.Text = text
	scroll.CanvasPosition = Vector2.zero
	gui.Enabled = true
	openedAt = rootPosition()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = close
	end
	if not watch then
		watch = RunService.Heartbeat:Connect(function()
			local here = rootPosition()
			if openedAt and (not here or (here - openedAt).Magnitude > CLOSE_DISTANCE) then
				shut()
			end
		end)
	end
end

close.Activated:Connect(shut)

UserInputService.InputBegan:Connect(function(input)
	if not gui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		shut()
	end
end)

remote.OnClientEvent:Connect(function(kind, a, b)
	if kind == "Read" and typeof(a) == "string" and typeof(b) == "string" then
		open(a, b)
	end
end)
