-- MoatGators: the alligators in Castle Dreadmoor's moat.
-- Six copies of ServerStorage.Moat_Alligator_Template (a skinned alligator with
-- an invisible "Root" facing its snout) swim round the square moat with just
-- their eyes, snout and back above the water. They live in Workspace.MoatGators,
-- tagged "MoatGator"; the server moves them (anchored, PivotTo) and sets two
-- attributes that MoatGators.client.luau animates the bones from:
--   Mood   "Swim", "Stalk", "Attack" or "Doze" (how hard the tail swishes)
--   SnapAt server time of the last snap (head up, jaws open, SNAP shut)
--
-- * Swim: drift along the moat, now and then turning round or idling.
-- * Stalk: someone on the bank outside the walls or on the drawbridge within
--   NOTICE studs: the nearest alligator swims over under them, hisses, and
--   snaps when they're close. That can't hurt you; it just tells you not to
--   fall in.
-- * Attack: CastleDreadmoor calls MoatGators.Attack when someone is in the
--   water. The nearest alligator races over and lunges, and the bite is what
--   throws them back onto the bank. Climb out before it gets there and you've
--   escaped.
-- * Doze: once the castle's spell is broken (CastleSpellBroken) they fall
--   asleep and barely drift, and the moat is safe to swim.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local MoatGators = {}

local CENTER = Vector3.new(-700, 0, -1560) -- middle of the castle (the moat is a square ring round it)
local WATER_Y = 44 -- the moat's water surface
local FLOAT = 1.3 -- how far the Root sits below the surface (eyes and back show)
local HALF = 120.5 -- the middle of the moat, from the centre (open water runs 109 to 132)
local CORNER = 16 -- corner rounding of the swimming ring
local SIDE_ROOM = 7 -- how far either side of the middle line they swim
local WATCH_SIDE = 3 -- how far toward the bank one watching you lies
local WATCH_TURN = math.rad(40) -- how far it turns its head off along the moat to look at you

local COUNT = 6
local SWIM_SPEED = { 2.5, 5 }
local STALK_SPEED = 8
local ATTACK_SPEED = 30
local DOZE_SPEED = 0.4
local TURN_RATE = math.rad(140) -- degrees a second they can turn
local NOTICE = 42 -- how close (flat) someone on the bank must be to be stalked
local SNAP_RANGE = 20 -- someone at the edge of the bank is about 18 from one lying under them
local SNAP_EVERY = 3.5
local HISS_EVERY = { 6, 11 }
local BITE_RANGE = 7
local ATTACK_GIVE_UP = 3 -- seconds: the bite lands by then wherever the alligator is
local ACTIVE_RANGE = 450 -- only move them while someone is this close to the castle
local WALLS = 96 -- square distance of the castle walls (people inside are out of sight)

local HISS = "rbxassetid://9114808824" -- "Hissing Alligator 1 (SFX)"
local SPLASH = "rbxassetid://9114081313" -- "Dinosaur Footsteps In Water 4 (SFX)"

type Gator = {
	model: Model,
	root: BasePart,
	s: number, -- where along the ring
	off: number, -- how far out (+) or in (-) from the middle line
	offGoal: number,
	dir: number, -- 1 or -1 along the ring
	speed: number,
	yaw: number,
	nextWhim: number,
	lastSnap: number,
	nextHiss: number,
	lift: number, -- rises a little out of the water in a lunge
	prey: Player?,
	attackStart: number,
	bite: (() -> ())?,
	stillIn: (() -> boolean)?,
}

local gators: { Gator } = {}
local folder: Folder
local random = Random.new()
local asleep = false

---------------------------------------------------------------------------
-- The swimming ring: a square with rounded corners, `HALF` from the centre.
-- s runs 0..LENGTH round it; each of the four sides is a straight then a
-- quarter circle, the next side being the last turned a quarter round.
---------------------------------------------------------------------------

local STRAIGHT = 2 * (HALF - CORNER)
local ARC = math.pi / 2 * CORNER
local SIDE = STRAIGHT + ARC
local LENGTH = 4 * SIDE

