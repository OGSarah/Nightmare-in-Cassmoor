-- Crayfish: little crayfish living in Cassmoor Creek, in the town park, plus the
-- sound of the creek.
-- The creek's centre line is the "Creek_Path" model in Town_Park (invisible
-- points, built in Studio, always streamed in). Each player's client makes its own
-- crayfish on the creek bed, so they cost the server nothing. They creep about
-- near home, waving their claws and feelers. When a player comes close they flick
-- their tails and shoot off backwards, the way real crayfish do, then sit still
-- for a while before creeping out again.
-- The creek's babbling plays from the point on the creek closest to the player.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local COUNT = 16
local DRAW_DISTANCE = 140 -- crayfish further than this are not animated
local CREEK_HALF_WIDTH = 3.2 -- they stay on the deep part of the bed
local CRAWL_SPEED = 1.3
local DART_SPEED = 14
local DART_DISTANCE = 6
local SCARE_DISTANCE = 9
local HIDE_TIME = { 5, 9 }
local SIZE = 1.25 -- body length is about 1.4 times this

local CREEK_SOUND = "rbxassetid://71529789940414" -- "Relaxing water sounds from the creek"
local CREEK_HEARING = 70

local player = Players.LocalPlayer
local random = Random.new()

local park = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Town_Park")
local pathModel = park:WaitForChild("Creek_Path")

-- the creek's centre line, in order
local points: { Vector3 } = {}
do
	local parts = pathModel:GetChildren()
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	for _, part in parts do
		if part:IsA("BasePart") then
			table.insert(points, part.Position)
		end
	end
end
if #points < 2 then
	return
end

local function closestOnCreek(position: Vector3): (Vector3, number)
	local best, bestDistance = points[1], math.huge
	local flat = position * Vector3.new(1, 0, 1)
	for i = 1, #points - 1 do
		local a, b = points[i] * Vector3.new(1, 0, 1), points[i + 1] * Vector3.new(1, 0, 1)
		local ab = b - a
		local t = math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local point = a + ab * t
		local distance = (point - flat).Magnitude
		if distance < bestDistance then
			best, bestDistance = point, distance
		end
	end
	return best, bestDistance
end

-- keeps a crayfish on the creek bed
local function keepInCreek(position: Vector3): Vector3
	local centre, distance = closestOnCreek(position)
	if distance > CREEK_HALF_WIDTH then
		local flat = position * Vector3.new(1, 0, 1)
		local pulled = centre + (flat - centre).Unit * CREEK_HALF_WIDTH
		return Vector3.new(pulled.X, position.Y, pulled.Z)
	end
	return position
end

local bedParams = RaycastParams.new()
bedParams.FilterType = Enum.RaycastFilterType.Include
bedParams.FilterDescendantsInstances = { workspace.Terrain }
bedParams.IgnoreWater = true

local function bedHeight(position: Vector3): number
	local hit = workspace:Raycast(Vector3.new(position.X, 4, position.Z), Vector3.new(0, -14, 0), bedParams)
	return if hit then hit.Position.Y else -4
end

---------------------------------------------------------------------------
-- The crayfish model (built from parts; moved as one with BulkMoveTo)
---------------------------------------------------------------------------

type Piece = { part: BasePart, offset: CFrame, kind: string, side: number }
type Crayfish = {
	pieces: { Piece },
	position: Vector3,
	facing: Vector3,
	home: Vector3,
	target: Vector3,
	nextWander: number,
	dartUntil: number,
	hideUntil: number,
	phase: number,
	visible: boolean,
}

local folder = Instance.new("Folder")
folder.Name = "Crayfish"

local SHELL = Color3.fromRGB(122, 52, 32)
local DARK = Color3.fromRGB(70, 32, 22)

