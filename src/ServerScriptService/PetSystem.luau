-- PetSystem: the pets that live at the houses (Main House porch, Log Cabin, Modern House,
-- the DOOOM house off Frostbite Pass).
-- Works on every Model in Workspace with a PetKind attribute ("Dog", "Cat",
-- "Poodle" or "Sheepdog").
-- When a player is near the pet's house, the pet walks up to them and stays close,
-- following them inside the house too. When nobody is near, it walks back to its
-- spot. Players can pet them. The poodle greets each player it reaches with a happy
-- yip and a wag.
-- A guard dog (the DOOOM house sheepdog) stays on its spot and barks at anyone near its
-- house, turning to face them, and sits back down once they've gone. "Near" is within
-- its GuardRadius attribute of its GuardCenter attribute (a Vector3, the middle of the
-- house), or of its spot if those aren't set. It counts each player's visits (coming
-- near after being well away); after FRIEND_AFTER_VISITS visits it's that player's
-- friend: while a friend is near it stops barking, walks inside (opening its
-- HouseDoor, an ObjectValue in the model) to its InsideSpot attribute (a Vector3, its
-- bed) and lets them pet it. Players it isn't friends with yet just get barked at if
-- they try. When its friends leave it goes back out to its spot. Visits are counted
-- for the server session.
-- Pets whose kind farts let one go now and then when someone is near (a sound and a
-- green cloud from the part named "Rear").
-- Pets whose parts have "Stand" and "Sit" CFrame attributes (relative to the pivot)
-- sit while they're at their spot with nothing to do, and stand to walk or bark.
-- Pets walk straight at their goal when nothing is in the way, and otherwise
-- follow a PathfindingService path (round walls, through doorways, past furniture).
-- The models are built in Studio (Workspace.Cassmoor.Greybox.Pets); their pivot
-- is at their feet and they face their LookVector. Their parts don't collide.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local ServerScriptService = game:GetService("ServerScriptService")

local Doors = require(ServerScriptService.Doors)

local NOTICE_RADIUS = 40 -- studs from the pet's spot; closer than this counts as "near the house"
local FOLLOW_RADIUS = 75 -- once following, keeps following anywhere this close to its spot (e.g. inside the house)
local MAX_PATH_LENGTH = 110 -- won't take a detour longer than this to reach someone
local CHECK_INTERVAL = 0.25 -- seconds between looking for the nearest player
local REPATH_DISTANCE = 2 -- recompute the path once its goal has moved this far
local UNREACHABLE_TIME = 2 -- seconds to ignore a player the pet couldn't find a path to
local PET_COOLDOWN = 1.5 -- seconds before the same pet can be petted again
local FRIEND_AFTER_VISITS = 3 -- a guard dog barks at your first this-many visits, then it's your friend
local VISIT_LEAVE_MARGIN = 10 -- studs past the guard radius you have to go before your next visit counts
local FART_HEARING = 45 -- a farting pet only lets one go when someone is this near
local FARTS = {
	"rbxassetid://140185787227440", -- short bubbling fart (the same ones as the toilets)
	"rbxassetid://138132180123464",
	"rbxassetid://140335089989960",
}



