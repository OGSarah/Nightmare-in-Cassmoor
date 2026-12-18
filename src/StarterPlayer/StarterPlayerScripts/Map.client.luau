-- Map: a live map of Cassmoor that fills in as you explore (see MapSystem).
--   * A minimap in the top-right corner, north up, with you as a red arrow in
--     the middle, N/E/S/W round its edge and the name of the place you're in
--     underneath.
--   * Press M (View/Select on a gamepad, or tap the minimap) for the full map:
--     drag to move it, scroll or use + and - to zoom, and the target button to
--     follow yourself again. B or X closes it. A compass rose sits in its
--     bottom-right corner.
-- Only the places you've been to are drawn, with the roads, paths and creek
-- you've seen on the way. A new place pops up as "Discovered: ...".
-- Both maps share one canvas (moved between them), laid out in world studs:
-- x goes right and z goes down, so north (-z) is up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Map") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local MINIMAP_SIZE = 180
local MINIMAP_ZOOM = 0.45 -- pixels per stud
local FULL_ZOOM = 0.35
local MIN_ZOOM = 0.12
local SMALL_NAMES_ZOOM = 0.25 -- zoomed out further than this, only the big places are named
local MAX_ZOOM = 1.6
local PAN_SPEED = 900 -- pixels per second with the gamepad stick

local CARD = Color3.fromRGB(14, 19, 30)
local CARD_STROKE = Color3.fromRGB(153, 57, 58)
local BUTTON = Color3.fromRGB(39, 34, 42)
local CREAM = Color3.fromRGB(242, 232, 213)
local OUTSIDE = Color3.fromRGB(28, 33, 44) -- beyond the edge of the world
local SNOW = Color3.fromRGB(226, 231, 237)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Balthazar.json")
local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

-- colour, transparency and draw order of each kind of shape
local STYLE: { [string]: { Color3 | number } } = {
	forest = { Color3.fromRGB(128, 168, 130), 0.25, 1 },
	darkForest = { Color3.fromRGB(88, 78, 104), 0.2, 1 },
	mountains = { Color3.fromRGB(206, 212, 222), 0, 1 },
	cave = { Color3.fromRGB(62, 56, 72), 0, 1 },
	meadow = { Color3.fromRGB(176, 174, 170), 0, 2 },
	pit = { Color3.fromRGB(46, 14, 12), 0, 3 },
	lava = { Color3.fromRGB(255, 112, 40), 0, 5 },
	park = { Color3.fromRGB(190, 216, 186), 0.2, 1 },
	lot = { Color3.fromRGB(244, 240, 230), 0, 2 },
	field = { Color3.fromRGB(208, 218, 186), 0, 2 },
	clearing = { Color3.fromRGB(172, 160, 146), 0, 2 },
	water = { Color3.fromRGB(86, 146, 206), 0, 3 },
	island = { Color3.fromRGB(150, 128, 160), 0, 4 },
	snow = { Color3.fromRGB(236, 240, 246), 0, 4 },
	plaza = { Color3.fromRGB(150, 153, 160), 0, 4 },
	creek = { Color3.fromRGB(86, 146, 206), 0, 5 },
	gorge = { Color3.fromRGB(58, 110, 176), 0, 5 },
	road = { Color3.fromRGB(78, 82, 92), 0, 6 },
	gravel = { Color3.fromRGB(160, 150, 135), 0, 6 },
	trail = { Color3.fromRGB(232, 124, 44), 0.1, 5 }, -- snowmobile trails, under the roads they cross
	path = { Color3.fromRGB(150, 116, 84), 0, 6 },
	tunnel = { Color3.fromRGB(96, 96, 106), 0.35, 7 },
	fence = { Color3.fromRGB(40, 40, 46), 0, 8 },
	building = { Color3.fromRGB(128, 72, 64), 0, 8 },
}
local LABEL_Z = 20
local ARROW_Z = 30

type Shape = { k: string, x: number, z: number, w: number, h: number, r: number, round: boolean? }
type Place = { id: string, name: string, region: { number }, maxY: number?, lx: number, lz: number, minor: boolean?, shapes: { Shape } }
type Piece = Shape & { id: string }

