-- CreekLines: where Cassmoor Creek runs. The creek itself is terrain (carved in
-- Studio), this module only remembers its centre lines so scripts can find the
-- water, e.g. CreekSounds.client.luau plays the running water near it.
-- The lines are {x, z} points. The town water sits at y = -4, like the pond and
-- the moat. Under the 4-way stop the creek drops over two waterfalls into a deep
-- walkable tunnel where the water sits at y = -20.
--
--   West:   moat -> under Main Street -> behind the Main House -> the pond
--   East:   moat -> past the cow pasture -> behind the Modern House -> under
--           Main Street -> joins the West line just before the pond
--   Tunnel: the pond -> waterfall -> tunnel under the 4-way stop -> waterfall
--   South:  the tunnel's south waterfall -> behind the Log Cabin -> past the
--           gravel clearing -> through Frostbite Hollow to a pool near the lair
--   Park:   behind the Log Cabin -> the creek in the Town Park

local CreekLines = {}

CreekLines.WATER_Y = -4
CreekLines.TUNNEL_WATER_Y = -20

-- The tunnel runs straight under the crossroads at TUNNEL_CENTRE, along
-- TUNNEL_DIRECTION, from TUNNEL_FROM to TUNNEL_TO studs along it. The open
-- ravines at each end reach out to RAVINE_FROM and RAVINE_TO, where the
-- waterfalls are.
CreekLines.TUNNEL_CENTRE = Vector3.new(-23, 0, 247)
CreekLines.TUNNEL_DIRECTION = Vector3.new(0.81, 0, 0.587).Unit
CreekLines.TUNNEL_FROM = -44
CreekLines.TUNNEL_TO = 64
CreekLines.RAVINE_FROM = -76
CreekLines.RAVINE_TO = 96

local function along(distance: number): { number }
	local point = CreekLines.TUNNEL_CENTRE + CreekLines.TUNNEL_DIRECTION * distance
	return { math.round(point.X * 10) / 10, math.round(point.Z * 10) / 10 }
end

CreekLines.lines = {
	West = {
		{ 126, -1246 }, { 95, -1200 }, { 55, -1140 }, { 14, -1075 }, { -40, -1030 }, { -110, -985 },
		{ -175, -940 }, { -210, -880 }, { -218, -813 }, { -215, -700 }, { -205, -500 }, { -200, -300 },
		{ -190, -120 }, { -175, 20 }, { -160, 90 }, { -140, 150 },
	},
	East = {
		{ 184, -1242 }, { 215, -1180 }, { 225, -1060 }, { 250, -960 }, { 255, -850 }, { 255, -700 },
		{ 245, -560 }, { 180, -450 }, { 150, -342 }, { 140, -230 }, { 110, -140 }, { 50, -105 },
		{ 0, -95 }, { -60, -70 }, { -120, -20 }, { -172, 30 },
	},
	Tunnel = {
		{ -92, 203 }, along(CreekLines.RAVINE_FROM), along(CreekLines.TUNNEL_FROM),
		along(CreekLines.TUNNEL_TO), along(CreekLines.RAVINE_TO),
	},
	South = {
		along(CreekLines.RAVINE_TO), { 75, 340 }, { 110, 420 }, { 135, 520 }, { 145, 650 }, { 148, 760 },
		{ 150, 813 }, { 152, 900 }, { 150, 1050 }, { 145, 1200 }, { 140, 1350 }, { 150, 1480 },
		{ 185, 1570 }, { 205, 1700 }, { 210, 1900 }, { 205, 2100 }, { 195, 2300 }, { 175, 2480 },
		{ 130, 2620 }, { 85, 2720 },
	},
	Park = {
		{ 152, 900 }, { 230, 920 }, { 330, 935 }, { 450, 945 }, { 560, 951 },
	},
}

-- The two waterfalls at the ends of the tunnel's ravines.
CreekLines.waterfalls = {}
for _, distance in { CreekLines.RAVINE_FROM, CreekLines.RAVINE_TO } do
	local point = along(distance)
	table.insert(CreekLines.waterfalls, Vector3.new(point[1], -12, point[2]))
end

-- The closest point on any creek line to `position` (at the water's height),
-- and how far away it is across the ground.
function CreekLines.closest(position: Vector3): (Vector3, number)
	local best, bestDistance = Vector3.zero, math.huge
	for name, line in CreekLines.lines do
		local y = if name == "Tunnel" then CreekLines.TUNNEL_WATER_Y else CreekLines.WATER_Y
		for i = 1, #line - 1 do
			local a = Vector3.new(line[i][1], y, line[i][2])
			local b = Vector3.new(line[i + 1][1], y, line[i + 1][2])
			local ab = b - a
			local t = math.clamp((position - a):Dot(ab) / ab:Dot(ab), 0, 1)
			local point = a + ab * t
			local distance = Vector2.new(position.X - point.X, position.Z - point.Z).Magnitude
			if distance < bestDistance then
				best, bestDistance = point, distance
			end
		end
	end
	return best, bestDistance
end

return CreekLines