type Kind = {
	displayName: string,
	speed: number, -- studs per second
	stopDistance: number, -- how close it comes to the player
	soundId: string,
	hopHeight: number,
	-- Each pet gets its own key, so both "Pet" prompts can show at once, and
	-- neither uses E (X on gamepad), which item pickups and the cows use.
	-- (Roblox only shows one prompt per key, and it isn't always the nearest.)
	key: Enum.KeyCode,
	gamepadKey: Enum.KeyCode,
	-- Size used for pathfinding. Cats are small enough for the Modern House
	-- doorway, which is narrower because its door is swung open inside it.
	agentRadius: number,
	agentHeight: number,
	soundSpeed: number?, -- playback speed of its sound (lower is deeper)
	greets: boolean?, -- yips and wags when it first reaches someone
	guard: boolean?, -- barks at people near its house until they've visited enough to be friends
	barkRadius: number?, -- guard dogs: how near counts, if the model has no GuardRadius
	farts: boolean?, -- lets one go now and then
}

local KINDS: { [string]: Kind } = {
	Dog = {
		displayName = "German Shepherd",
		speed = 12,
		stopDistance = 4,
		soundId = "rbxassetid://99723552215501", -- "Dog bark"
		hopHeight = 0.6,
		key = Enum.KeyCode.G,
		gamepadKey = Enum.KeyCode.ButtonB,
		agentRadius = 1,
		agentHeight = 3,
	},
	Poodle = {
		displayName = "Standard Poodle",
		speed = 11,
		stopDistance = 4,
		soundId = "rbxassetid://99723552215501", -- "Dog bark", played higher as a happy yip
		soundSpeed = 1.3,
		hopHeight = 0.7,
		-- not G like the sheepdog, who lives with it (only one prompt per key shows)
		key = Enum.KeyCode.F,
		gamepadKey = Enum.KeyCode.ButtonY,
		agentRadius = 1.2,
		agentHeight = 4,
		greets = true,
	},
	Sheepdog = {
		displayName = "Old English Sheepdog",
		speed = 9,
		stopDistance = 0,
		soundId = "rbxassetid://99723552215501", -- "Dog bark", played lower for a big dog
		soundSpeed = 0.78,
		hopHeight = 0.35,
		key = Enum.KeyCode.G,
		gamepadKey = Enum.KeyCode.ButtonB,
		agentRadius = 1.1,
		agentHeight = 4,
		guard = true,
		barkRadius = 40,
		farts = true,
	},
	Cat = {
		displayName = "Cat",
		speed = 8,
		stopDistance = 3,
		soundId = "rbxassetid://134699420140804", -- "cat-meow short"
		hopHeight = 0.3,
		key = Enum.KeyCode.F,
		gamepadKey = Enum.KeyCode.ButtonY,
		agentRadius = 0.6,
		agentHeight = 2,
	},
}

local PetSystem = {}

type Pet = {
	model: Model,
	kind: Kind,
	home: CFrame,
	tail: BasePart?,
	tailExtras: { BasePart }, -- parts named "Tail_*" that move with the tail
	offsets: { [BasePart]: { Stand: CFrame, Sit: CFrame? } }, -- each part relative to the pivot, per pose
	pose: string, -- "Stand" or "Sit"
	sound: AudioPlayer,
	sparkles: ParticleEmitter?,
	prompt: ProximityPrompt?,
	spot: CFrame, -- where it goes when it isn't with anyone (home, or a guard dog's bed inside)
	target: BasePart?, -- the HumanoidRootPart it is walking to
	busyUntil: number, -- paused while being petted
	lastPetted: number,
	waypoints: { Vector3 }?, -- path being followed; nil when walking straight
	waypointIndex: number,
	pathGoal: Vector3?, -- where the current path leads
	computing: boolean, -- a path is being computed
	clearLine: boolean, -- nothing in the way of walking straight to the goal
	ignoreUntil: { [BasePart]: number }, -- players it couldn't reach recently
	greeted: BasePart?, -- the player it last greeted (greeting pets)
	guardCenter: Vector3,
	guardRadius: number,
	nextBark: number, -- guard dogs
	barkCount: number,
	quietSince: number,
	visits: { [number]: number }, -- guard dogs: visits per player (UserId)
	visiting: { [Player]: boolean }, -- players near the house right now
	inside: CFrame?, -- guard dogs: its bed inside, where it goes with friends
	door: Model?, -- the house door it opens on the way
	calm: boolean, -- a friend is near
	walking: boolean, -- guard dogs: walking between the porch and its bed rather than guarding
	doorOpening: boolean, -- waiting for its door to swing open
	fartPlayer: AudioPlayer?,
	stink: ParticleEmitter?,
	nextFart: number,
}

local pets: { Pet } = {}

-- Ground height under a point, ignoring pets, players and parts you can walk
-- through (such as the invisible spawn pad on the porch).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function refreshGroundFilter()
	local ignore: { Instance } = {}
	for _, pet in pets do
		table.insert(ignore, pet.model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	-- and the buddy (the other boy, following a solo player)
	local buddyFolder = workspace:FindFirstChild("Buddy")
	if buddyFolder then
		table.insert(ignore, buddyFolder)
	end
	groundParams.FilterDescendantsInstances = ignore
end

local function groundHit(position: Vector3): RaycastResult?
	return workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), groundParams)
end

local function groundHeight(position: Vector3, fallback: number): number
	local hit = groundHit(position)
	return if hit then hit.Position.Y else fallback
end

