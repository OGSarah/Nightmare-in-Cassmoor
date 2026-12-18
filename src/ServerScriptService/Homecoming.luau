-- Homecoming: the ending. Runs once Christmas is saved (workspace attribute
-- ChristmasSaved, set by LairGiants).
--
--   1. Santa and Rudolph, good and jolly again, stay dancing in the stone circle
--      for LINGER seconds, then spin up into the sky in a whirl of sparkles
--      (LairGiants.Depart).
--   2. Santa flies home to the North Pole in his sleigh, Rudolph pulling it
--      (NorthPole.SantaComesHome): Mrs. Claus welcomes him on the porch,
--      Rudolph appears in his stall, Santa sits
--      in his armchair by the fire, and SantaHome is set.
--   3. Talking to Santa there starts Christmas morning for everyone
--      (ChristmasMorning): the screen fades to white and everyone wakes up by
--      the tree in the Main House on a bright, sunny morning, with presents
--      under it, and a great tree heaped with presents in Town Square. Captions
--      and the credits roll over the morning (Story.Morning, see Story.client),
--      and after that you can keep exploring.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local LairGiants = require(ServerScriptService.LairGiants)
local NorthPole = require(ServerScriptService.NorthPole)
local Story = require(ServerScriptService.Story)

local Homecoming = {}

local LINGER = 20 -- seconds the jolly giants stay at the stone circle
local FLIGHT = 7 -- seconds between them leaving and Santa's sleigh appearing over the North Pole
local WHITE_IN = 2.6 -- seconds until the screen is white (matches Story.client)
local GOLD = Color3.fromRGB(255, 225, 120)

-- the Main House living room: the tree stands in the north-west corner
local HOME_TREE = Vector3.new(-85, 2.1, -827)
local WAKE_SPOTS = { Vector3.new(-75, 2.1, -818), Vector3.new(-71, 2.1, -823) }
local HOME_CHECKPOINT = "Checkpoint_Main_House"

-- Town Square's new tree, in the corner of the paving south-east of the four-way stop
local SQUARE_TREE = Vector3.new(15, 0.31, 266)
local SQUARE_TREE_SCALE = 2.4

local WRAPPINGS = {
	{ Color3.fromRGB(200, 30, 40), Color3.fromRGB(245, 205, 80) },
	{ Color3.fromRGB(30, 130, 60), Color3.fromRGB(220, 30, 40) },
	{ Color3.fromRGB(40, 90, 200), Color3.fromRGB(230, 230, 240) },
	{ Color3.fromRGB(245, 200, 60), Color3.fromRGB(200, 30, 40) },
	{ Color3.fromRGB(130, 50, 170), Color3.fromRGB(250, 250, 250) },
	{ Color3.fromRGB(245, 245, 240), Color3.fromRGB(30, 140, 70) },
	{ Color3.fromRGB(230, 90, 150), Color3.fromRGB(250, 250, 250) },
}

local morningStarted = false
local random = Random.new()

---------------------------------------------------------------------------
-- Presents
---------------------------------------------------------------------------

