-- LairGiants: giant evil Santa and Rudolph wake up and hunt players.
-- Both sit huge in their lair (Models tagged "LairGiant", built in Studio, with a
-- GiantName attribute of "Santa" or "Rudolph"). When a player comes close they
-- wake up in a burst of red smoke, shrink to "hunting size" so they fit through
-- the tunnel and the door, and chase the nearest player:
--   * The lair door bursts open and stays locked open while they hunt (see
--     LairDoor.SetLocked), so nobody can shut them in.
--   * They are faster than a running player, so on foot you always get caught.
--     They can never catch a player riding a snowmobile (see Vehicles), which
--     is three times as fast as running and the only way to get away. The
--     bicycle is slower than they are, so they catch bike riders too.
--   * They follow players out along the dirt path and through the creepy forest,
--     but never past CHASE_END_Z, about a third of the way back along the path
--     towards town. Players who escape that far are safe, and the giants walk
--     back home.
--   * A player who gets caught fades to black and respawns (no damage shown).
--     Nobody can be caught while carrying the Pillow, and the giants don't chase
--     its carrier.
-- Back home they vanish in smoke and return to full size on their spots.
--
-- The Pillow (from the Elysian Fields, see Underworld) changes everything: when
-- its carrier comes into the lair, or near the giants while they hunt, they
-- forget about catching anyone and follow the Pillow instead ("Lured"). They
-- walk along the carrier's trail (LureSystem), keeping a little way behind,
-- hurrying to keep up with snowmobiles and puffing across portals, all the way
-- to the ritual site. Once they stand in the stone circle the magic of the
-- ritual turns them good and jolly ("Saved", see redeem): their red eyes,
-- fangs and spikes go, gold sparkles fall, and they stay at the ritual site,
-- bouncing happily, until Homecoming sends them home (Depart: they spin up into
-- the sky in sparkles and are gone). If the carrier loses the Pillow (leaves the game)
-- they go back to hunting, and vanish home if they're out past the forest.
--
-- The model's GiantState attribute (Home, Waking, Chasing, Returning, Lured,
-- Patrolling, Saved, Leaving, Gone) and its LastCatch attribute drive the
-- sounds and voice lines in GiantChase.client.luau.
-- While hunting, every part is welded to one anchored Root part and only the Root
-- and the leg joints move, so very little has to be sent to clients.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Catch = require(ServerScriptService.EnemyAI.Catch)
local Patrols = require(ServerScriptService.EnemyAI.Patrols)
local LairDoor = require(ServerScriptService.LairDoor)
local LureSystem = require(ServerScriptService.LureSystem)
local RitualSystem = require(ServerScriptService.RitualSystem)
local Story = require(ServerScriptService.Story)
local StoryTools = require(ServerScriptService.StoryTools)

local LairGiants = {}

local TAG = "LairGiant"

-- The lair (matches the map built in Studio)
local DOOR_Z = 3357 -- the door; inside the mountain is +Z
local LANDING_Z = 3342 -- the stone landing outside the door
local TUNNEL_MOUTH_Z = 3412 -- where the tunnel opens into the cavern
local TUNNEL_HALF_WIDTH = 2.5 -- how far off centre a giant can be in the tunnel
local CAVERN_HALF_WIDTH = 56
local CAVERN_BACK_Z = 3526
local LAIR_FLOOR_Y = 97.4

-- The chase
local CHASE_END_Z = 2610 -- the giants never chase further towards town than this
local FOREST_HALF_WIDTH = 240
local HUNT_HEIGHT = 23 -- studs tall while hunting (the door opening is 26 tall)
local GIVE_UP_TIME = 5 -- seconds with nobody to chase before walking home
local RETURN_TIME_LIMIT = 90 -- seconds; a giant still walking home after this vanishes home
local REWAKE_DELAY = 5 -- seconds back home before a giant can wake again
local CATCH_DISTANCE = 6
local CATCH_PAUSE = 3 -- seconds a giant stops (and laughs) after catching someone

-- Prowling the town at night (see the town patrol below)
local DEPART_TIME = 6.5 -- seconds the jolly giants take to rise out of sight when they go home
local DEPART_HEIGHT = 120 -- how high they rise before they're gone
local FIRST_PATROL_DELAY = 75 -- seconds after the black book is found before the first prowl
local PATROL_TIME = 150 -- seconds they prowl the streets before vanishing home
local PATROL_REST = 90 -- seconds at home between prowls
local PATROL_SPEED = 12 -- slower than a running player (16) while they just walk the streets
local TOWN_CHASE_SPEED = 0.85 -- of their lair chase speed: still faster than running
local SIGHT_RANGE = 90 -- they spot players this close, if nothing is in the way
local TOWN_GIVE_UP = 6 -- seconds without seeing (or reaching) anyone before going back to the patrol
local REPATH_TIME = 0.7

-- Following the Pillow
local LURE_DISTANCE = 100 -- hunting giants this close to the Pillow's carrier follow it instead
local LURE_WALK_SPEED = 15 -- studs a second when they've caught up
local LURE_MAX_SPEED = 75 -- when they've fallen far behind (snowmobiles go 48)
local SITE_RADIUS = 26 -- inside the stone circle
local SITE_WAIT = 25 -- seconds the first one waits at the site before the magic pulls the other in

local SETTINGS = {
	Santa = {
		wakeRadius = 72, -- studs from where he sits
		speed = 22, -- players run at 16 and snowmobiles go 48
		stride = 6, -- studs per step
		swing = math.rad(30), -- leg swing
		bob = 0.6,
		catchReach = 3, -- how far in front of his middle he grabs
		landingOffset = 8, -- he steps forward off the throne when he wakes
		lureGap = 18, -- how far behind the Pillow's carrier he follows
		siteSpot = Vector3.new(-690, 48, -1570), -- where he stands at the ritual site
	},
	Rudolph = {
		wakeRadius = 58,
		speed = 24,
		stride = 4.5,
		swing = math.rad(28),
		bob = 0.45,
		catchReach = 5,
		landingOffset = 0,
		lureGap = 32,
		siteSpot = Vector3.new(-690, 48, -1548),
	},
}

type Leg = { motor: Motor6D, baseC0: CFrame, phase: number }

type Giant = {
	name: string,
	model: Model,
	settings: typeof(SETTINGS.Santa),
	original: { [BasePart]: { cframe: CFrame, size: Vector3, canCollide: boolean, canQuery: boolean, canTouch: boolean } },
	originalPivot: CFrame,
	homeCenter: Vector3, -- middle of the giant where it sits, at floor level
	forward: Vector3, -- the way it faces at home
	homeSpot: Vector3, -- where it stands after waking, and walks back to
	state: string,
	root: BasePart?,
	legs: { Leg },
	joints: { Instance },
	position: Vector3, -- feet, on the ground
	facing: Vector3,
	walkPhase: number,
	swingAmount: number,
	lostSince: number?,
	returnStarted: number,
	pauseUntil: number,
	homeSince: number,
	trailIndex: number, -- the next point on the Pillow's trail to walk to
	trailGeneration: number,
	atSiteSince: number?,
	-- prowling the town
	inTown: boolean,
	routeIndex: number,
	patrolStarted: number,
	target: Player?,
	lastSeenAt: number,
	lastSeenPosition: Vector3?,
	reachableAt: number,
	path: { Vector3 }?,
	pathIndex: number,
	pathBusy: boolean,
	nextPathAt: number,
	nextLookAt: number,
}