-- The street: every road part in Greybox.Roads (asphalt, gravel shoulders,
-- road markings, the 4-way stop), except the Town Square paving and the dirt
-- lane to the Ritual Site. Pets never step onto it.
local roadsFolder: Instance? = nil

local function isStreet(part: Instance): boolean
	if not (roadsFolder and part:IsDescendantOf(roadsFolder)) then
		return false
	end
	return part.Name ~= "Town_Square_Paving" and not string.match(part.Name, "^Ritual_")
end

local function isOnStreet(position: Vector3): boolean
	local hit = groundHit(position)
	return hit ~= nil and isStreet(hit.Instance)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Moves the pet one step towards a point and faces where it is going.
-- Returns true once it is within stopDistance.
local function walkTowards(pet: Pet, goal: Vector3, stopDistance: number, dt: number): boolean
	local current = pet.model:GetPivot()
	local offset = flat(goal - current.Position)
	local distance = offset.Magnitude
	if distance <= stopDistance + 0.01 then -- small allowance for rounding
		return true
	end

	local direction = offset.Unit
	local step = math.min(pet.kind.speed * dt, distance - stopDistance)
	local nextXZ = current.Position + direction * step
	local hit = groundHit(nextXZ)
	if hit and isStreet(hit.Instance) and not isOnStreet(current.Position) then
		-- Never step into the street: wait at the edge, looking that way.
		pet.model:PivotTo(CFrame.lookAt(current.Position, current.Position + direction))
		return false
	end
	local y = if hit then hit.Position.Y else current.Position.Y
	local nextPosition = Vector3.new(nextXZ.X, y, nextXZ.Z)
	pet.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + direction))
	return false
end

-- Turns the pet in place to face a point.
local function face(pet: Pet, point: Vector3)
	local position = pet.model:GetPivot().Position
	local direction = flat(point - position)
	if direction.Magnitude > 0.1 then
		pet.model:PivotTo(CFrame.lookAt(position, position + direction.Unit))
	end
end

local function offsetOf(pet: Pet, part: BasePart): CFrame
	local o = pet.offsets[part]
	return if pet.pose == "Sit" and o.Sit then o.Sit else o.Stand
end

-- Sits the pet down or stands it up (only pets built with Sit poses can sit).
local function setPose(pet: Pet, pose: string)
	if pet.pose == pose then
		return
	end
	pet.pose = pose
	local pivot = pet.model:GetPivot()
	for part in pet.offsets do
		part.CFrame = pivot * offsetOf(pet, part)
	end
end

local function playSound(pet: Pet)
	pet.sound.TimePosition = 0
	pet.sound:Play()
end

local function wagTail(pet: Pet)
	local tail = pet.tail
	if not tail then
		return
	end
	local rest = offsetOf(pet, tail)
	local extras = {}
	for _, part in pet.tailExtras do
		extras[part] = rest:Inverse() * offsetOf(pet, part)
	end
	-- Rotate around the end of the tail that joins the body.
	local base = CFrame.new(0, 0, -tail.Size.Z / 2)
	local function swing(angle: number)
		local cf = pet.model:GetPivot() * rest * base * CFrame.Angles(0, angle, 0) * base:Inverse()
		tail.CFrame = cf
		for part, offset in extras do
			part.CFrame = cf * offset
		end
	end
	for i = 1, 8 do
		swing(math.rad(if i % 2 == 0 then 30 else -30))
		task.wait(0.08)
	end
	swing(0)
end

local function hop(pet: Pet)
	local start = pet.model:GetPivot()
	local frames = 10
	for i = 1, frames do
		local height = math.sin(i / frames * math.pi) * pet.kind.hopHeight
		pet.model:PivotTo(start + Vector3.new(0, height, 0))
		task.wait(0.025)
	end
	pet.model:PivotTo(start)
end

local function isAlive(root: BasePart): boolean
	local character = root.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root.Parent ~= nil and humanoid ~= nil and humanoid.Health > 0
end

-- A greeting pet reaching someone new: a happy yip, a wag and a little bounce.
local function greet(pet: Pet)
	pet.busyUntil = os.clock() + 1.1
	playSound(pet)
	task.spawn(wagTail, pet)
	hop(pet)
end

local function isFriend(pet: Pet, player: Player): boolean
	return (pet.visits[player.UserId] or 0) > FRIEND_AFTER_VISITS
end

