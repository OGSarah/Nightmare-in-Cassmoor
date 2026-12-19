-- Campsite (client): the player's side of Campsite.luau.
--   * Messages from the server ("You filled the bucket with water." and so on).
--   * Sleeping: while you're asleep in a sleeping bag (your Sleeping attribute)
--     the screen goes dark with a hint, and jumping wakes you up.
--   * Telescope: looking through the tree house telescope swaps the camera for a
--     zoomed-in view of Frostbite Hollow inside a round eyepiece. The hollow is
--     too far away for Roblox to draw from the tree house, so the view is taken
--     from the telescope's ViewFrom attribute (a spot inside the hollow, under
--     the gloom) looking at its Target: Evil Santa and Rudolph outside their
--     lair, talking, then going back inside (see "What you see through the
--     telescope" below). Move the mouse, drag, or use the right stick to look
--     around; scroll, the +/- buttons or the bumpers to zoom; Space, the B button
--     or the Back button to stop looking.
--   * Tree house ladder: you climb up it like any ladder. Getting back on at
--     the top is awkward in Roblox (walking off the edge doesn't grab it), so
--     a "LadderTop" part marks the top: walk out over it toward the ladder and
--     you're put on the ladder facing it (at its HangAt attribute), then keep
--     walking the same way to climb down.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Remotes:WaitForChild("Camp")

local FONT = Enum.Font.FredokaOne
local CREAM = Color3.fromRGB(255, 244, 220)

local LOOK_YAW = math.rad(35) -- how far you can turn the telescope from its target
local LOOK_PITCH = math.rad(12)
-- The view is from a long way off through a narrow lens, like a real telescope:
-- when you start looking it zooms in from FOV_INTRO times wider to FOV_START.
local FOV_START = 28
local FOV_MIN = 4
local FOV_MAX = 60
local FOV_INTRO = 2.2
local INTRO_TIME = 3
local TURN_FOV = 40 -- the zoom at which MOUSE_TURN and STICK_TURN apply as they are
local MOUSE_TURN = 0.0025 -- radians per pixel, scaled by the zoom
local STICK_TURN = 0.9 -- radians per second, scaled by the zoom

local playerGui = player:WaitForChild("PlayerGui")

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "CampMessages"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = playerGui

local message = Instance.new("TextLabel")
message.AnchorPoint = Vector2.new(0.5, 1)
message.Position = UDim2.new(0.5, 0, 0.72, 0)
message.Size = UDim2.new(0.9, 0, 0, 72)
message.BackgroundTransparency = 1
message.TextWrapped = true
message.TextYAlignment = Enum.TextYAlignment.Bottom
message.Font = FONT
message.TextSize = 28
message.TextColor3 = CREAM
message.TextTransparency = 1
message.TextStrokeTransparency = 1
message.Parent = gui

local messageId = 0
local function say(text: string)
	messageId += 1
	local id = messageId
	message.Text = text
	message.TextTransparency = 0
	message.TextStrokeTransparency = 0.4
	task.delay(2.4, function()
		if id == messageId then
			TweenService:Create(message, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function jumpName(): string
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "A"
	elseif preferred == Enum.PreferredInput.Touch then
		return "the jump button"
	end
	return "Space"
end

---------------------------------------------------------------------------
-- Sleeping
---------------------------------------------------------------------------

local sleepGui = Instance.new("ScreenGui")
sleepGui.Name = "CampSleep"
sleepGui.ResetOnSpawn = false
sleepGui.IgnoreGuiInset = true
sleepGui.DisplayOrder = 4
sleepGui.Enabled = false
sleepGui.Parent = playerGui

local dark = Instance.new("Frame")
dark.Size = UDim2.fromScale(1, 1)
dark.BackgroundColor3 = Color3.fromRGB(6, 8, 20)
dark.BackgroundTransparency = 1
dark.BorderSizePixel = 0
dark.Parent = sleepGui

local sleepHint = Instance.new("TextLabel")
sleepHint.AnchorPoint = Vector2.new(0.5, 0.5)
sleepHint.Position = UDim2.fromScale(0.5, 0.82)
sleepHint.Size = UDim2.fromOffset(520, 40)
sleepHint.BackgroundTransparency = 1
sleepHint.Font = FONT
sleepHint.TextSize = 24
sleepHint.TextColor3 = CREAM
sleepHint.TextStrokeTransparency = 0.5
sleepHint.Parent = sleepGui

local function updateSleeping()
	local asleep = player:GetAttribute("Sleeping") == true
	if asleep then
		sleepHint.Text = "Zzz... press " .. jumpName() .. " to wake up"
		sleepGui.Enabled = true
		dark.BackgroundTransparency = 1
		TweenService:Create(dark, TweenInfo.new(1.5), { BackgroundTransparency = 0.25 }):Play()
	else
		sleepGui.Enabled = false
	end
end
player:GetAttributeChangedSignal("Sleeping"):Connect(updateSleeping)

local lastWake = 0
UserInputService.JumpRequest:Connect(function()
	if player:GetAttribute("Sleeping") == true and os.clock() - lastWake > 0.5 then
		lastWake = os.clock()
		remote:FireServer("Wake")
	end
end)

---------------------------------------------------------------------------
-- Telescope
---------------------------------------------------------------------------

local scopeGui = Instance.new("ScreenGui")
scopeGui.Name = "Telescope"
scopeGui.ResetOnSpawn = false
scopeGui.IgnoreGuiInset = true
scopeGui.DisplayOrder = 6
scopeGui.Enabled = false
scopeGui.Parent = playerGui

-- the round eyepiece: a clear circle with a huge black outline around it
local lensFrame = Instance.new("Frame")
lensFrame.AnchorPoint = Vector2.new(0.5, 0.5)
lensFrame.Position = UDim2.fromScale(0.5, 0.5)
lensFrame.Size = UDim2.fromScale(0.9, 0.9)
lensFrame.BackgroundTransparency = 1
lensFrame.Parent = scopeGui
do
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = lensFrame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = lensFrame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4000
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = lensFrame
	local rim = Instance.new("Frame")
	rim.Size = UDim2.fromScale(1, 1)
	rim.BackgroundTransparency = 1
	rim.Parent = lensFrame
	local rimCorner = Instance.new("UICorner")
	rimCorner.CornerRadius = UDim.new(0.5, 0)
	rimCorner.Parent = rim
	local rimStroke = Instance.new("UIStroke")
	rimStroke.Thickness = 6
	rimStroke.Color = Color3.fromRGB(120, 92, 40)
	rimStroke.Parent = rim
	for _, size in { UDim2.new(0, 2, 0, 26), UDim2.new(0, 26, 0, 2) } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = size
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BackgroundTransparency = 0.4
		line.BorderSizePixel = 0
		line.Parent = lensFrame
	end
end

-- dark when you first put your eye to it, then it clears (and covers the far
-- side of the map streaming in)
local lensCap = Instance.new("Frame")
lensCap.Name = "LensCap"
lensCap.Size = UDim2.fromScale(1, 1)
lensCap.BackgroundColor3 = Color3.new(0, 0, 0)
lensCap.BackgroundTransparency = 1
lensCap.BorderSizePixel = 0
lensCap.ZIndex = 2
lensCap.Parent = lensFrame
do
	local capCorner = Instance.new("UICorner")
	capCorner.CornerRadius = UDim.new(0.5, 0)
	capCorner.Parent = lensCap
end
local focusing = Instance.new("TextLabel")
focusing.AnchorPoint = Vector2.new(0.5, 0.5)
focusing.Position = UDim2.fromScale(0.5, 0.5)
focusing.Size = UDim2.fromScale(0.5, 0.06)
focusing.BackgroundTransparency = 1
focusing.Font = FONT
focusing.TextScaled = true
focusing.TextColor3 = CREAM
focusing.Text = "Focusing..."
focusing.ZIndex = 3
focusing.Parent = lensCap
local LENS_CLEAR = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local LOAD_WAIT = 8 -- the longest the lens stays dark waiting for the far side to load
local LOAD_MIN = 2.5 -- and the shortest (the lair's lights and gloom come in after its door)

local scopeHint = Instance.new("TextLabel")
scopeHint.AnchorPoint = Vector2.new(0.5, 1)
scopeHint.Position = UDim2.new(0.5, 0, 1, -18)
scopeHint.Size = UDim2.fromOffset(700, 30)
scopeHint.BackgroundTransparency = 1
scopeHint.Font = FONT
scopeHint.TextSize = 20
scopeHint.TextColor3 = CREAM
scopeHint.TextStrokeTransparency = 0.5
scopeHint.Parent = scopeGui

local function scopeButton(name: string, text: string, position: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = position
	button.Size = UDim2.fromOffset(64, 64)
	button.BackgroundColor3 = Color3.fromRGB(120, 92, 40)
	button.Font = FONT
	button.TextSize = 32
	button.TextColor3 = CREAM
	button.Text = text
	button.AutoButtonColor = true
	button.Parent = scopeGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	return button
end
local zoomInButton = scopeButton("ZoomIn", "+", UDim2.new(1, -24, 0.42, 0))
local zoomOutButton = scopeButton("ZoomOut", "-", UDim2.new(1, -24, 0.58, 0))
local backButton = scopeButton("Back", "X", UDim2.new(1, -24, 0, 60))

local context = Instance.new("InputContext")
context.Name = "TelescopeContext"
context.Enabled = false
context.Priority = 100
context.Sink = true

local function action(name: string, actionType: Enum.InputActionType, bindings: { { [string]: any } }): InputAction
	local inputAction = Instance.new("InputAction")
	inputAction.Name = name
	inputAction.Type = actionType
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

local exitAction = action("StopLooking", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.Space },
	{ KeyCode = Enum.KeyCode.ButtonB },
	{ UIButton = backButton },
})
local zoomInAction = action("ZoomIn", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonR1 },
	{ UIButton = zoomInButton },
})
local zoomOutAction = action("ZoomOut", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonL1 },
	{ UIButton = zoomOutButton },
})
local lookAction = action("LookAround", Enum.InputActionType.Direction2D, {
	{ KeyCode = Enum.KeyCode.Thumbstick2 },
	{ KeyCode = Enum.KeyCode.Thumbstick1 },
})
-- the movement keys do nothing while you're looking
action("HoldStill", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.W },
	{ KeyCode = Enum.KeyCode.A },
	{ KeyCode = Enum.KeyCode.S },
	{ KeyCode = Enum.KeyCode.D },
	{ KeyCode = Enum.KeyCode.Up },
	{ KeyCode = Enum.KeyCode.Down },
	{ KeyCode = Enum.KeyCode.Left },
	{ KeyCode = Enum.KeyCode.Right },
})
context.Parent = scopeGui

