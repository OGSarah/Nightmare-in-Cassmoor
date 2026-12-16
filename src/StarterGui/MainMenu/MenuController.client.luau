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

local function showPage(name)
	for pageName, page in pages do
		page.Visible = pageName == name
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
-- Optional: add a Part named MenuCameraPoint to Workspace.Cassmoor, facing the
-- scene you want behind the menu. Without it, the normal camera is used.

local menuCameraPoint = workspace:WaitForChild("Cassmoor"):FindFirstChild("MenuCameraPoint", true)
if menuCameraPoint then
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = menuCameraPoint.CFrame
end

-- Play -----------------------------------------------------------------------

buttons:WaitForChild("PlayButton").Activated:Connect(function()
	menu.Enabled = false
	camera.CameraType = Enum.CameraType.Custom

	-- The HUD starts hidden (see HUD/init.meta.json) and appears once the game starts.
	local hud = menu.Parent:FindFirstChild("HUD")
	if hud then
		hud.Enabled = true
	end
end)

-- Volume ---------------------------------------------------------------------
-- Stored as the player attribute "MasterVolume" (0 to 1). Step 11 applies it to
-- the game's audio once there is audio to control.

local VOLUME_STEP = 10
local settingsPage = pages.Settings
local volumeReadout = settingsPage:WaitForChild("VolumeReadout")
local volumeFill = settingsPage:WaitForChild("VolumeBar"):WaitForChild("VolumeFill")

local volume = 100

local function setVolume(newVolume)
	volume = math.clamp(newVolume, 0, 100)
	volumeReadout.Text = `{volume}%`
	volumeFill.Size = UDim2.fromScale(volume / 100, 1)
	player:SetAttribute("MasterVolume", volume / 100)
end

settingsPage:WaitForChild("VolumeDown").Activated:Connect(function()
	setVolume(volume - VOLUME_STEP)
end)
settingsPage:WaitForChild("VolumeUp").Activated:Connect(function()
	setVolume(volume + VOLUME_STEP)
end)

setVolume(volume)
showPage("Main")