local giants: { Giant } = {}
local random = Random.new()

---------------------------------------------------------------------------
-- Where things are
---------------------------------------------------------------------------

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- x of the middle of the winding dirt path at a given z (matches the path built in Studio)
local function pathX(z: number): number
	local wiggle = 14 * math.sin((z - 2120) / 30) * smoothstep(2116, 2135, z) * (1 - smoothstep(2260, 2320, z))
	local amplitude = 125 * smoothstep(2250, 2360, z) * (1 - smoothstep(3210, 3320, z))
	local x = wiggle + amplitude * (math.sin((z - 2260) / 80) + 0.25 * math.sin((z - 2260) / 31 + 0.7))
	return math.clamp(x, -160, 160)
end

local function region(position: Vector3): string
	if position.Z >= TUNNEL_MOUTH_Z then
		return "Lair"
	elseif position.Z >= LANDING_Z then
		return "Tunnel"
	end
	return "Outside"
end

-- Can a giant hunt a player standing here?
local function isHuntable(position: Vector3): boolean
	if position.Z >= LANDING_Z then
		return math.abs(position.X) < CAVERN_HALF_WIDTH + 10 and position.Z < CAVERN_BACK_Z + 20 and position.Y < 166
	end
	return position.Z >= CHASE_END_Z and math.abs(position.X) <= FOREST_HALF_WIDTH
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundHeight(position: Vector3, currentY: number): number
	if position.Z >= LANDING_Z + 6 then
		return LAIR_FLOOR_Y
	end
	local result = workspace:Raycast(Vector3.new(position.X, currentY + 12, position.Z), Vector3.new(0, -40, 0), groundParams)
	return if result then result.Position.Y else currentY
end

