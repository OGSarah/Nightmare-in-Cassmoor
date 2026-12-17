-- Patrols: the routes the night-time enemies walk round Cassmoor, along the
-- middle of the streets (matching the roads built in Studio, x and z only;
-- the enemies find the ground themselves). Every route is a closed loop: the
-- last point leads back to the first.
--   Santa:   north Main Street, out and back along Holly Berry Lane, Cedar
--            Bend Road and Juniper Court.
--   Rudolph: Market Crossroad east to the park road and west to its end, then
--            south down Main Street towards the Main House.
--   The shadow reindeer each trot a shorter loop: Blitzen's down the middle
--   of Main Street, Comet's along Market Crossroad and the Public Works road,
--   Cupid's up north Main Street and round Cedar Bend Road.

local Patrols = {}

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- the streets, each from its Main Street end outwards
local MAIN_SOUTH = { v(-23, 247), v(-18, 0), v(12, -400), v(18, -500), v(28, -900) } -- the four-way stop south
local MAIN_NORTH = { v(-23, 247), v(-27, 470), v(-28, 500), v(-14, 700), v(-3, 860), v(0, 900), v(0, 1300), v(0, 1330) }
local HOLLY_BERRY = { v(-35, 470), v(-70, 470), v(-110, 480), v(-150, 505), v(-185, 520), v(-215, 504), v(-240, 474), v(-257, 438), v(-268, 418) }
local CEDAR_BEND = { v(-11, 860), v(-44, 860), v(-84, 852), v(-125, 830), v(-154, 828), v(-186, 846), v(-208, 879), v(-215, 913), v(-210, 941), v(-195, 963), v(-171, 976) }
local JUNIPER = { v(8, 1300), v(40, 1298), v(60, 1289), v(76, 1300), v(92, 1325), v(100, 1345) }
local MARKET_EAST = { v(-23, 247), v(60, 247), v(120, 247), v(200, 247), v(290, 247) }
local MARKET_WEST = { v(-23, 247), v(-100, 247), v(-188, 247) }
local PARK_ROAD = { v(290, 247), v(366, 340), v(440, 430) }
local WORKS_ROAD = { v(290, 247), v(366, 153), v(440, 64) }

local function append(route: { Vector3 }, points: { Vector3 })
	for _, point in points do
		if #route == 0 or (route[#route] - point).Magnitude > 1 then
			table.insert(route, point)
		end
	end
end

local function reversed(points: { Vector3 }): { Vector3 }
	local out = {}
	for i = #points, 1, -1 do
		table.insert(out, points[i])
	end
	return out
end

-- out along a street and back again
local function outAndBack(route: { Vector3 }, points: { Vector3 })
	append(route, points)
	append(route, reversed(points))
end

local function build(steps: { (route: { Vector3 }) -> () }): { Vector3 }
	local route = {}
	for _, step in steps do
		step(route)
	end
	-- a loop: drop the last point if it's the first again
	if #route > 1 and (route[#route] - route[1]).Magnitude < 1 then
		table.remove(route)
	end
	return route
end

Patrols.Santa = build({
	function(r)
		append(r, { v(-23, 247), v(-27, 470) })
	end,
	function(r)
		outAndBack(r, HOLLY_BERRY)
	end,
	function(r)
		append(r, { v(-28, 500), v(-14, 700), v(-3, 860) })
	end,
	function(r)
		outAndBack(r, CEDAR_BEND)
	end,
	function(r)
		append(r, { v(0, 900), v(0, 1300) })
	end,
	function(r)
		outAndBack(r, JUNIPER)
	end,
	function(r)
		append(r, reversed(MAIN_NORTH))
	end,
})

Patrols.Rudolph = build({
	function(r)
		append(r, MARKET_EAST)
	end,
	function(r)
		outAndBack(r, PARK_ROAD)
	end,
	function(r)
		append(r, reversed(MARKET_EAST))
	end,
	function(r)
		outAndBack(r, MARKET_WEST)
	end,
	function(r)
		outAndBack(r, MAIN_SOUTH)
	end,
})

Patrols.Reindeer = {
	{
		name = "Blitzen",
		route = build({
			function(r)
				outAndBack(r, { v(-23, 247), v(-18, 0), v(12, -400), v(18, -560) })
			end,
		}),
	},
	{
		name = "Comet",
		route = build({
			function(r)
				append(r, reversed(MARKET_WEST))
			end,
			function(r)
				append(r, MARKET_EAST)
			end,
			function(r)
				outAndBack(r, WORKS_ROAD)
			end,
			function(r)
				append(r, reversed(MARKET_EAST))
			end,
			function(r)
				append(r, MARKET_WEST)
			end,
		}),
	},
	{
		name = "Cupid",
		route = build({
			function(r)
				append(r, { v(-28, 500), v(-14, 700), v(-3, 860) })
			end,
			function(r)
				outAndBack(r, CEDAR_BEND)
			end,
			function(r)
				append(r, { v(0, 900), v(0, 1300), v(0, 900), v(-3, 860), v(-14, 700) })
			end,
		}),
	},
}

-- The index of the route point closest to a position.
function Patrols.Nearest(route: { Vector3 }, position: Vector3): number
	local best, bestDistance = 1, math.huge
	for i, point in route do
		local distance = ((point - position) * Vector3.new(1, 0, 1)).Magnitude
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	return best
end

return Patrols