local function turnQuarter(v: Vector2, times: number): Vector2
	for _ = 1, times do
		v = Vector2.new(-v.Y, v.X)
	end
	return v
end

-- the point on the middle line at s, and the outward direction there
local function ringAt(s: number): (Vector2, Vector2)
	s %= LENGTH
	local side = math.floor(s / SIDE)
	local t = s - side * SIDE
	local point, normal
	if t < STRAIGHT then
		point = Vector2.new(HALF, -(HALF - CORNER) + t)
		normal = Vector2.new(1, 0)
	else
		local angle = (t - STRAIGHT) / CORNER
		normal = Vector2.new(math.cos(angle), math.sin(angle))
		point = Vector2.new(HALF - CORNER, HALF - CORNER) + normal * CORNER
	end
	return turnQuarter(point, side), turnQuarter(normal, side)
end

local function worldAt(s: number, off: number): Vector3
	local point, normal = ringAt(s)
	local flat = point + normal * off
	return Vector3.new(CENTER.X + flat.X, WATER_Y - FLOAT, CENTER.Z + flat.Y)
end

-- the ring s nearest a world position: turn the point back onto side 0 (the
-- +X side), then read s off its straight or one of its two corners
local function nearestS(position: Vector3): number
	local x, z = position.X - CENTER.X, position.Z - CENTER.Z
	local side = if x >= math.abs(z) then 0 elseif z >= math.abs(x) then 1 elseif -x >= math.abs(z) then 2 else 3
	for _ = 1, side do
		x, z = z, -x
	end
	local inner = HALF - CORNER
	local s
	if math.abs(z) <= inner then
		s = z + inner
	elseif z > inner then
		s = STRAIGHT + math.clamp(math.atan2(z - inner, x - inner), 0, math.pi / 2) * CORNER
	else
		s = math.clamp(math.atan2(z + inner, x - inner), -math.pi / 2, 0) * CORNER
	end
	return (side * SIDE + s) % LENGTH
end

-- the shorter way round from a to b (signed)
local function ringDelta(a: number, b: number): number
	local d = (b - a) % LENGTH
	if d > LENGTH / 2 then
		d -= LENGTH
	end
	return d
end

local function squareDistance(position: Vector3): number
	return math.max(math.abs(position.X - CENTER.X), math.abs(position.Z - CENTER.Z))
end

-- out (+) or in (-) to be nearest someone at this position
local function sideToward(position: Vector3): number
	return if squareDistance(position) > HALF then WATCH_SIDE else -WATCH_SIDE
end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local function play(gator: Gator, asset: string, volume: number, speed: number)
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed
	audio.Parent = gator.root
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = gator.root:FindFirstChild("GatorEmitter")
	wire.Parent = audio
	audio:Play()
	task.delay(8, audio.Destroy, audio)
end

local function snap(gator: Gator, now: number)
	gator.lastSnap = now
	gator.lift = 1
	gator.model:SetAttribute("SnapAt", workspace:GetServerTimeNow())
	play(gator, SPLASH, 1.3, random:NextNumber(0.9, 1.1))
	play(gator, HISS, 1.2, random:NextNumber(0.95, 1.15))
end

---------------------------------------------------------------------------

local function setMood(gator: Gator, mood: string)
	if gator.model:GetAttribute("Mood") ~= mood then
		gator.model:SetAttribute("Mood", mood)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- someone on the bank outside the walls or on the drawbridge, near enough to
-- be stalked (the nearest such player within NOTICE of this alligator)
local function preyNear(gator: Gator): (Player?, BasePart?)
	local here = gator.root.Position
	local bestPlayer, bestRoot, bestDistance = nil, nil, NOTICE
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and root.Position.Y < WATER_Y + 16 and squareDistance(root.Position) > WALLS then
			local flat = (root.Position - here) * Vector3.new(1, 0, 1)
			if flat.Magnitude < bestDistance then
				bestPlayer, bestRoot, bestDistance = player, root, flat.Magnitude
			end
		end
	end
	return bestPlayer, bestRoot
end