local function updateGroundFilter()
	local ignore: { Instance } = {}
	for _, giant in giants do
		table.insert(ignore, giant.model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local greybox = workspace:FindFirstChild("Cassmoor") and workspace.Cassmoor:FindFirstChild("Greybox")
	local forest = greybox and greybox:FindFirstChild("Lair_Forest")
	if forest then
		for _, name in { "Trees", "Owls", "Warning_Signs" } do
			local folder = forest:FindFirstChild(name)
			if folder then
				table.insert(ignore, folder)
			end
		end
	end
	local lair = greybox and greybox:FindFirstChild("Evil_Lair")
	local door = lair and lair:FindFirstChild("Secret_Door")
	if door then
		table.insert(ignore, door)
	end
	groundParams.FilterDescendantsInstances = ignore
end

-- The next point to head for on the way to goal: through the cavern, the
-- tunnel and the door, then along the dirt path (or straight at a close target).
local function nextWaypoint(position: Vector3, goal: Vector3): Vector3
	local from, to = region(position), region(goal)
	if from == "Lair" then
		if to == "Lair" then
			return goal
		elseif math.abs(position.X) > TUNNEL_HALF_WIDTH + 1 then
			return Vector3.new(0, 0, TUNNEL_MOUTH_Z + 6) -- line up with the tunnel first
		end
		return Vector3.new(0, 0, TUNNEL_MOUTH_Z - 10)
	elseif from == "Tunnel" then
		if to == "Lair" then
			return Vector3.new(0, 0, TUNNEL_MOUTH_Z + 10)
		elseif to == "Tunnel" then
			return Vector3.new(0, 0, goal.Z)
		end
		return Vector3.new(0, 0, LANDING_Z - 12)
	end

	-- outside
	if to ~= "Outside" then
		if position.Z > LANDING_Z - 50 and math.abs(position.X) < 30 then
			return Vector3.new(0, 0, DOOR_Z + 10)
		end
		local z = position.Z + 14
		return Vector3.new(pathX(z), 0, z)
	end
	local flat = (goal - position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 70 or math.abs(goal.X - pathX(goal.Z)) > 45 then
		return goal -- close, or off in the trees: straight at them
	end
	local z = position.Z + math.sign(goal.Z - position.Z) * 14
	return Vector3.new(pathX(z), 0, z)
end

---------------------------------------------------------------------------
-- Changing shape: full size and sitting at home <-> hunting size and walking
---------------------------------------------------------------------------

local function remember(giant: Giant)
	for _, part in giant.model:GetDescendants() do
		if part:IsA("BasePart") then
			giant.original[part] = {
				cframe = part.CFrame,
				size = part.Size,
				canCollide = part.CanCollide,
				canQuery = part.CanQuery,
				canTouch = part.CanTouch,
			}
		end
	end
	giant.originalPivot = giant.model:GetPivot()
end

local function namedParts(model: Model, name: string): { BasePart }
	local found = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name == name then
			table.insert(found, child)
		end
	end
	return found
end

local function addHip(part: BasePart, localPosition: Vector3)
	local hip = Instance.new("Attachment")
	hip.Name = "GiantHip"
	hip.Position = localPosition
	hip.Parent = part
end

-- Santa sits on his throne, so his legs have to be stood up: each thigh swings
-- down from the hip and the shin and boot move underneath it.
local function standSantaUp(giant: Giant): { [BasePart]: { BasePart } }
	local model = giant.model
	local torso = model:FindFirstChild("Torso") :: BasePart
	local lowerLegs: { [BasePart]: { BasePart } } = {}
	for _, thigh in namedParts(model, "Thigh") do
		local side = math.sign(thigh.Position.X - torso.Position.X)
		local function sameSide(name: string): BasePart?
			for _, part in namedParts(model, name) do
				if math.sign(part.Position.X - torso.Position.X) == side then
					return part
				end
			end
			return nil
		end
		local shin, boot, cuff = sameSide("Shin"), sameSide("Boot"), sameSide("Boot_Cuff")
		local length, thickness = thigh.Size.Z, thigh.Size.Y
		local hip = Vector3.new(thigh.Position.X, thigh.Position.Y, thigh.Position.Z + length / 2 - thickness / 2)
		thigh.CFrame = CFrame.new(hip - Vector3.new(0, length / 2 - thickness / 2, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		addHip(thigh, Vector3.new(0, 0, -(length / 2 - thickness / 2)))
		lowerLegs[thigh] = {}
		if shin then
			local knee = hip - Vector3.new(0, length - thickness / 2, 0)
			local newShin = Vector3.new(hip.X, knee.Y + 1.5 - shin.Size.Y / 2, hip.Z)
			local offset = newShin - shin.Position
			for _, part in { shin, boot, cuff } do
				if part then
					part.CFrame += offset
					table.insert(lowerLegs[thigh], part)
				end
			end
		end
	end
	return lowerLegs
end

-- Rudolph already stands: each Leg swings from its top, with its Hoof.
local function findRudolphLegs(giant: Giant): { [BasePart]: { BasePart } }
	local legs: { [BasePart]: { BasePart } } = {}
	local hooves = namedParts(giant.model, "Hoof")
	for _, leg in namedParts(giant.model, "Leg") do
		addHip(leg, Vector3.new(0, leg.Size.Y / 2 - leg.Size.X / 2, 0))
		legs[leg] = {}
		local nearest, nearestDistance = nil, math.huge
		for _, hoof in hooves do
			local distance = ((hoof.Position - leg.Position) * Vector3.new(1, 0, 1)).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = hoof, distance
			end
		end
		if nearest then
			table.insert(legs[leg], nearest)
		end
	end
	return legs
end

local function weld(part0: BasePart, part1: BasePart, joints: { Instance })
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Name = "GiantJoint"
	weldConstraint.Part0 = part0
	weldConstraint.Part1 = part1
	weldConstraint.Parent = part1
	table.insert(joints, weldConstraint)
end

local function becomeHunter(giant: Giant)
	local model = giant.model
	local legParts = if giant.name == "Santa" then standSantaUp(giant) else findRudolphLegs(giant)

	-- shrink around the point between its feet, so it stays standing on the floor
	local boxCFrame, boxSize = model:GetBoundingBox()
	local feet = Vector3.new(giant.homeCenter.X, boxCFrame.Position.Y - boxSize.Y / 2, giant.homeCenter.Z)
	model.WorldPivot = CFrame.lookAt(feet, feet + giant.forward)
	model:ScaleTo(HUNT_HEIGHT / boxSize.Y)

	local root = Instance.new("Part")
	root.Name = "GiantRoot"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = model.WorldPivot
	root.Parent = model
	model.PrimaryPart = root
	giant.root = root

	local joints: { Instance } = {}
	local isLowerLeg: { [BasePart]: boolean } = {}
	for _, lower in legParts do
		for _, part in lower do
			isLowerLeg[part] = true
		end
	end
	local rootRotation = root.CFrame.Rotation
	giant.legs = {}
	for legPart, lower in legParts do
		local hip = legPart:FindFirstChild("GiantHip") :: Attachment
		local hipCFrame = CFrame.new(hip.WorldPosition) * rootRotation
		local motor = Instance.new("Motor6D")
		motor.Name = "GiantJoint"
		motor.Part0 = root
		motor.Part1 = legPart
		motor.C0 = root.CFrame:ToObjectSpace(hipCFrame)
		motor.C1 = legPart.CFrame:ToObjectSpace(hipCFrame)
		motor.Parent = legPart
		table.insert(joints, motor)
		for _, part in lower do
			weld(legPart, part, joints)
		end
		-- Santa's legs swing left/right in turn; Rudolph's in diagonal pairs
		local localHip = root.CFrame:PointToObjectSpace(hip.WorldPosition)
		local left = localHip.X < 0
		local front = localHip.Z < 0
		local phase = if giant.name == "Santa" then (if left then 0 else math.pi) else (if left == front then 0 else math.pi)
		table.insert(giant.legs, { motor = motor, baseC0 = motor.C0, phase = phase })
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if not legParts[part] and not isLowerLeg[part] then
				weld(root, part, joints)
			end
			part.Anchored = false
		end
	end
	giant.joints = joints

	local start = feet + giant.forward * giant.settings.landingOffset
	giant.position = Vector3.new(start.X, LAIR_FLOOR_Y, start.Z)
	giant.facing = giant.forward
	giant.homeSpot = giant.position
	giant.walkPhase = 0
	giant.swingAmount = 0
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing)
end

local function goHome(giant: Giant)
	local model = giant.model
	for _, joint in giant.joints do
		joint:Destroy()
	end
	giant.joints = {}
	giant.legs = {}
	for _, hip in model:GetDescendants() do
		if hip:IsA("Attachment") and hip.Name == "GiantHip" then
			hip:Destroy()
		end
	end
	if giant.root then
		giant.root:Destroy()
		giant.root = nil
	end
	for part in giant.original do
		part.Anchored = true
	end
	model:ScaleTo(1)
	for part, saved in giant.original do
		part.Size = saved.size
		part.CFrame = saved.cframe
		part.CanCollide = saved.canCollide
		part.CanQuery = saved.canQuery
		part.CanTouch = saved.canTouch
	end
	model.WorldPivot = giant.originalPivot
end

-- A burst of dark red smoke that hides the giant changing size.
local function puffOfSmoke(position: Vector3, size: number)
	local holder = Instance.new("Part")
	holder.Name = "GiantSmoke"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(size, size, size)
	holder.Position = position

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 10, 10), Color3.fromRGB(20, 0, 0))
	smoke.LightEmission = 0.3
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(1, size * 0.7) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.5, 2.5)
	smoke.Rate = 120
	smoke.Speed = NumberRange.new(4, 12)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 2
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Shape = Enum.ParticleEmitterShape.Box
	smoke.Parent = holder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 40, 20)
	flash.Range = size * 1.5
	flash.Brightness = 4
	flash.Parent = holder

	holder.Parent = workspace
	task.delay(0.9, function()
		smoke.Enabled = false
		flash.Enabled = false
	end)
	task.delay(4, function()
		holder:Destroy()
	end)
end

local function setState(giant: Giant, state: string)
	giant.state = state
	giant.model:SetAttribute("GiantState", state)
end

local startLure: (giant: Giant) -> ()

local function wake(giant: Giant, lured: boolean?)
	if giant.state ~= "Home" then
		return
	end
	setState(giant, "Waking")
	LairDoor.SetLocked(true) -- the door bursts open and nobody can shut it
	local boxCFrame, boxSize = giant.model:GetBoundingBox()
	puffOfSmoke(boxCFrame.Position, math.max(boxSize.X, boxSize.Z) * 1.2)
	task.wait(0.7) -- the smoke has covered it
	becomeHunter(giant)
	giant.lostSince = nil
	giant.pauseUntil = os.clock() + 1.2 -- a moment to glare before charging
	if lured and LureSystem.HolderRoot() then
		startLure(giant)
	else
		setState(giant, "Chasing")
	end
end

local function vanishHome(giant: Giant)
	setState(giant, "Waking")
	if giant.root then
		puffOfSmoke(giant.root.Position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT * 1.1)
	end
	task.wait(0.6)
	goHome(giant)
	giant.inTown = false
	giant.path = nil
	giant.target = nil
	giant.homeSince = os.clock()
	setState(giant, "Home")
	for _, other in giants do
		if other.state ~= "Home" then
			return
		end
	end
	LairDoor.SetLocked(false) -- both are home: the door can be shut again