local world = { x1 = -1550, z1 = -1830, x2 = 1150, z2 = 5210 }
local placesById: { [string]: Place } = {}
local piecesById: { [string]: Piece } = {}
local foundPlaces: { [string]: boolean } = {}
local drawnPieces: { [string]: boolean } = {}
local waitingPieces: { [string]: boolean } = {}
local waitingPlaces: { [string]: boolean } = {}
local placeCount = 0
local minorLabels: { TextLabel } = {}
local shownZoom = -1 -- the zoom the names were last shown or hidden for
local foundCount = 0

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function label(parent: Instance, name: string, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, text: string, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = position
	b.Size = UDim2.fromOffset(40, 40)
	b.BackgroundColor3 = BUTTON
	b.Text = text
	b.FontFace = BOLD
	b.TextSize = 22
	b.TextColor3 = CREAM
	b.AutoButtonColor = true
	corner(b, UDim.new(0, 8))
	stroke(b, CARD_STROKE, 1.5)
	b.Parent = parent
	return b
end

-- The screen -------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "MapGui"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.DisplayOrder = 5
gui.Enabled = false

-- the canvas everything is drawn on, in world studs
local canvas = Instance.new("Frame")
canvas.Name = "Canvas"
canvas.BackgroundColor3 = SNOW
canvas.BorderSizePixel = 0

local arrow = label(canvas, "You", "▲", BOLD, 22, Color3.fromRGB(214, 40, 40))
arrow.AnchorPoint = Vector2.new(0.5, 0.5)
arrow.Size = UDim2.fromOffset(24, 24)
arrow.TextStrokeColor3 = Color3.new(1, 1, 1)
arrow.TextStrokeTransparency = 0
arrow.ZIndex = ARROW_Z

-- minimap
local minimap = Instance.new("Frame")
minimap.Name = "Minimap"
minimap.AnchorPoint = Vector2.new(1, 0)
minimap.Position = UDim2.new(1, -14, 0, 14)
minimap.Size = UDim2.fromOffset(MINIMAP_SIZE, MINIMAP_SIZE)
minimap.BackgroundColor3 = OUTSIDE
minimap.ClipsDescendants = true
corner(minimap, UDim.new(0, 10))
stroke(minimap, CARD_STROKE, 2)
minimap.Parent = gui

-- the four compass points round the minimap's edge (north is always up)
for _, point in { { "N", 0.5, 0, Color3.fromRGB(235, 92, 84) }, { "E", 1, 0.5, CREAM }, { "S", 0.5, 1, CREAM }, { "W", 0, 0.5, CREAM } } do
	local letter = label(minimap, "Compass_" .. point[1], point[1], BOLD, if point[1] == "N" then 14 else 12, point[4])
	letter.AnchorPoint = Vector2.new(point[2], point[3])
	letter.Position = UDim2.new(point[2], (0.5 - point[2]) * 8, point[3], (0.5 - point[3]) * 6)
	letter.Size = UDim2.fromOffset(16, 16)
	letter.TextStrokeTransparency = 0.3
	letter.ZIndex = 50
end

local minimapButton = Instance.new("TextButton")
minimapButton.Name = "OpenMap"
minimapButton.BackgroundTransparency = 1
minimapButton.Size = UDim2.fromScale(1, 1)
minimapButton.Text = ""
minimapButton.ZIndex = 60
minimapButton.Parent = minimap

local hereLabel = label(gui, "Here", "Cassmoor", FONT, 14, CREAM)
hereLabel.AnchorPoint = Vector2.new(1, 0)
hereLabel.Position = UDim2.new(1, -14, 0, 14 + MINIMAP_SIZE + 6)
hereLabel.Size = UDim2.fromOffset(MINIMAP_SIZE, 22)
hereLabel.BackgroundColor3 = CARD
hereLabel.BackgroundTransparency = 0.25
hereLabel.TextTruncate = Enum.TextTruncate.AtEnd
corner(hereLabel, UDim.new(0, 6))

local keyHint = label(gui, "MapHint", "", FONT, 12, Color3.fromRGB(190, 198, 207))
keyHint.AnchorPoint = Vector2.new(1, 0)
keyHint.Position = UDim2.new(1, -14, 0, 14 + MINIMAP_SIZE + 30)
keyHint.Size = UDim2.fromOffset(MINIMAP_SIZE, 16)
keyHint.TextStrokeTransparency = 0.5

-- full map
local full = Instance.new("Frame")
full.Name = "FullMap"
full.AnchorPoint = Vector2.new(0.5, 0.5)
full.Position = UDim2.fromScale(0.5, 0.5)
full.Size = UDim2.fromScale(0.88, 0.86)
full.BackgroundColor3 = CARD
full.BackgroundTransparency = 0.04
full.Visible = false
corner(full, UDim.new(0, 12))
stroke(full, CARD_STROKE, 2)
full.Parent = gui

local title = label(full, "Title", "Map of Cassmoor", TITLE_FONT, 30, CREAM)
title.Position = UDim2.fromOffset(18, 8)
title.Size = UDim2.new(0.5, 0, 0, 40)
title.TextXAlignment = Enum.TextXAlignment.Left

local counter = label(full, "Counter", "", FONT, 14, Color3.fromRGB(190, 198, 207))
counter.AnchorPoint = Vector2.new(1, 0)
counter.Position = UDim2.new(1, -70, 0, 18)
counter.Size = UDim2.new(0.45, 0, 0, 22)
counter.TextXAlignment = Enum.TextXAlignment.Right

local view = Instance.new("Frame")
view.Name = "View"
view.Position = UDim2.fromOffset(16, 56)
view.Size = UDim2.new(1, -84, 1, -92)
view.BackgroundColor3 = OUTSIDE
view.ClipsDescendants = true
view.Active = true
corner(view, UDim.new(0, 8))
view.Parent = full

local helpLabel = label(full, "Help", "", FONT, 13, Color3.fromRGB(170, 178, 188))
helpLabel.AnchorPoint = Vector2.new(0, 1)
helpLabel.Position = UDim2.new(0, 18, 1, -8)
helpLabel.Size = UDim2.new(1, -36, 0, 22)
helpLabel.TextXAlignment = Enum.TextXAlignment.Left

local closeButton = button(full, "Close", "X", UDim2.new(1, -14, 0, 12))
local zoomInButton = button(full, "ZoomIn", "+", UDim2.new(1, -14, 0, 70))
local zoomOutButton = button(full, "ZoomOut", "-", UDim2.new(1, -14, 0, 118))
local followButton = button(full, "Follow", "◎", UDim2.new(1, -14, 0, 166))

-- A compass rose in the corner of the full map: a red needle pointing north,
-- a ring of ticks and N, E, S and W round it.
local COMPASS_SIZE = 96
local compass = Instance.new("Frame")
compass.Name = "Compass"
compass.AnchorPoint = Vector2.new(1, 1)
compass.Position = UDim2.new(1, -12, 1, -12)
compass.Size = UDim2.fromOffset(COMPASS_SIZE, COMPASS_SIZE)
compass.BackgroundColor3 = CARD
compass.BackgroundTransparency = 0.15
compass.ZIndex = 70
corner(compass, UDim.new(0.5, 0))
stroke(compass, CARD_STROKE, 2)
compass.Parent = view

local face = Instance.new("Frame")
face.Name = "Face"
face.AnchorPoint = Vector2.new(0.5, 0.5)
face.Position = UDim2.fromScale(0.5, 0.5)
face.Size = UDim2.fromScale(0.62, 0.62)
face.BackgroundTransparency = 1
face.ZIndex = 71
corner(face, UDim.new(0.5, 0))
stroke(face, Color3.fromRGB(96, 104, 120), 1)
face.Parent = compass

-- ticks every 45 degrees, long ones on the four main points
for i = 0, 7 do
	local main = i % 2 == 0
	local tick = Instance.new("Frame")
	tick.Name = "Tick"
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	local angle = math.rad(i * 45)
	local radius = COMPASS_SIZE * 0.31
	tick.Position = UDim2.new(0.5, math.sin(angle) * radius, 0.5, -math.cos(angle) * radius)
	tick.Size = UDim2.fromOffset(2, if main then 9 else 5)
	tick.Rotation = i * 45
	tick.BackgroundColor3 = if main then CREAM else Color3.fromRGB(130, 138, 150)
	tick.BorderSizePixel = 0
	tick.ZIndex = 72
	tick.Parent = compass
end

for _, point in { { "N", 0, Color3.fromRGB(235, 92, 84) }, { "E", 90, CREAM }, { "S", 180, CREAM }, { "W", 270, CREAM } } do
	local angle = math.rad(point[2])
	local radius = COMPASS_SIZE * 0.42
	local letter = label(compass, "Point_" .. point[1], point[1], BOLD, if point[1] == "N" then 15 else 12, point[3])
	letter.AnchorPoint = Vector2.new(0.5, 0.5)
	letter.Position = UDim2.new(0.5, math.sin(angle) * radius, 0.5, -math.cos(angle) * radius)
	letter.Size = UDim2.fromOffset(16, 16)
	letter.ZIndex = 73
end

-- the needle: red to the north, cream to the south, with a pin in the middle
local needleNorth = label(compass, "Needle_North", "▲", BOLD, 26, Color3.fromRGB(214, 48, 48))
needleNorth.AnchorPoint = Vector2.new(0.5, 1)
needleNorth.Position = UDim2.new(0.5, 0, 0.5, 2)
needleNorth.Size = UDim2.fromOffset(16, 26)
needleNorth.ZIndex = 74
local needleSouth = label(compass, "Needle_South", "▼", BOLD, 26, CREAM)
needleSouth.AnchorPoint = Vector2.new(0.5, 0)
needleSouth.Position = UDim2.new(0.5, 0, 0.5, -2)
needleSouth.Size = UDim2.fromOffset(16, 26)
needleSouth.ZIndex = 74
local pin = Instance.new("Frame")
pin.Name = "Pin"
pin.AnchorPoint = Vector2.new(0.5, 0.5)
pin.Position = UDim2.fromScale(0.5, 0.5)
pin.Size = UDim2.fromOffset(7, 7)
pin.BackgroundColor3 = Color3.fromRGB(60, 64, 76)
pin.ZIndex = 75
corner(pin, UDim.new(0.5, 0))
stroke(pin, CREAM, 1)
pin.Parent = compass

local toast = label(gui, "Discovered", "", TITLE_FONT, 30, CREAM)
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 70)
toast.Size = UDim2.fromOffset(460, 44)
toast.BackgroundColor3 = CARD
toast.BackgroundTransparency = 1
toast.TextTransparency = 1
corner(toast, UDim.new(0, 10))
local toastStroke = Instance.new("UIStroke")
toastStroke.Color = CARD_STROKE
toastStroke.Thickness = 2
toastStroke.Transparency = 1
toastStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
toastStroke.Parent = toast