type View = {
	eye: Vector3,
	base: CFrame,
	yaw: number,
	pitch: number,
	fov: number,
	intro: number, -- seconds left of the zoom in at the start
	loading: boolean, -- waiting for the far side to stream in (the lens is dark)
	saved: {
		cameraType: Enum.CameraType,
		fov: number,
		mouse: Enum.MouseBehavior,
		density: number?,
		haze: number?,
		walkSpeed: number?,
		jumpPower: number?,
		jumpHeight: number?,
	},
}
local view: View? = nil
local renderConnection: RBXScriptConnection? = nil

local function updateScopeHint()
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		scopeHint.Text = "Right stick to look around   RB / LB to zoom   B to stop looking"
	elseif preferred == Enum.PreferredInput.Touch then
		scopeHint.Text = "Drag to look around   + / - to zoom   X to stop looking"
	else
		scopeHint.Text = "Move the mouse to look around   Scroll to zoom   Space to stop looking"
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	updateScopeHint()
	if player:GetAttribute("Sleeping") == true then
		sleepHint.Text = "Zzz... press " .. jumpName() .. " to wake up"
	end
end)

local function zoomBy(factor: number)
	local current = view
	if current then
		current.intro = 0 -- zooming yourself stops the zoom in
		current.fov = math.clamp(current.fov * factor, FOV_MIN, FOV_MAX)
	end