end

local function startReturning(giant: Giant)
	setState(giant, "Returning")
	giant.returnStarted = os.clock()
	giant.lostSince = nil
end

---------------------------------------------------------------------------
-- Hunting
---------------------------------------------------------------------------

local function characterRoot(player: Player): BasePart?
	return Catch.Root(player)
end

-- The player to chase: the closest one.
local function pickTarget(giant: Giant): (Player?, Vector3?)
	local best, bestPosition, bestScore = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = characterRoot(player)
		if root and isHuntable(root.Position) and not StoryTools.Has(player, "Pillow") then
			local score = ((root.Position - giant.position) * Vector3.new(1, 0, 1)).Magnitude
			if score < bestScore then
				best, bestPosition, bestScore = player, root.Position, score
			end
		end
	end
	return best, bestPosition
end

-- Players riding a snowmobile can never be caught.
local isOnSnowmobile = Catch.OnSnowmobile

local function catchPlayer(giant: Giant, player: Player)
	if Catch.Player(player, giant.name) then
		giant.model:SetAttribute("LastCatch", workspace:GetServerTimeNow())
		giant.pauseUntil = os.clock() + CATCH_PAUSE
	end
end

local function animateLegs(giant: Giant, moved: number, dt: number)
	local settings = giant.settings
	local walking = moved > 0.01
	giant.swingAmount += ((if walking then 1 else 0) - giant.swingAmount) * math.min(dt * 6, 1)
	giant.walkPhase += moved / settings.stride * math.pi
	for _, leg in giant.legs do
		local angle = math.sin(giant.walkPhase + leg.phase) * settings.swing * giant.swingAmount
		leg.motor.C0 = leg.baseC0 * CFrame.Angles(angle, 0, 0)
	end
end

local function step(giant: Giant, dt: number, now: number)
	local root = giant.root
	if not root then
		return
	end
	local settings = giant.settings
	local goal: Vector3? = nil

	-- left far from the forest after following the Pillow: back home by magic
	if not isHuntable(giant.position) and giant.state ~= "Waking" then
		task.spawn(vanishHome, giant)
		return
	end

	if giant.state == "Chasing" then
		local target, targetPosition = pickTarget(giant)
		if target and targetPosition then
			goal = targetPosition
			giant.lostSince = nil
		else
			giant.lostSince = giant.lostSince or now
			if now - giant.lostSince > GIVE_UP_TIME then
				startReturning(giant)
				return
			end
		end
	elseif giant.state == "Returning" then
		goal = giant.homeSpot
		local _, targetPosition = pickTarget(giant)
		if targetPosition and (targetPosition - giant.position).Magnitude < 50 then
			setState(giant, "Chasing") -- someone came too close on the way home
		elseif now - giant.returnStarted > RETURN_TIME_LIMIT then
			task.spawn(vanishHome, giant)
			return
		elseif ((giant.homeSpot - giant.position) * Vector3.new(1, 0, 1)).Magnitude < 2 then
			task.spawn(vanishHome, giant) -- back on its spot
			return
		end
	end

	local position = giant.position
	local moved = 0
	if goal and now >= giant.pauseUntil then
		local waypoint = nextWaypoint(position, goal)
		local toWaypoint = (waypoint - position) * Vector3.new(1, 0, 1)
		local distance = toWaypoint.Magnitude
		if distance > 0.5 then
			local direction = toWaypoint.Unit
			local newPosition = position + direction * math.min(settings.speed * dt, distance)

			-- stay inside the tunnel and the cavern
			if newPosition.Z >= LANDING_Z + 4 and newPosition.Z < TUNNEL_MOUTH_Z then
				local x = math.clamp(newPosition.X, -TUNNEL_HALF_WIDTH, TUNNEL_HALF_WIDTH)
				newPosition = Vector3.new(position.X + (x - position.X) * math.min(dt * 8, 1), newPosition.Y, newPosition.Z)
			elseif newPosition.Z >= TUNNEL_MOUTH_Z then
				newPosition = Vector3.new(
					math.clamp(newPosition.X, -CAVERN_HALF_WIDTH, CAVERN_HALF_WIDTH),
					newPosition.Y,
					math.min(newPosition.Z, CAVERN_BACK_Z)
				)
			end
			-- never past the edge of the creepy forest
			newPosition = Vector3.new(
				math.clamp(newPosition.X, -FOREST_HALF_WIDTH, FOREST_HALF_WIDTH),
				newPosition.Y,
				math.max(newPosition.Z, CHASE_END_Z)
			)

			moved = ((newPosition - position) * Vector3.new(1, 0, 1)).Magnitude
			position = newPosition
			if moved > 0.01 then
				local turn = math.min(dt * 5, 1)
				giant.facing = (giant.facing + (direction - giant.facing) * turn) * Vector3.new(1, 0, 1)
				if giant.facing.Magnitude < 0.01 then
					giant.facing = direction
				end
				giant.facing = giant.facing.Unit
			end
		end
	end

	-- keep Santa and Rudolph from walking through each other
	for _, other in giants do
		if other ~= giant and other.root then
			local apart = (position - other.position) * Vector3.new(1, 0, 1)
			if apart.Magnitude < 9 and apart.Magnitude > 0.01 then
				position += apart.Unit * (9 - apart.Magnitude) * math.min(dt * 4, 1)
			end
		end
	end

	local groundY = groundHeight(position, giant.position.Y)
	local y = giant.position.Y + (groundY - giant.position.Y) * math.min(dt * 10, 1)
	giant.position = Vector3.new(position.X, y, position.Z)

	animateLegs(giant, moved, dt)
	local bob = math.abs(math.cos(giant.walkPhase)) * settings.bob * giant.swingAmount
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing) + Vector3.new(0, bob, 0)

	-- grab anyone within reach
	if now >= giant.pauseUntil then
		local hands = giant.position + giant.facing * settings.catchReach
		for _, player in Players:GetPlayers() do
			local playerRoot = characterRoot(player)
			if playerRoot and not isOnSnowmobile(player) and not StoryTools.Has(player, "Pillow") then
				local offset = playerRoot.Position - hands
				if (offset * Vector3.new(1, 0, 1)).Magnitude < CATCH_DISTANCE and math.abs(offset.Y) < HUNT_HEIGHT then
					catchPlayer(giant, player)
					break
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Following the Pillow
---------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end

-- Picks up the trail at the point nearest the giant.
local function findPlaceOnTrail(giant: Giant)
	local last = LureSystem.LastIndex()
	local best, bestDistance = last, math.huge
	for i = last, math.max(1, last - 600), -1 do
		local point = LureSystem.Point(i)
		if point then
			local distance = (point.position - giant.position).Magnitude
			if distance < bestDistance then
				best, bestDistance = i, distance
			end
		end
	end
	giant.trailIndex = math.max(best, 1)
	giant.trailGeneration = LureSystem.Generation()