-- Guard dogs: the nearest living player within the guard radius of the house
-- that it isn't friends with yet.
local function intruder(pet: Pet): BasePart?
	local best, bestDistance = nil, pet.guardRadius
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and isAlive(root) and not isFriend(pet, player) then
			local distance = flat(root.Position - pet.guardCenter).Magnitude
			if distance <= bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function bark(pet: Pet)
	-- "woof woof", with a toss of the body each time
	for i = 1, 2 do
		playSound(pet)
		hop(pet)
		if i == 1 then
			task.wait(0.3)
		end
	end
end

-- Counts a visit each time a player comes near the house after being well away,
-- and says whether a friend is near.
local function countVisits(pet: Pet): boolean
	local friendNear = false
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and isAlive(root) then
			local distance = flat(root.Position - pet.guardCenter).Magnitude
			if distance <= pet.guardRadius then
				if not pet.visiting[player] then
					pet.visiting[player] = true
					pet.visits[player.UserId] = (pet.visits[player.UserId] or 0) + 1
				end
				friendNear = friendNear or isFriend(pet, player)
			elseif distance > pet.guardRadius + VISIT_LEAVE_MARGIN then
				pet.visiting[player] = nil
			end
		end
	end
	for player in pet.visiting do
		if player.Parent == nil then
			pet.visiting[player] = nil
		end
	end
	return friendNear
end

-- Guard dogs: with a friend near, go in to its bed (and be pettable); otherwise
-- go back out to its spot, and once there guard it.
local function guardPlan(pet: Pet)
	local friendNear = countVisits(pet)
	pet.calm = friendNear
	pet.spot = if friendNear and pet.inside then pet.inside else pet.home
	if pet.prompt then
		pet.prompt.Enabled = friendNear
	end
	local position = pet.model:GetPivot().Position
	local atHome = flat(pet.home.Position - position).Magnitude < 0.3
	pet.walking = pet.spot ~= pet.home or not atHome
	if pet.walking then
		pet.target = nil
		local door = pet.door
		if door and not pet.doorOpening and Doors.IsOpen(door) == false and flat(pet.spot.Position - position).Magnitude > 0.5 then
			-- nose the door open, then find the way through it
			pet.doorOpening = true
			task.spawn(function()
				Doors.SetOpen(door, true)
				pet.waypoints = nil
				pet.pathGoal = nil
				pet.doorOpening = false
			end)
		end
	else
		pet.target = if friendNear then nil else intruder(pet)
	end
end