local function makeCrayfish(): { Piece }
	local pieces: { Piece } = {}
	local function add(kind: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?, side: number?)
		local part = Instance.new("Part")
		part.Name = "Crayfish_" .. kind
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		part.Size = size * SIZE
		if shape then
			part.Shape = shape
		end
		part.Parent = folder
		table.insert(pieces, {
			part = part,
			offset = CFrame.new(offset.Position * SIZE) * offset.Rotation,
			kind = kind,
			side = side or 0,
		})
	end
	-- forward is -Z; the tail is at +Z
	add("Body", Vector3.new(0.42, 0.3, 0.6), CFrame.new(0, 0.16, -0.05), SHELL)
	add("Head", Vector3.new(0.32, 0.24, 0.3), CFrame.new(0, 0.15, -0.45), SHELL)
	add("Tail1", Vector3.new(0.34, 0.2, 0.22), CFrame.new(0, 0.12, 0.33), SHELL)
	add("Tail2", Vector3.new(0.28, 0.16, 0.2), CFrame.new(0, 0.1, 0.52), SHELL)
	add("Tail3", Vector3.new(0.4, 0.06, 0.22), CFrame.new(0, 0.08, 0.7), DARK)
	for _, side in { -1, 1 } do
		add("Arm", Vector3.new(0.08, 0.08, 0.38), CFrame.new(side * 0.2, 0.14, -0.62) * CFrame.Angles(0, -side * math.rad(25), 0), SHELL, nil, side)
		add("Claw", Vector3.new(0.18, 0.1, 0.32), CFrame.new(side * 0.3, 0.14, -0.9) * CFrame.Angles(0, -side * math.rad(10), 0), DARK, nil, side)
		add("Pincer", Vector3.new(0.06, 0.08, 0.22), CFrame.new(side * 0.36, 0.14, -1.08), DARK, nil, side)
		add("Feeler", Vector3.new(0.025, 0.025, 1.1), CFrame.new(side * 0.2, 0.22, -1.05) * CFrame.Angles(math.rad(8), -side * math.rad(18), 0), DARK, nil, side)
		for leg = 0, 3 do
			add("Leg", Vector3.new(0.3, 0.04, 0.04), CFrame.new(side * 0.3, 0.06, -0.25 + leg * 0.12) * CFrame.Angles(0, 0, side * math.rad(-25)), DARK, nil, side)
		end
		add("Eye", Vector3.new(0.06, 0.06, 0.06), CFrame.new(side * 0.09, 0.3, -0.58), Color3.fromRGB(15, 15, 15), Enum.PartType.Ball, side)
	end
	return pieces
end