gui.Parent = playerGui

-- Input -----------------------------------------------------------------------

local function action(context: InputContext, name: string, actionType: Enum.InputActionType, bindings: { { [string]: any } }): InputAction
	local inputAction = Instance.new("InputAction")
	inputAction.Name = name
	inputAction.Type = actionType
	for i, props in bindings do
		local binding = Instance.new("InputBinding")
		binding.Name = name .. "Binding" .. i
		for k, value in props do
			(binding :: any)[k] = value
		end
		binding.Parent = inputAction
	end
	inputAction.Parent = context
	return inputAction
end

local mapContext = Instance.new("InputContext")
mapContext.Name = "MapContext"
mapContext.Enabled = false
local toggleAction = action(mapContext, "ToggleMap", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.M },
	{ KeyCode = Enum.KeyCode.ButtonSelect },
	{ UIButton = minimapButton },
})
mapContext.Parent = gui

-- while the full map is open: the gamepad stick moves the map instead of you
local openContext = Instance.new("InputContext")
openContext.Name = "OpenMapContext"
openContext.Enabled = false
openContext.Priority = 100
openContext.Sink = true
local closeAction = action(openContext, "CloseMap", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonB },
	{ UIButton = closeButton },
})
local zoomInAction = action(openContext, "ZoomIn", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonR1 },
	{ UIButton = zoomInButton },
})
local zoomOutAction = action(openContext, "ZoomOut", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonL1 },
	{ UIButton = zoomOutButton },
})
local followAction = action(openContext, "FollowMe", Enum.InputActionType.Bool, {
	{ KeyCode = Enum.KeyCode.ButtonY },
	{ UIButton = followButton },
})
local panAction = action(openContext, "PanMap", Enum.InputActionType.Direction2D, {
	{ KeyCode = Enum.KeyCode.Thumbstick1 },
})
openContext.Parent = gui