local function fart(pet: Pet)
	local audio = pet.fartPlayer
	if audio then
		audio.Asset = FARTS[math.random(#FARTS)]
		audio.PlaybackSpeed = 0.8 + math.random() * 0.2
		audio.TimePosition = 0
		audio:Play()
	end
	if pet.stink then
		pet.stink:Emit(12)
	end
end

local function maybeFart(pet: Pet, now: number)
	if now < pet.nextFart then
		return
	end
	local position = pet.model:GetPivot().Position
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= FART_HEARING then
			fart(pet)
			pet.nextFart = now + 30 + math.random() * 50
			return
		end
	end
	pet.nextFart = now + 5
end

local function guardUpdate(pet: Pet, now: number)
	local target = pet.target
	if target and target.Parent then
		setPose(pet, "Stand")
		face(pet, target.Position)
		pet.quietSince = now
		if now >= pet.nextBark then
			pet.barkCount += 1
			-- bark in bursts, with a breather now and then
			local rest = if pet.barkCount % 4 == 0 then 4 else 0
			pet.nextBark = now + 1.4 + math.random() * 1.2 + rest
			pet.busyUntil = now + 0.9
			task.spawn(bark, pet)
		end
	elseif now - pet.quietSince > 3 then
		-- everyone's gone: settle back on the spot and sit
		if pet.model:GetPivot() ~= pet.home then
			pet.model:PivotTo(pet.home)
		end
		setPose(pet, "Sit")
		pet.barkCount = 0
	end
end

-- Where the player is standing (their feet), for pathfinding.
local function feet(root: BasePart): Vector3
	return root.Position - Vector3.new(0, 2.5, 0)
end

-- Whether the pet can walk straight to a point: three rays (low left, low
-- right, and higher in the middle) so it won't clip door frames or furniture.
local function hasClearLine(pet: Pet, goal: Vector3): boolean
	local position = pet.model:GetPivot().Position
	local offset = flat(goal - position)
	if offset.Magnitude < 0.5 then
		return true
	end
	local side = offset.Unit:Cross(Vector3.yAxis) * 0.5
	for _, start in { position + side + Vector3.new(0, 0.6, 0), position - side + Vector3.new(0, 0.6, 0), position + Vector3.new(0, 1.6, 0) } do
		if workspace:Raycast(start, offset, groundParams) then
			return false
		end
	end
	return true
end

-- The player this pet should follow: keep following its current player while
-- they stay within FOLLOW_RADIUS of the pet's spot (so it follows them inside),
-- otherwise the nearest player within NOTICE_RADIUS.
local function chooseTarget(pet: Pet): BasePart?
	local now = os.clock()
	local current = pet.target
	if current and isAlive(current) and flat(current.Position - pet.home.Position).Magnitude <= FOLLOW_RADIUS then
		return current
	end
	local best, bestDistance = nil, NOTICE_RADIUS
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		-- Players already in the street don't get noticed (pets stay out of the road).
		if root and root:IsA("BasePart") and isAlive(root) and now >= (pet.ignoreUntil[root] or 0) and not isOnStreet(root.Position) then
			local distance = flat(root.Position - pet.home.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function pathLength(start: Vector3, points: { Vector3 }): number
	local length, previous = 0, start
	for _, point in points do
		length += (point - previous).Magnitude
		previous = point
	end
	return length
end

-- Computes a walking path to the goal (yields). If there isn't one, the pet
-- gives up on that player for a moment, or (going home) walks straight.
local function computePath(pet: Pet, goal: Vector3, target: BasePart?)
	local start = pet.model:GetPivot().Position
	local path = PathfindingService:CreatePath({
		AgentRadius = pet.kind.agentRadius,
		AgentHeight = pet.kind.agentHeight,
		AgentCanJump = true, -- lets paths go up porch steps
		WaypointSpacing = 3,
	})
	local ok = pcall(function()
		path:ComputeAsync(start, goal)
	end)
	pet.computing = false
	pet.pathGoal = goal

	local points = {}
	if ok and path.Status == Enum.PathStatus.Success then
		for i, waypoint in path:GetWaypoints() do
			if i > 1 then -- the first waypoint is where the pet already is
				table.insert(points, waypoint.Position)
			end
		end
	end

	if #points > 0 and pathLength(start, points) <= MAX_PATH_LENGTH then
		pet.waypoints = points
		pet.waypointIndex = 1
	else
		pet.waypoints = nil
		if target and pet.target == target then
			pet.ignoreUntil[target] = os.clock() + UNREACHABLE_TIME
			pet.target = nil
		end
	end
end

-- Picks the pet's target and makes sure it has a path when it needs one.
local function plan(pet: Pet)
	if pet.kind.farts then
		maybeFart(pet, os.clock())
	end
	local target
	if pet.kind.guard then
		guardPlan(pet)
		if not pet.walking or pet.doorOpening then
			return
		end
	else
		pet.target = chooseTarget(pet)
		target = pet.target
	end
	local goal = if target then feet(target) else pet.spot.Position

	pet.clearLine = hasClearLine(pet, goal)
	if pet.clearLine then
		pet.waypoints = nil
		pet.pathGoal = nil
		return
	end
	local needsPath = pet.waypoints == nil or pet.pathGoal == nil or flat(goal - pet.pathGoal).Magnitude > REPATH_DISTANCE
	if needsPath and not pet.computing then
		pet.computing = true
		task.spawn(computePath, pet, goal, target)
	end
end

local function onPetted(pet: Pet, player: Player)
	local now = os.clock()
	if now - pet.lastPetted < PET_COOLDOWN then
		return
	end
	if pet.kind.guard and not isFriend(pet, player) then
		-- not friends yet: a warning woof instead
		pet.lastPetted = now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			face(pet, root.Position)
		end
		pet.busyUntil = now + 0.9
		task.spawn(bark, pet)
		return
	end
	pet.lastPetted = now
	pet.busyUntil = now + 1.2

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		face(pet, root.Position)
	end

	setPose(pet, "Stand")
	playSound(pet)
	if pet.sparkles then
		pet.sparkles:Emit(12)
	end
	task.spawn(wagTail, pet)
	hop(pet)
end

local function setUpPet(model: Model)
	local kind = KINDS[model:GetAttribute("PetKind")]
	local head = model:FindFirstChild("Head")
	if not (kind and head and head:IsA("BasePart")) then
		warn(`[PetSystem] {model:GetFullName()} needs a PetKind of Dog or Cat and a Head part`)
		return
	end

	local home = model:GetPivot()

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "PetEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [20] = 0.5, [60] = 0 })
	emitter.Parent = head
	local sound = Instance.new("AudioPlayer")
	sound.Name = "PetSound"
	sound.Asset = kind.soundId
	sound.Volume = if kind.guard then 0.8 else 0.6
	sound.PlaybackSpeed = kind.soundSpeed or 1
	sound.Parent = head
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = emitter
	wire.Parent = sound

	local fartPlayer, stink = nil, nil
	local rear = model:FindFirstChild("Rear")
	if kind.farts and rear and rear:IsA("BasePart") then
		local rearEmitter = Instance.new("AudioEmitter")
		rearEmitter.Name = "FartEmitter"
		rearEmitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.5, [FART_HEARING] = 0 })
		rearEmitter.Parent = rear
		fartPlayer = Instance.new("AudioPlayer")
		fartPlayer.Name = "FartSound"
		fartPlayer.Volume = 1.3
		fartPlayer.Parent = rear
		local fartWire = Instance.new("Wire")
		fartWire.SourceInstance = fartPlayer
		fartWire.TargetInstance = rearEmitter
		fartWire.Parent = fartPlayer
		stink = Instance.new("ParticleEmitter")
		stink.Name = "Stink"
		stink.Enabled = false
		stink.Texture = "rbxasset://textures/particles/smoke_main.dds"
		stink.Color = ColorSequence.new(Color3.fromRGB(150, 175, 70), Color3.fromRGB(110, 120, 60))
		stink.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		stink.Size = NumberSequence.new(0.6, 2.4)
		stink.Lifetime = NumberRange.new(1.2, 2)
		stink.Speed = NumberRange.new(1, 2.5)
		stink.SpreadAngle = Vector2.new(60, 60)
		stink.Acceleration = Vector3.new(0, 1.5, 0)
		stink.Rotation = NumberRange.new(0, 360)
		stink.RotSpeed = NumberRange.new(-40, 40)
		stink.EmissionDirection = Enum.NormalId.Back
		stink.Parent = rear
	end

	-- a guard dog's bed inside, facing the door, and the door it opens
	local doorValue = model:FindFirstChild("HouseDoor")
	local door = if doorValue and doorValue:IsA("ObjectValue") and doorValue.Value and doorValue.Value:IsA("Model") then doorValue.Value else nil
	local insideSpot = model:GetAttribute("InsideSpot")
	local inside = nil
	if typeof(insideSpot) == "Vector3" then
		local y = groundHeight(insideSpot, insideSpot.Y)
		local at = Vector3.new(insideSpot.X, y, insideSpot.Z)
		local toward = if door then door:GetPivot().Position else home.Position
		local look = flat(toward - at)
		inside = if look.Magnitude > 0.1 then CFrame.lookAt(at, at + look.Unit) else CFrame.new(at)
	end

	-- each part's place relative to the pivot, standing and (if it can) sitting
	local offsets = {}
	local sits = false
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local stand = part:GetAttribute("Stand")
			local sit = part:GetAttribute("Sit")
			offsets[part] = {
				Stand = if typeof(stand) == "CFrame" then stand else home:ToObjectSpace(part.CFrame),
				Sit = if typeof(sit) == "CFrame" then sit else nil,
			}
			sits = sits or typeof(sit) == "CFrame"
		end
	end
	local tailExtras = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and string.match(part.Name, "^Tail_") then
			table.insert(tailExtras, part)
		end
	end
	local tail = model:FindFirstChild("Tail")
	local guardCenter = model:GetAttribute("GuardCenter")
	local guardRadius = model:GetAttribute("GuardRadius")
	local pet: Pet = {
		model = model,
		kind = kind,
		home = home,
		tail = if tail and tail:IsA("BasePart") then tail else nil,
		tailExtras = tailExtras,
		offsets = offsets,
		pose = "",
		sound = sound,
		sparkles = nil,
		prompt = nil,
		spot = home,
		target = nil,
		busyUntil = 0,
		lastPetted = -math.huge,
		waypoints = nil,
		waypointIndex = 1,
		pathGoal = nil,
		computing = false,
		clearLine = true,
		ignoreUntil = {},
		greeted = nil,
		guardCenter = if typeof(guardCenter) == "Vector3" then guardCenter else home.Position,
		guardRadius = if typeof(guardRadius) == "number" then guardRadius else kind.barkRadius or NOTICE_RADIUS,
		nextBark = 0,
		barkCount = 0,
		quietSince = -math.huge,
		visits = {},
		visiting = {},
		inside = inside,
		door = door,
		calm = false,
		walking = false,
		doorOpening = false,
		fartPlayer = fartPlayer,
		stink = stink,
		nextFart = os.clock() + 20 + math.random() * 30,
	}
	setPose(pet, if sits then "Sit" else "Stand")
	table.insert(pets, pet)

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "PetSparkles"
	sparkles.Enabled = false
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 120, 170))
	sparkles.Size = NumberSequence.new(0.35, 0)
	sparkles.Lifetime = NumberRange.new(0.6, 1)
	sparkles.Speed = NumberRange.new(2, 4)
	sparkles.SpreadAngle = Vector2.new(40, 40)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.LightEmission = 0.6
	sparkles.Parent = head

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PetPrompt"
	prompt.ActionText = "Pet"
	prompt.ObjectText = kind.displayName
	prompt.Enabled = not kind.guard -- a guard dog only once it's made friends
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = kind.key
	prompt.GamepadKeyCode = kind.gamepadKey
	prompt.Parent = head
	pet.sparkles = sparkles
	pet.prompt = prompt

	prompt.Triggered:Connect(function(player)
		onPetted(pet, player)
	end)