local crayfish: { Crayfish } = {}
for i = 1, COUNT do
	-- spread them along the creek, a little off the centre line
	local along = points[math.clamp(math.floor((i - 0.5) / COUNT * #points) + 1, 1, #points)]
	local home = keepInCreek(along + Vector3.new(random:NextNumber(-2.5, 2.5), 0, random:NextNumber(-2.5, 2.5)))
	home = Vector3.new(home.X, bedHeight(home), home.Z)
	local angle = random:NextNumber(0, math.pi * 2)
	table.insert(crayfish, {
		pieces = makeCrayfish(),
		position = home,
		facing = Vector3.new(math.cos(angle), 0, math.sin(angle)),
		home = home,
		target = home,
		nextWander = 0,
		dartUntil = 0,
		hideUntil = 0,
		phase = random:NextNumber(0, 10),
		visible = true,
	})
end
local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function pose(fish: Crayfish, now: number, darting: boolean)
	local base = CFrame.lookAt(fish.position, fish.position + fish.facing)
	local claw = math.sin(now * 2.2 + fish.phase) * 0.5 + 0.5 -- 0 shut .. 1 open
	local wave = math.sin(now * 3 + fish.phase)
	local flick = if darting then math.sin(now * 40) * 0.6 else 0
	for _, piece in fish.pieces do
		local offset = piece.offset
		if piece.kind == "Pincer" then
			offset = offset * CFrame.Angles(0, piece.side * math.rad(25 * claw), 0)
		elseif piece.kind == "Claw" or piece.kind == "Arm" then
			offset = CFrame.Angles(math.rad(-8 * claw), 0, 0) * offset
		elseif piece.kind == "Feeler" then
			offset = offset * CFrame.Angles(math.rad(6 * wave), piece.side * math.rad(10 * wave), 0)
		elseif piece.kind:sub(1, 4) == "Tail" then
			-- curl the tail under when darting
			offset = CFrame.new(0, 0.1 * SIZE, 0.2 * SIZE) * CFrame.Angles(flick, 0, 0) * CFrame.new(0, -0.1 * SIZE, -0.2 * SIZE) * offset
		elseif piece.kind == "Leg" then
			offset = offset * CFrame.Angles(0, math.rad(15 * math.sin(now * 8 + fish.phase + piece.offset.Z * 20)), 0)
		end
		table.insert(parts, piece.part)
		table.insert(cframes, base * offset)
	end
end

local function nearestPlayerDistance(position: Vector3): (number, Vector3?)
	local best, from = math.huge, nil
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local distance = ((root.Position - position) * Vector3.new(1, 0, 1)).Magnitude
			if distance < best then
				best, from = distance, root.Position
			end
		end
	end
	return best, from
end

local function update(fish: Crayfish, dt: number, now: number)
	local scaredDistance, from = nearestPlayerDistance(fish.position)
	local darting = now < fish.dartUntil
	if not darting and scaredDistance < SCARE_DISTANCE and from and now > fish.dartUntil + 1.5 then
		-- flick the tail and shoot off backwards, away from the player
		local away = ((fish.position - from) * Vector3.new(1, 0, 1))
		away = if away.Magnitude > 0.01 then away.Unit else -fish.facing
		fish.facing = -away -- crayfish swim tail first, so it faces the danger
		fish.dartUntil = now + DART_DISTANCE / DART_SPEED
		fish.hideUntil = now + random:NextNumber(HIDE_TIME[1], HIDE_TIME[2])
		darting = true
	end

	if darting then
		local moved = keepInCreek(fish.position - fish.facing * DART_SPEED * dt)
		fish.position = Vector3.new(moved.X, bedHeight(moved) + 0.02, moved.Z)
		fish.target = fish.position
	elseif now > fish.hideUntil then
		-- creep about near home
		if now > fish.nextWander then
			fish.nextWander = now + random:NextNumber(3, 8)
			local wander = fish.home + Vector3.new(random:NextNumber(-4, 4), 0, random:NextNumber(-4, 4))
			fish.target = keepInCreek(wander)
		end
		local toTarget = (fish.target - fish.position) * Vector3.new(1, 0, 1)
		if toTarget.Magnitude > 0.3 then
			local direction = toTarget.Unit
			fish.facing = fish.facing:Lerp(direction, math.min(dt * 2, 1)).Unit
			local moved = fish.position + fish.facing * math.min(CRAWL_SPEED * dt, toTarget.Magnitude)
			fish.position = Vector3.new(moved.X, fish.position.Y + (bedHeight(moved) - fish.position.Y) * math.min(dt * 5, 1), moved.Z)
		end
	end
	pose(fish, now, darting)
end

-- put every crayfish in place before showing them
for _, fish in crayfish do
	pose(fish, 0, false)
end
for i, part in parts do
	part.CFrame = cframes[i]
end
folder.Parent = workspace

---------------------------------------------------------------------------
-- The creek's sound
---------------------------------------------------------------------------

local speaker = Instance.new("Part")
speaker.Name = "CreekSpeaker"
speaker.Anchored = true
speaker.CanCollide = false
speaker.CanQuery = false
speaker.CanTouch = false
speaker.Transparency = 1
speaker.Size = Vector3.new(1, 1, 1)
speaker.Parent = folder

local emitter = Instance.new("AudioEmitter")
emitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.8, [CREEK_HEARING / 2] = 0.35, [CREEK_HEARING] = 0 })
emitter.Parent = speaker
local creekSound = Instance.new("AudioPlayer")
creekSound.Asset = CREEK_SOUND
creekSound.Looping = true
creekSound.Volume = 0.8
creekSound.Parent = speaker
local wire = Instance.new("Wire")
wire.SourceInstance = creekSound
wire.TargetInstance = emitter
wire.Parent = creekSound

local creekPlaying = false
local function updateCreekSound()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local point, distance = closestOnCreek(camera.Focus.Position)
	speaker.Position = Vector3.new(point.X, -1, point.Z)
	local shouldPlay = distance < CREEK_HEARING + 10
	if shouldPlay and not creekPlaying then
		creekPlaying = true
		creekSound:Play()
	elseif not shouldPlay and creekPlaying then
		creekPlaying = false
		creekSound:Stop()
	end
end

---------------------------------------------------------------------------

local nextSound = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	if now >= nextSound then
		nextSound = now + 0.25
		updateCreekSound()
	end

	local camera = workspace.CurrentCamera
	local eye = if camera then camera.Focus.Position else Vector3.zero
	table.clear(parts)
	table.clear(cframes)
	for _, fish in crayfish do
		local near = (fish.position - eye).Magnitude < DRAW_DISTANCE
		if near then
			update(fish, dt, now)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
