-- QuestLog: the strange black book, open on your screen.
-- Once someone has found the book (workspace attribute NightmareStarted), a
-- Book button appears under the item list. It, B on a keyboard or up on the
-- D-pad opens the book; the same again (or B on a gamepad, or the X) closes it.
-- The player who found the book has it opened for them at the end of the
-- opening scene (Story "OpenBook", from OpeningScene).
--
-- The left page is the book's warning; the right page lists what must be done.
-- Done steps are ticked, the next one is in bold, and the ones after it stay
-- hidden until you get there. Steps tick off from the team's items
-- (InventoryChanged) and the story's workspace attributes. A dot on the Book
-- button means something new has been written since you last looked.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local InventoryChanged = remotes:WaitForChild("InventoryChanged")
local storyRemote = remotes:WaitForChild("Story")

local CASTLE_CENTER = Vector3.new(-700, 48, -1560)
local CASTLE_REACHED_RADIUS = 230 -- the top of Boulder Run and the hilltop

local INK = Color3.fromRGB(48, 30, 24)
local FADED_INK = Color3.fromRGB(120, 96, 80)
local BLOOD = Color3.fromRGB(120, 18, 18)
local PAGE = Color3.fromRGB(226, 211, 176)
local COVER = Color3.fromRGB(22, 18, 20)
local HANDWRITING = Font.new("rbxasset://fonts/families/Fondamento.json")
local HANDWRITING_BOLD = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Bold)

-- What must be done, in order. `done` is checked against what has happened.
type Step = { text: string, done: () -> boolean }

local counts: { [string]: number } = {}
local castleReached = false

local function attribute(name: string): () -> boolean
	return function()
		return workspace:GetAttribute(name) == true
	end
end

local STEPS: { Step } = {
	{
		text = "Find the five candles and the lighter hidden around Cassmoor.",
		done = function()
			return (counts.Candle or 0) >= 5 and (counts.Lighter or 0) >= 1
		end,
	},
	{
		text = "Find Castle Dreadmoor at the end of Wraithwood Road, and get past its guards.",
		done = function()
			return castleReached
		end,
	},
	{ text = "Light the candles and perform the ritual in the stone circle.", done = attribute("RitualDone") },
	{ text = "Take the Magic Key to the Gate of the Underworld, at the end of the creek past Frostbite Hollow.", done = attribute("UnderworldOpen") },
	{
		text = "Find the pillow in the Underworld.",
		done = function()
			return (counts.Pillow or 0) >= 1
		end,
	},
	{ text = "Lead Evil Santa and Rudolph into the stone circle with the pillow.", done = attribute("ChristmasSaved") },
	{ text = "See Santa and Rudolph home to the North Pole.", done = attribute("SantaHome") },
	{ text = "Visit Santa in his house, and wish him a merry Christmas.", done = attribute("ChristmasMorning") },
}

-- The screen -------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "QuestLog"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = playerGui

local bookButton = Instance.new("TextButton")
bookButton.Name = "BookButton"
bookButton.AnchorPoint = Vector2.new(0, 0)
bookButton.Position = UDim2.new(0, 16, 0, 240)
bookButton.Size = UDim2.new(0, 120, 0, 34)
bookButton.BackgroundColor3 = Color3.fromRGB(14, 19, 30)
bookButton.BackgroundTransparency = 0.1
bookButton.FontFace = Font.new("rbxasset://fonts/families/Balthazar.json")
bookButton.Text = "📖 Book"
bookButton.TextColor3 = Color3.fromRGB(242, 232, 213)
bookButton.TextSize = 20
bookButton.Visible = false
bookButton.Parent = gui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bookButton
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(153, 57, 58)
	stroke.Thickness = 1.5
	stroke.Parent = bookButton
end

local newDot = Instance.new("Frame")
newDot.Name = "NewDot"
newDot.AnchorPoint = Vector2.new(0.5, 0.5)
newDot.Position = UDim2.new(1, -4, 0, 4)
newDot.Size = UDim2.new(0, 12, 0, 12)
newDot.BackgroundColor3 = Color3.fromRGB(220, 40, 40)
newDot.Visible = false
newDot.Parent = bookButton
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = newDot
end

local keyHint = Instance.new("TextLabel")
keyHint.Name = "KeyHint"
keyHint.BackgroundTransparency = 1
keyHint.Position = UDim2.new(0, 0, 1, 2)
keyHint.Size = UDim2.new(1, 0, 0, 14)
keyHint.Font = Enum.Font.Gotham
keyHint.TextSize = 11
keyHint.TextColor3 = Color3.fromRGB(190, 198, 207)
keyHint.Parent = bookButton

