-- GhostDeerHerd: the six evil ghost deer of the creepy forest (server).
-- There are only HERD_SIZE deer in the whole forest, shared by every player. They
-- wander between the creepy trees, and every so often one fades in beside the
-- dirt path ahead of a player and crosses it. Only one deer may be near
-- (NEAR_RADIUS) any player at a time: deer won't wander towards a player who
-- already has one nearby, and if a second one ends up close anyway it screams
-- and fades away.
-- Walk right up to a deer and it stops and stares at you; get too close and it
-- screams and fades away, then reappears somewhere far from everyone.
--
-- The server only decides where each deer goes. Each deer is a Configuration in
-- ReplicatedStorage.GhostDeerHerd with these attributes, and GhostDeer.client.luau
-- draws it, works out where it is at any moment and plays its sounds:
--   From, To (Vector3, ground level), Speed, MoveStart (server time): its walk
--   Shown (bool), ShownAt (server time): fading in or out over FADE_TIME
--   Mode: Wander, Pause, Stare, Cross or Gone;  StareAt: UserId it stares at

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostDeerHerd = {}

local HERD_SIZE = 6
local ZONE_MIN_Z = 1600 -- just inside the archway, all the way up to the mountain
local ZONE_MAX_Z = 2750
local ZONE_HALF_WIDTH = 230
local NEAR_RADIUS = 90 -- only one deer may be this close to a player
local STARE_RADIUS = 28
local RESUME_RADIUS = 36 -- a staring deer walks on once you're this far away
local VANISH_RADIUS = 13
local WALK_SPEED = 4.5
local CROSS_SPEED = 7
local FADE_TIME = 1.6 -- seconds to fade in or out (the client uses the same)
local CROSS_INTERVAL = { 16, 32 } -- seconds between path crossings in front of each player
local PATH_CLEARANCE = 10 -- deer don't stop on the path
local TICK = 0.2

type Deer = {
	config: Configuration,
	from: Vector3,
	to: Vector3,
	speed: number,
	moveStart: number,
	shown: boolean,
	mode: string,
	pauseUntil: number,
	goneUntil: number,
	nextPlan: ((Deer, number) -> ())?,
}

local herd: { Deer } = {}
local nextCross: { [Player]: number } = {}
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
	local wiggle = 14 * math.sin((z - 1560) / 30) * smoothstep(1556, 1575, z) * (1 - smoothstep(1700, 1760, z))
	local amplitude = 125 * smoothstep(1690, 1800, z) * (1 - smoothstep(2650, 2760, z))
	local x = wiggle + amplitude * (math.sin((z - 1700) / 80) + 0.25 * math.sin((z - 1700) / 31 + 0.7))
	return math.clamp(x, -160, 160)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function clampToZone(position: Vector3): Vector3
	return Vector3.new(
		math.clamp(position.X, -ZONE_HALF_WIDTH, ZONE_HALF_WIDTH),
		0,
		math.clamp(position.Z, ZONE_MIN_Z, ZONE_MAX_Z)
	)
end

local function offPath(position: Vector3): Vector3
	local fromPath = position.X - pathX(position.Z)
	if math.abs(fromPath) < PATH_CLEARANCE then
		local side = if fromPath < 0 then -1 else 1
		return Vector3.new(pathX(position.Z) + side * PATH_CLEARANCE, 0, position.Z)
	end
	return position
end

local function inForest(position: Vector3, margin: number): boolean
	return position.Z > ZONE_MIN_Z - margin
		and position.Z < ZONE_MAX_Z + margin
		and math.abs(position.X) < ZONE_HALF_WIDTH + margin
end

local function positionOf(deer: Deer, now: number): Vector3
	local route = deer.to - deer.from
	local length = route.Magnitude
	if length < 0.01 or deer.speed <= 0 then
		return deer.from
	end
	return deer.from + route.Unit * math.min(deer.speed * math.max(now - deer.moveStart, 0), length)
end

local function hasArrived(deer: Deer, now: number): boolean
	return deer.speed <= 0 or now >= deer.moveStart + (deer.to - deer.from).Magnitude / deer.speed
end

type PlayerSpot = { player: Player, position: Vector3, look: Vector3 }

local function playersInForest(): { PlayerSpot }
	local spots = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and inForest(root.Position, NEAR_RADIUS) then
			table.insert(spots, { player = player, position = flat(root.Position), look = root.CFrame.LookVector })
		end
	end
	return spots
end

---------------------------------------------------------------------------
-- Telling the clients
---------------------------------------------------------------------------