local function piece(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, collide: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = collide
	part.CanTouch = false
	part.CastShadow = collide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A wrapped box with a ribbon each way and a bow on top, standing on `ground`.
local function present(parent: Instance, ground: Vector3, size: Vector3)
	local wrapping = WRAPPINGS[random:NextInteger(1, #WRAPPINGS)]
	local model = Instance.new("Model")
	model.Name = "Present"
	local base = CFrame.new(ground) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	local middle = base * CFrame.new(0, size.Y / 2, 0)
	local box = piece(model, "Box", size, middle, wrapping[1], true)
	local band = math.min(size.X, size.Z) * 0.16
	piece(model, "Ribbon", Vector3.new(size.X + 0.04, size.Y + 0.04, band), middle, wrapping[2], false)
	piece(model, "Ribbon", Vector3.new(band, size.Y + 0.04, size.Z + 0.04), middle, wrapping[2], false)
	for _, side in { -1, 1 } do
		local loop = piece(
			model,
			"Bow",
			Vector3.new(band * 2.4, band * 1.6, band * 1.2),
			middle * CFrame.new(side * band, size.Y / 2 + band * 0.5, 0) * CFrame.Angles(0, 0, math.rad(side * -30)),
			wrapping[2],
			false
		)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = loop
	end
	model.PrimaryPart = box
	model.Parent = parent
end

-- Presents in a ring round a point, between two distances, kept within a box
-- of allowed offsets (so they stay out of walls).
local function heap(parent: Instance, center: Vector3, count: number, near: number, far: number, small: number, big: number, allowed: ((Vector3) -> boolean)?)
	local placed = 0
	local tries = 0
	while placed < count and tries < count * 20 do
		tries += 1
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(near, far)
		local offset = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if not allowed or allowed(offset) then
			local width = random:NextNumber(small, big)
			local size = Vector3.new(width, random:NextNumber(small * 0.7, big * 0.85), random:NextNumber(small, big))
			present(parent, center + offset, size)
			placed += 1
		end
	end
end

-- The lowest point of a model, measured from its parts' world bounding boxes.
local function bottomOf(model: Model): number
	local lowest = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local cf = part.CFrame
			local half = 0.5
				* (math.abs(cf.RightVector.Y) * part.Size.X + math.abs(cf.UpVector.Y) * part.Size.Y + math.abs(cf.LookVector.Y) * part.Size.Z)
			lowest = math.min(lowest, part.Position.Y - half)
		end
	end
	return lowest
end

local function christmasPresents()
	local folder = Instance.new("Folder")
	folder.Name = "Christmas_Morning"
	folder.Parent = workspace

	-- under the Main House tree: the walls are to the west and north
	local home = Instance.new("Model")
	home.Name = "Main_House_Presents"
	home.Parent = folder
	heap(home, HOME_TREE, 10, 4.6, 7.5, 1.1, 2.3, function(offset)
		return offset.X > -1 and offset.Z > -1
	end)

	-- a great tree for the town, heaped with presents
	local houseTree = workspace:FindFirstChild("Cassmoor")
	houseTree = houseTree and houseTree:FindFirstChild("Greybox")
	houseTree = houseTree and houseTree:FindFirstChild("Houses")
	houseTree = houseTree and houseTree:FindFirstChild("Main_House")
	houseTree = houseTree and houseTree:FindFirstChild("Interior")
	houseTree = houseTree and houseTree:FindFirstChild("Christmas_Tree")
	local square = Instance.new("Model")
	square.Name = "Town_Square_Tree"
	square.Parent = folder
	if houseTree and houseTree:IsA("Model") then
		local tree = houseTree:Clone()
		tree.Name = "Christmas_Tree"
		tree:ScaleTo(SQUARE_TREE_SCALE)
		tree:PivotTo(CFrame.new(SQUARE_TREE) * houseTree:GetPivot().Rotation)
		local lift = SQUARE_TREE.Y - bottomOf(tree)
		tree:PivotTo(tree:GetPivot() + Vector3.new(0, lift, 0))
		tree.Parent = square
	end
	heap(square, SQUARE_TREE, 16, 7.5, 12, 1.6, 3.6, function(offset)
		-- stay on the paving and off the roads
		local x, z = SQUARE_TREE.X + offset.X, SQUARE_TREE.Z + offset.Z
		return x > -5 and x < 32 and z > 258 and z < 273
	end)
end

---------------------------------------------------------------------------
-- Christmas morning
---------------------------------------------------------------------------

local function wakeUpAtHome(player: Player, index: number)
	player:SetAttribute("Checkpoint", HOME_CHECKPOINT)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and humanoid) then
		return
	end
	if humanoid.Sit then
		humanoid.Sit = false -- off any seat or snowmobile first
		task.wait(0.2)
	end
	local spot = WAKE_SPOTS[(index - 1) % #WAKE_SPOTS + 1]
	local height = humanoid.HipHeight + 1.1
	character:PivotTo(CFrame.lookAt(spot + Vector3.new(0, height, 0), HOME_TREE + Vector3.new(0, height, 0)))
end

function Homecoming.ChristmasMorning()
	if morningStarted then
		return
	end
	morningStarted = true
	Story.Morning(nil)
	task.wait(WHITE_IN)
	workspace:SetAttribute("ChristmasMorning", true)
	christmasPresents()
	for index, player in Players:GetPlayers() do
		task.spawn(wakeUpAtHome, player, index)
	end
end

---------------------------------------------------------------------------
-- Set up
---------------------------------------------------------------------------

local function homecoming()
	task.wait(LINGER)
	Story.Caption(nil, "Santa and Rudolph rise up into the night sky... they're going home!", 5, GOLD)
	LairGiants.Depart()
	task.wait(FLIGHT)
	Story.Caption(nil, "Sleigh bells ring out over the North Pole... Santa is home!", 5, GOLD)
	NorthPole.SantaComesHome(function()
		Homecoming.ChristmasMorning()
	end)
	Story.Notice(nil, "Visit Santa at home in Santa's Village")
end

function Homecoming.Init()
	task.spawn(function()
		while not workspace:GetAttribute("ChristmasSaved") do
			workspace:GetAttributeChangedSignal("ChristmasSaved"):Wait()
		end
		homecoming()
	end)
end

return Homecoming