local function updateHints()
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		keyHint.Text = "Tap the map to open it"
		helpLabel.Text = "Drag to move · + and - to zoom · ◎ to find yourself"
	elseif input == Enum.PreferredInput.Gamepad then
		keyHint.Text = "View button: map"
		helpLabel.Text = "Left stick to move · RB/LB to zoom · Y to find yourself · B to close"
	else
		keyHint.Text = "M: map"
		helpLabel.Text = "Drag to move · Scroll to zoom · ◎ to find yourself · M to close"
	end
end
updateHints()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHints)

-- Drawing ----------------------------------------------------------------------

local function worldSize(): (number, number)
	return world.x2 - world.x1, world.z2 - world.z1
end

local function draw(shape: Shape, minimumPixels: number?)
	local style = STYLE[shape.k] or STYLE.building
	local width, height = worldSize()
	local frame = Instance.new("Frame")
	frame.Name = shape.k
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale((shape.x - world.x1) / width, (shape.z - world.z1) / height)
	local extra = minimumPixels or 0
	frame.Size = UDim2.new(shape.w / width, extra, shape.h / height, extra)
	frame.Rotation = shape.r
	frame.BackgroundColor3 = style[1] :: Color3
	frame.BackgroundTransparency = style[2] :: number
	frame.BorderSizePixel = 0
	frame.ZIndex = style[3] :: number
	if shape.round then
		corner(frame, UDim.new(0.5, 0))
	end
	frame.Parent = canvas