local function setWalk(deer: Deer, from: Vector3, to: Vector3, speed: number, now: number)
	deer.from, deer.to, deer.speed, deer.moveStart = from, to, speed, now
	deer.config:SetAttribute("From", from)
	deer.config:SetAttribute("To", to)
	deer.config:SetAttribute("Speed", speed)
	deer.config:SetAttribute("MoveStart", now)
end

local function setMode(deer: Deer, mode: string, stareAt: number?)
	deer.mode = mode
	deer.config:SetAttribute("Mode", mode)
	deer.config:SetAttribute("StareAt", stareAt or 0)
end

local function setShown(deer: Deer, shown: boolean, now: number)
	deer.shown = shown
	deer.config:SetAttribute("Shown", shown)
	deer.config:SetAttribute("ShownAt", now)
end

local function stopAt(deer: Deer, position: Vector3, now: number)
	setWalk(deer, position, position, 0, now)
end

---------------------------------------------------------------------------
-- Choosing where to go
---------------------------------------------------------------------------

-- Is any other visible deer already near a player who is near this point?
local function crowdsAPlayer(deer: Deer, point: Vector3, players: { PlayerSpot }, now: number): boolean
	for _, spot in players do
		if (point - spot.position).Magnitude < NEAR_RADIUS + 10 then
			for _, other in herd do
				if other ~= deer and other.mode ~= "Gone" then
					local otherPosition = positionOf(other, now)
					if (otherPosition - spot.position).Magnitude < NEAR_RADIUS + 10
						or (other.to - spot.position).Magnitude < NEAR_RADIUS + 10
					then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Somewhere in the forest well away from every player and the other deer.
local function faraway(deer: Deer, players: { PlayerSpot }, now: number): Vector3
	local best, bestScore = nil, -math.huge
	for _ = 1, 25 do
		local point = offPath(Vector3.new(
			random:NextNumber(-ZONE_HALF_WIDTH, ZONE_HALF_WIDTH),
			0,
			random:NextNumber(ZONE_MIN_Z, ZONE_MAX_Z)
		))
		local score = math.huge
		for _, spot in players do
			score = math.min(score, (point - spot.position).Magnitude - NEAR_RADIUS - 40)
		end
		for _, other in herd do
			if other ~= deer and other.mode ~= "Gone" then
				score = math.min(score, (point - positionOf(other, now)).Magnitude - 40)
			end
		end
		if score >= 0 then
			return point
		elseif score > bestScore then
			best, bestScore = point, score
		end
	end
	return best :: Vector3
end

local function wander(deer: Deer, players: { PlayerSpot }, now: number)
	local here = positionOf(deer, now)
	for _ = 1, 12 do
		local target
		if random:NextNumber() < 0.3 then
			-- over to the other side of the path
			local side = if here.X < pathX(here.Z) then 1 else -1
			local z = here.Z + random:NextNumber(-20, 20)
			target = Vector3.new(pathX(z) + side * random:NextNumber(20, 50), 0, z)
		else
			local angle = random:NextNumber(0, math.pi * 2)
			local distance = random:NextNumber(25, 70)
			target = here + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		end
		target = offPath(clampToZone(target))
		if not crowdsAPlayer(deer, target, players, now) then
			setWalk(deer, here, target, WALK_SPEED, now)
			setMode(deer, "Wander")
			return
		end
	end
	stopAt(deer, here, now)
	setMode(deer, "Pause")
	deer.pauseUntil = now + 2
end

-- Fades the deer away (it screams), then runs nextPlan (or reappears far away).
local function fadeAway(deer: Deer, now: number, nextPlan: ((Deer, number) -> ())?)
	stopAt(deer, positionOf(deer, now), now)
	setShown(deer, false, now)
	setMode(deer, "Gone")
	deer.goneUntil = now + FADE_TIME + random:NextNumber(0.5, 2)
	deer.nextPlan = nextPlan
end

local function reappearFarAway(deer: Deer, now: number)
	local spot = faraway(deer, playersInForest(), now)
	stopAt(deer, spot, now)
	setShown(deer, true, now)
	setMode(deer, "Pause")
	deer.pauseUntil = now + FADE_TIME + random:NextNumber(1, 4)
end