end

local function turnBy(dx: number, dy: number)
	local current = view
	if current then
		current.yaw = math.clamp(current.yaw - dx, -LOOK_YAW, LOOK_YAW)
		current.pitch = math.clamp(current.pitch - dy, -LOOK_PITCH, LOOK_PITCH)
	end
end

---------------------------------------------------------------------------
-- What you see through the telescope: Evil Santa and Rudolph standing outside
-- their lair, talking. Only you see them: they're copies of the lair giants
-- (the real ones stay put), made when you start looking and removed when you
-- stop. They stand at the telescope's SantaSpot and RudolphSpot attributes
-- (CFrames on the ground, facing the way they look), take turns to talk in
-- speech bubbles and fidget while they listen (the lair Santa sits on his
-- throne, so his copy is stood up first). There are three conversations: each
-- time you look you get the next one. When it's over they walk back into the
-- lair: the lair door swings open (for you only, unless it's open already),
-- Rudolph goes in first with Santa well behind him, and it shuts behind them. Once Christmas is
-- saved they're not there any more.
---------------------------------------------------------------------------

local SCENE_CONVERSATIONS = {
	{
		{ "Santa", "Ho... ho... ho. Any sign of those two boys?" },
		{ "Rudolph", "Sniffing round the town, boss. I saw them by the old house." },
		{ "Santa", "Let them come. Nobody outruns us on foot." },
		{ "Rudolph", "Unless they find a snowmobile..." },
		{ "Santa", "BAH! Don't even say it!" },
		{ "Rudolph", "And if they light the candles up at the castle?" },
		{ "Santa", "Then the nightmare really begins. Heh heh heh..." },
		{ "Rudolph", "*snort* Hope they bring snacks." },
		{ "Santa", "Quiet! Did you hear something? Back inside. NOW." },
	},
	{
		{ "Rudolph", "Boss, the elves won't stop wailing. They want to go home." },
		{ "Santa", "Home? HA! There's no more Christmas. Not ever." },
		{ "Rudolph", "Bad news though. Those boys have got the black book." },
		{ "Santa", "WHAT?! Then they'll know about the candles!" },
		{ "Rudolph", "Relax. I hid the candles all over town." },
		{ "Santa", "Good. They'll never find them all. Ho... ho... ho..." },
		{ "Rudolph", "And the lighter? Where did you put the lighter?" },
		{ "Santa", "...Where did YOU put it?" },
		{ "Rudolph", "Uh oh." },
		{ "Santa", "Inside! We're turning the whole lair upside down!" },
	},
	{
		{ "Santa", "Rudolph. Your nose. Turn it DOWN. The whole town can see us." },
		{ "Rudolph", "I can't turn it down, boss. It's a nose." },
		{ "Santa", "Then put a sock on it!" },
		{ "Rudolph", "Last time I did that I walked into a tree." },
		{ "Santa", "Hmph. If those boys come knocking, we'll be ready." },
		{ "Rudolph", "They're sneaky ones. Smart kids." },
		{ "Santa", "Not smart enough. Ho... ho... HO!" },
		{ "Rudolph", "Brrr. It's freezing out here. Can we go in?" },
		{ "Santa", "Fine. Inside. And wipe your hooves." },
	},
}
local nextConversation = 1 -- each look plays the next one, round and round
local SCENE_HEIGHT = { Santa = 25, Rudolph = 20 }
local LINE_TIME = 3.6 -- seconds per line, plus a little for long ones
local LINE_GAP = 0.7
local WALK_SPEED = 7 -- studs a second, going back inside
-- the way in: the landing in front of the lair door, then down the tunnel
-- behind it (out of sight once the door shuts)
local DOOR_FRONT = Vector3.new(0, 0, 3346)
local TUNNEL_END = Vector3.new(0, 0, 3380)
local FOLLOW_GAP = 26 -- Santa keeps this far behind Rudolph going in
local DOOR_SWING = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

type Actor = {
	model: Model,
	base: CFrame,
	lift: number, -- how far the pivot is above the feet
	mouth: BasePart?,
	mouthSize: Vector3?,
	talking: boolean,
	path: { Vector3 }?, -- where it's walking to, one point after another
}
type DoorLeaf = { part: BasePart, closed: CFrame, open: CFrame, prompt: ProximityPrompt?, tween: Tween? }
local scene: { actors: { [string]: Actor }, folder: Folder, alive: boolean, door: { DoorLeaf }? }? = nil

-- The ground on the way in: the landing, then the step up into the tunnel.
local function floorAt(z: number): number
	return if z < 3352 then 96.4 else 97.4
end

-- Whether the server has the lair door open: its prompt says "Close" then.
local function serverDoorOpen(prompt: ProximityPrompt?): boolean
	return prompt ~= nil and prompt.ActionText == "Close"
end

-- The lair door's leaves, if the door is shut (so the giants can open it).
-- Only for you: the server never hears about it, and the door is put back the
-- way the server has it when they're inside.
local function shutLairDoor(): { DoorLeaf }?
	local leaves = {}
	for _, door in CollectionService:GetTagged("LairDoor") do
		local prompt = door:FindFirstChildWhichIsA("ProximityPrompt", true)
		if serverDoorOpen(prompt) then
			return nil -- it's open already (someone's been in, or the giants are out)
		end
		for _, child in door:GetChildren() do
			local leaf = child:IsA("Model") and child:FindFirstChild("Leaf")
			if leaf and leaf:IsA("BasePart") then
				local side = leaf:GetAttribute("HingeSide") or 1
				local angle = math.rad(leaf:GetAttribute("OpenAngle") or 90)
				local closed = leaf.CFrame
				local hinge = closed * CFrame.new(side * leaf.Size.X / 2, 0, 0)
				local open = hinge * CFrame.Angles(0, angle, 0) * hinge:ToObjectSpace(closed)
				table.insert(leaves, { part = leaf, closed = closed, open = open, prompt = prompt })
			end
		end
	end
	return if #leaves > 0 then leaves else nil