end

startLure = function(giant: Giant)
	giant.lostSince = nil
	giant.atSiteSince = nil
	findPlaceOnTrail(giant)
	setState(giant, "Lured")
end

local function atSite(position: Vector3): boolean
	return flat(position - RitualSystem.CENTER).Magnitude < SITE_RADIUS
end

-- Moves the giant along the Pillow's trail, a little way behind its carrier.
local function stepLured(giant: Giant, dt: number, now: number)
	local root = giant.root
	local holderRoot = LureSystem.HolderRoot()
	if not root then
		return
	end
	if not holderRoot then
		-- the Pillow is gone: back to hunting (or home by magic, if far away)
		setState(giant, "Chasing")
		giant.lostSince = now
		return
	end
	if giant.trailGeneration ~= LureSystem.Generation() then
		findPlaceOnTrail(giant)
	end
	local settings = giant.settings
	local position = giant.position
	local moved = 0
	local targetY = position.Y

	if atSite(position) or giant.atSiteSince then
		-- in the stone circle: walk to its spot and wait for the magic
		giant.atSiteSince = giant.atSiteSince or now
		local spot = Vector3.new(settings.siteSpot.X, RitualSystem.CENTER.Y, settings.siteSpot.Z)
		local toSpot = flat(spot - position)
		if toSpot.Magnitude > 0.5 then
			local stepLength = math.min(LURE_WALK_SPEED * dt, toSpot.Magnitude)
			position += toSpot.Unit * stepLength
			moved = stepLength
			giant.facing = (giant.facing + (toSpot.Unit - giant.facing) * math.min(dt * 5, 1)).Unit
		else
			local toMiddle = flat(RitualSystem.CENTER - position - Vector3.new(14, 0, 0))
			if toMiddle.Magnitude > 0.1 then
				giant.facing = (giant.facing + (toMiddle.Unit - giant.facing) * math.min(dt * 3, 1)).Unit
			end
		end
		targetY = RitualSystem.CENTER.Y
	else
		-- how far along the trail the carrier is
		local behind = LureSystem.LengthFrom(giant.trailIndex)
		local nextPoint = LureSystem.Point(giant.trailIndex)
		if nextPoint then
			behind += (nextPoint.position - position).Magnitude
		end
		-- once the carrier is in the stone circle, follow them right in
		local gap = if atSite(holderRoot.Position) then 0 else settings.lureGap
		local extra = behind - gap
		if extra > 0 then
			local speed = math.clamp(LURE_WALK_SPEED + extra * 0.8, LURE_WALK_SPEED, LURE_MAX_SPEED)
			local budget = math.min(speed * dt, extra)
			while budget > 0.01 do
				local point = LureSystem.Point(giant.trailIndex)
				if not point then
					break
				end
				if point.jump then
					-- the carrier jumped (a portal): puff across
					puffOfSmoke(position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT)
					position = point.position
					puffOfSmoke(position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT)
					giant.position = position
					giant.trailIndex += 1
					break
				end
				local toPoint = point.position - position
				local distance = flat(toPoint).Magnitude
				if distance <= budget then
					position = Vector3.new(point.position.X, position.Y, point.position.Z)
					budget -= distance
					moved += distance
					targetY = point.position.Y
					if giant.trailIndex >= LureSystem.LastIndex() then
						break
					end
					giant.trailIndex += 1
				else
					local direction = flat(toPoint).Unit
					position += direction * budget
					moved += budget
					budget = 0
					targetY = point.position.Y
				end
			end
		end
		local look = flat((LureSystem.Point(giant.trailIndex) or { position = holderRoot.Position }).position - position)
		if moved < 0.01 then
			look = flat(holderRoot.Position - position)
		end
		if look.Magnitude > 0.1 then
			giant.facing = (giant.facing + (look.Unit - giant.facing) * math.min(dt * 5, 1))
			giant.facing = if giant.facing.Magnitude > 0.01 then giant.facing.Unit else look.Unit
		end
	end

	-- keep Santa and Rudolph from walking through each other
	for _, other in giants do
		if other ~= giant and other.root then
			local apart = flat(position - other.position)
			if apart.Magnitude < 9 and apart.Magnitude > 0.01 then
				position += apart.Unit * (9 - apart.Magnitude) * math.min(dt * 4, 1)
			end
		end
	end

	local y = position.Y + (targetY - position.Y) * math.min(dt * 8, 1)
	giant.position = Vector3.new(position.X, y, position.Z)
	animateLegs(giant, moved, dt)
	local bob = math.abs(math.cos(giant.walkPhase)) * settings.bob * giant.swingAmount
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing) + Vector3.new(0, bob, 0)
end

---------------------------------------------------------------------------
-- Saved: good and jolly again
---------------------------------------------------------------------------

local saved = false

local FRIENDLY_EYE = Color3.fromRGB(25, 25, 35)
local SMILE = Color3.fromRGB(205, 95, 105)
local WARM = Color3.fromRGB(255, 220, 150)

local function makeJolly(giant: Giant)
	for _, part in giant.model:GetDescendants() do
		if part:IsA("BasePart") then
			local name = part.Name
			if name == "Eye" then
				part.Material = Enum.Material.SmoothPlastic
				part.Color = FRIENDLY_EYE
			elseif name == "Fang" or name == "Collar_Spike" or name == "Cane_Spike" then
				part.Transparency = 1
			elseif name == "Mouth" then
				part.Color = SMILE
			elseif name == "Brow" then
				part.Color = Color3.fromRGB(70, 45, 30)
			elseif name == "Collar" then
				part.Color = Color3.fromRGB(190, 20, 30)
				part.Material = Enum.Material.Fabric
			end
		elseif part:IsA("PointLight") then
			part.Color = WARM
		end
	end
	local body = giant.model:FindFirstChild(if giant.name == "Santa" then "Torso" else "Body")
	if body and body:IsA("BasePart") then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "JollySparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 255, 255))
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(1.5, 2.5)
		sparkles.Rate = 25
		sparkles.Speed = NumberRange.new(2, 5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Acceleration = Vector3.new(0, -3, 0)
		sparkles.Shape = Enum.ParticleEmitterShape.Box
		sparkles.Parent = body
	end
	local nose = giant.model:FindFirstChild("Nose")
	if giant.name == "Rudolph" and nose and nose:IsA("BasePart") then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 60, 50)
		glow.Range = 24
		glow.Brightness = 3
		glow.Parent = nose
	end
end

