-- SleighRoute: the path of the Christmas lights sleigh ride (see SleighRide.luau), built
-- from the road centre lines in PlowRoads. It starts and ends at the sleigh's stand at
-- the west end of Market Crossroad, by the Town Square shops:
--   east past the shops to the four-way stop, up Main Street, out and back along Holly
--   Berry Lane, Cedar Bend Road and Juniper Court (round each cul-de-sac), past the
--   police station, out Hemlock Road to Fox Hollow Road and round its country homes and
--   courts (Tamarack Court, Birch Court, Sugarbush Lane), back along Hemlock Road, up
--   Main Street past the Modern House to the square, then west past the shops again and
--   round the snowfield at the end of the road to stop where it started.
-- The sleigh keeps to the right-hand side of the road. It goes slowly past the lights
-- and a little faster along the empty stretches between them.
--
--   SleighRoute.Build(startPosition) -> Route
--   route.length                       total length in studs
--   route:At(distance) -> (Vector3, speed)   flat point (y = 0) and wanted speed there
--   route.marks                        { { distance, name, line } }: places the driver
--                                      talks about, in order along the route

local PlowRoads = require(script.Parent.PlowRoads)

local SleighRoute = {}

local SLOW = 11 -- studs per second past the lights (players walk at 16)
local MEDIUM = 15
local FAST = 21 -- along the empty connecting roads

local LANE_TOWN = 3.8 -- how far right of the centre line it drives
local LANE_STREET = 2.6
local LANE_COUNTRY = 3.0

type Point = { x: number, z: number, speed: number, lane: number, mark: Mark? }
type Mark = { name: string, line: string }