end

local function swingDoor(leaves: { DoorLeaf }, open: boolean)
	for _, leaf in leaves do
		if leaf.tween then
			leaf.tween:Cancel()
		end
		leaf.tween = TweenService:Create(leaf.part, DOOR_SWING, { CFrame = if open then leaf.open else leaf.closed })
		leaf.tween:Play()
	end
end

-- Puts the door back the way the server has it (someone may have opened it
-- for real while the giants were going in).
local function restoreDoor(leaves: { DoorLeaf })
	for _, leaf in leaves do
		if leaf.tween then
			leaf.tween:Cancel()
			leaf.tween = nil
		end
		leaf.part.CFrame = if serverDoorOpen(leaf.prompt) then leaf.open else leaf.closed
	end
end

local function giantNamed(name: string): Model?
	for _, giant in CollectionService:GetTagged("LairGiant") do
		if giant:IsA("Model") and giant:GetAttribute("GiantName") == name then
			return giant
		end
	end
	return nil
end

-- The lair Santa sits on his throne (thighs out in front, shins hanging down).
-- Outside he stands: his thighs go straight down under his coat, his shins and
-- boots under them, and his cane comes down to the ground with him.
local function standUp(santa: Model)
	local pivot = santa:GetPivot()
	local torso = santa:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local torsoAt = pivot:ToObjectSpace(torso.CFrame)
	local hip = torsoAt.Y - torso.Size.Y / 2 -- bottom of the coat
	local thighLength, shinTop, footBefore, footAfter = 0, nil, math.huge, math.huge
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Thigh" then
			thighLength = math.max(part.Size.Z, part.Size.Y) * 0.6
		elseif part:IsA("BasePart") and part.Name == "Shin" then
			shinTop = pivot:ToObjectSpace(part.CFrame).Y + part.Size.Y / 2
		end
	end
	if not shinTop or thighLength == 0 then
		return
	end
	local legsDown, legsBack = 0, 0
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Shin" then
			local at = pivot:ToObjectSpace(part.CFrame)
			legsDown = (hip - thighLength) - shinTop
			legsBack = torsoAt.Z - at.Z
			break
		end
	end
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") then
			local at = pivot:ToObjectSpace(part.CFrame)
			footBefore = math.min(footBefore, at.Y - part.Size.Y / 2)
			if part.Name == "Thigh" then
				part.Size = Vector3.new(part.Size.X, thighLength, part.Size.X)
				part.CFrame = pivot * CFrame.new(at.X, hip - thighLength / 2, torsoAt.Z)
			elseif part.Name == "Shin" or part.Name == "Boot" or part.Name == "Boot_Cuff" then
				part.CFrame = pivot * (at + Vector3.new(0, legsDown, legsBack))
			end
		end
	end
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") then
			footAfter = math.min(footAfter, pivot:ToObjectSpace(part.CFrame).Y - part.Size.Y / 2)
		end
	end
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") and part.Name:sub(1, 4) == "Cane" then
			part.CFrame = part.CFrame - pivot.UpVector * (footBefore - footAfter)
		end
	end