-- Plans a crossing of the path a little way ahead of a player.
local function crossingFor(spot: PlayerSpot): (Deer, number) -> ()
	local ahead = if spot.look.Z < 0 then -1 else 1
	local z = math.clamp(spot.position.Z + ahead * random:NextNumber(35, 70), ZONE_MIN_Z, ZONE_MAX_Z)
	local side = if random:NextNumber() < 0.5 then -1 else 1
	local start = clampToZone(Vector3.new(pathX(z) - side * random:NextNumber(30, 45), 0, z + random:NextNumber(-6, 6)))
	local finish = clampToZone(Vector3.new(pathX(z) + side * random:NextNumber(30, 45), 0, z + random:NextNumber(-6, 6)))
	return function(deer: Deer, now: number)
		setWalk(deer, start, finish, CROSS_SPEED, now + FADE_TIME * 0.5)
		setShown(deer, true, now)
		setMode(deer, "Cross")
	end
end

---------------------------------------------------------------------------
-- Every tick
---------------------------------------------------------------------------

local function update()
	local now = workspace:GetServerTimeNow()
	local players = playersInForest()

	for _, deer in herd do
		if deer.mode == "Gone" then
			if now >= deer.goneUntil then
				local plan = deer.nextPlan or reappearFarAway
				deer.nextPlan = nil
				plan(deer, now)
			end
			continue
		end

		local position = positionOf(deer, now)
		local closest, closestDistance = nil, math.huge
		for _, spot in players do
			local distance = (spot.position - position).Magnitude
			if distance < closestDistance then
				closest, closestDistance = spot, distance
			end
		end

		if closestDistance < VANISH_RADIUS then
			fadeAway(deer, now)
		elseif closest and closestDistance < STARE_RADIUS and deer.mode ~= "Cross" then
			if deer.mode ~= "Stare" then
				stopAt(deer, position, now)
				setMode(deer, "Stare", closest.player.UserId)
			end
		elseif deer.mode == "Stare" then
			if closestDistance > RESUME_RADIUS then
				wander(deer, players, now)
			end
		elseif deer.mode == "Cross" then
			if hasArrived(deer, now) then
				fadeAway(deer, now) -- crossed over: screams and fades back into the trees
			end
		elseif deer.mode == "Wander" then
			if hasArrived(deer, now) then
				setMode(deer, "Pause")
				deer.pauseUntil = now + random:NextNumber(2, 6)
			end
		elseif deer.mode == "Pause" and now >= deer.pauseUntil then
			wander(deer, players, now)
		end
	end

	-- Only one deer near each player: any extras scream and fade away.
	for _, spot in players do
		local keep, keepScore = nil, math.huge
		local near = {}
		for _, deer in herd do
			if deer.mode ~= "Gone" then
				local distance = (positionOf(deer, now) - spot.position).Magnitude
				if distance < NEAR_RADIUS then
					table.insert(near, deer)
					local score = if deer.mode == "Cross" then -1 else distance
					if score < keepScore then
						keep, keepScore = deer, score
					end
				end
			end
		end
		for _, deer in near do
			if deer ~= keep then
				fadeAway(deer, now)
			end
		end

		-- Now and then a deer crosses the path ahead of this player.
		local playerTime = nextCross[spot.player]
		if not playerTime then
			nextCross[spot.player] = now + random:NextNumber(6, 12)
		elseif now >= playerTime and inForest(spot.position, 0) then
			nextCross[spot.player] = now + random:NextNumber(CROSS_INTERVAL[1], CROSS_INTERVAL[2])
			if #near == 0 then
				-- the deer furthest from everyone comes over to cross
				local chosen, furthest = nil, -1
				for _, deer in herd do
					if deer.mode ~= "Gone" and deer.mode ~= "Cross" then
						local distance = math.huge
						for _, other in players do
							distance = math.min(distance, (positionOf(deer, now) - other.position).Magnitude)
						end
						if distance > furthest then
							chosen, furthest = deer, distance
						end
					end
				end
				if chosen then
					fadeAway(chosen, now, crossingFor(spot))
				end
			end
		end
	end
end

function GhostDeerHerd.Init()
	local folder = Instance.new("Folder")
	folder.Name = "GhostDeerHerd"
	folder:SetAttribute("FadeTime", FADE_TIME)

	local now = workspace:GetServerTimeNow()
	for index = 1, HERD_SIZE do
		local config = Instance.new("Configuration")
		config.Name = "Deer" .. index
		config.Parent = folder
		local deer: Deer = {
			config = config,
			from = Vector3.zero,
			to = Vector3.zero,
			speed = 0,
			moveStart = now,
			shown = false,
			mode = "Pause",
			pauseUntil = now + random:NextNumber(0, 5),
			goneUntil = 0,
			nextPlan = nil,
		}
		table.insert(herd, deer)
		stopAt(deer, faraway(deer, {}, now), now)
		setShown(deer, true, now - FADE_TIME)
		setMode(deer, "Pause")
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		nextCross[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			update()
		end
	end)
end

return GhostDeerHerd
