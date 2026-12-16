-- TreeSway: the dark, rotting Burmis trees and tangled trunks of Frostbite
-- Hollow move in the wind, and their branches groan, on each client.
-- Trees are Models tagged "SwayTree" (built in Studio), with attributes:
--   Base   (Vector3) the foot of the trunk, which the tree bends around
--   Height (number)  roughly how tall it is
--   Kind   (string)  "Burmis" or "Tangled"
-- Each part leans further the higher up the tree it is, so the trunk barely
-- moves and the crown sways. Tangled trunks are stiffer than single trees.
-- "Perch_Branch" and "Perch_Snow" parts stay still, so the owls sitting on them
-- don't float.
-- Every so often (more often when the wind gusts) a tree near you creaks and
-- groans, deep and slow.
-- Only trees near the camera move, and each one is updated every other frame.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "SwayTree"
local ACTIVE_RADIUS = 110 -- trees closer than this to the camera sway
local REFRESH_TIME = 0.5 -- seconds between checks for which trees are close
local CELL = 64 -- size of the grid squares trees are sorted into

local LEAN = math.rad(1.8) -- how far the crown leans in a steady wind
local SWAY = math.rad(1.4) -- how far it rocks back and forth
local KIND_STIFFNESS = { Burmis = 0.7, Tangled = 0.45 }
local WIND_DIRECTION = Vector3.new(1, 0, 0.35).Unit -- the way the wind blows toward

local GROAN_RADIUS = 60 -- groans come from trees this close
local GROAN_HEARING = 110
local GROAN_GAP = { 6, 14 } -- seconds between groans in a light wind
local GROANS = {
	"rbxassetid://9126282474", -- "Wood Strain Stress Metal Creaking Squeaking 6 (SFX)", Pro Sound Effects
	"rbxassetid://9126282061", -- "Wood Strain Stress Metal Creaking Squeaking 1 (SFX)"
	"rbxassetid://9126263691", -- "Wood Groan Creak Opening Wood Chest Coffin 11 (SFX)"
	"rbxassetid://9120829478", -- "Wood Creak 1 (SFX)"
}

local STILL = { Perch_Branch = true, Perch_Snow = true }

type Piece = {
	part: BasePart,
	rest: CFrame,
	bend: number, -- 0 at the foot of the trunk, about 1 at the top
}

type Tree = {
	model: Model,
	base: Vector3,
	height: number,
	pieces: { Piece },
	stiffness: number,
	phase: number,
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
			table.insert(pieces, {
				part = part,
				rest = part.CFrame,
				bend = bendAt(part.Position.Y, base, height),
			})
		end
	end
	local tree: Tree = {
		model = model,
		base = base,
		height = height,
		pieces = pieces,
		stiffness = KIND_STIFFNESS[model:GetAttribute("Kind")] or 0.7,
		phase = (base.X * 0.031 + base.Z * 0.017) % (math.pi * 2),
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
			restTree(tree)
		end
	end
	active = nowActive
end

-- How hard the wind is blowing right now: a steady breeze with slow gusts.
local function gust(t: number): number
	return 0.75 + 0.6 * math.max(0, math.noise(t * 0.12, 0.3))
end

---------------------------------------------------------------------------
-- Groaning branches
---------------------------------------------------------------------------

local speaker = Instance.new("Part")
speaker.Name = "TreeGroanSpeaker"
speaker.Anchored = true
speaker.CanCollide = false
speaker.CanQuery = false
speaker.CanTouch = false
speaker.Transparency = 1
speaker.Size = Vector3.one
speaker.Parent = workspace

local emitter = Instance.new("AudioEmitter")
emitter:SetDistanceAttenuation({ [0] = 1, [25] = 0.7, [GROAN_HEARING / 2] = 0.3, [GROAN_HEARING] = 0 })
emitter.Parent = speaker
local reverb = Instance.new("AudioReverb")
reverb.DecayTime = 2.2
reverb.WetLevel = -6
reverb.Parent = speaker
local groan = Instance.new("AudioPlayer")
groan.Volume = 1.1
groan.Parent = speaker
local wireIn = Instance.new("Wire")
wireIn.SourceInstance = groan
wireIn.TargetInstance = reverb
wireIn.Parent = speaker
local wireOut = Instance.new("Wire")
wireOut.SourceInstance = reverb
wireOut.TargetInstance = emitter
wireOut.Parent = speaker

local nextGroanAt = os.clock() + random:NextNumber(GROAN_GAP[1], GROAN_GAP[2])

local function tryGroan(now: number, strength: number)
	if now < nextGroanAt then
		return
	end
	-- stronger gusts make the trees groan more often
	local windy = math.clamp((strength - 0.75) / 0.6, 0, 1)
	nextGroanAt = now + random:NextNumber(GROAN_GAP[1], GROAN_GAP[2]) * (1 - windy * 0.6)
	local camera = workspace.CurrentCamera
	if not camera or #active == 0 then
		return
	end
	local focus = camera.CFrame.Position
	local nearby = {}
	for _, tree in active do
		local offset = tree.base - focus
		if Vector3.new(offset.X, 0, offset.Z).Magnitude < GROAN_RADIUS then
			table.insert(nearby, tree)
		end
	end
	if #nearby == 0 then
		return
	end
	local tree = nearby[random:NextInteger(1, #nearby)]
	speaker.Position = tree.base + Vector3.new(0, tree.height * 0.6, 0)
	groan:Stop()
	groan.Asset = GROANS[random:NextInteger(1, #GROANS)]
	groan.PlaybackSpeed = random:NextNumber(0.5, 0.72) -- slowed down into a deep groan
	groan.TimePosition = 0
	groan:Play()
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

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
	tryGroan(t, strength)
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
			if part.Parent then
				table.insert(parts, part)
				table.insert(cframes, CFrame.new(base) * CFrame.fromAxisAngle(axis, angle * piece.bend) * toBase * piece.rest)
			end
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
