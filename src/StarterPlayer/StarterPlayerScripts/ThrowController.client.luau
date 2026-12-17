-- ThrowController: aiming and throwing the lighter.
-- With the lighter (Lighter_Tool) in your hand, hold the left mouse button,
-- the right trigger, or the THROW button on a touch screen to aim: a glowing
-- arc shows where it will land, and the longer you hold, the further it goes.
-- Let go to throw: this fires Remotes.ThrowLighter (direction, strength) and
-- ThrowSystem throws it on the server along the same arc (ThrowConfig).
-- A hint at the bottom of the screen says how, and tells you to get the
-- lighter out when the candles are waiting for it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ThrowConfig = require(ReplicatedStorage.Modules.ThrowConfig)

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Remotes:WaitForChild("ThrowLighter") :: RemoteEvent

local ORANGE = Color3.fromRGB(255, 170, 70)
local STEP = 1 / 30
local MAX_TIME = 4

---------------------------------------------------------------------------
-- The screen: hint and touch button
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ThrowGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -96)
hint.Size = UDim2.fromOffset(0, 30)
hint.AutomaticSize = Enum.AutomaticSize.X
hint.BackgroundColor3 = Color3.fromRGB(20, 14, 10)
hint.BackgroundTransparency = 0.35
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 16
hint.TextColor3 = Color3.fromRGB(255, 225, 180)
hint.Visible = false
hint.Parent = gui
local hintCorner = Instance.new("UICorner")
hintCorner.CornerRadius = UDim.new(0, 8)
hintCorner.Parent = hint
local hintPadding = Instance.new("UIPadding")
hintPadding.PaddingLeft = UDim.new(0, 14)
hintPadding.PaddingRight = UDim.new(0, 14)
hintPadding.Parent = hint

local button = Instance.new("TextButton")
button.Name = "ThrowButton"
button.AnchorPoint = Vector2.new(1, 1)
button.Position = UDim2.new(1, -30, 1, -190)
button.Size = UDim2.fromOffset(84, 84)
button.BackgroundColor3 = Color3.fromRGB(150, 60, 20)
button.BackgroundTransparency = 0.15
button.Font = Enum.Font.GothamBold
button.Text = "🔥\nTHROW"
button.TextSize = 15
button.TextColor3 = Color3.fromRGB(255, 235, 200)
button.AutoButtonColor = true
button.Visible = false
button.Parent = gui
local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(1, 0)
buttonCorner.Parent = button
local buttonStroke = Instance.new("UIStroke")
buttonStroke.Color = ORANGE
buttonStroke.Thickness = 2
buttonStroke.Parent = button

-- the charge ring round the button fills as you hold
local charge = Instance.new("Frame")
charge.Name = "Charge"
charge.AnchorPoint = Vector2.new(0.5, 1)
charge.Position = UDim2.new(0.5, 0, 1, -132)
charge.Size = UDim2.fromOffset(160, 8)
charge.BackgroundColor3 = Color3.fromRGB(20, 14, 10)
charge.BackgroundTransparency = 0.3
charge.Visible = false
charge.Parent = gui
local chargeCorner = Instance.new("UICorner")
chargeCorner.CornerRadius = UDim.new(1, 0)
chargeCorner.Parent = charge
local chargeFill = Instance.new("Frame")
chargeFill.Name = "Fill"
chargeFill.Size = UDim2.fromScale(0, 1)
chargeFill.BackgroundColor3 = ORANGE
chargeFill.Parent = charge
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = chargeFill

---------------------------------------------------------------------------
-- Input: one Throw action for mouse, gamepad and touch
---------------------------------------------------------------------------

local context = Instance.new("InputContext")
context.Name = "ThrowContext"
context.Enabled = false
context.Parent = gui

local throwAction = Instance.new("InputAction")
throwAction.Name = "Throw"
throwAction.Type = Enum.InputActionType.Bool
throwAction.Parent = context
for i, props in { { KeyCode = Enum.KeyCode.MouseLeftButton }, { KeyCode = Enum.KeyCode.ButtonR2 }, { UIButton = button } } do
	local binding = Instance.new("InputBinding")
	binding.Name = "ThrowBinding" .. i
	for key, value in props do
		(binding :: any)[key] = value
	end
	binding.Parent = throwAction