end

local function drawPiece(id: string)
	if drawnPieces[id] then
		return
	end
	local piece = piecesById[id]
	if not piece then
		waitingPieces[id] = true
		return
	end
	drawnPieces[id] = true
	draw(piece, if piece.k == "path" or piece.k == "gravel" then 1 else 0)
end

local function drawPlace(id: string)
	if foundPlaces[id] then
		return
	end
	local place = placesById[id]
	if not place then
		waitingPlaces[id] = true
		return
	end
	foundPlaces[id] = true
	foundCount += 1
	for _, shape in place.shapes do
		draw(shape)
	end
	local width, height = worldSize()
	local name = label(canvas, place.id, place.name, BOLD, 13, Color3.fromRGB(30, 34, 44))
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale((place.lx - world.x1) / width, (place.lz - world.z1) / height)
	name.Size = UDim2.fromOffset(170, 16)
	name.TextStrokeColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.15
	name.ZIndex = LABEL_Z
	if place.minor then
		table.insert(minorLabels, name)
	end
	shownZoom = -1 -- check which names to show again
	counter.Text = string.format("Places discovered: %d of %d", foundCount, placeCount)
end

local toastToken = 0
local function announce(text: string)
	toastToken += 1
	local token = toastToken
	toast.Text = "Discovered: " .. text
	local show = TweenInfo.new(0.35)
	TweenService:Create(toast, show, { TextTransparency = 0, BackgroundTransparency = 0.15 }):Play()
	TweenService:Create(toastStroke, show, { Transparency = 0 }):Play()
	task.delay(3.2, function()
		if token ~= toastToken then
			return
		end
		local hide = TweenInfo.new(0.8)
		TweenService:Create(toast, hide, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		TweenService:Create(toastStroke, hide, { Transparency = 1 }):Play()
	end)
end

remote.OnClientEvent:Connect(function(message: string, data: any, quiet: boolean?)
	if message == "Map" then
		world = data.world
		placeCount = #data.places
		for _, place in data.places do
			placesById[place.id] = place
		end
		for _, piece in data.pieces do
			piecesById[piece.id] = piece
		end
		for id in waitingPieces do
			drawPiece(id)
		end
		for id in waitingPlaces do
			drawPlace(id)
		end
		table.clear(waitingPieces)
		table.clear(waitingPlaces)
		counter.Text = string.format("Places discovered: %d of %d", foundCount, placeCount)
	elseif message == "Found" then
		for _, id in data.pieces do
			drawPiece(id)
		end
		for _, id in data.places do
			local isNew = not foundPlaces[id]
			drawPlace(id)
			local place = placesById[id]
			if isNew and place and not quiet then
				announce(place.name)
			end
		end
	end
end)

-- Showing it -----------------------------------------------------------------

local open = false
local zoom = FULL_ZOOM
local follow = true
local centre = Vector2.zero -- world x, z in the middle of the full map

local function setZoom(value: number)
	zoom = math.clamp(value, MIN_ZOOM, MAX_ZOOM)
end

local function setOpen(value: boolean)
	open = value
	full.Visible = open
	minimap.Visible = not open
	hereLabel.Visible = not open
	keyHint.Visible = not open
	openContext.Enabled = open
	canvas.Parent = if open then view else minimap
	if open then
		follow = true
	end
end
setOpen(false)

toggleAction.Pressed:Connect(function()
	setOpen(not open)
end)
closeAction.Pressed:Connect(function()
	setOpen(false)
end)
zoomInAction.Pressed:Connect(function()
	setZoom(zoom * 1.4)
end)
zoomOutAction.Pressed:Connect(function()
	setZoom(zoom / 1.4)
end)
followAction.Pressed:Connect(function()
	follow = true
end)

-- drag to move, scroll to zoom
local dragging: InputObject? = nil
local lastDrag = Vector2.zero
view.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = input
		lastDrag = Vector2.new(input.Position.X, input.Position.Y)
	end
end)
view.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		setZoom(zoom * 1.15 ^ input.Position.Z)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging then
		local now = Vector2.new(input.Position.X, input.Position.Y)
		centre -= (now - lastDrag) / zoom
		lastDrag = now
		follow = false
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragging or (dragging and input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = nil
	end
end)

