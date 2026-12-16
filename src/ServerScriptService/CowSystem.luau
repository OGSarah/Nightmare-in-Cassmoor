-- CowSystem: the cows and the bull in the cow pasture at Maple Hollow Farm.
-- Works on every Model in Workspace with the attribute AnimalInteractionReady = true.
-- Uses the animal's AnimalInteractionPrompt (built in Studio) if it has one.
--
--   * Cows moo when a player comes near, and players can tip them over.
--   * Bulls (models named "Bull...") don't moo; they make the bull sound. They are
--     too heavy to tip: they rock, then chase the player who pushed them for a few
--     seconds, staying inside the pasture, and walk back to where they were.
--   * Animals in a pasture (the biggest flat part in their folders, e.g.
--     Winter_Pasture_Field) live there: they graze, wander about, eat hay at the
--     ring feeders, and walk down the muddy ramps on the creek bank to drink.
--     The creek runs through the middle of the pasture and they don't swim, so
--     each one stays on its own side of it.
--   * Cows on the barn's side of the creek sometimes walk out through the cattle
--     gate, along the fenced lane and into a stall in the barn (the Stall_N
--     models' Cow_Spot parts), stay a while, and walk back out to the pasture.
--     The bull stays in the pasture.
-- The animals walk with their legs swinging and lower their heads to eat and
-- drink. They only move while a player is near enough to see them.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CreekLines = require(ReplicatedStorage.Modules.CreekLines)

local MOO_RADIUS = 18 -- studs; a cow moos when a player comes this close
local MOO_COOLDOWN = 6 -- seconds before the same cow can moo again
local CHECK_INTERVAL = 0.3 -- seconds between proximity checks

local FALL_TIME = 0.6
local LIE_TIME = 6 -- seconds a tipped cow stays down
local GET_UP_TIME = 1.2

local ROCK_AMOUNT = 0.12 -- how far a bull leans when someone tries to tip it (1 = fully over)
local ROCK_TIME = 0.25

local BULL_SOUND_ID = "rbxassetid://103577229356174" -- "Bull Sound"; bulls use this instead of a moo

local CHASE_TIME = 5 -- seconds a bull chases the player who pushed it
local CHASE_SPEED = 13 -- studs per second; players walk at 16, so they can outrun it
local RETURN_SPEED = 6 -- studs per second when walking back to its spot
local CATCH_DISTANCE = 8 -- studs from the bull's centre that counts as caught
local KNOCKBACK_SPEED = 45 -- how hard a caught player is thrown
local KNOCKBACK_LIFT = 30
local PEN_MARGIN = 6 -- studs the bull keeps away from the pasture edge

-- Pasture life
local WALK_SPEED = 3.2 -- studs per second
local TURN_SPEED = 1.6 -- radians per second
local MOVE_RATE = 1 / 20 -- seconds between moves sent to players
local ACTIVE_DISTANCE = 320 -- studs; animals only move while a player is this close
local WANDER_MARGIN = 10 -- studs animals keep from the fence when wandering
local CREEK_CLEARANCE = 18 -- studs from the creek's centre line, except at a ramp
local GRAZE_TIME = { 6, 16 }
local DRINK_TIME = { 6, 10 }
local FEED_TIME = { 8, 16 }
local BARN_STAY = { 25, 50 }
local BARN_CHANCE = 0.18 -- chance a cow on the barn's side heads to the barn when it picks what to do

local HEAD_GRAZE = math.rad(-38)
local HEAD_DRINK = math.rad(-42)
local HEAD_FEED = math.rad(-24)
local LEG_SWING = math.rad(22)

-- Where the animals stand to drink: on the muddy ramps down the creek bank,
-- facing the water. "East"/"West" is the side of the creek the ramp is on.
local DRINK_SPOTS = {
	{ side = "East", at = Vector3.new(392.2, 0, -900.4), facing = Vector3.new(-0.800, 0, 0.600) },
	{ side = "East", at = Vector3.new(428.6, 0, -780.5), facing = Vector3.new(-0.988, 0, -0.152) },
	{ side = "East", at = Vector3.new(363.2, 0, -662.1), facing = Vector3.new(-0.664, 0, -0.747) },
	{ side = "West", at = Vector3.new(396.3, 0, -835.5), facing = Vector3.new(0.933, 0, -0.359) },
	{ side = "West", at = Vector3.new(381.3, 0, -724.2), facing = Vector3.new(0.844, 0, 0.537) },
}
local RAMP_APPROACH = 10 -- studs back from the drinking spot, at the top of the ramp

-- The cows' way to the barn: through the cattle gate and along the fenced lane.
local BARN_SIDE = "East"
local BARN_ROUTE = {
	Vector3.new(588, 0, -754), -- inside the pasture, at the gate
	Vector3.new(612, 0, -754), -- the lane
	Vector3.new(636, 0, -754),
	Vector3.new(650, 0, -757), -- just inside the barn's cattle door
}
local BARN_AISLE_Z = -765 -- the aisle in front of the stalls

local CowSystem = {}

type Bone = {
	parts: { BasePart },
	rest: { CFrame }, -- relative to the animal's rest pivot
}

type Animal = {
	model: Model,
	moo: Sound?,
	prompt: ProximityPrompt,
	uprightPivot: CFrame,
	halfWidth: number,
	canTip: boolean,
	isBull: boolean,
	pen: BasePart?, -- the pasture ground the animal must stay on
	lastMoo: number,
	playerWasNear: boolean,
	tipped: boolean,
	-- pose
	body: Bone,
	head: Bone,
	neck: CFrame,
	legs: { { bone: Bone, hip: CFrame, sign: number } },
	tail: Bone?,
	tailBase: CFrame,
	pivotHeight: number, -- how far the pivot sits above the ground
	pos: Vector3, -- on the ground
	yaw: number,
	headAngle: number,
	stride: number,
	gait: number, -- 0 standing still .. 1 walking
	lastMove: number,
	side: string?,
}

local animals: { Animal } = {}
local stallTaken: { [BasePart]: Animal } = {}
local stalls: { BasePart } = {}
local feeders: { Vector3 } = {}
local obstacles: { { at: Vector3, radius: number } } = {}
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true -- the bull wades through the creek when it chases someone

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

-- Finds the sound an animal makes when a player comes near or tips it.
-- Cows moo; bulls get the bull sound. Animals missing a sound get one from
-- the CowMooTemplate in ReplicatedStorage.Assets.
local function findAnimalSound(model: Model, isBull: boolean, soundParent: BasePart): Sound?
	if isBull then
		local bullSound = Instance.new("Sound")
		bullSound.Name = "BullSound"
		bullSound.SoundId = BULL_SOUND_ID
		bullSound.Volume = 0.65
		bullSound.RollOffMaxDistance = 65
		bullSound.Parent = soundParent
		return bullSound
	end

	local moo = model:FindFirstChild("CowMoo", true)
	if moo and moo:IsA("Sound") then
		return moo
	end

	local template = ReplicatedStorage:FindFirstChild("Assets")
		and ReplicatedStorage.Assets:FindFirstChild("CowMooTemplate")
	if template and template:IsA("Sound") then
		local copy = template:Clone()
		copy.Name = "CowMoo"
		copy.Parent = soundParent
		return copy
	end
	return nil
end

local function moo(animal: Animal)
	if animal.moo then
		animal.moo:Play()
		animal.lastMoo = os.clock()
	end
end

---------------------------------------------------------------------------
-- The creek and the ground
---------------------------------------------------------------------------

local creekLine = CreekLines.lines.East

-- How far a point is from the creek's centre line, and which side it's on.
local function creekSide(position: Vector3): (number, string)
	local bestDistance, bestSide = math.huge, "East"
	for i = 1, #creekLine - 1 do
		local a = Vector3.new(creekLine[i][1], 0, creekLine[i][2])
		local b = Vector3.new(creekLine[i + 1][1], 0, creekLine[i + 1][2])
		local ab = b - a
		local flat = Vector3.new(position.X, 0, position.Z)
		local t = math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local offset = flat - (a + ab * t)
		local distance = offset.Magnitude
		if distance < bestDistance then
			bestDistance = distance
			-- the creek flows roughly north to south here: east is on its left
			local cross = ab.X * offset.Z - ab.Z * offset.X
			bestSide = if cross < 0 then "East" else "West"
		end
	end
	return bestDistance, bestSide
end

local function groundHeight(x: number, z: number, fallback: number): number
	local hit = workspace:Raycast(Vector3.new(x, fallback + 12, z), Vector3.new(0, -40, 0), groundParams)
	return if hit then hit.Position.Y else fallback
end

---------------------------------------------------------------------------
-- Posing: body, head, legs and tail
---------------------------------------------------------------------------

local HEAD_GROUPS = { Head = true, Muzzle = true, Ears = true, ["Short Horns"] = true, ["Curved Horns"] = true }

local function newBone(): Bone
	return { parts = {}, rest = {} }
end

local function addToBone(bone: Bone, part: BasePart, restPivot: CFrame)
	table.insert(bone.parts, part)
	table.insert(bone.rest, restPivot:ToObjectSpace(part.CFrame))
end

-- Sorts the animal's parts into body, head, legs and tail, remembering where
-- each sits relative to the animal's pivot.
local function buildRig(animal: Animal)
	local model = animal.model
	local restPivot = model:GetPivot()
	animal.body, animal.head = newBone(), newBone()
	animal.legs = {}

	local legParts = {}
	local legGroup = model:FindFirstChild("Four Legs")
	if legGroup then
		for _, leg in legGroup:GetChildren() do
			if leg:IsA("BasePart") then
				local offset = restPivot:ToObjectSpace(leg.CFrame)
				local half = math.max(leg.Size.X, leg.Size.Y, leg.Size.Z) / 2
				local bone = newBone()
				-- diagonal pairs step together
				local sign = if (offset.X > 0) == (offset.Z > 0) then 1 else -1
				table.insert(animal.legs, { bone = bone, hip = CFrame.new(offset.X, offset.Y + half, offset.Z), sign = sign })
				legParts[leg] = bone
			end
		end
	end
	local function nearestLeg(part: BasePart): Bone?
		local offset = restPivot:PointToObjectSpace(part.Position)
		local best, bestDistance = nil, math.huge
		for _, leg in animal.legs do
			local d = Vector2.new(leg.hip.X - offset.X, leg.hip.Z - offset.Z).Magnitude
			if d < bestDistance then
				best, bestDistance = leg.bone, d
			end
		end
		return best
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group = part.Parent and part.Parent.Name or ""
			if legParts[part] then
				addToBone(legParts[part], part, restPivot)
			elseif group == "Hooves" and nearestLeg(part) then
				addToBone(nearestLeg(part) :: Bone, part, restPivot)
			elseif HEAD_GROUPS[group] then
				addToBone(animal.head, part, restPivot)
			elseif group == "Tail" then
				animal.tail = animal.tail or newBone()
				addToBone(animal.tail :: Bone, part, restPivot)
			else
				addToBone(animal.body, part, restPivot)
			end
		end
	end

	-- the neck is where the head joins the body: just behind and below the head
	local headMain = model:FindFirstChild("HeadMain", true)
	local headOffset = if headMain and headMain:IsA("BasePart")
		then restPivot:PointToObjectSpace(headMain.Position)
		else Vector3.new(0, 5, -6)
	animal.neck = CFrame.new(0, headOffset.Y - 0.4, headOffset.Z + 1.5)

	local tailBase = model:FindFirstChild("TailBase", true)
	animal.tailBase = if tailBase and tailBase:IsA("BasePart")
		then CFrame.new(restPivot:PointToObjectSpace(tailBase.Position + Vector3.new(0, tailBase.Size.Y / 2, 0)))
		else CFrame.new()

	-- the pivot is at the hooves
	animal.pivotHeight = 0.1
	animal.pos = Vector3.new(restPivot.X, groundHeight(restPivot.X, restPivot.Z, restPivot.Y), restPivot.Z)
	local look = restPivot.LookVector
	animal.yaw = math.atan2(-look.X, -look.Z)
	animal.headAngle = 0
	animal.stride = 0
	animal.gait = 0
	animal.lastMove = 0
end

-- Where the animal's pivot goes: on the ground, tilted to follow a slope.
local function bodyFrame(animal: Animal): CFrame
	local rotation = CFrame.Angles(0, animal.yaw, 0)
	local forward = rotation.LookVector
	local front = animal.pos + forward * 3.3
	local back = animal.pos - forward * 3.3
	local frontY = groundHeight(front.X, front.Z, animal.pos.Y)
	local backY = groundHeight(back.X, back.Z, animal.pos.Y)
	local pitch = math.atan2(frontY - backY, 6.6)
	local y = (frontY + backY) / 2 + animal.pivotHeight
	return CFrame.new(animal.pos.X, y, animal.pos.Z) * rotation * CFrame.Angles(pitch, 0, 0)
end

local function pose(animal: Animal, force: boolean?)
	local now = os.clock()
	if not force and now - animal.lastMove < MOVE_RATE then
		return
	end
	animal.lastMove = now
	local frame = bodyFrame(animal)
	local parts, frames = {}, {}
	local function place(bone: Bone, joint: CFrame)
		for i, part in bone.parts do
			table.insert(parts, part)
			table.insert(frames, joint * bone.rest[i])
		end
	end
	animal.model.WorldPivot = frame -- (the parts move on their own, so keep the pivot with them)
	place(animal.body, frame)
	place(animal.head, frame * animal.neck * CFrame.Angles(animal.headAngle, 0, 0) * animal.neck:Inverse())
	local swing = math.sin(animal.stride) * LEG_SWING * animal.gait
	for _, leg in animal.legs do
		place(leg.bone, frame * leg.hip * CFrame.Angles(swing * leg.sign, 0, 0) * leg.hip:Inverse())
	end
	if animal.tail then
		local sway = math.sin(now * 2.3 + animal.pos.X) * 0.25
		place(animal.tail :: Bone, frame * animal.tailBase * CFrame.Angles(0, 0, sway) * animal.tailBase:Inverse())
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------
-- Tipping and the bull's chase
---------------------------------------------------------------------------

-- Rotates the animal around the bottom edge of one side, so it rolls onto that side.
local function tippedPivot(animal: Animal, amount: number): CFrame
	local edge = CFrame.new(animal.halfWidth, 0, 0)
	return animal.uprightPivot * edge * CFrame.Angles(0, 0, -math.rad(90) * amount) * edge:Inverse()
end

local function animate(animal: Animal, from: number, to: number, duration: number, style: Enum.EasingStyle)
	local progress = Instance.new("NumberValue")
	progress.Value = from
	local connection = progress.Changed:Connect(function(value)
		animal.model:PivotTo(tippedPivot(animal, value))
	end)

	local tween = TweenService:Create(progress, TweenInfo.new(duration, style), { Value = to })
	tween:Play()
	tween.Completed:Wait()

	connection:Disconnect()
	progress:Destroy()
	animal.model:PivotTo(tippedPivot(animal, to))
end

-- Keeps a position inside the animal's pasture (if it has one).
local function keepInPen(animal: Animal, position: Vector3): Vector3
	local pen = animal.pen
	if pen then
		local localPos = pen.CFrame:PointToObjectSpace(position)
		local halfX = math.max(pen.Size.X / 2 - PEN_MARGIN, 0)
		local halfZ = math.max(pen.Size.Z / 2 - PEN_MARGIN, 0)
		position = pen.CFrame:PointToWorldSpace(
			Vector3.new(math.clamp(localPos.X, -halfX, halfX), 0, math.clamp(localPos.Z, -halfZ, halfZ))
		)
	end
	return position
end

local function turnTowards(animal: Animal, yaw: number, maxTurn: number)
	local difference = (yaw - animal.yaw + math.pi) % (2 * math.pi) - math.pi
	animal.yaw += math.clamp(difference, -maxTurn, maxTurn)
end

-- Moves the animal one step towards a target, facing where it is going and
-- swinging its legs. Returns the distance left to the target (ignoring height).
local function stepTowards(animal: Animal, target: Vector3, speed: number, dt: number, stayInPen: boolean?): number
	local offset = Vector3.new(target.X - animal.pos.X, 0, target.Z - animal.pos.Z)
	local distance = offset.Magnitude
	if distance < 0.05 then
		return 0
	end
	local direction = offset.Unit
	local wantYaw = math.atan2(-direction.X, -direction.Z)
	local before = animal.yaw
	turnTowards(animal, wantYaw, TURN_SPEED * dt * math.max(speed / WALK_SPEED, 1))
	local facing = math.abs((wantYaw - animal.yaw + math.pi) % (2 * math.pi) - math.pi)
	-- turn on the spot first if it's facing well away from where it's going
	local moveBy = if facing > math.rad(60) then 0 else math.min(speed * dt, distance)
	local nextPosition = animal.pos + direction * moveBy
	if stayInPen then
		nextPosition = keepInPen(animal, nextPosition)
	end
	animal.pos = Vector3.new(nextPosition.X, animal.pos.Y, nextPosition.Z)
	animal.stride += (moveBy + math.abs(animal.yaw - before) * 2) * 1.8
	animal.gait = math.min(animal.gait + dt * 3, 1)
	pose(animal)
	return distance
end

-- Throws a player away from the bull. The player's own client simulates their
-- character, so this uses a short-lived LinearVelocity, which replicates to it.
local function knockBack(root: BasePart, fromPosition: Vector3)
	local away = Vector3.new(root.Position.X - fromPosition.X, 0, root.Position.Z - fromPosition.Z)
	away = if away.Magnitude > 0.01 then away.Unit else root.CFrame.LookVector * -1

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.MaxForce = math.huge
	push.VectorVelocity = away * KNOCKBACK_SPEED + Vector3.yAxis * KNOCKBACK_LIFT
	push.Parent = root

	Debris:AddItem(push, 0.2)
	Debris:AddItem(attachment, 0.2)
end

local function chase(animal: Animal, player: Player)
	local startTime = os.clock()
	while os.clock() - startTime < CHASE_TIME do
		local dt = RunService.Heartbeat:Wait()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid and humanoid.Health > 0) then
			return
		end

		local distance = stepTowards(animal, root.Position, CHASE_SPEED, dt, true)
		if distance <= CATCH_DISTANCE then
			moo(animal)
			knockBack(root, animal.pos)
			return
		end
	end