-- Brings a giant that isn't at the site there by magic (hunting size, on its spot).
local function pullToSite(giant: Giant)
	if not giant.root then
		becomeHunter(giant) -- still sitting at home (redeem has already marked it "Saving")
	end
	if giant.root then
		puffOfSmoke(giant.position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT)
	end
	giant.position = Vector3.new(giant.settings.siteSpot.X, RitualSystem.CENTER.Y, giant.settings.siteSpot.Z)
	giant.facing = Vector3.new(-1, 0, 0)
	if giant.root then
		giant.root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing)
	end
	puffOfSmoke(giant.position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT)
end

local function redeem()
	if saved then
		return
	end
	saved = true
	for _, giant in giants do
		setState(giant, "Saving")
	end
	Story.Caption(nil, "The ritual circle blazes with light...", 4, Color3.fromRGB(255, 225, 140))
	RitualSystem.Flare(Color3.fromRGB(255, 220, 120), 6, true)
	for _, giant in giants do
		if not (giant.root and atSite(giant.position)) then
			pullToSite(giant)
		end
	end
	task.wait(2.5)
	Story.Flash(nil, Color3.fromRGB(255, 250, 225), 2.5)
	task.wait(0.4)
	for _, giant in giants do
		makeJolly(giant)
		setState(giant, "Saved")
	end
	RitualSystem.Flare(Color3.fromRGB(255, 200, 90), 2, true)
	LairDoor.SetLocked(false)
	workspace:SetAttribute("ChristmasSaved", true)
	task.wait(1.5)
	Story.Caption(nil, "Santa and Rudolph are good and jolly again! Christmas in Cassmoor is saved!", 10, Color3.fromRGB(255, 225, 120))
end

-- Happy bouncing on the spot, turning to whoever is closest.
local function stepSaved(giant: Giant, dt: number, now: number)
	local root = giant.root
	if not root then
		return
	end
	local closest, closestDistance = nil, 80
	for _, player in Players:GetPlayers() do
		local playerRoot = characterRoot(player)
		if playerRoot then
			local distance = flat(playerRoot.Position - giant.position).Magnitude
			if distance < closestDistance then
				closest, closestDistance = playerRoot, distance
			end
		end
	end
	if closest then
		local look = flat(closest.Position - giant.position)
		if look.Magnitude > 0.1 then
			giant.facing = (giant.facing + (look.Unit - giant.facing) * math.min(dt * 2, 1)).Unit
		end
	end
	-- a little dance: legs swing and the whole giant hops
	giant.swingAmount = 0.6
	giant.walkPhase += dt * 5
	for _, leg in giant.legs do
		local angle = math.sin(giant.walkPhase + leg.phase) * giant.settings.swing * 0.6
		leg.motor.C0 = leg.baseC0 * CFrame.Angles(angle, 0, 0)
	end
	local hop = math.abs(math.sin(now * (if giant.name == "Santa" then 2.6 else 3.2))) * 1.2
	local sway = math.sin(now * 1.3) * 0.08
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing) * CFrame.Angles(0, 0, sway) + Vector3.new(0, hop, 0)
end

