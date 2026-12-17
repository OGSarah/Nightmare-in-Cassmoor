-- ForestLife: the animals, bugs and birdsong in the pine forest behind the
-- creek behind the Main House, on each client.
-- The forest is the Folder Greybox.Pine_Forest (built in Studio), with
-- attributes AreaMin and AreaMax (the corners of the forest) and HouseSide (a
-- point on the house's side of the creek; the forest is on the other side).
--   * Animals: Models tagged "ForestAnimal" (white-tailed deer, a red fox, a
--     raccoon, wild turkeys, cottontail rabbits and gray squirrels), streamed in
--     whole. Each wanders around its Home attribute (within Roam studs), stops to
--     graze, peck, sniff, nibble or sit up, and runs away from players who come
--     closer than FleeRadius. Gait "Walk" animals swing their "Leg_*" parts;
--     gait "Hop" animals hop. "Head*" parts turn around the NeckHinge attribute
--     and "Tail*" parts around TailHinge (both in the model's own space). A
--     running deer raises its white tail. They go round tree trunks, logs and
--     rocks, and never cross the creek.
--   * Bugs, made by this script while you're in the forest: beetles and
--     ladybugs crawling over the ground near you, ants marching along the fallen
--     logs, clouds of gnats, and mourning cloak butterflies fluttering in the
--     clearings.
--   * Birds chirp while you're in the forest.
-- Everything here is only on this client, so each player sees the animals in
-- slightly different places.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local CreekLines = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CreekLines"))

local forest = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Pine_Forest")
local AREA_MIN: Vector3 = forest:GetAttribute("AreaMin") or Vector3.new(-488, 0, -1014)
local AREA_MAX: Vector3 = forest:GetAttribute("AreaMax") or Vector3.new(-150, 0, -594)
local HOUSE_SIDE: Vector3 = forest:GetAttribute("HouseSide") or Vector3.new(-80, 0, -800)

local ANIMAL_TAG = "ForestAnimal"
local ANIMAL_ACTIVE = 180 -- animals further than this from the camera stand still
local CREEK_CLEARANCE = 22 -- animals keep this far from the middle of the creek

local BIRDS_SOUND = "rbxassetid://9112835056" -- "Neighborhood Birds 1 (SFX)", Pro Sound Effects
local BIRDS_VOLUME = 0.35

local BEETLES = 18
local BEETLE_RANGE = 28
local ANTS_PER_LOG = 8
local ANT_RANGE = 45
local GNAT_SWARMS = 7
local GNATS_PER_SWARM = 12
local GNAT_RANGE = 55
local BUTTERFLIES = 5
local BUG_MARGIN = 20 -- bugs appear when the camera is this close to the forest

local random = Random.new()

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function obstacleParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local list: { Instance } = {}
	for _, name in { "Trees", "Floor" } do
		local folder = forest:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	params.FilterDescendantsInstances = list
	return params
end
local obstacles = obstacleParams()
forest.ChildAdded:Connect(function()
	obstacles = obstacleParams()
end)

local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), groundParams)
	return hit and hit.Position.Y or 0
end

-- Is this spot in the forest, on the far side of the creek from the house?
local function inForest(position: Vector3, margin: number?): boolean
	local m = margin or 0
	if position.X < AREA_MIN.X - m or position.X > AREA_MAX.X + m or position.Z < AREA_MIN.Z - m or position.Z > AREA_MAX.Z + m then
		return false
	end
	local flat = Vector3.new(position.X, 0, position.Z)
	local point, distance = CreekLines.closest(flat)
	point = Vector3.new(point.X, 0, point.Z)
	if (flat - point):Dot(HOUSE_SIDE - point) > 0 then
		return false
	end
	return distance > CREEK_CLEARANCE - m
end

local function clearPath(from: Vector3, to: Vector3, height: number): boolean
	local up = Vector3.new(0, height, 0)
	return workspace:Raycast(from + up, (to - from), obstacles) == nil
end

local function focusPosition(): Vector3
	local camera = workspace.CurrentCamera
	return camera and camera.Focus.Position or Vector3.zero
end

---------------------------------------------------------------------------------
-- Animals