end

local function walkHome(animal: Animal)
	local home = animal.uprightPivot.Position
	local giveUpAt = os.clock() + 30 -- safety net in case home can't be reached
	while os.clock() < giveUpAt and stepTowards(animal, home, RETURN_SPEED, RunService.Heartbeat:Wait(), true) > 0.1 do
		-- keep walking
	end
	animal.gait = 0
	pose(animal, true)
end

local function tipOver(animal: Animal, player: Player)
	if animal.tipped then
		return
	end
	animal.tipped = true
	animal.prompt.Enabled = false

	-- stand it up straight where it is first
	animal.headAngle = 0
	animal.gait = 0
	pose(animal, true)
	animal.uprightPivot = animal.model:GetPivot()

	moo(animal)
	if animal.canTip then
		animate(animal, 0, 1, FALL_TIME, Enum.EasingStyle.Quad)
		task.wait(LIE_TIME)
		animate(animal, 1, 0, GET_UP_TIME, Enum.EasingStyle.Sine)
	else
		-- Too heavy: lean a little, settle back, then go after whoever pushed it.
		animate(animal, 0, ROCK_AMOUNT, ROCK_TIME, Enum.EasingStyle.Sine)
		animate(animal, ROCK_AMOUNT, 0, ROCK_TIME, Enum.EasingStyle.Bounce)
		chase(animal, player)
		walkHome(animal)
	end

	pose(animal, true)
	animal.tipped = false
	animal.prompt.Enabled = true
