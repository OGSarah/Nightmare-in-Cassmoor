-- CreekLines: where Cassmoor Creek runs. The creek itself is terrain (carved in
-- Studio), this module only remembers its centre lines so scripts can find the
-- water, e.g. CreekSounds.client.luau plays the running water near it.
-- The lines are {x, z} points. The water flows from Creek Spring to the pond at
-- y = -4 (the same level as the pond and the spring), then drops over a waterfall
-- into a deep walkable tunnel under the 4-way stop and flows out of its south end
-- into a deep rocky gorge at y = -20. Past the brick wall the gorge climbs up
-- through the mountains of Frostbite Pass and Frostbite Hollow in little steps
-- of up to 4 studs (shallow enough for a canoe), so points from there on are
-- {x, z, y} with the water's height at that point.
--
--   West:   Creek Spring -> under Main Street -> behind the Main House's backyard -> the pond
--   East:   Creek Spring -> winding through the middle of the cow pasture -> behind the Modern House -> under
--           Main Street -> joins the West line just before the pond
--   Tunnel: the pond -> waterfall -> tunnel under the 4-way stop -> out the south end
--   South:  the gorge from the tunnel -> behind the Log Cabin -> under the brick
--           wall -> up through Frostbite Pass -> under the iron fence -> past
--           the gravel clearing -> through Frostbite Hollow to a pool near the lair
--   Park:   from the gorge behind the Log Cabin to the creek in the Town Park,
--           which pours into the gorge over a waterfall
--   Acheron: from the pool through the Gate of the Underworld, down the tunnel
--           over three 16-stud waterfalls, into the River Styx
--   Styx:   the river across the Underworld's great cavern, at y = 24
--   Elysium: the clear stream through the Elysian Fields, at y = 36
--   North:  from Creek Spring (where the ritual site used to be) east through the forest to the moat
--           round the North Pole's island (the moat itself is a ring of water
--           170 studs from the island's centre at x 570, z -1420), at y = -4

local CreekLines = {}

CreekLines.WATER_Y = -4
CreekLines.GORGE_WATER_Y = -20 -- the tunnel and the gorge down to the brick wall
-- lines whose points without a height are at WATER_Y (the rest are at GORGE_WATER_Y)
CreekLines.AT_WATER_Y = { West = true, East = true, North = true }

-- The tunnel runs straight under the crossroads at TUNNEL_CENTRE, along
-- TUNNEL_DIRECTION, from TUNNEL_FROM to TUNNEL_TO studs along it. The open
-- ravines at each end reach out to RAVINE_FROM (where the pond's waterfall is)
-- and RAVINE_TO (where the gorge starts).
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
		{ -190, -955 }, { -260, -915 }, { -282, -845 }, { -282, -760 }, { -262, -670 }, { -228, -590 },
		{ -205, -500 }, { -200, -300 }, { -190, -120 }, { -175, 20 }, { -160, 90 }, { -140, 150 }, { -124, 178 },
	},
	East = {
		{ 184, -1242 }, { 215, -1180 }, { 225, -1060 }, { 262, -1022 }, { 305, -985 }, { 350, -935 },
		{ 395, -875 }, { 420, -810 }, { 410, -745 }, { 375, -690 }, { 330, -650 }, { 290, -615 },
		{ 255, -570 }, { 215, -505 }, { 180, -450 }, { 150, -342 }, { 140, -230 }, { 110, -140 },
		{ 50, -105 }, { 0, -95 }, { -60, -70 }, { -120, -20 }, { -172, 30 },
	},
	Tunnel = {
		{ -118, 190 }, { -92, 203 }, along(CreekLines.RAVINE_FROM), along(CreekLines.TUNNEL_FROM),
		along(CreekLines.TUNNEL_TO), along(CreekLines.RAVINE_TO),
	},
	South = {
		along(CreekLines.RAVINE_TO), { 75, 340 }, { 110, 420 }, { 135, 520 }, { 145, 650 }, { 148, 760 },
		{ 150, 813 }, { 152, 900 }, { 150, 1050 }, { 145, 1200 }, { 140, 1350 }, { 150, 1480, -20 },
		{ 153, 1640, -12 }, { 149, 1800, 4 }, { 146, 1960, 16 }, { 150, 2040, 20 }, { 185, 2130, 20 },
		{ 205, 2260, 20 }, { 210, 2460, 28 }, { 205, 2660, 40 }, { 195, 2860, 52 }, { 175, 3040, 64 },
		{ 130, 3180, 68 }, { 85, 3280, 72 },
	},
	Park = {
		{ 152, 900 }, { 230, 920 }, { 330, 935 }, { 450, 945 }, { 530, 948 },
	},
	Acheron = {
		{ 85, 3280, 72 }, { 92, 3292, 72 }, { 93, 3330, 72 }, { 100, 3380, 72 }, { 112, 3440, 72 },
		{ 122, 3510, 56 }, { 126, 3590, 56 }, { 125, 3670, 40 }, { 122, 3750, 40 }, { 120, 3830, 24 },
		{ 120, 3912, 24 }, { 120, 4052, 24 },
	},
	Styx = {
		{ -220, 4036, 24 }, { -160, 4024, 24 }, { -100, 4020, 24 }, { -40, 4027, 24 }, { 20, 4041, 24 },
		{ 80, 4051, 24 }, { 140, 4051, 24 }, { 200, 4040, 24 }, { 220, 4036, 24 },
	},
	North = {
		{ 200, -1277 }, { 235, -1272 }, { 275, -1280 }, { 320, -1292 }, { 365, -1305 }, { 410, -1320 }, { 440, -1338 },
	},
	Elysium = {
		{ 30, 4870, 36 }, { 80, 4930, 36 }, { 120, 5000, 36 }, { 160, 5040, 36 }, { 200, 5080, 36 }, { 228, 5140, 36 },
	},
}

-- The waterfalls: from the pond into the tunnel's north ravine, from the
-- Town Park creek into the end of the gorge, and the River Acheron's three falls
-- in the tunnel under the mountains (each at the middle of its drop).
local pondFall = along(CreekLines.RAVINE_FROM)
CreekLines.waterfalls = {
	Vector3.new(pondFall[1], -12, pondFall[2]),
	Vector3.new(551, -10, 949),
	Vector3.new(119.1, 64, 3489.8),
	Vector3.new(125.3, 48, 3649.5),
	Vector3.new(121, 32, 3789.4),
}

-- The closest point on any creek line to `position` (at the water's height,
-- roughly, where it climbs), and how far away it is across the ground.
function CreekLines.closest(position: Vector3): (Vector3, number)
	local best, bestDistance = Vector3.zero, math.huge
	for name, line in CreekLines.lines do
		local y = if CreekLines.AT_WATER_Y[name] then CreekLines.WATER_Y else CreekLines.GORGE_WATER_Y
		for i = 1, #line - 1 do
			local a = Vector3.new(line[i][1], line[i][3] or y, line[i][2])
			local b = Vector3.new(line[i + 1][1], line[i + 1][3] or y, line[i + 1][2])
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