type Piece = { part: BasePart, offset: CFrame, group: string, sign: number, top: Vector3? }
type Animal = {
	model: Model,
	pieces: { Piece },
	gait: string,
	idle: string,
	speed: number,
	fleeSpeed: number,
	fleeRadius: number,
	home: Vector3,
	roam: number,
	neck: Vector3?,
	tail: Vector3?,
	isDeer: boolean,
	size: number, -- roughly how tall it is
	position: Vector3,
	y: number,
	yaw: number,
	target: Vector3?,
	mode: string, -- "Idle", "Walk" or "Flee"
	modeUntil: number,
	phase: number,
	headPitch: number,
	tailPitch: number,
	sitUp: number,
	lookUpUntil: number,
	nextLookUp: number,
}

local animals: { [Model]: Animal } = {}

local function addAnimal(model: Instance)
	if not model:IsA("Model") or animals[model] then
		return
	end
	local pivot = model:GetPivot()
	local pieces = {}
	local height = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local offset = pivot:ToObjectSpace(part.CFrame)
			local name = part.Name
			local group, sign, top = "Body", 0, nil
			if name:sub(1, 4) == "Head" then
				group = "Head"
			elseif name:sub(1, 4) == "Tail" then
				group = "Tail"
			elseif name:sub(1, 4) == "Leg_" then
				group = "Leg"
				sign = if name == "Leg_FL" or name == "Leg_BR" then 1 else -1
				top = offset.Position + offset.UpVector * part.Size.Y / 2
			end
			height = math.max(height, offset.Position.Y + part.Size.Y / 2)
			table.insert(pieces, { part = part, offset = offset, group = group, sign = sign, top = top })
		end
	end
	local look = pivot.LookVector
	local home = model:GetAttribute("Home") or pivot.Position
	animals[model] = {
		model = model,
		pieces = pieces,
		gait = model:GetAttribute("Gait") or "Walk",
		idle = model:GetAttribute("Idle") or "Sniff",
		speed = model:GetAttribute("Speed") or 3,
		fleeSpeed = model:GetAttribute("FleeSpeed") or 14,
		fleeRadius = model:GetAttribute("FleeRadius") or 12,
		home = Vector3.new(home.X, 0, home.Z),
		roam = model:GetAttribute("Roam") or 25,
		neck = model:GetAttribute("NeckHinge"),
		tail = model:GetAttribute("TailHinge"),
		isDeer = model:GetAttribute("Kind") == "Deer",
		size = math.max(height, 0.5),
		position = Vector3.new(pivot.Position.X, 0, pivot.Position.Z),
		y = pivot.Position.Y,
		yaw = math.atan2(-look.X, -look.Z),
		target = nil,
		mode = "Idle",
		modeUntil = os.clock() + random:NextNumber(0, 4),
		phase = random:NextNumber(0, 6),
		headPitch = 0,
		tailPitch = 0,
		sitUp = 0,
		lookUpUntil = 0,
		nextLookUp = os.clock() + random:NextNumber(2, 6),
	}
end

local function removeAnimal(model: Instance)
	animals[model :: Model] = nil
end

local function validSpot(animal: Animal, spot: Vector3, reach: number): boolean
	return (spot - animal.home).Magnitude <= reach and inForest(spot)
end

-- Somewhere new to wander to, that it can walk straight to.
local function pickWanderTarget(animal: Animal): Vector3?
	for _ = 1, 8 do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(4, math.max(6, animal.roam * 0.6))
		local spot = animal.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		if validSpot(animal, spot, animal.roam) and clearPath(animal.position, spot, animal.size * 0.3) then
			return spot
		end
	end
	return nil
end