end

local function copyGiant(name: string, spot: CFrame, parent: Instance): Actor?
	local giant = giantNamed(name)
	if not giant then
		return nil
	end
	giant.Archivable = true
	local copy = giant:Clone()
	if not copy then
		return nil
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("ProximityPrompt") or item:IsA("Sound") or item:IsA("AudioPlayer") then
			item:Destroy()
		end
	end
	for _, item in { copy, unpack(copy:GetDescendants()) } do
		for _, tag in item:GetTags() do
			item:RemoveTag(tag)
		end
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
	copy.Name = "Telescope_" .. name
	if name == "Santa" then
		standUp(copy)
	end
	local _, size = copy:GetBoundingBox()
	copy:ScaleTo(copy:GetScale() * SCENE_HEIGHT[name] / size.Y)
	copy:PivotTo(spot)
	-- stand on the ground: put the bottom of the model at the spot
	local box, boxSize = copy:GetBoundingBox()
	copy:PivotTo(copy:GetPivot() + Vector3.new(0, spot.Y - (box.Y - boxSize.Y / 2), 0))
	local mouth = copy:FindFirstChild("Mouth")
	copy.Parent = parent
	return {
		model = copy,
		base = copy:GetPivot(),
		lift = copy:GetPivot().Y - spot.Y,
		mouth = if mouth and mouth:IsA("BasePart") then mouth else nil,
		mouthSize = if mouth and mouth:IsA("BasePart") then mouth.Size else nil,
		talking = false,
	}