end

local function update(dt: number)
	local now = os.clock()
	for _, pet in pets do
		if now < pet.busyUntil then
			continue
		end
		if pet.kind.guard and not pet.walking then
			guardUpdate(pet, now)
			continue
		end
		if pet.doorOpening then
			continue -- wait for the door
		end

		local target = pet.target
		if not (target and target.Parent) then
			pet.greeted = nil
		end
		if target or flat(pet.spot.Position - pet.model:GetPivot().Position).Magnitude > 0.2 then
			setPose(pet, "Stand")
		end
		local goal = if target and target.Parent then target.Position else pet.spot.Position
		local stopDistance = if target and target.Parent then pet.kind.stopDistance else 0.1

		-- Following a path: walk waypoint to waypoint until close to the goal.
		local waypoints = pet.waypoints
		if waypoints and flat(goal - pet.model:GetPivot().Position).Magnitude > stopDistance then
			local waypoint = waypoints[pet.waypointIndex]
			if waypoint then
				if walkTowards(pet, waypoint, 0, dt) then
					pet.waypointIndex += 1
				end
				continue
			end
			pet.waypoints = nil
			pet.pathGoal = nil -- ran out of path: ask for a new one
		end

		-- Something is in the way and there's no path yet: wait rather than
		-- walk through a wall.
		if not pet.clearLine and not pet.waypoints then
			continue
		end

		if target and target.Parent then
			-- Walk up to the player, then keep facing them.
			if walkTowards(pet, target.Position, pet.kind.stopDistance, dt) then
				face(pet, target.Position)
				if pet.kind.greets and pet.greeted ~= target then
					pet.greeted = target
					task.spawn(greet, pet)
				end
			end
		elseif walkTowards(pet, pet.spot.Position, 0.1, dt) then
			-- Back on its spot: settle into its original pose, sitting if it can.
			if pet.model:GetPivot() ~= pet.spot then
				pet.model:PivotTo(pet.spot)
			end
			setPose(pet, "Sit")
		end
	end
end

function PetSystem.Init()
	local cassmoor = workspace:FindFirstChild("Cassmoor")
	local greybox = cassmoor and cassmoor:FindFirstChild("Greybox")
	roadsFolder = greybox and greybox:FindFirstChild("Roads")
	if not roadsFolder then
		warn("[PetSystem] Workspace.Cassmoor.Greybox.Roads not found; pets won't know where the street is")
	end

	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute("PetKind") ~= nil then
			setUpPet(descendant)
		end
	end
	if #pets == 0 then
		return
	end

	task.spawn(function()
		while true do
			refreshGroundFilter()
			for _, pet in pets do
				plan(pet)
			end
			task.wait(CHECK_INTERVAL)
		end
	end)

	RunService.Heartbeat:Connect(update)
end

return PetSystem
