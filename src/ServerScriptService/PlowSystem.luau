-- PlowSystem: the Cassmoor Public Works snow plows.
-- Two plow trucks (Models tagged "SnowPlow", built in Studio, each with a Bay
-- attribute and an invisible "Root" part that everything else is welded to) wait in
-- bays 1 and 2 of the Public Works Facility. Every so often one rolls up its bay
-- door, drives out with its amber beacons flashing and plows a route. Between them
-- they clear both lanes of every paved road (the centre lines are in PlowRoads);
-- the dirt and gravel roads are left alone:
--   * Plow 1 (route A): up Main Street to Hemlock Road, all the way round Hemlock
--     Road and Fox Hollow Road (into Sugarbush Lane, Birch Court and Tamarack Court
--     and round their turnarounds), back up Main Street, out along North Pole Lane
--     and home.
--   * Plow 2 (route B): down Main Street into Holly Berry Lane and Cedar Bend Road,
--     round Hemlock Road and Fox Hollow Road the other way, down Main Street again
--     into Juniper Court and up Frostbite Pass, then west to the end of Market
--     Crossroad, out to the town park and home.
-- The roads are dusted with snow (patches made here, one per lane every few
-- studs). A passing plow scrapes its lane clear and the snow slowly falls back.
-- The trucks follow the roads up and down hills and tilt with the slope.
-- Watch out in the road: a plow honks at players in front of it, and anyone it
-- hits is thrown aside and hurt.
-- Only the Root moves (it is anchored and its CFrame is set every frame), so very
-- little has to be sent to clients.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PlowRoads = require(script.Parent.PlowRoads)

local PlowSystem = {}

local TAG = "SnowPlow"

local ROAD_Y = 0.43 -- the top of the flat town roads and the Public Works lot
local ABOVE_ROAD = 0.03 -- plows drive this far above the traced road tops
local LANE_OFFSET = 4.5 -- plows keep right, this far from the centre line
local ROOT_OFFSET = CFrame.new(0, 2.6, -1.5) -- the Root, relative to the truck's base (forward is -Z)
local ROAD_SPEED = 24 -- studs per second (players run at 16)
local YARD_SPEED = 7 -- in the garage
local LOT_SPEED = 14 -- crossing the parking lot
local LOOK_AHEAD = 7 -- studs; the truck steers towards this far ahead on its route

local FIRST_TRIP_DELAY = { 25, 70 } -- seconds after the server starts
local TIME_BETWEEN_TRIPS = { 70, 160 }
local DOOR_TIME = 2.5

-- Being hit
local HIT_HALF_WIDTH = 7.5 -- the blade is 14 wide
local HIT_FRONT = -17.5 -- local Z of the front of the blade (forward is -Z)
local HIT_BACK = 12
local HIT_DAMAGE = 25
local HIT_COOLDOWN = 2
local KNOCK_SPEED = 70
local KNOCK_LIFT = 38
local HONK_DISTANCE = 45
local HONK_COOLDOWN = 5

-- Snow on the roads
local SNOW_PATCH_LENGTH = 14
local SNOW_PATCH_WIDTH = 8.6
local SNOW_TRANSPARENCY = 0.28 -- a fresh layer of snow
local SNOW_REGROW_TIME = 240 -- seconds for a plowed lane to fill back in
local CLEAR_RADIUS = 7.5

local ENGINE_ASSET = "rbxassetid://9112908684" -- "Zamboni Ice Surfacer 2 (SFX)", Pro Sound Effects
local HORN_ASSET = "rbxassetid://9114075901" -- "Diesel Truck Horn Air Horn Exterior 3 (SFX)", Pro Sound Effects
local BEACON_ON = Color3.fromRGB(255, 150, 20)
local BEACON_OFF = Color3.fromRGB(90, 50, 10)