end

local function bubble(actor: Actor, text: string): BillboardGui
	local head = actor.model:FindFirstChild("Head") :: BasePart?
	local board = Instance.new("BillboardGui")
	board.Name = "Speech"
	board.Adornee = head or actor.model.PrimaryPart
	board.Size = UDim2.fromScale(14, 4.5) -- in studs, so it zooms with the telescope
	-- above Santa's hat, and above the tips of Rudolph's antlers
	board.StudsOffsetWorldSpace = Vector3.new(0, if actor.model.Name == "Telescope_Rudolph" then 11 else 7, 0)
	board.LightInfluence = 0
	board.MaxDistance = 1000
	local panel = Instance.new("TextLabel")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(250, 244, 230)
	panel.BackgroundTransparency = 0.05
	panel.TextColor3 = Color3.fromRGB(110, 14, 14)
	panel.Font = FONT
	panel.TextScaled = true
	panel.TextWrapped = true
	panel.Text = text
	panel.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(110, 14, 14)
	stroke.Thickness = 3
	stroke.Parent = panel
	board.Parent = actor.model
	return board
end

local function stopScene()
	local current = scene
	if not current then
		return
	end
	scene = nil
	current.alive = false
	current.folder:Destroy()
	if current.door then
		restoreDoor(current.door)
	end
end