local function step(gator: Gator, dt: number, now: number)
	local goalS: number? = nil
	local speed = gator.speed

	if asleep then
		setMood(gator, "Doze")
		speed = DOZE_SPEED
	elseif gator.prey then
		-- racing to bite someone in the water
		setMood(gator, "Attack")
		local root = rootOf(gator.prey)
		local stillIn = gator.stillIn
		if not root or not (stillIn and stillIn()) then
			-- they got out (or left): gone
			gator.prey, gator.bite, gator.stillIn = nil, nil, nil
		else
			goalS = nearestS(root.Position)
			gator.offGoal = math.clamp(squareDistance(root.Position) - HALF, -SIDE_ROOM, SIDE_ROOM)
			speed = ATTACK_SPEED
			local flat = (root.Position - gator.root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude < BITE_RANGE or now - gator.attackStart > ATTACK_GIVE_UP then
				snap(gator, now)
				local bite = gator.bite
				gator.prey, gator.bite, gator.stillIn = nil, nil, nil
				gator.nextWhim = now + 2
				if bite then
					bite()
				end
			end
		end
	else
		local _, root = preyNear(gator)
		if root then
			setMood(gator, "Stalk")
			goalS = nearestS(root.Position)
			gator.offGoal = sideToward(root.Position)
			speed = STALK_SPEED
			local flat = (root.Position - gator.root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude < SNAP_RANGE and now - gator.lastSnap > SNAP_EVERY then
				snap(gator, now)
			elseif now > gator.nextHiss then
				gator.nextHiss = now + random:NextNumber(HISS_EVERY[1], HISS_EVERY[2])
				play(gator, HISS, 0.9, random:NextNumber(0.9, 1.1))
			end
		else
			setMood(gator, "Swim")
			if now > gator.nextWhim then
				-- a new whim: turn round, idle, change speed or drift sideways
				gator.nextWhim = now + random:NextNumber(6, 16)
				local roll = random:NextNumber()
				if roll < 0.25 then
					gator.dir = -gator.dir
				end
				gator.speed = if roll > 0.8 then 0.3 else random:NextNumber(SWIM_SPEED[1], SWIM_SPEED[2])
				gator.offGoal = random:NextNumber(-SIDE_ROOM, SIDE_ROOM)
			end
			speed = gator.speed
		end
	end

	-- along the ring
	local move = speed * dt
	if goalS then
		local delta = ringDelta(gator.s, goalS)
		if math.abs(delta) < 1.5 then
			move = 0
		else
			gator.dir = if delta > 0 then 1 else -1
			move = math.min(move, math.abs(delta))
		end
	end
	local before = worldAt(gator.s, gator.off)
	gator.s = (gator.s + gator.dir * move) % LENGTH
	local offStep = math.clamp(gator.offGoal - gator.off, -3 * dt, 3 * dt)
	gator.off += offStep
	local after = worldAt(gator.s, gator.off)

	-- face the way it's going, or, lying still, the player it's watching:
	-- along the moat with its head turned their way (so its snout stays out
	-- of the bank)
	local heading = after - before
	if goalS and heading.Magnitude < 0.01 then
		local target = gator.prey and rootOf(gator.prey) or select(2, preyNear(gator))
		if target then
			local toward = (target.Position - after) * Vector3.new(1, 0, 1)
			local along = worldAt(gator.s + 1, gator.off) - after
			if along:Dot(toward) < 0 then
				along = -along
			end
			local alongYaw = math.atan2(-along.X, -along.Z)
			local towardYaw = math.atan2(-toward.X, -toward.Z)
			local off = (towardYaw - alongYaw + math.pi) % (2 * math.pi) - math.pi
			local yaw = alongYaw + math.clamp(off, -WATCH_TURN, WATCH_TURN)
			heading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		end
	end
	if heading.Magnitude > 0.005 then
		local want = math.atan2(-heading.X, -heading.Z)
		local turn = (want - gator.yaw + math.pi) % (2 * math.pi) - math.pi
		gator.yaw += math.clamp(turn, -TURN_RATE * dt, TURN_RATE * dt)
	end

	gator.lift = math.max(0, gator.lift - dt * 1.6)
	local bob = math.sin(now * 1.3 + gator.s) * 0.08
	local rise = math.sin(gator.lift * math.pi) * 0.9
	gator.model:PivotTo(CFrame.new(after + Vector3.new(0, bob + rise, 0)) * CFrame.Angles(0, gator.yaw, 0))
end

local function anyoneNear(): boolean
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position * Vector3.new(1, 0, 1) - CENTER).Magnitude < ACTIVE_RANGE then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------

-- Someone is in the moat: the nearest free alligator races over to bite. `bite`
-- runs when it gets them; `stillIn` says whether they're still in the water
-- (if not, it gives up). With no alligators the bite happens at once.
function MoatGators.Attack(player: Player, stillIn: () -> boolean, bite: () -> ())
	for _, gator in gators do
		if gator.prey == player then
			return -- one's already on its way
		end
	end
	local root = rootOf(player)
	if not root or asleep then
		return
	end
	local target = nearestS(root.Position)
	local best: Gator? = nil
	local bestDistance = math.huge
	for _, gator in gators do
		local distance = math.abs(ringDelta(gator.s, target))
		if not gator.prey and distance < bestDistance then
			best, bestDistance = gator, distance
		end
	end
	if not best then
		bite()
		return
	end
	best.prey = player
	best.stillIn = stillIn
	best.bite = bite
	best.attackStart = os.clock()
	play(best, HISS, 1.3, 1.1)
end

function MoatGators.Init()
	local template = ServerStorage:FindFirstChild("Moat_Alligator_Template") :: Model?
	if not (template and template.PrimaryPart) then
		warn("[MoatGators] ServerStorage.Moat_Alligator_Template (with a Root PrimaryPart) is missing")
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "MoatGators"
	folder.Parent = workspace

	local now = os.clock()
	for i = 1, COUNT do
		local model = template:Clone()
		model.Name = "Moat_Alligator_" .. i
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		local root = model.PrimaryPart :: BasePart
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "GatorEmitter"
		emitter:SetDistanceAttenuation({ [0] = 1, [25] = 0.5, [90] = 0 })
		emitter.Parent = root
		model:SetAttribute("Mood", "Swim")
		model:SetAttribute("SnapAt", 0)
		CollectionService:AddTag(model, "MoatGator")

		local gator: Gator = {
			model = model,
			root = root,
			s = (i - 1) / COUNT * LENGTH + random:NextNumber(0, 20),
			off = random:NextNumber(-SIDE_ROOM, SIDE_ROOM),
			offGoal = 0,
			dir = if random:NextNumber() < 0.5 then 1 else -1,
			speed = random:NextNumber(SWIM_SPEED[1], SWIM_SPEED[2]),
			yaw = 0,
			nextWhim = now + random:NextNumber(2, 10),
			lastSnap = 0,
			nextHiss = now + random:NextNumber(HISS_EVERY[1], HISS_EVERY[2]),
			lift = 0,
			prey = nil,
			attackStart = 0,
			bite = nil,
			stillIn = nil,
		}
		gator.offGoal = gator.off
		local ahead = worldAt(gator.s + gator.dir, gator.off) - worldAt(gator.s, gator.off)
		gator.yaw = math.atan2(-ahead.X, -ahead.Z)
		model:PivotTo(CFrame.new(worldAt(gator.s, gator.off)) * CFrame.Angles(0, gator.yaw, 0))
		model.Parent = folder
		table.insert(gators, gator)
	end

	local function checkSpell()
		asleep = workspace:GetAttribute("CastleSpellBroken") == true
		if asleep then
			for _, gator in gators do
				gator.prey, gator.bite, gator.stillIn = nil, nil, nil
			end
		end
	end
	workspace:GetAttributeChangedSignal("CastleSpellBroken"):Connect(checkSpell)
	checkSpell()

	local checkTimer = 0
	local active = false
	RunService.Heartbeat:Connect(function(dt)
		checkTimer -= dt
		if checkTimer <= 0 then
			checkTimer = 1
			active = anyoneNear()
		end
		if not active then
			return
		end
		local now = os.clock()
		for _, gator in gators do
			step(gator, dt, now)
		end
	end)
end

return MoatGators