-- The open book: a dark cover with two parchment pages.
local book = Instance.new("Frame")
book.Name = "Book"
book.AnchorPoint = Vector2.new(0.5, 0.5)
book.Position = UDim2.fromScale(0.5, 0.52)
book.Size = UDim2.fromScale(0.86, 0.8)
book.BackgroundColor3 = COVER
book.Visible = false
book.Parent = gui
do
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.55
	aspect.Parent = book
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(980, 640)
	size.Parent = book
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = book
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(90, 20, 20)
	stroke.Thickness = 2
	stroke.Parent = book
end

local function newPage(name: string, x: number): Frame
	local page = Instance.new("Frame")
	page.Name = name
	page.Position = UDim2.fromScale(x, 0.035)
	page.Size = UDim2.fromScale(0.475, 0.93)
	page.BackgroundColor3 = PAGE
	page.Parent = book
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = page
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 190, 160)),
	})
	shade.Rotation = if x < 0.5 then 0 else 180 -- darker toward the spine
	shade.Parent = page
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.07, 0)
	padding.PaddingRight = UDim.new(0.07, 0)
	padding.PaddingTop = UDim.new(0.06, 0)
	padding.PaddingBottom = UDim.new(0.05, 0)
	padding.Parent = page
	return page
end

local function text(parent: Instance, name: string, value: string, y: number, height: number, font: Font, color: Color3, maxSize: number, align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, y)
	label.Size = UDim2.fromScale(1, height)
	label.FontFace = font
	label.Text = value
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	return label
end

local leftPage = newPage("LeftPage", 0.02)
local rightPage = newPage("RightPage", 0.505)

text(leftPage, "Title", "The Black Book", 0, 0.13, HANDWRITING_BOLD, BLOOD, 40, Enum.TextXAlignment.Center)
text(
	leftPage,
	"Warning",
	"Whoever reads these words has woken him.\n\n"
		.. "The Evil Santa has taken Christmas in Cassmoor, and his red-eyed reindeer run through the dark. "
		.. "The night will not end while he holds it.\n\n"
		.. "Only the old ritual can turn him: five candles, a flame, and this book, in the stone circle "
		.. "behind the walls of Castle Dreadmoor.\n\n"
		.. "Be quick. Be quiet. Do not let him catch you.",
	0.17,
	0.8,
	HANDWRITING,
	INK,
	22
)

text(rightPage, "Title", "What must be done", 0, 0.1, HANDWRITING_BOLD, BLOOD, 34, Enum.TextXAlignment.Center)
local stepList = Instance.new("Frame")
stepList.Name = "Steps"
stepList.BackgroundTransparency = 1
stepList.Position = UDim2.fromScale(0, 0.13)
stepList.Size = UDim2.fromScale(1, 0.87)
stepList.Parent = rightPage
local stepLabels: { TextLabel } = {}
for index in STEPS do
	stepLabels[index] = text(stepList, "Step" .. index, "", (index - 1) / #STEPS, 1 / #STEPS - 0.01, HANDWRITING, INK, 20)
end

local closeButton = Instance.new("TextButton")
closeButton.Name = "Close"
closeButton.AnchorPoint = Vector2.new(0.5, 0.5)
closeButton.Position = UDim2.new(1, -6, 0, 6)
closeButton.Size = UDim2.fromOffset(40, 40)
closeButton.BackgroundColor3 = COVER
closeButton.Text = "X"
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 20
closeButton.TextColor3 = Color3.fromRGB(242, 232, 213)
closeButton.ZIndex = 5
closeButton.Parent = book
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = closeButton
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(153, 57, 58)
	stroke.Thickness = 1.5
	stroke.Parent = closeButton
end

-- Steps -------------------------------------------------------------------------

local lastSeenDone = 0

-- How many steps are done: a step counts as done if it, or any later step, is
-- (finding the pillow means you must have opened the gate, and so on).
local function stepsDone(): number
	for index = #STEPS, 1, -1 do
		if STEPS[index].done() then
			return index
		end
	end
	return 0
end

local function render()
	local done = stepsDone()
	for index, step in STEPS do
		local label = stepLabels[index]
		if index <= done then
			label.Text = "✓  " .. step.text
			label.TextColor3 = FADED_INK
			label.FontFace = HANDWRITING
		elseif index == done + 1 then
			label.Text = "→  " .. step.text
			label.TextColor3 = INK
			label.FontFace = HANDWRITING_BOLD
		else
			label.Text = "·  · · ·"
			label.TextColor3 = FADED_INK
			label.FontFace = HANDWRITING
		end
	end
	if book.Visible then
		lastSeenDone = done
	end
	newDot.Visible = done > lastSeenDone
end

-- Opening and closing ------------------------------------------------------------

local function openBook()
	if book.Visible then
		return
	end
	render()
	lastSeenDone = stepsDone()
	newDot.Visible = false
	book.Visible = true
	book.Size = UDim2.fromScale(0.8, 0.74)
	TweenService:Create(book, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.86, 0.8) }):Play()