-- Points on the flat town roads (x, z), matching the map built in Studio. The long
-- roads come from PlowRoads.
local FORK = Vector3.new(290, ROAD_Y, 247) -- where Market Crossroad splits east of town
local FOUR_WAY = Vector3.new(-22.9, ROAD_Y, 246.7) -- the four-way stop on Main Street
local MARKET_WEST_END = Vector3.new(-188, ROAD_Y, 246.7)
local PARK_LOT = Vector3.new(462, ROAD_Y, 452)
local LOT_EXIT = Vector3.new(440, ROAD_Y, 64)
-- where Hemlock Road leaves Main Street, and where Fox Hollow Road leaves Hemlock Road
local HEMLOCK_NORTH = Vector3.new(22, 0, -540)
local HEMLOCK_SOUTH = Vector3.new(0, 0, 1070)
local FOX_HOLLOW_NORTH = Vector3.new(-590, 0, -150)
local FOX_HOLLOW_SOUTH = Vector3.new(-588, 0, 800)
local FOX_HOLLOW_COURTS = { "sugarbush", "birch", "tamarack" }
local TURN_POINTS = 14 -- points on the circle a plow drives round a turnaround

type Waypoint = { position: Vector3, speed: number }

type Plow = {
	model: Model,
	root: BasePart,
	bay: number,
	door: BasePart?,
	home: CFrame, -- the truck's base in its bay, facing out
	route: { Waypoint },
	state: string, -- Parked, Driving
	distance: number, -- how far along the route
	lengths: { number }, -- cumulative distance to each waypoint
	facing: Vector3,
	position: Vector3,
	slope: number, -- rise over run of the road under the truck
	engine: AudioPlayer?,
	horn: AudioPlayer?,
	spray: ParticleEmitter?,
	beacons: { BasePart },
	lastHonk: number,
}

local plows: { Plow } = {}
local lastHit: { [Player]: number } = {}

---------------------------------------------------------------------------
-- Routes
---------------------------------------------------------------------------

local function reversed(points: { Vector3 }): { Vector3 }
	local out = {}
	for i = #points, 1, -1 do
		table.insert(out, points[i])
	end
	return out
end

local function append(list: { Vector3 }, points: { Vector3 })
	for _, point in points do
		if #list == 0 or (list[#list] - point).Magnitude > 0.5 then
			table.insert(list, point)
		end
	end
end

local function rightOf(direction: Vector3): Vector3
	return Vector3.new(-direction.Z, 0, direction.X)
end

local function flatDirection(from: Vector3, to: Vector3): Vector3?
	local d = (to - from) * Vector3.new(1, 0, 1)
	return if d.Magnitude > 0.01 then d.Unit else nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- A traced road from PlowRoads, as points on top of the asphalt.
local function roadLine(name: string): { Vector3 }
	local points = {}
	for _, p in PlowRoads.lines[name] do
		table.insert(points, Vector3.new(p[1], p[2] + ABOVE_ROAD, p[3]))
	end
	return points
end

local function nearestIndex(points: { Vector3 }, at: Vector3): number
	local best, index = math.huge, 1
	for i, point in points do
		local d = flatDistance(point, at)
		if d < best then
			best, index = d, i
		end
	end
	return index
end

-- The stretch of a road from the point nearest `from` to the point nearest `to`.
local function between(points: { Vector3 }, from: Vector3, to: Vector3): { Vector3 }
	local i, j = nearestIndex(points, from), nearestIndex(points, to)
	local out = {}
	for k = i, j, if i <= j then 1 else -1 do
		table.insert(out, points[k])
	end
	return out
end

