-- MenuController: runs the title screen.
-- The layout (Card, pages, buttons) is built in Studio inside the MainMenu ScreenGui.

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local menu = script.Parent
local card = menu:WaitForChild("Card")

local pages = {
	Main = card:WaitForChild("MainPage"),
	Settings = card:WaitForChild("SettingsPage"),
	Credits = card:WaitForChild("CreditsPage"),
	Quit = card:WaitForChild("QuitPage"),
}

local buttons = pages.Main:WaitForChild("ButtonStack")

-- Pages ----------------------------------------------------------------------

-- The gold line under the tagline sits on the card, not in MainPage, so it is
-- shown with the main page only.
local goldAccent = card:FindFirstChild("Gold_Accent")

local function showPage(name)
	for pageName, page in pages do
		page.Visible = pageName == name
	end
	if goldAccent then
		goldAccent.Visible = name == "Main"
	end
end

buttons:WaitForChild("SettingsButton").Activated:Connect(function()
	showPage("Settings")
end)
buttons:WaitForChild("CreditsButton").Activated:Connect(function()
	showPage("Credits")
end)
buttons:WaitForChild("QuitButton").Activated:Connect(function()
	showPage("Quit")
end)

for _, pageName in { "Settings", "Credits", "Quit" } do
	pages[pageName]:WaitForChild("BackButton").Activated:Connect(function()
		showPage("Main")
	end)
end

-- Menu camera ----------------------------------------------------------------
-- A Part named MenuCameraPoint in Workspace.Cassmoor (on Wraithwood Road, looking
-- at Castle Dreadmoor) is where the camera sits behind the menu; it drifts
-- slowly from side to side. Without it, the normal camera is used.
-- While the menu is up your character is held still (its root anchored on this
-- client, which owns it), so it can't wander off behind the menu.

local RunService = game:GetService("RunService")

-- The point sits in a Model set to stream Persistent, so it is always on the
-- client; the scenery it looks at is far from spawn, so it's streamed in on
-- request.
local menuCameraModel = workspace:WaitForChild("Cassmoor"):WaitForChild("MenuCamera", 10)
local menuCameraPoint = menuCameraModel and menuCameraModel:WaitForChild("MenuCameraPoint", 10)
local drift: RBXScriptConnection?
if menuCameraPoint and menuCameraPoint:IsA("BasePart") then
	local home = menuCameraPoint.CFrame
	-- Let the castle show through the backdrop behind the card.
	local backdrop = menu:FindFirstChild("Backdrop")
	if backdrop and backdrop:IsA("GuiObject") then
		backdrop.BackgroundTransparency = 0.45
	end
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(home.Position + home.LookVector * 150, 10)
		end)
	end)
	drift = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = home
			* CFrame.Angles(math.rad(1.5 * math.sin(t * 0.13)), math.rad(6 * math.sin(t * 0.07)), 0)
			* CFrame.new(0, 0, -2 * math.sin(t * 0.05))
	end)
end