end

local function closeBook()
	book.Visible = false
end

local function toggleBook()
	if book.Visible then
		closeBook()
	elseif bookButton.Visible then
		openBook()
	end
end

-- Input (Input Action System) --------------------------------------------------

local function action(context: InputContext, name: string, bindings: { { [string]: any } }): InputAction
	local inputAction = Instance.new("InputAction")
	inputAction.Name = name
	inputAction.Type = Enum.InputActionType.Bool
	for i, props in bindings do
		local binding = Instance.new("InputBinding")
		binding.Name = name .. "Binding" .. i
		for key, value in props do
			(binding :: any)[key] = value
		end
		binding.Parent = inputAction
	end
	inputAction.Parent = context
	return inputAction
end

local bookContext = Instance.new("InputContext")
bookContext.Name = "BookContext"
bookContext.Enabled = false
local toggleAction = action(bookContext, "ToggleBook", {
	{ KeyCode = Enum.KeyCode.B },
	{ KeyCode = Enum.KeyCode.DPadUp },
	{ UIButton = bookButton },
})
bookContext.Parent = gui

-- While the book is open, B on a gamepad (or the X) closes it, and isn't passed on.
local openContext = Instance.new("InputContext")
openContext.Name = "OpenBookContext"
openContext.Enabled = false
openContext.Priority = 100
openContext.Sink = true
local closeAction = action(openContext, "CloseBook", {
	{ KeyCode = Enum.KeyCode.ButtonB },
	{ UIButton = closeButton },
})
openContext.Parent = gui

toggleAction.Pressed:Connect(toggleBook)
closeAction.Pressed:Connect(closeBook)
book:GetPropertyChangedSignal("Visible"):Connect(function()
	openContext.Enabled = book.Visible
end)

local function updateHint()
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		keyHint.Text = ""
	elseif input == Enum.PreferredInput.Gamepad then
		keyHint.Text = "D-pad up"
	else
		keyHint.Text = "B"
	end
end
updateHint()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)

-- When to show it ------------------------------------------------------------------

-- The book only exists once it has been found, and only once you're playing
-- (the HUD appears when the menu closes).
local hud = playerGui:WaitForChild("HUD")

-- The Book button sits just under the HUD's item list, whatever its height.
local itemList = hud:WaitForChild("ItemList") :: GuiObject
local function placeButton()
	bookButton.Position = UDim2.new(0, itemList.AbsolutePosition.X, 0, itemList.AbsolutePosition.Y + itemList.AbsoluteSize.Y + 10)
end
itemList:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeButton)
itemList:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeButton)
placeButton()

local function updateAvailable()
	local available = workspace:GetAttribute("NightmareStarted") == true and hud.Enabled
	gui.Enabled = available
	bookButton.Visible = available
	bookContext.Enabled = available
	if not available then
		closeBook()
	end
	render()
end
hud:GetPropertyChangedSignal("Enabled"):Connect(updateAvailable)
workspace:GetAttributeChangedSignal("NightmareStarted"):Connect(updateAvailable)
for _, name in { "RitualDone", "UnderworldOpen", "ChristmasSaved", "SantaHome", "ChristmasMorning" } do
	workspace:GetAttributeChangedSignal(name):Connect(render)
end
updateAvailable()

InventoryChanged.OnClientEvent:Connect(function(newCounts)
	counts = newCounts
	render()
end)
InventoryChanged:FireServer() -- ask for the current counts

storyRemote.OnClientEvent:Connect(function(kind: string)
	if kind == "OpenBook" then
		updateAvailable()
		openBook()
	end
end)

-- Reaching Castle Dreadmoor is noticed here, on your own screen.
local checkTimer = 0
RunService.Heartbeat:Connect(function(dt)
	if castleReached then
		return
	end
	checkTimer += dt
	if checkTimer < 1 then
		return
	end
	checkTimer = 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and ((root.Position - CASTLE_CENTER) * Vector3.new(1, 0, 1)).Magnitude < CASTLE_REACHED_RADIUS then
		castleReached = true
		render()
	end
end)
