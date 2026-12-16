-- LeafCrunch: dead leaves crunch underfoot on the Frostbite Hollow path.
-- The leaf drifts are Models tagged "LeafPatch" (built in Studio), each with a
-- Radius attribute. Whenever a player (you, or anyone near you) walks or runs
-- through one, each footstep plays a short, dry crunch from their feet.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TAG = "LeafPatch"
local HEARING = 45 -- crunches from players further than this aren't played
local MIN_SPEED = 3 -- standing still or shuffling doesn't crunch
local STRIDE = 5.2 -- studs between footsteps
local SNIPPET = 0.3 -- seconds of the leaf sound played per footstep
local CELL = 32

local CRUNCH = "rbxassetid://9114576499" -- "Giant Leaves 7 (SFX)", Pro Sound Effects: crunchy rustling leaves
local CRUNCH_LENGTH = 2.2

type Patch = { center: Vector3, radius: number, cell: number }
type Walker = { player: AudioPlayer, nextStepAt: number }

local patches: { [Instance]: Patch } = {}
local grid: { [number]: { Patch } } = {}
local walkers: { [Model]: Walker } = {}
local random = Random.new()

local function cellKey(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end

local function addPatch(model: Instance)
	if not model:IsA("Model") or patches[model] then
		return
	end
	local center = model:GetPivot().Position
	local patch: Patch = { center = center, radius = model:GetAttribute("Radius") or 2.5, cell = cellKey(center.X, center.Z) }
	patches[model] = patch
	grid[patch.cell] = grid[patch.cell] or {}
	table.insert(grid[patch.cell], patch)
end

local function removePatch(model: Instance)
	local patch = patches[model]
	if not patch then
		return
	end
	patches[model] = nil
	local list = grid[patch.cell]
	local index = list and table.find(list, patch)
	if index then
		table.remove(list, index)
	end
end

local function onLeaves(position: Vector3): boolean
	local cx, cz = math.floor(position.X / CELL), math.floor(position.Z / CELL)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = grid[(cx + dx) * 4096 + cz + dz]
			if list then
				for _, patch in list do
					local offset = patch.center - position
					if Vector3.new(offset.X, 0, offset.Z).Magnitude < patch.radius + 0.6 then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Each character gets its own crunch sound at its feet.
local function walkerFor(character: Model, root: BasePart): Walker
	local walker = walkers[character]
	if walker and walker.player.Parent then
		return walker
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "LeafCrunchEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [12] = 0.6, [HEARING] = 0 })
	emitter.Parent = root
	local sound = Instance.new("AudioPlayer")
	sound.Name = "LeafCrunch"
	sound.Asset = CRUNCH
	sound.Volume = 0.9
	sound.Parent = root
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = emitter
	wire.Parent = sound
	walker = { player = sound, nextStepAt = 0 }
	walkers[character] = walker
	return walker
end

local function crunch(walker: Walker)
	local sound = walker.player
	sound:Stop()
	sound.TimePosition = random:NextNumber(0, CRUNCH_LENGTH - SNIPPET)
	sound.PlaybackSpeed = random:NextNumber(0.9, 1.25)
	sound:Play()
	local started = sound.TimePosition
	task.delay(SNIPPET, function()
		-- only cut it off if this is still the same footstep
		if sound.IsPlaying and math.abs(sound.TimePosition - started) < SNIPPET * 2 then
			sound:Stop()
		end
	end)
end

local checkAt = 0

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < checkAt then
		return
	end
	checkAt = now + 0.05
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.CFrame.Position
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and root:IsA("BasePart") and humanoid) then
			continue
		end
		if (root.Position - focus).Magnitude > HEARING or humanoid.FloorMaterial == Enum.Material.Air or humanoid.Sit then
			continue
		end
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if speed < MIN_SPEED or not onLeaves(root.Position) then
			continue
		end
		local walker = walkerFor(character, root)
		if now >= walker.nextStepAt then
			walker.nextStepAt = now + math.clamp(STRIDE / speed, 0.22, 0.6)
			crunch(walker)
		end
	end
	for character in walkers do
		if not character.Parent then
			walkers[character] = nil
		end
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(addPatch)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removePatch)
for _, model in CollectionService:GetTagged(TAG) do
	addPatch(model)
end