-- A dead-end road: out to the end, once round its turnaround (keeping the middle on
-- the plow's left, as traffic does) and back. With no turnaround it turns in the road.
local function outAndBack(name: string): { Vector3 }
	local points = roadLine(name)
	local turnaround = PlowRoads.turnarounds[name]
	if not turnaround then
		local out = {}
		append(out, points)
		append(out, reversed(points))
		return out
	end
	local centre = Vector3.new(turnaround[1], turnaround[2] + ABOVE_ROAD, turnaround[3])
	local radius = turnaround[4]
	local spur = {}
	for _, point in points do
		if flatDistance(point, centre) > radius - 2 then
			table.insert(spur, point)
		end
	end
	if #spur == 0 then
		spur = { points[1] }
	end
	local entry = spur[#spur]
	local ringRadius = math.max(radius - 9, 6) -- the lane offset moves it back out
	local start = math.atan2(entry.Z - centre.Z, entry.X - centre.X)
	local ring = {}
	for k = 0, TURN_POINTS do
		local angle = start - k / TURN_POINTS * math.pi * 2
		table.insert(ring, centre + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ringRadius)
	end
	local out = {}
	append(out, spur)
	append(out, ring)
	append(out, reversed(spur))
	return out
end

-- Fox Hollow Road from one end to the other, popping into each court on the way
-- (only when driving the courts too).
local function foxHollow(forwards: boolean, withCourts: boolean): { Vector3 }
	local points = roadLine("fox_hollow")
	local courtAt = {}
	if withCourts then
		for _, court in FOX_HOLLOW_COURTS do
			local first = PlowRoads.lines[court][1]
			courtAt[nearestIndex(points, Vector3.new(first[1], 0, first[3]))] = court
		end
	end
	local out = {}
	local from, to, step = 1, #points, 1
	if not forwards then
		from, to, step = #points, 1, -1
	end
	for i = from, to, step do
		append(out, { points[i] })
		if courtAt[i] then
			append(out, outAndBack(courtAt[i]))
			append(out, { points[i] })
		end
	end
	return out
end

-- Turns a list of road centre points into the lane the plow drives in (keeping
-- right), with a wide turn wherever the route doubles back on itself.
local function toLane(points: { Vector3 }): { Vector3 }
	local lane = {}
	for i, point in points do
		local before = if i > 1 then flatDirection(points[i - 1], point) else nil
		local after = if i < #points then flatDirection(point, points[i + 1]) else nil
		if before and after and before:Dot(after) < -0.5 then
			-- a U-turn: swing out across the road
			table.insert(lane, point + rightOf(before) * LANE_OFFSET - before * 6)
			table.insert(lane, point + before * 3)
			table.insert(lane, point - rightOf(before) * LANE_OFFSET - before * 6)
		else
			local direction = (before or Vector3.zero) + (after or Vector3.zero)
			direction = if direction.Magnitude > 0.01 then direction.Unit else (before or after or Vector3.zAxis)
			table.insert(lane, point + rightOf(direction) * LANE_OFFSET)
		end
	end
	return lane
end

-- The full trip for a plow: out of its bay, through the lot, along its roads and back.
local function buildRoute(home: CFrame, roads: { Vector3 }): { Waypoint }
	-- out of the bay, across the apron and into the lot
	local yardOut = {
		home.Position,
		home.Position + home.LookVector * 30,
		home.Position + home.LookVector * 62,
		home.Position + home.LookVector * 130,
	}
	local trip = {}
	append(trip, { LOT_EXIT })
	append(trip, roads)
	append(trip, { LOT_EXIT })
	local lane = toLane(trip)

	-- creep through the garage, then cross the lot a bit faster
	local yardSpeeds = { YARD_SPEED, YARD_SPEED, LOT_SPEED, LOT_SPEED }
	local route: { Waypoint } = {}
	for i, point in yardOut do
		table.insert(route, { position = Vector3.new(point.X, ROAD_Y, point.Z), speed = yardSpeeds[i] })
	end
	for _, point in lane do
		table.insert(route, { position = point, speed = ROAD_SPEED })
	end
	for i = #yardOut, 1, -1 do
		local point = yardOut[i]
		table.insert(route, { position = Vector3.new(point.X, ROAD_Y, point.Z), speed = yardSpeeds[i] })
	end
	return route
end

local function routeRoads(bay: number): { Vector3 }
	local main = roadLine("main")
	local hemlock = roadLine("hemlock")
	local northEnd = main[#main]
	local southEnd = main[1]
	local roads = {}
	if bay == 1 then
		-- Route A: Hemlock Road and Fox Hollow Road with their courts, then north
		append(roads, { FORK, FOUR_WAY })
		append(roads, between(main, FOUR_WAY, HEMLOCK_NORTH))
		append(roads, between(hemlock, HEMLOCK_NORTH, FOX_HOLLOW_NORTH))
		append(roads, foxHollow(true, true))
		append(roads, between(hemlock, FOX_HOLLOW_SOUTH, HEMLOCK_SOUTH))
		append(roads, between(main, HEMLOCK_SOUTH, FOUR_WAY))
		append(roads, between(main, FOUR_WAY, northEnd))
		append(roads, outAndBack("north_pole_lane"))
		append(roads, between(main, northEnd, FOUR_WAY))
		append(roads, { FORK })
	else
		-- Route B: the side streets, Hemlock and Fox Hollow the other way, the south end
		-- and Frostbite Pass, then Market Crossroad and the park
		local holly = PlowRoads.lines.holly_berry[1]
		local cedar = PlowRoads.lines.cedar_bend[1]
		local juniper = PlowRoads.lines.juniper[1]
		append(roads, { FORK, FOUR_WAY })
		append(roads, between(main, FOUR_WAY, Vector3.new(holly[1], 0, holly[3])))
		append(roads, outAndBack("holly_berry"))
		append(roads, between(main, Vector3.new(holly[1], 0, holly[3]), Vector3.new(cedar[1], 0, cedar[3])))
		append(roads, outAndBack("cedar_bend"))
		append(roads, between(main, Vector3.new(cedar[1], 0, cedar[3]), HEMLOCK_SOUTH))
		append(roads, between(hemlock, HEMLOCK_SOUTH, FOX_HOLLOW_SOUTH))
		append(roads, foxHollow(false, false))
		append(roads, between(hemlock, FOX_HOLLOW_NORTH, HEMLOCK_NORTH))
		append(roads, between(main, HEMLOCK_NORTH, Vector3.new(juniper[1], 0, juniper[3])))
		append(roads, outAndBack("juniper"))
		append(roads, between(main, Vector3.new(juniper[1], 0, juniper[3]), southEnd))
		append(roads, outAndBack("frostbite_pass"))
		append(roads, between(main, southEnd, FOUR_WAY))
		append(roads, { MARKET_WEST_END, FOUR_WAY, FORK, PARK_LOT, FORK })
	end
	return roads
end

---------------------------------------------------------------------------
-- Snow on the roads
---------------------------------------------------------------------------

local GRID = 16
local snowGrid: { [string]: { BasePart } } = {}
local plowedAt: { [BasePart]: number } = {}

local function gridKey(x: number, z: number): string
	return math.floor(x / GRID) .. "," .. math.floor(z / GRID)
end

local function makeRoadSnow()
	local folder = Instance.new("Folder")
	folder.Name = "Road_Snow"
	-- every stretch of paved road, as pairs of points on its centre line
	local lines = {
		{ FORK, FOUR_WAY },
		{ FOUR_WAY, MARKET_WEST_END },
		{ FORK, LOT_EXIT },
		{ FORK, PARK_LOT },
	}
	for name in PlowRoads.lines do
		local points = roadLine(name)
		for i = 1, #points - 1 do
			table.insert(lines, { points[i] - Vector3.yAxis * ABOVE_ROAD, points[i + 1] - Vector3.yAxis * ABOVE_ROAD })
		end
	end

	for _, line in lines do
		local a, b = line[1], line[2]
		local direction = (b - a).Unit
		local flat = flatDirection(a, b)
		local length = (b - a).Magnitude
		if not flat or length < 1 then
			continue
		end
		local count = math.max(1, math.floor(length / SNOW_PATCH_LENGTH + 0.5))
		local step = length / count
		for i = 0, count - 1 do
			local centre = a + direction * (step * (i + 0.5))
			for _, side in { -1, 1 } do
				local position = centre + rightOf(flat) * side * LANE_OFFSET
				local patch = Instance.new("Part")
				patch.Name = "Road_Snow_Patch"
				patch.Anchored = true
				patch.CanCollide = false
				patch.CanQuery = false
				patch.CanTouch = false
				patch.CastShadow = false
				patch.Material = Enum.Material.Snow
				patch.Color = Color3.fromRGB(236, 242, 248)
				patch.Transparency = SNOW_TRANSPARENCY
				patch.Size = Vector3.new(SNOW_PATCH_WIDTH, 0.04, step + 0.3)
				local surface = Vector3.new(position.X, position.Y + 0.07, position.Z)
				patch.CFrame = CFrame.lookAt(surface, surface + direction)
				patch.Parent = folder
				local key = gridKey(position.X, position.Z)
				snowGrid[key] = snowGrid[key] or {}
				table.insert(snowGrid[key], patch)
			end
		end
	end
	folder.Parent = workspace
end

-- Scrapes the snow off the road under the blade.
local function plowSnow(at: Vector3)
	local now = os.clock()
	local gx, gz = math.floor(at.X / GRID), math.floor(at.Z / GRID)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local cell = snowGrid[(gx + dx) .. "," .. (gz + dz)]
			if cell then
				for _, patch in cell do
					local offset = (patch.Position - at) * Vector3.new(1, 0, 1)
					if offset.Magnitude < CLEAR_RADIUS and (plowedAt[patch] == nil or now - plowedAt[patch] > 20) then
						plowedAt[patch] = now
						TweenService:Create(patch, TweenInfo.new(0.4), { Transparency = 1 }):Play()
					end
				end
			end
		end
	end
end

-- Lets plowed lanes slowly fill back in with snow.
local function regrowSnow()
	while true do
		task.wait(5)
		local now = os.clock()
		for patch, time in plowedAt do
			local amount = math.clamp((now - time) / SNOW_REGROW_TIME, 0, 1)
			local transparency = 1 + (SNOW_TRANSPARENCY - 1) * amount
			if math.abs(patch.Transparency - transparency) > 0.03 or amount >= 1 then
				patch.Transparency = transparency
			end
			if amount >= 1 then
				plowedAt[patch] = nil
			end
		end
	end
end

---------------------------------------------------------------------------
-- The trucks
---------------------------------------------------------------------------

local function makeSounds(plow: Plow)
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "PlowEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [30] = 0.75, [90] = 0.3, [160] = 0 })
	emitter.Parent = plow.root

	local function sound(name: string, asset: string, volume: number, looping: boolean): AudioPlayer
		local player = Instance.new("AudioPlayer")
		player.Name = name
		player.Asset = asset
		player.Volume = volume
		player.Looping = looping
		player.Parent = plow.root
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = player
		return player
	end
	plow.engine = sound("PlowEngine", ENGINE_ASSET, 1.4, true)
	plow.horn = sound("PlowHorn", HORN_ASSET, 1.8, false)
end

-- Snow thrown off the right end of the blade.
local function makeSpray(plow: Plow)
	local blade = plow.model:FindFirstChild("Plow_Blade")
	if not blade or not blade:IsA("BasePart") then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SprayAttachment"
	attachment.Position = Vector3.new(blade.Size.X / 2, -1, 0)
	attachment.Parent = blade
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "SnowSpray"
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	spray.LightEmission = 0.2
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.5) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(0.6, 1.2)
	spray.Rate = 60
	spray.Speed = NumberRange.new(14, 22)
	spray.SpreadAngle = Vector2.new(25, 25)
	spray.Acceleration = Vector3.new(0, -30, 0)
	spray.EmissionDirection = Enum.NormalId.Right
	spray.Enabled = false
	spray.Parent = attachment
	plow.spray = spray
end

local function setDoor(plow: Plow, open: boolean)
	local door = plow.door
	if not door then
		return
	end
	local closedHeight = door:GetAttribute("ClosedHeight") or 17.55
	local top = 18 -- the doors roll up into a housing at this height
	local height = if open then 0.6 else closedHeight
	local position = Vector3.new(door.Position.X, top - height / 2, door.Position.Z)
	TweenService:Create(door, TweenInfo.new(DOOR_TIME, Enum.EasingStyle.Sine), {
		Size = Vector3.new(door.Size.X, height, door.Size.Z),
		CFrame = CFrame.new(position) * door.CFrame.Rotation,
	}):Play()
	task.wait(DOOR_TIME)
end

local function placeTruck(plow: Plow)
	-- tilt nose up or down with the road
	local ahead = plow.facing + Vector3.yAxis * plow.slope
	local base = CFrame.lookAt(plow.position, plow.position + ahead)
	plow.root.CFrame = base * ROOT_OFFSET
end

local function setBeacons(plow: Plow, on: boolean)
	for _, beacon in plow.beacons do
		beacon.Color = if on then BEACON_ON else BEACON_OFF
		local light = beacon:FindFirstChildWhichIsA("PointLight")
		if light then
			light.Enabled = on
		end
	end
end

-- Where along the route `distance` is, and the speed there.
local function pointAt(plow: Plow, distance: number): (Vector3, number)
	local route, lengths = plow.route, plow.lengths
	if distance <= 0 then
		return route[1].position, route[1].speed
	end
	for i = 2, #route do
		if lengths[i] >= distance then
			local segment = lengths[i] - lengths[i - 1]
			local t = if segment > 0 then (distance - lengths[i - 1]) / segment else 1
			return route[i - 1].position:Lerp(route[i].position, t), math.min(route[i - 1].speed, route[i].speed)
		end
	end
	return route[#route].position, route[#route].speed
end

local function startTrip(plow: Plow)
	plow.state = "Leaving"
	if plow.engine then
		plow.engine.TimePosition = 0
		plow.engine:Play()
	end
	setDoor(plow, true)
	plow.distance = 0
	plow.position = plow.home.Position
	plow.facing = plow.home.LookVector
	plow.state = "Driving"
end

local function endTrip(plow: Plow)
	plow.state = "Parking"
	if plow.spray then
		plow.spray.Enabled = false
	end
	setDoor(plow, false)
	-- turn round behind the closed door, ready to drive out next time
	plow.position = plow.home.Position
	plow.facing = plow.home.LookVector
	plow.slope = 0
	placeTruck(plow)
	setBeacons(plow, false)
	if plow.engine then
		plow.engine:Stop()
	end
	plow.state = "Parked"
	task.delay(math.random(TIME_BETWEEN_TRIPS[1], TIME_BETWEEN_TRIPS[2]), startTrip, plow)
end

local function knockAside(plow: Plow, player: Player, root: BasePart, localX: number)
	local now = os.clock()
	if lastHit[player] and now - lastHit[player] < HIT_COOLDOWN then
		return
	end
	lastHit[player] = now
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:TakeDamage(HIT_DAMAGE)
	end
	-- thrown forward and off to whichever side of the blade they were on
	local side = plow.root.CFrame.RightVector * (if localX >= 0 then 1 else -1)
	local away = (plow.facing * 0.6 + side).Unit
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.MaxForce = math.huge
	push.VectorVelocity = away * KNOCK_SPEED + Vector3.yAxis * KNOCK_LIFT
	push.Parent = root
	Debris:AddItem(push, 0.2)
	Debris:AddItem(attachment, 0.2)
	if plow.horn then
		plow.horn.TimePosition = 0
		plow.horn:Play()
	end
end

-- Honks at players ahead in the road, and throws aside anyone it hits.
local function watchForPlayers(plow: Plow, now: number)
	local rootCFrame = plow.root.CFrame
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 and not player:GetAttribute("OnSleigh") then
			local offset = rootCFrame:PointToObjectSpace(root.Position)
			if math.abs(offset.X) < HIT_HALF_WIDTH and offset.Z > HIT_FRONT and offset.Z < HIT_BACK and offset.Y > -4 and offset.Y < 10 then
				knockAside(plow, player, root, offset.X)
			elseif math.abs(offset.X) < HIT_HALF_WIDTH + 2 and offset.Z < 0 and offset.Z > -HONK_DISTANCE and math.abs(offset.Y) < 10 then
				if now - plow.lastHonk > HONK_COOLDOWN and plow.horn then
					plow.lastHonk = now
					plow.horn.TimePosition = 0
					plow.horn:Play()
				end
			end
		end
	end
end

-- Keeps behind the Christmas lights sleigh (SleighRide.luau) when it's ahead in
-- the same lane, at its pace, instead of driving through the horses.
local function behindSleigh(plow: Plow, speed: number): number
	for _, sleigh in CollectionService:GetTagged("SleighRide") do
		local root = sleigh:IsA("Model") and sleigh.PrimaryPart
		if root and sleigh:GetAttribute("State") == "Touring" then
			local offset = plow.root.CFrame:PointToObjectSpace(root.Position)
			if math.abs(offset.X) < 5 and offset.Z < 0 and offset.Z > -45 and math.abs(offset.Y) < 12 then
				local sleighSpeed = sleigh:GetAttribute("Speed") or 0
				return if offset.Z > -28 then 0 else math.min(speed, sleighSpeed)
			end
		end
	end
	return speed
end

local function drive(plow: Plow, dt: number, now: number)
	local _, speed = pointAt(plow, plow.distance)
	-- slow down for sharp turns
	local ahead = pointAt(plow, plow.distance + LOOK_AHEAD)
	local toAhead = (ahead - plow.position) * Vector3.new(1, 0, 1)
	if toAhead.Magnitude > 0.5 then
		local wanted = toAhead.Unit
		local turn = math.acos(math.clamp(plow.facing:Dot(wanted), -1, 1))
		speed *= math.clamp(1 - turn / math.pi * 1.6, 0.3, 1)
		local blend = math.min(dt * 3, 1)
		local facing = plow.facing:Lerp(wanted, blend) * Vector3.new(1, 0, 1)
		if facing.Magnitude > 0.01 then
			plow.facing = facing.Unit
		end
	end

	speed = behindSleigh(plow, speed)

	plow.distance += speed * dt
	plow.position = pointAt(plow, plow.distance)
	local behind = pointAt(plow, plow.distance - 4)
	local front = pointAt(plow, plow.distance + 4)
	local run = flatDistance(front, behind)
	plow.slope = if run > 0.5 then math.clamp((front.Y - behind.Y) / run, -0.3, 0.3) else 0
	placeTruck(plow)

	local onRoad = speed > LOT_SPEED + 1
	if plow.spray then
		plow.spray.Enabled = onRoad
	end
	if plow.engine then
		plow.engine.PlaybackSpeed = 0.75 + speed / ROAD_SPEED * 0.4
	end
	plowSnow(plow.root.CFrame * Vector3.new(0, -2, -13))
	watchForPlayers(plow, now)

	if plow.distance >= plow.lengths[#plow.lengths] then
		task.spawn(endTrip, plow)
	end
end

local function addPlow(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local root = model:FindFirstChild("Root")
	local bay = model:GetAttribute("Bay")
	if not root or not root:IsA("BasePart") or type(bay) ~= "number" then
		warn("[PlowSystem] " .. model:GetFullName() .. " needs a Root part and a Bay attribute")
		return
	end
	local home = root.CFrame * ROOT_OFFSET:Inverse()
	home = CFrame.lookAt(Vector3.new(home.X, ROAD_Y, home.Z), Vector3.new(home.X, ROAD_Y, home.Z) + home.LookVector * Vector3.new(1, 0, 1))

	local doors = workspace:FindFirstChild("Bay_Doors", true)
	local door = doors and doors:FindFirstChild("Bay_Door_" .. bay)

	local beacons = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Name:match("^Beacon") then
			table.insert(beacons, part)
		end
	end

	local route = buildRoute(home, routeRoads(bay))
	local lengths = { 0 }
	for i = 2, #route do
		lengths[i] = lengths[i - 1] + (route[i].position - route[i - 1].position).Magnitude
	end

	local plow: Plow = {
		model = model,
		root = root,
		bay = bay,
		door = if door and door:IsA("BasePart") then door else nil,
		home = home,
		route = route,
		state = "Parked",
		distance = 0,
		lengths = lengths,
		facing = home.LookVector,
		position = home.Position,
		slope = 0,
		engine = nil,
		horn = nil,
		spray = nil,
		beacons = beacons,
		lastHonk = 0,
	}
	makeSounds(plow)
	makeSpray(plow)
	setBeacons(plow, false)
	placeTruck(plow)
	table.insert(plows, plow)

	local delay = math.random(FIRST_TRIP_DELAY[1], FIRST_TRIP_DELAY[2]) + (bay - 1) * 45
	task.delay(delay, startTrip, plow)
end

function PlowSystem.Init()
	makeRoadSnow()
	task.spawn(regrowSnow)
	for _, model in CollectionService:GetTagged(TAG) do
		addPlow(model)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
	end)

	local beaconOn = false
	local nextFlash = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local flash = now >= nextFlash
		if flash then
			nextFlash = now + 0.35
			beaconOn = not beaconOn
		end
		for _, plow in plows do
			if plow.state == "Driving" then
				drive(plow, dt, now)
			end
			if plow.state ~= "Parked" and flash then
				setBeacons(plow, beaconOn)
			end
		end
	end)
end

return PlowSystem