end

---------------------------------------------------------------------------
-- The arc
---------------------------------------------------------------------------

local start = Instance.new("Attachment")
start.Name = "ThrowArcStart"
local finish = Instance.new("Attachment")
finish.Name = "ThrowArcEnd"
local arc = Instance.new("Beam")
arc.Name = "ThrowArc"
arc.Attachment0 = start
arc.Attachment1 = finish
arc.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), ORANGE)
arc.LightEmission = 1
arc.LightInfluence = 0
arc.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0.15), NumberSequenceKeypoint.new(1, 0.1) })
arc.Width0 = 0.3
arc.Width1 = 0.55
arc.Segments = 40
arc.FaceCamera = true
arc.Enabled = false

local marker = Instance.new("Part")
marker.Name = "ThrowMarker"
marker.Shape = Enum.PartType.Cylinder
marker.Size = Vector3.new(0.12, 3, 3)
marker.Material = Enum.Material.Neon
marker.Color = ORANGE
marker.Transparency = 0.35
marker.Anchored = true
marker.CanCollide = false
marker.CanQuery = false
marker.CanTouch = false
marker.CastShadow = false

local function placeArcParts()
	local terrain = workspace.Terrain
	start.Parent = terrain
	finish.Parent = terrain
	arc.Parent = terrain
end
placeArcParts()