-- Somewhere away from the threat, trying straight away first, then off to the sides.
local function pickFleeTarget(animal: Animal, threat: Vector3): Vector3?
	local away = animal.position - Vector3.new(threat.X, 0, threat.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	away = away.Unit
	local distance = animal.fleeRadius * 1.2
	for _, degrees in { 0, 35, -35, 70, -70, 110, -110 } do
		local direction = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(away)
		local spot = animal.position + direction * distance
		if validSpot(animal, spot, animal.roam * 2) and clearPath(animal.position, spot, animal.size * 0.3) then
			return spot
		end
	end
	return nil
end

local function nearestPlayer(position: Vector3): (Vector3?, number)
	local best, bestDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
			local distance = (flat - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = root.Position, distance
			end
		end
	end
	return best, bestDistance
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * math.min(1, rate * dt)
end

local function turnToward(current: number, target: number, rate: number, dt: number): number
	local difference = (target - current + math.pi) % (math.pi * 2) - math.pi
	return current + math.clamp(difference, -rate * dt, rate * dt)
end

local function stepAnimal(animal: Animal, dt: number, now: number)
	-- run from anyone who gets too close
	local threat, threatDistance = nearestPlayer(animal.position)
	if threat and threatDistance < animal.fleeRadius then
		if animal.mode ~= "Flee" or not animal.target or (animal.target - animal.position).Magnitude < 1 then
			local spot = pickFleeTarget(animal, threat)
			if spot then
				animal.target = spot
				animal.mode = "Flee"
			end
		end
	elseif animal.mode == "Flee" and threatDistance > animal.fleeRadius * 1.4 then
		animal.mode = "Idle"
		animal.target = nil
		animal.modeUntil = now + random:NextNumber(2, 4)
	end

	if animal.mode == "Idle" and now > animal.modeUntil then
		local spot = pickWanderTarget(animal)
		if spot then
			animal.target = spot
			animal.mode = "Walk"
		else
			animal.modeUntil = now + 1
		end
	end

	local moving = false
	if (animal.mode == "Walk" or animal.mode == "Flee") and animal.target then
		local toTarget = animal.target - animal.position
		local distance = toTarget.Magnitude
		if distance < 0.4 then
			if animal.mode == "Walk" then
				animal.mode = "Idle"
				animal.modeUntil = now + random:NextNumber(2, 8)
			end
			animal.target = nil
		else
			local speed = if animal.mode == "Flee" then animal.fleeSpeed else animal.speed
			local wantYaw = math.atan2(-toTarget.X, -toTarget.Z)
			animal.yaw = turnToward(animal.yaw, wantYaw, if animal.mode == "Flee" then 9 else 3, dt)
			-- only walk forward once it's mostly facing the way it wants to go
			local facing = Vector3.new(-math.sin(animal.yaw), 0, -math.cos(animal.yaw))
			if facing:Dot(toTarget.Unit) > 0.6 then
				local stepLength = math.min(distance, speed * dt)
				animal.position += facing * stepLength
				animal.phase += stepLength / math.max(animal.size * 0.35, 0.25) * math.pi
				moving = true
			end
		end
	end

	animal.y = approach(animal.y, groundY(animal.position.X, animal.position.Z), 10, dt)

	-- what the head, tail and body are doing
	local headTarget = 0
	local sitTarget = 0
	if not moving and animal.mode == "Idle" then
		if now > animal.nextLookUp then
			animal.lookUpUntil = now + random:NextNumber(1, 2.5)
			animal.nextLookUp = now + random:NextNumber(4, 9)
		end
		local lookingUp = now < animal.lookUpUntil
		if animal.idle == "Graze" then
			headTarget = if lookingUp then 0.1 else -1.05
		elseif animal.idle == "Peck" then
			headTarget = if lookingUp then 0 else -1.0 * math.max(0, math.sin(now * 5 + animal.phase)) ^ 3
		elseif animal.idle == "Sniff" then
			headTarget = if lookingUp then 0.15 else -0.55 + 0.12 * math.sin(now * 9)
		elseif animal.idle == "Nibble" then
			headTarget = -0.25 + 0.1 * math.sin(now * 12)
		elseif animal.idle == "SitUp" then
			sitTarget = if lookingUp then 0 else 0.65
		end
	end
	animal.headPitch = approach(animal.headPitch, headTarget, 6, dt)
	animal.sitUp = approach(animal.sitUp, sitTarget, 5, dt)
	local tailTarget = if animal.isDeer and animal.mode == "Flee" then -1.2 else 0.12 * math.sin(now * 3 + animal.phase)
	animal.tailPitch = approach(animal.tailPitch, tailTarget, 8, dt)

	-- pose every part
	local fleeing = animal.mode == "Flee"
	local base = CFrame.new(animal.position.X, animal.y, animal.position.Z) * CFrame.Angles(0, animal.yaw, 0)
	local legSwing = 0
	if animal.gait == "Hop" then
		if moving then
			local hop = math.abs(math.sin(animal.phase * 0.5)) * animal.size * (if fleeing then 0.6 else 0.35)
			base *= CFrame.new(0, hop, 0) * CFrame.Angles(math.sin(animal.phase) * 0.15, 0, 0)
		end
	elseif moving then
		legSwing = math.sin(animal.phase) * (if fleeing then 0.75 else 0.45)
		base *= CFrame.new(0, math.abs(math.sin(animal.phase)) * animal.size * 0.02, 0)
	end
	if animal.sitUp > 0.01 then
		local back = animal.size * 0.6
		base *= CFrame.new(0, 0, back) * CFrame.Angles(animal.sitUp, 0, 0) * CFrame.new(0, 0, -back)
	end
	local headTurn = if animal.neck
		then CFrame.new(animal.neck) * CFrame.Angles(animal.headPitch, 0, 0) * CFrame.new(-animal.neck)
		else CFrame.identity
	local tailTurn = if animal.tail
		then CFrame.new(animal.tail) * CFrame.Angles(animal.tailPitch, 0, 0) * CFrame.new(-animal.tail)
		else CFrame.identity

	local parts, cframes = table.create(#animal.pieces), table.create(#animal.pieces)
	for _, piece in animal.pieces do
		local cf = piece.offset
		if piece.group == "Head" then
			cf = headTurn * cf
		elseif piece.group == "Tail" then
			cf = tailTurn * cf
		elseif piece.group == "Leg" and piece.top and legSwing ~= 0 then
			cf = CFrame.new(piece.top) * CFrame.Angles(legSwing * piece.sign, 0, 0) * CFrame.new(-piece.top) * cf
		end
		table.insert(parts, piece.part)
		table.insert(cframes, base * cf)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------
-- Bugs

local bugFolder = Instance.new("Folder")
bugFolder.Name = "ForestBugs"

local function bugPart(size: Vector3, color: Color3, material: Enum.Material?, round: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = bugFolder
	return part
end

-- beetles and ladybugs
type Beetle = { part: BasePart, position: Vector3, heading: number, speed: number, y: number, nextGround: number, nextTurn: number }
local beetles: { Beetle } = {}
local BEETLE_COLOURS = {
	{ Color3.fromRGB(20, 20, 24), Enum.Material.Metal },
	{ Color3.fromRGB(30, 60, 40), Enum.Material.Metal },
	{ Color3.fromRGB(60, 35, 25), Enum.Material.Metal },
	{ Color3.fromRGB(200, 30, 25), Enum.Material.SmoothPlastic }, -- ladybug
}
for i = 1, BEETLES do
	local look = BEETLE_COLOURS[(i - 1) % #BEETLE_COLOURS + 1]
	local isLadybug = look[2] == Enum.Material.SmoothPlastic
	local size = if isLadybug then Vector3.new(0.22, 0.13, 0.26) else Vector3.new(0.26, 0.14, 0.42)
	local part = bugPart(size, look[1], look[2], true)
	part.Name = if isLadybug then "Ladybug" else "Beetle"
	table.insert(beetles, { part = part, position = Vector3.new(0, -100, 0), heading = 0, speed = 0, y = 0, nextGround = 0, nextTurn = 0 })
end

local function placeBeetle(beetle: Beetle, focus: Vector3)
	for _ = 1, 6 do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(5, BEETLE_RANGE)
		local spot = Vector3.new(focus.X, 0, focus.Z) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		if inForest(spot) then
			beetle.position = spot
			beetle.y = groundY(spot.X, spot.Z)
			beetle.heading = random:NextNumber(0, math.pi * 2)
			beetle.speed = random:NextNumber(0.4, 1.1)
			return
		end
	end
	beetle.position = Vector3.new(0, -100, 0)
end

-- ants on the fallen logs
type AntLine = { log: BasePart, ants: { BasePart }, speed: number, offset: number }
local antLines: { [BasePart]: AntLine } = {}

local function updateAnts(focus: Vector3, now: number)
	local logs = forest:FindFirstChild("Floor") and forest.Floor:FindFirstChild("Fallen_Logs")
	if logs then
		for _, model in logs:GetChildren() do
			local log = model:FindFirstChild("Log")
			if log and log:IsA("BasePart") and not antLines[log] and (log.Position - focus).Magnitude < ANT_RANGE then
				local ants = {}
				for _ = 1, ANTS_PER_LOG do
					local ant = bugPart(Vector3.new(0.24, 0.07, 0.09), Color3.fromRGB(15, 12, 12))
					ant.Name = "Ant"
					table.insert(ants, ant)
				end
				antLines[log] = { log = log, ants = ants, speed = random:NextNumber(0.6, 1.0) * (if random:NextNumber() < 0.5 then 1 else -1), offset = random:NextNumber(0, 10) }
			end
		end
	end
	for log, line in antLines do
		if not log.Parent or (log.Position - focus).Magnitude > ANT_RANGE + 10 then
			for _, ant in line.ants do
				ant:Destroy()
			end
			antLines[log] = nil
		else
			local length = log.Size.X - 0.6
			local radius = log.Size.Y / 2
			for i, ant in line.ants do
				local along = ((now * line.speed + line.offset + i * 0.55) % length) - length / 2
				local wiggle = math.sin(now * 6 + i) * 0.05
				ant.CFrame = log.CFrame * CFrame.new(along, radius + 0.03, wiggle) * CFrame.Angles(0, if line.speed < 0 then math.pi else 0, 0)
			end
		end
	end
end

-- gnat swarms, hovering in place
type Swarm = { centre: Vector3, gnats: { BasePart }, seed: number }
local swarms: { Swarm } = {}
do
	local layout = Random.new(6061)
	local tries = 0
	while #swarms < GNAT_SWARMS and tries < 300 do
		tries += 1
		local spot = Vector3.new(layout:NextNumber(AREA_MIN.X, AREA_MAX.X), 0, layout:NextNumber(AREA_MIN.Z, AREA_MAX.Z))
		if inForest(spot) then
			local gnats = {}
			for _ = 1, GNATS_PER_SWARM do
				local gnat = bugPart(Vector3.new(0.07, 0.07, 0.07), Color3.fromRGB(25, 25, 25))
				gnat.Name = "Gnat"
				table.insert(gnats, gnat)
			end
			table.insert(swarms, { centre = spot + Vector3.new(0, layout:NextNumber(2.5, 4), 0), gnats = gnats, seed = layout:NextNumber(0, 100) })
		end
	end
end

-- mourning cloak butterflies: dark maroon wings with pale yellow edges
type Butterfly = { body: BasePart, wings: { { part: BasePart, edge: BasePart, side: number } }, position: Vector3, target: Vector3, home: Vector3, heading: number, phase: number }
local butterflies: { Butterfly } = {}
do
	-- each one keeps to its own patch of the forest
	local layout = Random.new(4242)
	local homes = {}
	local tries = 0
	while #homes < BUTTERFLIES and tries < 300 do
		tries += 1
		local spot = Vector3.new(layout:NextNumber(AREA_MIN.X, AREA_MAX.X), 0, layout:NextNumber(AREA_MIN.Z, AREA_MAX.Z))
		if inForest(spot) then
			table.insert(homes, spot)
		end
	end
	if #homes == 0 then
		table.insert(homes, (AREA_MIN + AREA_MAX) / 2)
	end
	for i = 1, BUTTERFLIES do
		local home = homes[(i - 1) % #homes + 1]
		local body = bugPart(Vector3.new(0.08, 0.08, 0.38), Color3.fromRGB(35, 25, 20), nil, true)
		body.Name = "Butterfly"
		local wings = {}
		for _, side in { -1, 1 } do
			local wing = bugPart(Vector3.new(0.5, 0.02, 0.42), Color3.fromRGB(80, 30, 32))
			local edge = bugPart(Vector3.new(0.06, 0.025, 0.42), Color3.fromRGB(235, 215, 140))
			wing.Name = "Wing"
			edge.Name = "Wing_Edge"
			table.insert(wings, { part = wing, edge = edge, side = side })
		end
		local start = home + Vector3.new(0, 2.5, 0)
		table.insert(butterflies, { body = body, wings = wings, position = start, target = start, home = home, heading = 0, phase = random:NextNumber(0, 6) })
	end
end

local function updateButterfly(butterfly: Butterfly, dt: number, now: number)
	local toTarget = butterfly.target - butterfly.position
	if toTarget.Magnitude < 0.8 then
		local angle = random:NextNumber(0, math.pi * 2)
		local spot = butterfly.home + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(2, 14)
		butterfly.target = Vector3.new(spot.X, groundY(spot.X, spot.Z) + random:NextNumber(1.2, 5), spot.Z)
		toTarget = butterfly.target - butterfly.position
	end
	local direction = toTarget.Unit
	-- fluttery: a little up and down on every wingbeat
	local bob = math.sin(now * 9 + butterfly.phase) * 0.6
	butterfly.position += (direction * 2.6 + Vector3.new(0, bob, 0)) * dt
	butterfly.heading = turnToward(butterfly.heading, math.atan2(-direction.X, -direction.Z), 5, dt)
	local body = CFrame.new(butterfly.position) * CFrame.Angles(0, butterfly.heading, 0)
	butterfly.body.CFrame = body
	local flap = math.sin(now * 14 + butterfly.phase) * 1.0
	for _, wing in butterfly.wings do
		local hinge = body * CFrame.Angles(0, 0, wing.side * flap)
		wing.part.CFrame = hinge * CFrame.new(wing.side * 0.27, 0, 0)
		wing.edge.CFrame = hinge * CFrame.new(wing.side * 0.53, 0, 0)
	end
end

---------------------------------------------------------------------------------
-- Birds

local birds = Instance.new("AudioPlayer")
birds.Name = "ForestBirds"
birds.Asset = BIRDS_SOUND
birds.Looping = true
birds.Volume = 0
birds.Parent = SoundService
local output = AudioMix.Output("Ambience")
local birdsWire = Instance.new("Wire")
birdsWire.SourceInstance = birds
birdsWire.TargetInstance = output
birdsWire.Parent = birds

---------------------------------------------------------------------------------

for _, model in CollectionService:GetTagged(ANIMAL_TAG) do
	addAnimal(model)
end
CollectionService:GetInstanceAddedSignal(ANIMAL_TAG):Connect(addAnimal)
CollectionService:GetInstanceRemovedSignal(ANIMAL_TAG):Connect(removeAnimal)

local inside = false
local nextAreaCheck = 0
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local focus = focusPosition()

	for _, animal in animals do
		if (animal.position - Vector3.new(focus.X, 0, focus.Z)).Magnitude < ANIMAL_ACTIVE then
			stepAnimal(animal, dt, now)
		end
	end

	if now >= nextAreaCheck then
		nextAreaCheck = now + 0.5
		local wasInside = inside
		inside = inForest(focus, BUG_MARGIN)
		if inside and not wasInside then
			bugFolder.Parent = workspace
			for _, beetle in beetles do
				placeBeetle(beetle, focus)
			end
			if not birds.IsPlaying then
				birds:Play()
			end
		elseif not inside and wasInside then
			bugFolder.Parent = nil
		end
	end

	-- birdsong fades in and out at the edge of the forest
	birds.Volume = approach(birds.Volume, if inside then BIRDS_VOLUME else 0, 1.5, dt)
	if not inside and birds.Volume < 0.01 and birds.IsPlaying then
		birds:Stop()
	end

	if not inside then
		return
	end

	for _, beetle in beetles do
		local flat = Vector3.new(focus.X, 0, focus.Z)
		if (beetle.position - flat).Magnitude > BEETLE_RANGE + 10 then
			placeBeetle(beetle, focus)
		end
		if now > beetle.nextTurn then
			beetle.nextTurn = now + random:NextNumber(0.5, 2.5)
			beetle.heading += random:NextNumber(-1.2, 1.2)
			beetle.speed = if random:NextNumber() < 0.25 then 0 else random:NextNumber(0.4, 1.1)
		end
		beetle.position += Vector3.new(-math.sin(beetle.heading), 0, -math.cos(beetle.heading)) * beetle.speed * dt
		if now > beetle.nextGround then
			beetle.nextGround = now + 0.4
			beetle.y = groundY(beetle.position.X, beetle.position.Z)
		end
		beetle.part.CFrame = CFrame.new(beetle.position.X, beetle.y + beetle.part.Size.Y * 0.4, beetle.position.Z)
			* CFrame.Angles(0, beetle.heading, 0)
	end

	updateAnts(focus, now)

	for _, swarm in swarms do
		local near = (swarm.centre - focus).Magnitude < GNAT_RANGE
		for i, gnat in swarm.gnats do
			if near then
				local t = now * 1.6
				local offset = Vector3.new(
					math.noise(t, i * 1.7, swarm.seed),
					math.noise(i * 1.7, t, swarm.seed),
					math.noise(swarm.seed, i * 1.7, t)
				) * 2.2
				gnat.Position = swarm.centre + offset
			elseif gnat.Position.Y > -50 then
				gnat.Position = Vector3.new(0, -100, 0)
			end
		end
	end

	for _, butterfly in butterflies do
		if (butterfly.position - focus).Magnitude < 90 then
			updateButterfly(butterfly, dt, now)
		end
	end
end)
