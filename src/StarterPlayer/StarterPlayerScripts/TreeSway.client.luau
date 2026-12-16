-- TreeSway: the weeping willows and Burmis trees of Frostbite Hollow move in
-- the wind, on each client.
-- Trees are Models tagged "SwayTree" (built in Studio), with attributes:
--   Base   (Vector3) the foot of the trunk, which the tree bends around
--   Height (number)  roughly how tall it is
--   Kind   (string)  "Willow" or "Burmis"
-- Each part leans further the higher up the tree it is, so the trunk barely
-- moves and the crown sways. Willow "Strand" parts (with a Top attribute where
-- they hang from) also swing loosely on their own, like long whips. Burmis trees
-- are old and stiff, so they sway less. "Perch_Branch" and "Perch_Snow" parts
-- stay still, so the owls sitting on them don't float.
-- Only trees near the camera move, and each one is updated every other frame.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "SwayTree"
local ACTIVE_RADIUS = 110 -- trees closer than this to the camera sway
local REFRESH_TIME = 0.5 -- seconds between checks for which trees are close
local CELL = 64 -- size of the grid squares trees are sorted into

local LEAN = math.rad(1.8) -- how far the crown leans in a steady wind
local SWAY = math.rad(1.4) -- how far it rocks back and forth
local STRAND_SWING = math.rad(5) -- extra loose swinging of willow strands
local KIND_STIFFNESS = { Willow = 1, Burmis = 0.55 }
local WIND_DIRECTION = Vector3.new(1, 0, 0.35).Unit -- the way the wind blows toward

local STILL = { Perch_Branch = true, Perch_Snow = true }

type Piece = {
	part: BasePart,
	rest: CFrame,
	bend: number, -- 0 at the foot of the trunk, about 1 at the top
	top: Vector3?, -- where a strand hangs from
	topBend: number,
	phase: number,
}

type Tree = {
	model: Model,
	base: Vector3,
	pieces: { Piece },
	stiffness: number,
	phase: number,
	active: boolean,
	cell: number,
}

local trees: { [Model]: Tree } = {}
local grid: { [number]: { Tree } } = {}
local active: { Tree } = {}
local random = Random.new()

local function cellKey(x: number, z: number): number
	return x * 4096 + z
end

local function cellOf(position: Vector3): (number, number)
	return math.floor(position.X / CELL), math.floor(position.Z / CELL)
end

local function bendAt(y: number, base: Vector3, height: number): number
	local f = math.clamp((y - base.Y) / height, 0, 1.3)
	return f ^ 1.4
end

local function addTree(model: Instance)
	if not model:IsA("Model") or trees[model] then
		return
	end
	local base = model:GetAttribute("Base")
	local height = model:GetAttribute("Height")
	if typeof(base) ~= "Vector3" or type(height) ~= "number" then
		return
	end
	local pieces: { Piece } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and not STILL[part.Name] then
			local top = part:GetAttribute("Top")
			local piece: Piece = {
				part = part,
				rest = part.CFrame,
				bend = bendAt(part.Position.Y, base, height),
				top = if typeof(top) == "Vector3" then top else nil,
				topBend = if typeof(top) == "Vector3" then bendAt(top.Y, base, height) else 0,
				phase = random:NextNumber(0, math.pi * 2),
			}
			table.insert(pieces, piece)
		end
	end
	local tree: Tree = {
		model = model,
		base = base,
		pieces = pieces,
		stiffness = KIND_STIFFNESS[model:GetAttribute("Kind")] or 1,
		phase = (base.X * 0.031 + base.Z * 0.017) % (math.pi * 2),
		active = false,
		cell = cellKey(cellOf(base)),
	}
	trees[model] = tree
	grid[tree.cell] = grid[tree.cell] or {}
	table.insert(grid[tree.cell], tree)
end

local function restTree(tree: Tree)
	local parts, cframes = {}, {}
	for _, piece in tree.pieces do
		if piece.part.Parent then
			table.insert(parts, piece.part)
			table.insert(cframes, piece.rest)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function removeTree(model: Instance)
	local tree = trees[model :: Model]
	if not tree then
		return
	end
	trees[model :: Model] = nil
	local list = grid[tree.cell]
	if list then
		local index = table.find(list, tree)
		if index then
			table.remove(list, index)
		end
	end
	local index = table.find(active, tree)
	if index then
		table.remove(active, index)
	end
end

-- Which trees are close enough to the camera to sway.
local function refresh()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.CFrame.Position
	local centerX, centerZ = cellOf(focus)
	local reach = math.ceil(ACTIVE_RADIUS / CELL)
	local nowActive: { Tree } = {}
	for dx = -reach, reach do
		for dz = -reach, reach do
			local list = grid[cellKey(centerX + dx, centerZ + dz)]
			if list then
				for _, tree in list do
					local offset = tree.base - focus
					if Vector3.new(offset.X, 0, offset.Z).Magnitude < ACTIVE_RADIUS then
						table.insert(nowActive, tree)
					end
				end
			end
		end
	end
	local keep = {}
	for _, tree in nowActive do
		keep[tree] = true
	end
	for _, tree in active do
		if not keep[tree] then
			tree.active = false
			restTree(tree)
		end
	end
	for _, tree in nowActive do
		tree.active = true
	end
	active = nowActive
end

-- How hard the wind is blowing right now: a steady breeze with slow gusts.
local function gust(t: number): number
	return 0.75 + 0.6 * math.max(0, math.noise(t * 0.12, 0.3))
end

local frame = 0
local axis = Vector3.yAxis:Cross(WIND_DIRECTION) -- turning about this leans trees downwind
local refreshAt = 0

RunService.PreRender:Connect(function()
	local t = os.clock()
	if t >= refreshAt then
		refreshAt = t + REFRESH_TIME
		refresh()
	end
	frame += 1
	local strength = gust(t)
	local parts, cframes = {}, {}
	for index, tree in active do
		if (index + frame) % 2 ~= 0 then
			continue -- every tree moves every other frame
		end
		local wave = t + tree.phase
		local angle = tree.stiffness * strength * (LEAN + SWAY * (math.sin(wave * 1.3) * 0.7 + math.sin(wave * 2.9) * 0.3))
		local base = tree.base
		local toBase = CFrame.new(-base)
		for _, piece in tree.pieces do
			local part = piece.part
			if not part.Parent then
				continue
			end
			local cframe
			if piece.top then
				-- Follow the branch it hangs from, then swing loose.
				local bend = CFrame.new(base) * CFrame.fromAxisAngle(axis, angle * piece.topBend) * toBase
				local top = bend * piece.top
				local swing = strength * STRAND_SWING * (0.6 + 0.4 * math.sin(wave * 1.9 + piece.phase))
				local twist = STRAND_SWING * 0.4 * math.sin(wave * 2.6 + piece.phase * 2)
				cframe = CFrame.new(top)
					* CFrame.fromAxisAngle(axis, angle * piece.topBend + swing)
					* CFrame.fromAxisAngle(WIND_DIRECTION, twist)
					* CFrame.new(-piece.top)
					* piece.rest
			else
				cframe = CFrame.new(base) * CFrame.fromAxisAngle(axis, angle * piece.bend) * toBase * piece.rest
			end
			table.insert(parts, part)
			table.insert(cframes, cframe)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
	task.defer(addTree, model) -- let the rest of the tree stream in first
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeTree)
for _, model in CollectionService:GetTagged(TAG) do
	addTree(model)
end