end

---------------------------------------------------------------------------
-- Pasture life
---------------------------------------------------------------------------

local function playerNear(position: Vector3, radius: number): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude <= radius then
			return true
		end
	end
	return false
end

-- Waits for a while, giving way to a tip or a chase, and nodding the head
-- towards `headAngle` with a little chewing bob.
local function linger(animal: Animal, seconds: number, headAngle: number)
	local untilTime = os.clock() + seconds
	while os.clock() < untilTime do
		local dt = RunService.Heartbeat:Wait()
		if not animal.tipped then
			animal.gait = math.max(animal.gait - dt * 3, 0)
			local chew = if headAngle ~= 0 then math.sin(os.clock() * 5) * 0.04 else 0
			local target = headAngle + chew
			animal.headAngle += (target - animal.headAngle) * math.min(dt * 3, 1)
			pose(animal)
		end
	end
end

-- Walks to a point. Returns false if it was interrupted and should rethink.
local function walkTo(animal: Animal, target: Vector3): boolean
	local giveUpAt = os.clock() + 120
	while os.clock() < giveUpAt do
		local dt = RunService.Heartbeat:Wait()
		if animal.tipped then
			while animal.tipped do
				task.wait(0.5)
			end
			return false
		end
		animal.headAngle += (0 - animal.headAngle) * math.min(dt * 3, 1)
		if stepTowards(animal, target, WALK_SPEED, dt) <= 0.2 then
			return true
		end
	end
	return false