local function startScene(model: Model)
	stopScene()
	if workspace:GetAttribute("ChristmasSaved") == true then
		return
	end
	local santaSpot = model:GetAttribute("SantaSpot")
	local rudolphSpot = model:GetAttribute("RudolphSpot")
	if typeof(santaSpot) ~= "CFrame" or typeof(rudolphSpot) ~= "CFrame" then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Telescope_Scene"
	folder.Parent = workspace
	local santa = copyGiant("Santa", santaSpot, folder)
	local rudolph = copyGiant("Rudolph", rudolphSpot, folder)
	if not (santa and rudolph) then
		folder:Destroy()
		return
	end
	-- Rudolph's nose lights up the pair in the dark
	local nose = rudolph.model:FindFirstChild("Nose")
	if nose and nose:IsA("BasePart") then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 40, 30)
		glow.Range = 12
		glow.Brightness = 0.8
		glow.Parent = nose
	end
	local current: any = { actors = { Santa = santa, Rudolph = rudolph }, folder = folder, alive = true }
	scene = current
	local lines = SCENE_CONVERSATIONS[nextConversation]
	nextConversation = nextConversation % #SCENE_CONVERSATIONS + 1

	-- moving: the talker leans in, bobs and works its mouth; the listener
	-- breathes and now and then nods; walking, they turn the way they're going
	-- and plod along
	local start = os.clock()
	local moving
	moving = RunService.RenderStepped:Connect(function(dt)
		if not current.alive then
			moving:Disconnect()
			return
		end
		local t = os.clock() - start
		for name, actor in current.actors do
			local phase = if name == "Santa" then 0 else 1.7
			local path = actor.path
			-- Santa waits until Rudolph is well ahead, so he doesn't walk into him
			local ahead = if name == "Santa" then current.actors.Rudolph else nil
			local blocked = ahead ~= nil
				and ahead.path ~= nil
				and #ahead.path > 0
				and ((ahead.base.Position - actor.base.Position) * Vector3.new(1, 0, 1)).Magnitude < FOLLOW_GAP
			if path and path[1] and not blocked then
				local here = actor.base.Position
				local goal = Vector3.new(path[1].X, here.Y, path[1].Z)
				local step = WALK_SPEED * dt
				local offset = goal - here
				local nextPos = if offset.Magnitude <= step then goal else here + offset.Unit * step
				if offset.Magnitude <= step then
					table.remove(path, 1)
				end
				nextPos = Vector3.new(nextPos.X, floorAt(nextPos.Z) + actor.lift, nextPos.Z)
				local facing = if offset.Magnitude > 0.05 then CFrame.lookAt(here, here + offset) else actor.base
				local turned = actor.base.Rotation:Lerp(facing.Rotation, math.min(1, dt * 5))
				actor.base = turned + nextPos
				local stride = math.sin(t * 9 + phase)
				actor.model:PivotTo(actor.base * CFrame.new(0, math.abs(stride) * 0.6, 0) * CFrame.Angles(0, 0, stride * math.rad(4)))
				continue
			end
			local lean, turn, bob
			if actor.talking then
				lean = math.rad(4) + math.sin(t * 7 + phase) * math.rad(2.5)
				turn = math.sin(t * 2.3 + phase) * math.rad(6)
				bob = math.abs(math.sin(t * 7 + phase)) * 0.3
			else
				lean = math.sin(t * 1.4 + phase) * math.rad(1) + math.max(0, math.sin(t * 0.9 + phase) - 0.85) * math.rad(18)
				turn = math.sin(t * 0.6 + phase) * math.rad(3)
				bob = math.sin(t * 1.4 + phase) * 0.08
			end
			actor.model:PivotTo(actor.base * CFrame.new(0, bob, 0) * CFrame.Angles(-lean, turn, 0))
			if actor.mouth and actor.mouthSize then
				local open = if actor.talking then 1 + math.abs(math.sin(t * 11)) * 1.6 else 1
				actor.mouth.Size = Vector3.new(actor.mouthSize.X, actor.mouthSize.Y * open, actor.mouthSize.Z)
			end
		end
	end)

	-- talking: take turns, line after line; then back inside, Rudolph first,
	-- and the door shuts behind them
	local function walkIn(actor: Actor, deeper: number)
		actor.path = { DOOR_FRONT, TUNNEL_END + Vector3.new(0, 0, deeper) }
	end
	local function inside(actor: Actor): boolean
		return actor.path ~= nil and #actor.path == 0
	end
	task.spawn(function()
		task.wait(0.8)
		for _, line in lines do
			if not current.alive then
				return
			end
			local actor = current.actors[line[1]]
			actor.talking = true
			local board = bubble(actor, line[2])
			task.wait(LINE_TIME + #line[2] * 0.02)
			actor.talking = false
			board:Destroy()
			task.wait(LINE_GAP)
		end
		if not current.alive then
			return
		end
		current.door = shutLairDoor()
		if current.door then
			swingDoor(current.door, true)
			task.wait(DOOR_SWING.Time * 0.6)
		end
		walkIn(rudolph, FOLLOW_GAP)
		walkIn(santa, 0)
		while current.alive and not (inside(santa) and inside(rudolph)) do
			task.wait(0.1)
		end
		if not current.alive then
			return
		end
		if current.door then
			-- (if someone opened the real door meanwhile, it stays open)
			swingDoor(current.door, serverDoorOpen(current.door[1].prompt))
			task.wait(DOOR_SWING.Time + 0.1)
			if not current.alive then
				return
			end
			restoreDoor(current.door)
			current.door = nil
		end
		-- they're in: nothing more to see out here
		for _, actor in current.actors do
			actor.model:Destroy()
		end
	end)
end

-- Whether the lair door has streamed in (both its leaves are there).
local function lairLoaded(): boolean
	for _, door in CollectionService:GetTagged("LairDoor") do
		local leaves = 0
		for _, child in door:GetChildren() do
			if child:IsA("Model") and child:FindFirstChild("Leaf") then
				leaves += 1
			end
		end
		if leaves >= 2 then
			return true
		end
	end
	return false
end

local function stopLooking()
	local current = view
	if not current then
		return
	end
	view = nil
	stopScene()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	context.Enabled = false
	scopeGui.Enabled = false

	local camera = workspace.CurrentCamera
	camera.FieldOfView = current.saved.fov
	camera.CameraType = current.saved.cameraType
	UserInputService.MouseBehavior = current.saved.mouse
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere and current.saved.density then
		atmosphere.Density = current.saved.density
		atmosphere.Haze = current.saved.haze :: number
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and current.saved.walkSpeed then
		humanoid.WalkSpeed = current.saved.walkSpeed
		humanoid.JumpPower = current.saved.jumpPower :: number
		humanoid.JumpHeight = current.saved.jumpHeight :: number
	end
	remote:FireServer("TelescopeDone")
end

local function startLooking(model: Model)
	if view then
		return
	end
	local eye = model:GetAttribute("ViewFrom")
	local target = model:GetAttribute("Target")
	if typeof(eye) ~= "Vector3" or typeof(target) ~= "Vector3" then
		return
	end
	local camera = workspace.CurrentCamera
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local current: View = {
		eye = eye,
		base = CFrame.lookAt(eye, target),
		yaw = 0,
		pitch = 0,
		fov = FOV_START * FOV_INTRO,
		intro = INTRO_TIME,
		loading = true,
		saved = {
			cameraType = camera.CameraType,
			fov = camera.FieldOfView,
			mouse = UserInputService.MouseBehavior,
			density = atmosphere and atmosphere.Density,
			haze = atmosphere and atmosphere.Haze,
			walkSpeed = humanoid and humanoid.WalkSpeed,
			jumpPower = humanoid and humanoid.JumpPower,
			jumpHeight = humanoid and humanoid.JumpHeight,
		},
	}
	view = current

	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	end
	-- clear the haze so you can see that far
	if atmosphere then
		atmosphere.Density = math.min(atmosphere.Density, 0.05)
		atmosphere.Haze = 0
	end
	camera.CameraType = Enum.CameraType.Scriptable
	-- keep the lens dark until the lair door has streamed in (a few seconds the
	-- first time), then clear it, zoom in and start the scene
	lensCap.BackgroundTransparency = 0
	task.spawn(function()
		local waited = 0
		focusing.TextTransparency = 0
		while view == current and waited < LOAD_WAIT and (waited < LOAD_MIN or not lairLoaded()) do
			waited += task.wait(0.2)
		end
		if view ~= current then
			return
		end
		current.loading = false
		TweenService:Create(lensCap, LENS_CLEAR, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(focusing, LENS_CLEAR, { TextTransparency = 1 }):Play()
		startScene(model)
	end)
	updateScopeHint()
	scopeGui.Enabled = true
	context.Enabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	renderConnection = RunService.RenderStepped:Connect(function(dt)
		local v = view
		if not v then
			return
		end
		if v.intro > 0 and not v.loading then
			v.intro = math.max(0, v.intro - dt)
			local left = v.intro / INTRO_TIME
			v.fov = FOV_START * (1 + (FOV_INTRO - 1) * left * left)
		end
		local scale = v.fov / TURN_FOV
		if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			local delta = UserInputService:GetMouseDelta()
			turnBy(delta.X * MOUSE_TURN * scale, delta.Y * MOUSE_TURN * scale)
		end
		local stick = lookAction:GetState()
		if typeof(stick) == "Vector2" and stick.Magnitude > 0.15 then
			turnBy(stick.X * STICK_TURN * scale * dt, -stick.Y * STICK_TURN * scale * dt)
		end
		if zoomInAction:GetState() == true then
			zoomBy(1 - dt * 1.5)
		end
		if zoomOutAction:GetState() == true then
			zoomBy(1 + dt * 1.5)
		end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = v.fov
		cam.CFrame = v.base * CFrame.Angles(0, v.yaw, 0) * CFrame.Angles(v.pitch, 0, 0)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not h or h.Health <= 0 then
			stopLooking()
		end
	end)
end

exitAction.Pressed:Connect(stopLooking)

UserInputService.InputChanged:Connect(function(input, processed)
	if not view then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomBy(if input.Position.Z > 0 then 0.85 else 1 / 0.85)
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
		local scale = view.fov / TURN_FOV
		turnBy(input.Delta.X * MOUSE_TURN * scale, input.Delta.Y * MOUSE_TURN * scale)
	end
end)

player.CharacterRemoving:Connect(stopLooking)

---------------------------------------------------------------------------
-- Getting onto the tree house ladder from the top
---------------------------------------------------------------------------

local LADDER_TAG = "LadderTop"
local lastHang = 0

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) or view or os.clock() - lastHang < 1 then
		return
	end
	local state = humanoid:GetState()
	if state ~= Enum.HumanoidStateType.Running and state ~= Enum.HumanoidStateType.Freefall then
		return
	end
	for _, zone in CollectionService:GetTagged(LADDER_TAG) do
		local hangAt = zone:GetAttribute("HangAt")
		if zone:IsA("BasePart") and typeof(hangAt) == "Vector3" then
			local offset = zone.CFrame:PointToObjectSpace(root.Position)
			local half = zone.Size / 2
			local inside = math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
			local outward = zone.CFrame.LookVector
			-- which way you're heading: your controls, or failing that how you're moving
			local heading = humanoid.MoveDirection
			if heading.Magnitude < 0.1 then
				heading = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				heading = if heading.Magnitude > 2 then heading.Unit else Vector3.zero
			end
			if inside and heading:Dot(outward) > 0.5 then
				lastHang = os.clock()
				-- hang on the far side of the ladder, facing it
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(CFrame.lookAt(hangAt, hangAt - outward))
				humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
				return
			end
		end
	end
end)

---------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(kind: string, value: any)
	if kind == "Say" and typeof(value) == "string" then
		say(value)
	elseif kind == "Telescope" and typeof(value) == "Instance" and value:IsA("Model") then
		startLooking(value)
	end
end)
