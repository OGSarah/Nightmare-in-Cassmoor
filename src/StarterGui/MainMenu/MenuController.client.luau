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

-- Play -----------------------------------------------------------------------

buttons:WaitForChild("PlayButton").Activated:Connect(function()
	menu.Enabled = false
	letGo()
	camera.CameraType = Enum.CameraType.Custom

	-- The HUD starts hidden (see HUD/init.meta.json) and appears once the game starts.
	local hud = menu.Parent:FindFirstChild("HUD")
	if hud then
		hud.Enabled = true
	end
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