-- Where a throw would go: the end point, how long it takes and the end speed.
local function predict(origin: Vector3, velocity: Vector3, ignore: { Instance }): (Vector3, number, Vector3, Vector3?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	params.RespectCanCollide = true -- land where the real lighter would bump into things
	local gravity = Vector3.new(0, -workspace.Gravity, 0)
	local position, t = origin, 0
	while t < MAX_TIME do
		local nextT = t + STEP
		local nextPosition = origin + velocity * nextT + gravity * (0.5 * nextT * nextT)
		local hit = workspace:Raycast(position, nextPosition - position, params)
		if hit then
			local fraction = (hit.Position - position).Magnitude / math.max((nextPosition - position).Magnitude, 1e-3)
			local hitT = t + STEP * fraction
			return hit.Position, hitT, velocity + gravity * hitT, hit.Normal
		end
		position, t = nextPosition, nextT
	end
	return position, t, velocity + gravity * t, nil
end

local function showArc(origin: Vector3, velocity: Vector3, ignore: { Instance })
	local landing, flight, endVelocity, normal = predict(origin, velocity, ignore)
	-- a parabola is a Bézier curve with control points a third of the way along each end's velocity
	start.WorldCFrame = CFrame.lookAt(origin, origin + velocity) * CFrame.Angles(0, math.rad(90), 0)
	finish.WorldCFrame = CFrame.lookAt(landing, landing + endVelocity) * CFrame.Angles(0, math.rad(90), 0)
	arc.CurveSize0 = velocity.Magnitude * flight / 3
	arc.CurveSize1 = endVelocity.Magnitude * flight / 3
	arc.Enabled = true
	if normal then
		marker.CFrame = CFrame.lookAt(landing + normal * 0.08, landing + normal * 2) * CFrame.Angles(0, math.rad(90), 0)
		marker.Parent = workspace.CurrentCamera
	else
		marker.Parent = nil
	end
end

local function hideArc()
	arc.Enabled = false
	marker.Parent = nil
end

---------------------------------------------------------------------------
-- Aiming and throwing
---------------------------------------------------------------------------

local aiming = false
local aimStarted = 0

local function lighterInHand(): Tool?
	local character = player.Character
	if not character then
		return nil
	end
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("StoryItem") == "Lighter" then
			return child
		end
	end
	return nil
end

local function lighterInBackpack(): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return false
	end
	for _, child in backpack:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("StoryItem") == "Lighter" then
			return true
		end
	end
	return false
end

-- Where you're looking: through the mouse pointer on a computer, else straight ahead.
local function lookDirection(): Vector3
	local camera = workspace.CurrentCamera
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		local mouse = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(mouse.X, mouse.Y).Direction
	end
	return camera.CFrame.LookVector
end

local function strength(): number
	local held = os.clock() - aimStarted
	return math.clamp(held / ThrowConfig.CHARGE_SECONDS, ThrowConfig.MIN_STRENGTH, 1)
end

local function currentThrow(): (Vector3?, Vector3?)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil, nil
	end
	local direction = ThrowConfig.Aim(lookDirection())
	return direction, ThrowConfig.Origin(head, direction)
end

-- A click on a button or panel (the book, the map, the item list) isn't a throw.
local function pointerOverGui(): boolean
	if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		return false
	end
	local mouse = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	for _, object in player.PlayerGui:GetGuiObjectsAtPosition(mouse.X - inset.X, mouse.Y - inset.Y) do
		if not object:IsDescendantOf(gui) and (object:IsA("GuiButton") or object.BackgroundTransparency < 0.95) then
			return true
		end
	end
	return false
end

throwAction.Pressed:Connect(function()
	if not lighterInHand() or pointerOverGui() then
		return
	end
	aiming = true
	aimStarted = os.clock()
end)

throwAction.Released:Connect(function()
	if not aiming then
		return
	end
	aiming = false
	hideArc()
	charge.Visible = false
	if not lighterInHand() then
		return
	end
	local direction = currentThrow()
	if direction then
		remote:FireServer(direction, strength())
	end
end)

local function hintText(): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return "Hold THROW to aim, let go to throw the lighter"
	elseif input == Enum.PreferredInput.Gamepad then
		return "Hold RT to aim, let go to throw the lighter"
	end
	return "Hold the left mouse button to aim, let go to throw the lighter"
end

-- On touch screens the THROW button sits just left of Roblox's jump button (which is
-- 70 px on small screens and 120 px on big ones), and the hint and charge bar drop
-- to the free space at the bottom between the thumbstick and the jump button.
local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if touch then
		local viewport = workspace.CurrentCamera.ViewportSize
		local small = math.min(viewport.X, viewport.Y) <= 500
		local jumpSize = if small then 70 else 120
		local jumpRight = if small then 95 else 170 -- from the right edge to the jump button's left side
		local jumpBottom = if small then 20 else 90 -- from the bottom edge to the jump button's bottom
		local size = if small then 64 else 96
		button.Size = UDim2.fromOffset(size, size)
		button.Position = UDim2.new(1, -(jumpRight + 12), 1, -(jumpBottom + (jumpSize - size) / 2))
		button.TextSize = if small then 12 else 15
		hint.Position = UDim2.new(0.5, 0, 1, -10)
		charge.Position = UDim2.new(0.5, 0, 1, -21)
	else
		hint.Position = UDim2.new(0.5, 0, 1, -96)
		charge.Position = UDim2.new(0.5, 0, 1, -107)
	end
end
layout()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

RunService.RenderStepped:Connect(function()
	local inHand = lighterInHand() ~= nil
	context.Enabled = inHand
	button.Visible = inHand and UserInputService.PreferredInput == Enum.PreferredInput.Touch

	if inHand then
		hint.Text = if workspace:GetAttribute("AwaitingFlame") then "The candles are waiting! " .. hintText() else hintText()
		hint.Visible = not aiming
	elseif workspace:GetAttribute("AwaitingFlame") and lighterInBackpack() then
		hint.Text = "Take the lighter out of your backpack and throw it at the candles"
		hint.Visible = true
	else
		hint.Visible = false
	end

	if aiming and inHand then
		local direction, origin = currentThrow()
		if direction and origin then
			if not arc.Parent then
				placeArcParts()
			end
			local power = strength()
			showArc(origin, direction * ThrowConfig.Speed(power), { player.Character :: Instance, workspace.CurrentCamera :: Instance })
			charge.Visible = true
			chargeFill.Size = UDim2.fromScale(power, 1)
		end
	else
		if aiming then
			aiming = false
		end
		hideArc()
		charge.Visible = false
	end
end)