local function holdStill(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root and root:IsA("BasePart") and menu.Enabled then
		root.Anchored = true
	end
end
if player.Character then
	task.spawn(holdStill, player.Character)
end
local holdConnection = player.CharacterAdded:Connect(holdStill)

-- The touch thumbstick and jump button would show behind the menu on phones.
local GuiService = game:GetService("GuiService")
GuiService.TouchControlsEnabled = false

local function letGo()
	holdConnection:Disconnect()
	GuiService.TouchControlsEnabled = true
	if drift then
		drift:Disconnect()
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
end

-- Play: how many players, and who you are ------------------------------------
-- Nightmare in Cassmoor is for 1 or 2 players. Play asks how many:
--   1 Player  -> Choose your character, Logan or Declan.
--   2 Players -> invite a friend and wait for them; once they're here, both of
--                you choose. A boy the other player has taken greys out with
--                their name on it.
-- Someone joining a game that's already going skips straight to choosing.
-- These pages are built here from the Studio-built ones (QuitPage and the Play
-- button are the templates), so they match the rest of the menu.
-- The server (CharacterSelect) decides who gets whom; the game starts once it
-- says you're in and your new character has spawned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local CharacterLooks = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CharacterLooks"))
local chooseRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChooseCharacter")

local GOLD = Color3.fromRGB(190, 153, 91)
local CREAM = Color3.fromRGB(242, 232, 213)
local MUTED = Color3.fromRGB(190, 198, 207)
local BUTTON_BACK = Color3.fromRGB(39, 34, 42)

local pageTemplate = pages.Quit
local buttonTemplate = buttons:WaitForChild("PlayButton")

-- A new empty page with a title, a message line and a Back button.
local function newPage(name: string, title: string, message: string): (Frame, TextLabel)
	local page = pageTemplate:Clone()
	page.Name = name .. "Page"
	page.Visible = false
	for _, child in page:GetChildren() do
		if child:IsA("GuiObject") and not (child.Name == "PageTitle" or child.Name == "BackButton" or child.Name == "QuitMessage") then
			child:Destroy()
		end
	end
	local titleLabel = page:WaitForChild("PageTitle") :: TextLabel
	titleLabel.Text = title
	titleLabel.Position = UDim2.fromScale(0.05, 0.07)
	local messageLabel = page:WaitForChild("QuitMessage") :: TextLabel
	messageLabel.Name = "Message"
	messageLabel.Text = message
	messageLabel.Position = UDim2.fromScale(0.08, 0.22)
	messageLabel.Size = UDim2.fromScale(0.84, 0.13)
	local back = page:WaitForChild("BackButton") :: TextButton
	back.Text = "BACK"
	back.Position = UDim2.new(0.225, 0, 0.86, 0)
	back.Size = UDim2.new(0.55, 0, 0, 40)
	page.Parent = card
	pages[name] = page
	return page, messageLabel
end

local function newButton(page: Frame, text: string, y: number): TextButton
	local button = buttonTemplate:Clone()
	button.Name = text:gsub("%W", "") .. "Button"
	button.Text = text
	button.LayoutOrder = 0
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.new(0.5, 0, y, 0)
	button.Size = UDim2.new(0.76, 0, 0, 45)
	button.Parent = page
	return button
end

-- How many players?
local playersPage = newPage("Players", "HOW MANY PLAYERS?", "Play alone as Logan or Declan, or bring a friend and be both.")
local onePlayerButton = newButton(playersPage, "1 PLAYER", 0.42)
local twoPlayersButton = newButton(playersPage, "2 PLAYERS", 0.58)

-- Waiting for the friend
local waitingPage, waitingMessage =
	newPage("Waiting", "2 PLAYERS", "Waiting for your friend to join...")
local inviteButton = newButton(waitingPage, "INVITE A FRIEND", 0.42)
local startAloneButton = newButton(waitingPage, "START WITHOUT THEM", 0.58)

-- Choose your character
local characterPage, characterMessage = newPage("Character", "CHOOSE YOUR CHARACTER", "")
local characterTitle = characterPage:WaitForChild("PageTitle") :: TextLabel
characterTitle.TextWrapped = false -- one line, so it stays above the cards
characterTitle.Size = UDim2.fromScale(0.9, 0.1)
characterMessage.Position = UDim2.fromScale(0.06, 0.765)
characterMessage.Size = UDim2.fromScale(0.88, 0.075)
local messageSize = Instance.new("UITextSizeConstraint")
messageSize.MaxTextSize = 18
messageSize.Parent = characterMessage

type CardUI = { button: TextButton, stroke: UIStroke, taken: TextLabel, name: string }
local cardsUI: { [string]: CardUI } = {}

-- Each portrait is a model of the boy built here on the client (layered
-- clothing doesn't show on a model built on the server and copied over).
local function showPreview(viewport: ViewportFrame, name: string)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(CharacterLooks.Describe(name), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[MenuController] couldn't build the " .. name .. " portrait: " .. tostring(model))
		return
	end
	local world = Instance.new("WorldModel") -- layered clothing only shows in a WorldModel
	world.Parent = viewport
	model:PivotTo(CFrame.new())
	model.Parent = world
	local viewCamera = Instance.new("Camera")
	viewCamera.FieldOfView = 40
	-- The same camera for both boys, so Declan shows up shorter than Logan.
	viewCamera.CFrame = CFrame.lookAt(Vector3.new(0, -0.1, -8.6), Vector3.new(0, -0.1, 0))
	viewCamera.Parent = viewport
	viewport.CurrentCamera = viewCamera
end

for index, name in CharacterLooks.Order do
	local look = CharacterLooks.Looks[name]
	local button = Instance.new("TextButton")
	button.Name = name .. "Card"
	button.Text = ""
	button.AutoButtonColor = true
	button.BackgroundColor3 = BUTTON_BACK
	button.Position = UDim2.fromScale(if index == 1 then 0.06 else 0.53, 0.2)
	button.Size = UDim2.fromScale(0.41, 0.55)
	button.Parent = characterPage
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(145, 53, 56)
	stroke.Thickness = 1.5
	stroke.Parent = button

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromScale(0.05, 0.03)
	viewport.Size = UDim2.fromScale(0.9, 0.62)
	viewport.Ambient = Color3.fromRGB(170, 170, 185)
	viewport.LightColor = Color3.fromRGB(255, 240, 220)
	viewport.LightDirection = Vector3.new(-0.4, -1, 0.6)
	viewport.Parent = button
	task.spawn(showPreview, viewport, name)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "CharacterName"
	nameLabel.BackgroundTransparency = 1
	nameLabel.FontFace = Font.new("rbxasset://fonts/families/Balthazar.json")
	nameLabel.Text = string.upper(name)
	nameLabel.TextColor3 = CREAM
	nameLabel.TextScaled = true
	nameLabel.Position = UDim2.fromScale(0.05, 0.65)
	nameLabel.Size = UDim2.fromScale(0.9, 0.13)
	nameLabel.Parent = button

	local blurb = Instance.new("TextLabel")
	blurb.Name = "Blurb"
	blurb.BackgroundTransparency = 1
	blurb.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json")
	blurb.Text = look.Blurb
	blurb.TextColor3 = MUTED
	blurb.TextScaled = true
	blurb.TextWrapped = true
	blurb.Position = UDim2.fromScale(0.07, 0.79)
	blurb.Size = UDim2.fromScale(0.86, 0.17)
	blurb.Parent = button
	local blurbSize = Instance.new("UITextSizeConstraint")
	blurbSize.MaxTextSize = 14
	blurbSize.Parent = blurb

	local taken = Instance.new("TextLabel")
	taken.Name = "Taken"
	taken.Visible = false
	taken.BackgroundColor3 = Color3.new(0, 0, 0)
	taken.BackgroundTransparency = 0.3
	taken.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
	taken.TextColor3 = CREAM
	taken.TextScaled = true
	taken.Size = UDim2.fromScale(1, 1)
	taken.ZIndex = 5
	taken.Parent = button
	local takenCorner = corner:Clone()
	takenCorner.Parent = taken
	local takenPadding = Instance.new("UIPadding")
	takenPadding.PaddingLeft = UDim.new(0.12, 0)
	takenPadding.PaddingRight = UDim.new(0.12, 0)
	takenPadding.PaddingTop = UDim.new(0.38, 0)
	takenPadding.PaddingBottom = UDim.new(0.38, 0)
	takenPadding.Parent = taken

	cardsUI[name] = { button = button, stroke = stroke, taken = taken, name = name }
end

-- Choosing --------------------------------------------------------------------

type Pick = { UserId: number, Name: string }
local currentPicks: { [string]: Pick } = {}
local twoPlayers = false
local waitingForServer = false
local started = false

local function othersHere(): boolean
	return #Players:GetPlayers() > 1
end

local function holderOf(name: string): Pick?
	local holder = currentPicks[name]
	if holder and holder.UserId ~= player.UserId then
		return holder
	end
	return nil
end

local function defaultCharacterMessage(): string
	if othersHere() or twoPlayers then
		return "Decide between you who is Logan and who is Declan."
	end
	return "Who will you be?"
end

local function refreshCards()
	for name, ui in cardsUI do
		local holder = holderOf(name)
		ui.taken.Visible = holder ~= nil
		ui.taken.Text = if holder then "TAKEN BY " .. string.upper(holder.Name) else ""
		ui.button.AutoButtonColor = holder == nil
		ui.stroke.Color = if holder then Color3.fromRGB(70, 70, 78) else Color3.fromRGB(145, 53, 56)
	end
end

local function openCharacterPage()
	refreshCards()
	if not waitingForServer then
		characterMessage.Text = defaultCharacterMessage()
	end
	showPage("Character")
end

local function startGame()
	if started then
		return
	end
	started = true
	menu.Enabled = false
	letGo()
	camera.CameraType = Enum.CameraType.Custom
	if player.Character then
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end

	-- The HUD starts hidden (see HUD/init.meta.json) and appears once the game starts.
	local hud = menu.Parent:FindFirstChild("HUD")
	if hud then
		hud.Enabled = true
	end
end

for name, ui in cardsUI do
	ui.button.Activated:Connect(function()
		if waitingForServer or started then
			return
		end
		local holder = holderOf(name)
		if holder then
			characterMessage.Text = holder.Name .. " is already " .. name .. ". You can be the other one!"
			return
		end
		waitingForServer = true
		characterMessage.Text = "Getting " .. name .. " ready..."
		chooseRemote:FireServer("Pick", name)
	end)
end

chooseRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "Picks" then
		currentPicks = a
		refreshCards()
	elseif kind == "Taken" then
		waitingForServer = false
		characterMessage.Text = tostring(b) .. " just picked " .. tostring(a) .. ". You can be the other one!"
		refreshCards()
	elseif kind == "Chosen" then
		-- The server reloads your character dressed as the boy you chose; start
		-- once the new one is here (or after a few seconds, whatever happens).
		local arrived = false
		local connection = player.CharacterAdded:Connect(function()
			arrived = true
		end)
		local waitedSince = os.clock()
		while not arrived and os.clock() - waitedSince < 8 do
			task.wait(0.1)
		end
		connection:Disconnect()
		task.wait(0.3)
		startGame()
	end
end)
chooseRemote:FireServer("Hello")

local function invite()
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		waitingMessage.Text = "Waiting for your friend to join...\nOnce they're here you'll both choose who to be."
	else
		waitingMessage.Text = "Invites can't be sent from here. Ask your friend to join your game from your profile, or start without them and they can join later."
	end
end

buttons:WaitForChild("PlayButton").Activated:Connect(function()
	if othersHere() then
		twoPlayers = true
		openCharacterPage()
	else
		showPage("Players")
	end
end)
onePlayerButton.Activated:Connect(function()
	twoPlayers = false
	openCharacterPage()
end)
twoPlayersButton.Activated:Connect(function()
	twoPlayers = true
	if othersHere() then
		openCharacterPage()
		return
	end
	waitingMessage.Text = "Waiting for your friend to join..."
	showPage("Waiting")
	invite()
end)
inviteButton.Activated:Connect(invite)
startAloneButton.Activated:Connect(openCharacterPage)

-- When the friend arrives, both of you go on to choosing.
Players.PlayerAdded:Connect(function()
	if pages.Waiting.Visible then
		openCharacterPage()
	elseif pages.Character.Visible and not waitingForServer then
		characterMessage.Text = defaultCharacterMessage()
	end
end)
Players.PlayerRemoving:Connect(function()
	task.defer(function()
		if pages.Character.Visible and not waitingForServer then
			characterMessage.Text = defaultCharacterMessage()
		end
	end)
end)

playersPage.BackButton.Activated:Connect(function()
	showPage("Main")
end)
waitingPage.BackButton.Activated:Connect(function()
	showPage("Players")
end)
characterPage.BackButton.Activated:Connect(function()
	if waitingForServer then
		return
	end
	showPage("Main")
end)

-- Volume ---------------------------------------------------------------------
-- Four rows: Master, Music, Effects and Ambience. Each is stored as a player
-- attribute (0 to 1) that AudioMix (ReplicatedStorage.Modules) applies to the
-- game's sound. The Studio-built Master row is the template for the others,
-- and all four are laid out here so they fit on the page.

local VOLUME_STEP = 10
local settingsPage = pages.Settings
local template = {
	label = settingsPage:WaitForChild("VolumeLabel"),
	down = settingsPage:WaitForChild("VolumeDown"),
	up = settingsPage:WaitForChild("VolumeUp"),
	bar = settingsPage:WaitForChild("VolumeBar"),
	readout = settingsPage:WaitForChild("VolumeReadout"),
}
local note = settingsPage:FindFirstChild("SettingsNote")
if note then
	note.Visible = false
end

local ROWS = {
	{ title = "MASTER VOLUME", attribute = "MasterVolume" },
	{ title = "MUSIC", attribute = "MusicVolume" },
	{ title = "SOUND EFFECTS", attribute = "EffectsVolume" },
	{ title = "AMBIENCE", attribute = "AmbienceVolume" },
}
local FIRST_ROW_Y = 0.25
local ROW_GAP = 0.135
local CONTROL_HEIGHT = 0.06

for i, row in ROWS do
	local y = FIRST_ROW_Y + (i - 1) * ROW_GAP
	local parts = {}
	for key, original in template do
		parts[key] = if i == 1 then original else original:Clone()
		parts[key].Name = original.Name .. (if i == 1 then "" else "_" .. row.attribute)
		parts[key].Parent = settingsPage
	end
	parts.label.Text = row.title
	parts.label.TextScaled = true
	parts.label.Position = UDim2.fromScale(0.1, y)
	parts.label.Size = UDim2.fromScale(0.8, 0.045)
	parts.down.Position = UDim2.fromScale(0.08, y + 0.052)
	parts.down.Size = UDim2.fromScale(0.13, CONTROL_HEIGHT)
	parts.bar.AnchorPoint = Vector2.new(0, 0.5)
	parts.bar.Position = UDim2.fromScale(0.25, y + 0.052 + CONTROL_HEIGHT / 2)
	parts.bar.Size = UDim2.new(0.36, 0, 0.022, 0)
	parts.up.Position = UDim2.fromScale(0.65, y + 0.052)
	parts.up.Size = UDim2.fromScale(0.13, CONTROL_HEIGHT)
	parts.readout.TextScaled = true
	parts.readout.Position = UDim2.fromScale(0.79, y + 0.06)
	parts.readout.Size = UDim2.fromScale(0.16, CONTROL_HEIGHT * 0.75)

	local fill = parts.bar:WaitForChild("VolumeFill")
	local volume = 100
	local function setVolume(newVolume: number)
		volume = math.clamp(newVolume, 0, 100)
		parts.readout.Text = `{volume}%`
		fill.Size = UDim2.fromScale(volume / 100, 1)
		player:SetAttribute(row.attribute, volume / 100)
	end
	parts.down.Activated:Connect(function()
		setVolume(volume - VOLUME_STEP)
	end)
	parts.up.Activated:Connect(function()
		setVolume(volume + VOLUME_STEP)
	end)
	setVolume(volume)
end

showPage("Main")