local function flat(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

local function roadLine(name: string): { Vector3 }
	local out = {}
	for _, p in PlowRoads.lines[name] do
		table.insert(out, flat(p[1], p[3]))
	end
	return out
end

local function nearestIndex(points: { Vector3 }, at: Vector3): number
	local best, bestDistance = 1, math.huge
	for i, p in points do
		local d = (p - at).Magnitude
		if d < bestDistance then
			best, bestDistance = i, d
		end
	end
	return best
end

-- the stretch of a road line from the point nearest `from` to the point nearest `to`
local function between(points: { Vector3 }, from: Vector3, to: Vector3): { Vector3 }
	local i, j = nearestIndex(points, from), nearestIndex(points, to)
	local out = {}
	local step = if j >= i then 1 else -1
	for k = i, j, step do
		table.insert(out, points[k])
	end
	return out
end

local function reversed(points: { Vector3 }): { Vector3 }
	local out = {}
	for i = #points, 1, -1 do
		table.insert(out, points[i])
	end
	return out
end

local Builder = {}
Builder.__index = Builder

local function newBuilder()
	return setmetatable({ points = {} :: { Point }, marks = {} :: { Mark } }, Builder)
end

function Builder:add(points: { Vector3 }, speed: number, lane: number)
	for _, p in points do
		local last = self.points[#self.points]
		if not last or (Vector3.new(last.x, 0, last.z) - p).Magnitude > 0.5 then
			table.insert(self.points, { x = p.X, z = p.Z, speed = speed, lane = lane })
		end
	end
end

function Builder:mark(name: string, line: string)
	local mark = { name = name, line = line }
	self.points[#self.points].mark = mark
	table.insert(self.marks, mark)
end

-- once round a cul-de-sac (or the snowfield): a full circle about `centre`, keeping the
-- island on the left, starting and ending where the road meets it
function Builder:loop(centre: Vector3, radius: number, speed: number)
	local last = self.points[#self.points]
	local before = self.points[#self.points - 1]
	local entry = Vector3.new(last.x, 0, last.z)
	local inbound = (entry - Vector3.new(before.x, 0, before.z))
	inbound = if inbound.Magnitude > 0.01 then inbound.Unit else Vector3.zAxis
	local out = entry - centre
	out = if out.Magnitude > 0.01 then out.Unit else -inbound
	local a0 = math.atan2(out.Z, out.X)
	local left = -inbound:Cross(Vector3.yAxis)
	local tangent = Vector3.new(-math.sin(a0), 0, math.cos(a0))
	local turn = if tangent:Dot(left) >= 0 then 1 else -1
	local n = math.max(16, math.floor(2 * math.pi * radius / 2.5))
	for k = 0, n do
		local a = a0 + turn * 2 * math.pi * k / n
		table.insert(self.points, { x = centre.X + math.cos(a) * radius, z = centre.Z + math.sin(a) * radius, speed = speed, lane = 0 })
	end
end

-- out along a side street, round its cul-de-sac and back
function Builder:outAndBack(name: string, speed: number, lane: number)
	local points = roadLine(name)
	local turnaround = PlowRoads.turnarounds[name]
	local centre = flat(turnaround[1], turnaround[3])
	local radius = turnaround[4]
	local going = {}
	for _, p in points do
		if (p - centre).Magnitude < radius * 0.9 then
			break
		end
		table.insert(going, p)
	end
	self:add(going, speed, lane)
	self:loop(centre, radius * 0.58, speed * 0.85)
	self:add(reversed(going), speed, lane)
end

-- Fox Hollow Road from its north end to its south end, with each court on the way
local FOX_HOLLOW_COURTS = {
	{ name = "tamarack", label = "Tamarack Court", line = "Tamarack Court! See the cabins all lit up?" },
	{ name = "birch", label = "Birch Court", line = "Birch Court. Somebody has a candy cane lane!" },
	{ name = "sugarbush", label = "Sugarbush Lane", line = "And Sugarbush Lane. Ho ho, look at that one!" },
}

function Builder:foxHollow(speed: number)
	local points = reversed(roadLine("fox_hollow"))
	local courtAt = {}
	for _, court in FOX_HOLLOW_COURTS do
		local first = PlowRoads.lines[court.name][1]
		courtAt[nearestIndex(points, flat(first[1], first[3]))] = court
	end
	for i, p in points do
		self:add({ p }, speed, LANE_COUNTRY)
		local court = courtAt[i]
		if court then
			self:mark(court.label, court.line)
			self:outAndBack(court.name, speed, LANE_COUNTRY)
			self:add({ p }, speed, LANE_COUNTRY)
		end
	end
end

-- Chaikin corner cutting: rounds every corner, carrying speed and lane along
local function smooth(points: { Point }, rounds: number): { Point }
	for _ = 1, rounds do
		local out = { points[1] }
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local function mix(t: number): Point
				return {
					x = a.x + (b.x - a.x) * t,
					z = a.z + (b.z - a.z) * t,
					speed = a.speed + (b.speed - a.speed) * t,
					lane = a.lane + (b.lane - a.lane) * t,
				}
			end
			local first = mix(0.25)
			first.mark = a.mark
			table.insert(out, first)
			table.insert(out, mix(0.75))
		end
		table.insert(out, points[#points])
		points = out
	end
	return points
end

-- moves each point off the centre line into the right-hand lane
local function keepRight(points: { Point }): { Point }
	local out = {}
	for i, p in points do
		local a = points[math.max(i - 1, 1)]
		local b = points[math.min(i + 1, #points)]
		local dir = Vector3.new(b.x - a.x, 0, b.z - a.z)
		if dir.Magnitude < 0.001 or p.lane == 0 then
			table.insert(out, p)
		else
			local right = dir.Unit:Cross(Vector3.yAxis)
			table.insert(out, { x = p.x + right.X * p.lane, z = p.z + right.Z * p.lane, speed = p.speed, lane = p.lane, mark = p.mark })
		end
	end
	return out
end

local Route = {}
Route.__index = Route

function Route:At(distance: number): (Vector3, number)
	local cum = self.cum
	distance = math.clamp(distance, 0, self.length)
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= distance then
			lo = mid
		else
			hi = mid
		end
	end
	local span = cum[hi] - cum[lo]
	local t = if span > 0 then (distance - cum[lo]) / span else 0
	local x = self.xs[lo] + (self.xs[hi] - self.xs[lo]) * t
	local z = self.zs[lo] + (self.zs[hi] - self.zs[lo]) * t
	local speed = self.speeds[lo] + (self.speeds[hi] - self.speeds[lo]) * t
	return Vector3.new(x, 0, z), speed
end

function SleighRoute.Build(start: Vector3): any
	local b = newBuilder()
	local square = flat(-23, 247)
	local main = roadLine("main") -- north to south

	-- the shops and the square
	b:add({ flat(start.X, 247), flat(-165, 247) }, SLOW, LANE_TOWN)
	b:mark("Town Square", "Hold on tight, boys! Off we go to see the Christmas lights. Here's the Town Square, all lit up.")
	b:add({ flat(-150, 247), flat(-100, 247), flat(-60, 247), flat(-35, 247), square }, SLOW, LANE_TOWN)

	-- north up Main Street to Holly Berry Lane
	b:add(between(main, flat(-23, 262), flat(-27, 450)), MEDIUM, LANE_TOWN)
	b:add({ flat(-31, 470) }, SLOW, LANE_TOWN)
	b:mark("Holly Berry Lane", "Holly Berry Lane. I do love the holly bushes and the old lantern lamps.")
	b:outAndBack("holly_berry", SLOW, LANE_STREET)

	-- on up Main Street (past the school) to Cedar Bend Road
	b:add(between(main, flat(-28, 499), flat(-3, 860)), MEDIUM, LANE_TOWN)
	b:mark("Cedar Bend Road", "Cedar Bend Road! Wait till you see the nutcrackers, and the penguins.")
	b:outAndBack("cedar_bend", SLOW, LANE_STREET)

	-- up Main Street past the police station to Juniper Court
	b:add(between(main, flat(0, 900), flat(0, 1080)), MEDIUM, LANE_TOWN)
	b:mark("Police Station", "Even the police station has its Christmas lights on tonight.")
	b:add(between(main, flat(0, 1125), flat(0, 1300)), SLOW, LANE_TOWN)
	b:mark("Juniper Court", "Juniper Court: reindeer games, a red Christmas and a great big snow globe!")
	b:outAndBack("juniper", SLOW, LANE_STREET)

	-- back down to Hemlock Road and out to the country
	b:add(between(main, flat(0, 1261), flat(0, 1080)), MEDIUM, LANE_TOWN)
	local hemlock = roadLine("hemlock") -- from Main Street (south) round the west to Main Street (north)
	b:mark("Hemlock Road", "Now out along Hemlock Road to the country homes. Giddy-up!")
	b:add(between(hemlock, flat(0.3, 1070), flat(-587.5, 803)), FAST, LANE_COUNTRY)

	-- Fox Hollow Road and its courts
	b:add({ flat(-599, 799.3) }, SLOW + 1, LANE_COUNTRY)
	b:mark("Fox Hollow Road", "Fox Hollow Road. These country folk really go all out for Christmas!")
	b:foxHollow(SLOW + 1)

	-- back along Hemlock Road to Main Street
	b:mark("Hemlock Road South", "Back along Hemlock Road, and home through town.")
	b:add(between(hemlock, flat(-590, -161), flat(5.6, -540)), FAST, LANE_COUNTRY)
	b:add(between(main, flat(18, -500.5), flat(10, -380)), MEDIUM, LANE_TOWN)
	b:mark("Main Street", "There's the Modern House, all lit up. Nearly home now.")
	b:add(between(main, flat(10, -370), flat(-3.6, -199.9)), MEDIUM, LANE_TOWN)
	b:add(between(main, flat(-7.2, -149.8), flat(-23, 232)), MEDIUM, LANE_TOWN)

	-- west past the shops again, round the snowfield, and stop at the stand
	b:add({ flat(-35, 247), flat(-60, 247), flat(-120, 247) }, SLOW, LANE_TOWN)
	b:mark("Town Square Shops", "One more look at the shops...")
	b:add({ flat(-170, 247), flat(-192, 247) }, SLOW, LANE_TOWN)
	b:loop(flat(-209, 247), 8.5, SLOW * 0.75)
	b:add({ flat(-192, 247), flat(start.X - 6, 247), flat(start.X, 247) }, SLOW * 0.7, LANE_TOWN)

	local points = keepRight(b.points)
	-- pin the ends to the stand
	points[1] = { x = start.X, z = start.Z, speed = SLOW, lane = 0 }
	points[#points] = { x = start.X, z = start.Z, speed = SLOW * 0.6, lane = 0 }
	points = smooth(points, 4)

	-- distance along the route to each point, and where the driver's marks fall
	local xs, zs, speeds, cum, marks = {}, {}, {}, {}, {}
	local total = 0
	for i, p in points do
		if i > 1 then
			local a = points[i - 1]
			total += math.sqrt((p.x - a.x) ^ 2 + (p.z - a.z) ^ 2)
		end
		if p.mark then
			table.insert(marks, { distance = total, name = p.mark.name, line = p.mark.line })
		end
		table.insert(xs, p.x)
		table.insert(zs, p.z)
		table.insert(speeds, p.speed)
		table.insert(cum, total)
	end

	return setmetatable({ xs = xs, zs = zs, speeds = speeds, cum = cum, length = total, marks = marks }, Route)
end

return SleighRoute