-- the smallest place you've found that you're standing in
local function placeAt(position: Vector3): string
	local best, bestArea = "Cassmoor", math.huge
	for id in foundPlaces do
		local place = placesById[id]
		local r = place.region
		local under = place.maxY == nil or position.Y < place.maxY
		if under and position.X >= r[1] and position.X <= r[3] and position.Z >= r[2] and position.Z <= r[4] then
			-- (somewhere you can only be underground counts as smallest)
			local area = if place.maxY then 0 else (r[3] - r[1]) * (r[4] - r[2])
			if area < bestArea then
				best, bestArea = place.name, area
			end
		end
	end
	return best
end

local lastPlaceCheck = 0
RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local position = if root then root.Position else Vector3.zero
	local width, height = worldSize()

	local scale = if open then zoom else MINIMAP_ZOOM
	canvas.Size = UDim2.fromOffset(width * scale, height * scale)
	if scale ~= shownZoom then
		shownZoom = scale
		for _, name in minorLabels do
			name.Visible = scale >= SMALL_NAMES_ZOOM
		end
	end

	if root then
		arrow.Visible = true
		arrow.Position = UDim2.fromScale((position.X - world.x1) / width, (position.Z - world.z1) / height)
		local look = root.CFrame.LookVector
		arrow.Rotation = math.deg(math.atan2(look.Z, look.X)) + 90
	else
		arrow.Visible = false
	end

	local viewSize: Vector2
	local middle: Vector2
	if open then
		local pan = panAction:GetState() :: Vector2
		if pan.Magnitude > 0.15 then
			centre += Vector2.new(pan.X, -pan.Y) * PAN_SPEED * dt / zoom
			follow = false
		end
		if follow and root then
			centre = Vector2.new(position.X, position.Z)
		end
		viewSize = view.AbsoluteSize
		middle = centre
	else
		viewSize = Vector2.new(MINIMAP_SIZE, MINIMAP_SIZE)
		middle = Vector2.new(position.X, position.Z)
	end
	canvas.Position = UDim2.fromOffset(
		math.round(viewSize.X / 2 - (middle.X - world.x1) * scale),
		math.round(viewSize.Y / 2 - (middle.Y - world.z1) * scale)
	)

	lastPlaceCheck += dt
	if lastPlaceCheck > 0.3 and root then
		lastPlaceCheck = 0
		hereLabel.Text = placeAt(position)
	end
end)

-- Only after the title screen ------------------------------------------------------

local function setShown(shown: boolean)
	gui.Enabled = shown
	mapContext.Enabled = shown
	if not shown then
		setOpen(false)
	end
end

local menu = playerGui:WaitForChild("MainMenu", 10)
if menu and menu:IsA("ScreenGui") then
	setShown(not menu.Enabled)
	menu:GetPropertyChangedSignal("Enabled"):Connect(function()
		setShown(not menu.Enabled)
	end)
else
	setShown(true)
end

remote:FireServer("Ready")