-- Every so often: do the hunting giants smell the Pillow? Are both at the site?
local function checkLure(now: number)
	if saved then
		return
	end
	local holderRoot = LureSystem.HolderRoot()
	if holderRoot then
		for _, giant in giants do
			local hunting = giant.state == "Chasing" or giant.state == "Returning" or giant.state == "Patrolling"
			if hunting and flat(holderRoot.Position - giant.position).Magnitude < LURE_DISTANCE then
				startLure(giant)
			end
		end
	end
	local waiting, firstArrival = 0, math.huge
	for _, giant in giants do
		if giant.state == "Lured" and giant.atSiteSince then
			waiting += 1
			firstArrival = math.min(firstArrival, giant.atSiteSince)
		end
	end
	if waiting > 0 and (waiting == #giants or now - firstArrival > SITE_WAIT) then
		task.spawn(redeem)
	end
end

-- Wake both giants when a player comes close to either of them at home.
local function checkForIntruders(now: number)
	-- They sleep through everything until the black book has been found.
	if not workspace:GetAttribute("NightmareStarted") then
		return
	end
	for _, giant in giants do
		if giant.state == "Home" and now - giant.homeSince > REWAKE_DELAY then
			for _, player in Players:GetPlayers() do
				local root = characterRoot(player)
				if root and region(root.Position) == "Lair" then
					local distance = ((root.Position - giant.homeCenter) * Vector3.new(1, 0, 1)).Magnitude
					if distance < giant.settings.wakeRadius then
						local holderRoot = LureSystem.HolderRoot()
						local lured = holderRoot ~= nil and region(holderRoot.Position) ~= "Outside"
						for index, other in giants do
							if other.state == "Home" then
								task.delay((index - 1) * 0.8, wake, other, lured)
							end
						end
						return
					end
				end
			end
		end
	end
end


---------------------------------------------------------------------------
-- Prowling the town at night
---------------------------------------------------------------------------
-- Once the black book has been found (NightmareStarted) and until Christmas is
-- saved, Santa and Rudolph leave the lair every few minutes when nobody is
-- near it: they vanish in red smoke and appear somewhere on their routes in
-- town (EnemyAI/Patrols), then walk the streets ("Patrolling", slower than a
-- running player). Anyone they can see within SIGHT_RANGE gets chased
-- ("Chasing", faster than running), with PathfindingService finding the way
-- round buildings for a giant too big for doors, so the houses are safe. After
-- TOWN_GIVE_UP seconds without seeing or reaching anyone they go back to the
-- patrol, and after PATROL_TIME they vanish home. The Pillow still lures them.

local townPath = PathfindingService:CreatePath({
	AgentRadius = 4,
	AgentHeight = 12,
	AgentCanJump = false,
	AgentCanClimb = false,
	WaypointSpacing = 10,
	Costs = { Water = math.huge },
})

local townGroundParams = RaycastParams.new()
townGroundParams.FilterType = Enum.RaycastFilterType.Exclude
townGroundParams.RespectCanCollide = true

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude

local function updateTownFilters()
	local ignore: { Instance } = {}
	for _, giant in giants do
		table.insert(ignore, giant.model)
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
	townGroundParams.FilterDescendantsInstances = ignore
	sightParams.FilterDescendantsInstances = ignore
end

-- The ground under a point in town (from just above it, so tree tops and
-- roofs overhead don't count).
local function townGround(position: Vector3, fromHeight: number?): number?
	local start = position + Vector3.new(0, fromHeight or 4, 0)
	local result = workspace:Raycast(start, Vector3.new(0, -((fromHeight or 4) + 30), 0), townGroundParams)
	return result and result.Position.Y
end

-- The closest player a prowling giant can see.
local function spot(giant: Giant): (Player?, BasePart?)
	local eye = giant.position + Vector3.new(0, HUNT_HEIGHT * 0.85, 0)
	local best, bestRoot, bestDistance = nil, nil, SIGHT_RANGE
	for _, player in Players:GetPlayers() do
		local root = characterRoot(player)
		if root and Catch.CanCatch(player) then
			local distance = (root.Position - giant.position).Magnitude
			if distance < bestDistance then
				local head = player.Character and player.Character:FindFirstChild("Head")
				local look = (if head and head:IsA("BasePart") then head.Position else root.Position) - eye
				if not workspace:Raycast(eye, look, sightParams) then
					best, bestRoot, bestDistance = player, root, distance
				end
			end
		end
	end
	return best, bestRoot
end

local function computePath(giant: Giant, goal: Vector3)
	giant.pathBusy = true
	task.spawn(function()
		local ok = pcall(function()
			townPath:ComputeAsync(giant.position + Vector3.new(0, 2, 0), goal)
		end)
		giant.pathBusy = false
		if not giant.inTown or giant.state ~= "Chasing" then
			return
		end
		if ok and townPath.Status == Enum.PathStatus.Success then
			local points = {}
			for _, waypoint in townPath:GetWaypoints() do
				table.insert(points, waypoint.Position)
			end
			giant.path = points
			giant.pathIndex = math.min(2, #points)
			giant.reachableAt = os.clock()
		else
			giant.path = nil -- can't get there (indoors, over water): wait and glare
		end
	end)
end

-- Walks the giant towards a point, following the ground; returns how far it went.
local function walkTowards(giant: Giant, point: Vector3, speed: number, dt: number): number
	local toPoint = flat(point - giant.position)
	local distance = toPoint.Magnitude
	if distance < 0.3 then
		return 0
	end
	local direction = toPoint.Unit
	local stepLength = math.min(speed * dt, distance)
	local position = giant.position + direction * stepLength
	giant.facing = flat(giant.facing + (direction - giant.facing) * math.min(dt * 5, 1))
	giant.facing = if giant.facing.Magnitude > 0.01 then giant.facing.Unit else direction
	local groundY = townGround(position) or position.Y
	position = Vector3.new(position.X, giant.position.Y + (groundY - giant.position.Y) * math.min(dt * 10, 1), position.Z)
	giant.position = position
	return stepLength
end

local function startPatrol(giant: Giant)
	if giant.state ~= "Home" then
		return
	end
	local route = Patrols[giant.name]
	if not route or #route == 0 then
		return
	end
	setState(giant, "Waking")
	local boxCFrame, boxSize = giant.model:GetBoundingBox()
	puffOfSmoke(boxCFrame.Position, math.max(boxSize.X, boxSize.Z) * 1.2)
	task.wait(0.7)
	becomeHunter(giant)
	updateTownFilters()
	giant.routeIndex = random:NextInteger(1, #route)
	local start = route[giant.routeIndex]
	local groundY = townGround(start, 60) or 0
	giant.position = Vector3.new(start.X, groundY, start.Z)
	local nextPoint = route[giant.routeIndex % #route + 1]
	giant.facing = flat(nextPoint - start).Magnitude > 0.1 and flat(nextPoint - start).Unit or Vector3.new(0, 0, -1)
	giant.inTown = true
	giant.patrolStarted = os.clock()
	giant.target = nil
	giant.path = nil
	giant.pauseUntil = os.clock() + 1.5
	if giant.root then
		giant.root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing)
	end
	puffOfSmoke(giant.position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT * 1.1)
	setState(giant, "Patrolling")
	for _, player in Players:GetPlayers() do
		local root = characterRoot(player)
		if root and flat(root.Position - giant.position).Magnitude < 300 then
			Story.Caption(player, "The ground shakes... " .. giant.name .. " is prowling the streets!", 5, Color3.fromRGB(255, 90, 80))
		end
	end
end

local function backToPatrol(giant: Giant, now: number)
	local route = Patrols[giant.name]
	giant.target = nil
	giant.path = nil
	if not route or #route == 0 then
		task.spawn(vanishHome, giant)
		return
	end
	giant.routeIndex = Patrols.Nearest(route, giant.position)
	if flat(route[giant.routeIndex] - giant.position).Magnitude > 220 or now - giant.patrolStarted > PATROL_TIME then
		task.spawn(vanishHome, giant) -- led far away (by the Pillow), or the prowl is over
		return
	end
	setState(giant, "Patrolling")
end

local function stepTown(giant: Giant, dt: number, now: number)
	local root = giant.root
	if not root then
		return
	end
	local settings = giant.settings

	-- look around a few times a second
	if now >= giant.nextLookAt then
		giant.nextLookAt = now + 0.25
		local seen, seenRoot = spot(giant)
		if seen and seenRoot then
			if giant.state == "Patrolling" then
				setState(giant, "Chasing")
				giant.reachableAt = now
				giant.nextPathAt = 0
				giant.pauseUntil = math.max(giant.pauseUntil, now + 0.6) -- a moment to glare
			end
			if giant.target ~= seen then
				giant.nextPathAt = 0
			end
			giant.target = seen
			giant.lastSeenAt = now
			giant.lastSeenPosition = seenRoot.Position
		end
	end

	local moved = 0
	if giant.state == "Patrolling" then
		if now - giant.patrolStarted > PATROL_TIME then
			task.spawn(vanishHome, giant)
			return
		end
		local route = Patrols[giant.name]
		local point = route[giant.routeIndex]
		if flat(point - giant.position).Magnitude < 4 then
			giant.routeIndex = giant.routeIndex % #route + 1
			point = route[giant.routeIndex]
		end
		if now >= giant.pauseUntil then
			moved = walkTowards(giant, point, PATROL_SPEED, dt)
		end
	elseif giant.state == "Chasing" then
		if now - giant.lastSeenAt > TOWN_GIVE_UP or now - giant.reachableAt > TOWN_GIVE_UP then
			backToPatrol(giant, now)
			return
		end
		local goal = giant.lastSeenPosition
		if goal and now >= giant.nextPathAt and not giant.pathBusy then
			giant.nextPathAt = now + REPATH_TIME
			computePath(giant, goal)
		end
		local path = giant.path
		if path and now >= giant.pauseUntil then
			local budget = settings.speed * TOWN_CHASE_SPEED * dt
			while budget > 0.01 and giant.pathIndex <= #path do
				local point = path[giant.pathIndex]
				local distance = flat(point - giant.position).Magnitude
				if distance < 1.5 then
					giant.pathIndex += 1
				else
					local went = walkTowards(giant, point, budget / dt, dt)
					moved += went
					budget -= went
					if went < 0.01 then
						break
					end
				end
			end
		end
	end

	-- keep Santa and Rudolph from walking through each other
	for _, other in giants do
		if other ~= giant and other.root then
			local apart = flat(giant.position - other.position)
			if apart.Magnitude < 9 and apart.Magnitude > 0.01 then
				giant.position += apart.Unit * (9 - apart.Magnitude) * math.min(dt * 4, 1)
			end
		end
	end

	animateLegs(giant, moved, dt)
	local bob = math.abs(math.cos(giant.walkPhase)) * settings.bob * giant.swingAmount
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing) + Vector3.new(0, bob, 0)

	-- grab anyone within reach
	if now >= giant.pauseUntil then
		local hands = giant.position + giant.facing * settings.catchReach
		for _, player in Players:GetPlayers() do
			local playerRoot = characterRoot(player)
			if playerRoot and Catch.CanCatch(player) then
				local offset = playerRoot.Position - hands
				if flat(offset).Magnitude < CATCH_DISTANCE and math.abs(offset.Y) < HUNT_HEIGHT then
					catchPlayer(giant, player)
					if Catch.IsCaught(player) then
						-- got one: that's enough prowling for this giant, so it
						-- doesn't wait by the checkpoint for them
						task.delay(CATCH_PAUSE, function()
							if giant.inTown and (giant.state == "Chasing" or giant.state == "Patrolling") then
								vanishHome(giant)
							end
						end)
					end
					break
				end
			end
		end
	end
end

-- Time for a prowl? Only at night, with both giants at home, no Pillow out
-- and nobody near the lair.
local nightStarted: number? = nil
local nextPatrolAt = math.huge

local function checkPatrol(now: number)
	if saved or not workspace:GetAttribute("NightmareStarted") or workspace:GetAttribute("ChristmasSaved") then
		return
	end
	if not nightStarted then
		nightStarted = now
		nextPatrolAt = now + FIRST_PATROL_DELAY
	end
	if now < nextPatrolAt then
		return
	end
	nextPatrolAt = now + 10 -- try again in a bit if it can't happen yet
	for _, giant in giants do
		if giant.state ~= "Home" then
			return
		end
	end
	if LureSystem.HolderRoot() then
		return
	end
	for _, player in Players:GetPlayers() do
		local root = characterRoot(player)
		if root and root.Position.Z >= CHASE_END_Z - 150 then
			return
		end
	end
	nextPatrolAt = now + PATROL_TIME + PATROL_REST
	for index, giant in giants do
		task.delay((index - 1) * 1.5, startPatrol, giant)
	end
end

-- For testing in Studio: start a prowl straight away.
function LairGiants.Prowl()
	for index, giant in giants do
		task.delay((index - 1) * 1.5, startPatrol, giant)
	end
end

-- Christmas is saved, and it's time to go home (called by Homecoming): the
-- jolly giants spin up into the sky from the stone circle in a whirl of
-- sparkles and are gone ("Leaving", then "Gone"). Yields until they've left.
function LairGiants.Depart()
	local leaving = {}
	for _, giant in giants do
		if giant.root and giant.state == "Saved" then
			leaving[giant] = giant.root.CFrame
			setState(giant, "Leaving")
			for _, emitter in giant.model:GetDescendants() do
				if emitter:IsA("ParticleEmitter") and emitter.Name == "JollySparkles" then
					emitter.Rate = 90
				end
			end
		end
	end
	if next(leaving) == nil then
		return
	end
	local started = os.clock()
	while os.clock() - started < DEPART_TIME do
		local t = os.clock() - started
		for giant, from in leaving do
			if giant.root then
				local progress = t / DEPART_TIME
				local rise = progress * progress * DEPART_HEIGHT -- slowly at first, then faster and faster
				local spin = progress * progress * 9
				giant.root.CFrame = (from + Vector3.new(0, rise, 0)) * CFrame.Angles(0, spin, 0)
			end
		end
		RunService.Heartbeat:Wait()
	end
	for giant in leaving do
		setState(giant, "Gone")
		giant.model.Parent = ServerStorage
	end
end

---------------------------------------------------------------------------
-- Set up
---------------------------------------------------------------------------

local function addGiant(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local name = model:GetAttribute("GiantName")
	local settings = SETTINGS[name]
	if not settings then
		warn("[LairGiants] " .. model:GetFullName() .. " needs a GiantName attribute of Santa or Rudolph")
		return
	end
	local body = model:FindFirstChild(if name == "Santa" then "Torso" else "Body")
	local nose = model:FindFirstChild("Nose")
	if not body or not body:IsA("BasePart") or not nose or not nose:IsA("BasePart") then
		warn("[LairGiants] " .. model:GetFullName() .. " is missing its body or nose part")
		return
	end
	local forward = (nose.Position - body.Position) * Vector3.new(1, 0, 1)
	local giant: Giant = {
		name = name,
		model = model,
		settings = settings,
		original = {},
		originalPivot = model:GetPivot(),
		homeCenter = Vector3.new(body.Position.X, LAIR_FLOOR_Y, body.Position.Z),
		forward = forward.Unit,
		homeSpot = Vector3.zero,
		state = "Home",
		root = nil,
		legs = {},
		joints = {},
		position = Vector3.zero,
		facing = forward.Unit,
		walkPhase = 0,
		swingAmount = 0,
		lostSince = nil,
		returnStarted = 0,
		pauseUntil = 0,
		homeSince = -math.huge,
		trailIndex = 1,
		trailGeneration = -1,
		atSiteSince = nil,
		inTown = false,
		routeIndex = 1,
		patrolStarted = 0,
		target = nil,
		lastSeenAt = 0,
		lastSeenPosition = nil,
		reachableAt = 0,
		path = nil,
		pathIndex = 1,
		pathBusy = false,
		nextPathAt = 0,
		nextLookAt = 0,
	}
	remember(giant)
	setState(giant, "Home")
	table.insert(giants, giant)
	updateGroundFilter()
end

function LairGiants.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		addGiant(model)
	end
	local function onCharacter()
		updateGroundFilter()
		updateTownFilters()
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(onCharacter)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(onCharacter)
	end

	-- Studio only, for testing the ending: setting the workspace attribute
	-- DebugSaveChristmas saves Christmas straight away.
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("DebugSaveChristmas"):Connect(function()
			task.spawn(redeem)
		end)
	end

	local nextIntruderCheck = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now >= nextIntruderCheck then
			nextIntruderCheck = now + 0.25
			if workspace:GetAttribute("SleighTour") then
				-- nobody is chased while the Christmas lights sleigh ride is out (SleighRide.luau)
				for _, giant in giants do
					if giant.state == "Patrolling" or giant.state == "Chasing" then
						task.spawn(vanishHome, giant)
					end
				end
			elseif not saved then
				checkForIntruders(now)
				checkPatrol(now)
			end
			checkLure(now)
		end
		for _, giant in giants do
			if giant.inTown and (giant.state == "Patrolling" or giant.state == "Chasing") then
				stepTown(giant, dt, now)
			elseif giant.state == "Chasing" or giant.state == "Returning" then
				step(giant, dt, now)
			elseif giant.state == "Lured" then
				stepLured(giant, dt, now)
			elseif giant.state == "Saved" then
				stepSaved(giant, dt, now)
			end
		end
	end)
end

return LairGiants