end

local function faceDirection(animal: Animal, direction: Vector3)
	local wantYaw = math.atan2(-direction.X, -direction.Z)
	for _ = 1, 200 do
		local dt = RunService.Heartbeat:Wait()
		if animal.tipped then
			return
		end
		local before = animal.yaw
		turnTowards(animal, wantYaw, TURN_SPEED * dt)
		animal.stride += math.abs(animal.yaw - before) * 2
		pose(animal)
		if math.abs(animal.yaw - before) < 0.001 then
			break
		end
	end
end

-- Can the animal walk straight there without crossing the creek, the fence or
-- (unless it's going to one) a hay feeder?
local function clearPath(animal: Animal, target: Vector3, toFeeder: boolean?): boolean
	local pen = animal.pen
	if not pen then
		return false
	end
	local localPos = pen.CFrame:PointToObjectSpace(target)
	if math.abs(localPos.X) > pen.Size.X / 2 - WANDER_MARGIN or math.abs(localPos.Z) > pen.Size.Z / 2 - WANDER_MARGIN then
		return false
	end
	local from = Vector3.new(animal.pos.X, 0, animal.pos.Z)
	local to = Vector3.new(target.X, 0, target.Z)
	local steps = math.max(1, math.ceil((to - from).Magnitude / 4))
	for i = 1, steps do
		local point = from:Lerp(to, i / steps)
		local distance, side = creekSide(point)
		if distance < CREEK_CLEARANCE or side ~= animal.side then
			return false
		end
		for _, obstacle in if toFeeder then {} else obstacles do
			if (Vector3.new(obstacle.at.X, 0, obstacle.at.Z) - point).Magnitude < obstacle.radius then
				return false
			end
		end
	end
	return true
end

local function wander(animal: Animal)
	for _ = 1, 12 do
		local angle = math.random() * math.pi * 2
		local distance = 15 + math.random() * 45
		local target = animal.pos + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		if clearPath(animal, target) then
			walkTo(animal, target)
			return
		end
	end
end

local function drink(animal: Animal)
	local spots = {}
	for _, spot in DRINK_SPOTS do
		if spot.side == animal.side then
			table.insert(spots, spot)
		end
	end
	if #spots == 0 then
		return
	end
	local spot = spots[math.random(#spots)]
	local top = spot.at - spot.facing * RAMP_APPROACH
	if not clearPath(animal, top) then
		return
	end
	if walkTo(animal, top) and walkTo(animal, spot.at) then
		faceDirection(animal, spot.facing)
		linger(animal, between(DRINK_TIME), HEAD_DRINK)
		walkTo(animal, top)
	end
end

local function eatHay(animal: Animal)
	local nearest, nearestDistance = nil, math.huge
	for _, feeder in feeders do
		local d = (feeder - animal.pos).Magnitude
		local _, side = creekSide(feeder)
		if side == animal.side and d < nearestDistance then
			nearest, nearestDistance = feeder, d
		end
	end
	if not nearest then
		return
	end
	local away = Vector3.new(animal.pos.X - nearest.X, 0, animal.pos.Z - nearest.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	local angle = math.atan2(away.Z, away.X) + (math.random() - 0.5)
	local standAt = Vector3.new(nearest.X + math.cos(angle) * 7.5, 0, nearest.Z + math.sin(angle) * 7.5)
	if clearPath(animal, standAt, true) and walkTo(animal, standAt) then
		faceDirection(animal, Vector3.new(nearest.X - standAt.X, 0, nearest.Z - standAt.Z).Unit)
		linger(animal, between(FEED_TIME), HEAD_FEED)
	end
end

local function visitBarn(animal: Animal)
	local stall
	for _, spot in stalls do
		if not stallTaken[spot] then
			stall = spot
			break
		end
	end
	if not stall or not clearPath(animal, BARN_ROUTE[1]) then
		return
	end
	stallTaken[stall] = animal
	local aisle = Vector3.new(stall.Position.X, 0, BARN_AISLE_Z)
	local route = table.clone(BARN_ROUTE)
	table.insert(route, aisle)
	table.insert(route, stall.Position)

	local made = true
	for _, point in route do
		if not walkTo(animal, point) then
			made = false
			break
		end
	end
	if made then
		faceDirection(animal, stall.CFrame.LookVector)
		linger(animal, between(BARN_STAY), HEAD_GRAZE * 0.6)
	end
	-- back out the way it came
	for i = #route - 1, 1, -1 do
		while not walkTo(animal, route[i]) do
			-- tipped on the way; carry on once it's up
		end
	end
	stallTaken[stall] = nil
end

local function live(animal: Animal)
	local pen = animal.pen :: BasePart
	while true do
		if animal.tipped or not playerNear(pen.Position, ACTIVE_DISTANCE + pen.Size.Magnitude / 2) then
			task.wait(1)
			continue
		end
		local _, side = creekSide(animal.pos)
		animal.side = side
		local roll = math.random()
		if not animal.isBull and side == BARN_SIDE and #stalls > 0 and roll < BARN_CHANCE then
			visitBarn(animal)
		elseif roll < 0.45 then
			linger(animal, between(GRAZE_TIME), HEAD_GRAZE)
		elseif roll < 0.75 then
			wander(animal)
		elseif roll < 0.88 then
			drink(animal)
		else
			eatHay(animal)
		end
		linger(animal, 0.5 + math.random(), 0)
	end
end

---------------------------------------------------------------------------
-- Setting up
---------------------------------------------------------------------------

-- The biggest part is the body, which is the best place for the prompt.
local function findBodyPart(model: Model): BasePart?
	local body, biggest = nil, 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local volume = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
			if volume > biggest then
				body, biggest = descendant, volume
			end
		end
	end
	return body
end

-- The pasture is the largest flat part next to the animal's folder
-- (e.g. Winter_Pasture_Field in CowPasture). Returns nil if there isn't one.
local function findPen(model: Model): BasePart?
	local container = model.Parent
	while container and container ~= workspace do
		local pen, biggestArea = nil, 400
		for _, child in container:GetChildren() do
			if child:IsA("BasePart") then
				local area = child.Size.X * child.Size.Z
				if area > biggestArea then
					pen, biggestArea = child, area
				end
			end
		end
		if pen then
			return pen
		end
		container = container.Parent
	end
	return nil
end

local function setUpAnimal(model: Model)
	local _, size = model:GetBoundingBox()
	local promptParent = findBodyPart(model)
	if not promptParent then
		return
	end

	local isBull = string.match(model.Name, "^Bull") ~= nil

	local prompt = model:FindFirstChild("AnimalInteractionPrompt", true)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AnimalInteractionPrompt"
		prompt.ActionText = if isBull then "Try to Tip" else "Tip"
		prompt.ObjectText = if isBull then "Bull" else "Cow"
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptParent
	end

	local animal = {
		model = model,
		moo = findAnimalSound(model, isBull, promptParent),
		prompt = prompt,
		uprightPivot = model:GetPivot(),
		halfWidth = size.X / 2,
		canTip = not isBull,
		isBull = isBull,
		pen = findPen(model),
		lastMoo = -math.huge,
		playerWasNear = false,
		tipped = false,
	} :: Animal
	buildRig(animal)
	table.insert(animals, animal)

	prompt.Triggered:Connect(function(player)
		tipOver(animal, player)
	end)

	if animal.pen then
		task.spawn(live, animal)
	end
end

local function isPlayerNear(position: Vector3): boolean
	return playerNear(position, MOO_RADIUS)
end

local function checkForNearbyPlayers()
	local now = os.clock()
	for _, animal in animals do
		local near = isPlayerNear(animal.model:GetPivot().Position)
		-- Moo when a player first comes close, not continuously while they stand there.
		if near and not animal.playerWasNear and not animal.tipped and now - animal.lastMoo >= MOO_COOLDOWN then
			moo(animal)
		end
		animal.playerWasNear = near
	end
end

-- The farm: stalls in the barn, the hay feeders and bales the animals walk round,
-- and the ground they walk on.
local function findFarm()
	local greybox = workspace:FindFirstChild("Cassmoor") and workspace.Cassmoor:FindFirstChild("Greybox")
	local farm = greybox and greybox:FindFirstChild("Farm")
	local ground: { Instance } = { workspace.Terrain }
	if farm then
		local barn = farm:FindFirstChild("Barn")
		local floor = barn and barn:FindFirstChild("Shell") and barn.Shell:FindFirstChild("Floor")
		if floor then
			table.insert(ground, floor)
		end
		local lane = farm:FindFirstChild("Farm_Lane")
		if lane then
			table.insert(ground, lane)
		end
		local stallFolder = barn and barn:FindFirstChild("Stalls")
		if stallFolder then
			for _, stall in stallFolder:GetChildren() do
				local spot = stall:FindFirstChild("Cow_Spot")
				if spot and spot:IsA("BasePart") then
					table.insert(stalls, spot)
				end
			end
			table.sort(stalls, function(a, b)
				return a.Position.X < b.Position.X
			end)
		end
		local bales = farm:FindFirstChild("Round_Bales")
		if bales then
			for _, thing in bales:GetChildren() do
				if thing:IsA("Model") then
					local cf, size = thing:GetBoundingBox()
					if thing.Name == "Ring_Feeder" then
						table.insert(feeders, cf.Position)
					end
					table.insert(obstacles, { at = cf.Position, radius = math.max(size.X, size.Z) / 2 + 6 })
				end
			end
		end
	end
	groundParams.FilterDescendantsInstances = ground
end

function CowSystem.Init()
	findFarm()
	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute("AnimalInteractionReady") == true then
			setUpAnimal(descendant)
		end
	end

	task.spawn(function()
		while true do
			checkForNearbyPlayers()
			task.wait(CHECK_INTERVAL)
		end
	end)
end

return CowSystem
