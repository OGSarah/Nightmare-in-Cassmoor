-- NorthPole: the moving toys at Santa's Village, on each client.
--   * Models tagged "ToyTrain" go round and round their track. The whole train
--     turns about a vertical axis through its Centre attribute (Vector3) at
--     Speed radians a second (default 0.5), engine first.
--   * Models tagged "ConveyorBelt" carry the toys in their Belt_Toys folder
--     round a stadium-shaped loop: two straights 2 * HalfLength long joined by
--     half circles of Radius, centred on Centre, at Speed studs a second. Each
--     toy's Offset attribute (0 to 1) says how far round the loop it starts.
--   * Parts tagged "SpinningGear" turn about their own X axis (a cylinder's
--     axis) at Spin radians a second.
-- They are all anchored decorations, so each client moves its own copy, and
-- only while the camera is near.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ACTIVE_DISTANCE = 220

type Train = { model: Model, centre: Vector3, speed: number, base: CFrame, angle: number }
type Toy = { model: Model, offset: number, rel: CFrame }
type Belt = { model: Model, centre: Vector3, half: number, radius: number, speed: number, toys: { Toy }, travelled: number }
type Gear = { part: BasePart, spin: number, base: CFrame, angle: number }

local trains: { [Model]: Train } = {}
local belts: { [Model]: Belt } = {}
local gears: { [BasePart]: Gear } = {}

-- the train's parts in its own space, relative to the turning axis
local function addTrain(model: Instance)
	if not model:IsA("Model") or trains[model] then
		return
	end
	local centre = model:GetAttribute("Centre")
	if typeof(centre) ~= "Vector3" then
		return
	end
	local axis = CFrame.new(centre)
	local base = axis:ToObjectSpace(model:GetPivot())
	-- turn the way that takes the caboose toward the engine
	local direction = 1
	local engine, caboose = model:FindFirstChild("Engine"), model:FindFirstChild("Caboose")
	if engine and engine:IsA("BasePart") and caboose and caboose:IsA("BasePart") then
		local e = engine.Position - centre
		local c = caboose.Position - centre
		local nudged = CFrame.Angles(0, 0.05, 0):VectorToWorldSpace(c)
		if (nudged - e).Magnitude > (c - e).Magnitude then
			direction = -1
		end
	end
	trains[model] = {
		model = model,
		centre = centre,
		speed = (model:GetAttribute("Speed") or 0.5) * direction,
		base = base,
		angle = 0,
	}
end

-- where a point that has gone `s` studs round the belt is, facing along the belt
local function beltFrame(belt: Belt, s: number): CFrame
	local half, r, c = belt.half, belt.radius, belt.centre
	local straight = 2 * half
	local arc = math.pi * r
	local loop = 2 * straight + 2 * arc
	s %= loop
	local pos, heading
	if s < straight then
		pos = Vector3.new(c.X - half + s, c.Y, c.Z + r)
		heading = Vector3.new(1, 0, 0)
	elseif s < straight + arc then
		local a = (s - straight) / r -- 0 .. pi, from +z round through +x to -z
		pos = Vector3.new(c.X + half + math.sin(a) * r, c.Y, c.Z + math.cos(a) * r)
		heading = Vector3.new(math.cos(a), 0, -math.sin(a))
	elseif s < 2 * straight + arc then
		local d = s - straight - arc
		pos = Vector3.new(c.X + half - d, c.Y, c.Z - r)
		heading = Vector3.new(-1, 0, 0)
	else
		local a = (s - 2 * straight - arc) / r -- 0 .. pi, from -z round through -x to +z
		pos = Vector3.new(c.X - half - math.sin(a) * r, c.Y, c.Z - math.cos(a) * r)
		heading = Vector3.new(-math.cos(a), 0, math.sin(a))
	end
	return CFrame.lookAt(pos, pos + heading)
end

local function beltLength(belt: Belt): number
	return 4 * belt.half + 2 * math.pi * belt.radius
end

local function addBelt(model: Instance)
	if not model:IsA("Model") or belts[model] then
		return
	end
	local centre = model:GetAttribute("Centre")
	local holder = model:FindFirstChild("Belt_Toys")
	if typeof(centre) ~= "Vector3" or not holder then
		return
	end
	local belt: Belt = {
		model = model,
		centre = centre,
		half = model:GetAttribute("HalfLength") or 20,
		radius = model:GetAttribute("Radius") or 5,
		speed = model:GetAttribute("Speed") or 4,
		toys = {},
		travelled = 0,
	}
	local length = beltLength(belt)
	for _, toy in holder:GetChildren() do
		if toy:IsA("Model") then
			local offset = (toy:GetAttribute("Offset") or 0) * length
			-- keep the toy's height and turn as built, relative to the belt
			local frame = beltFrame(belt, offset)
			table.insert(belt.toys, { model = toy, offset = offset, rel = frame:ToObjectSpace(toy:GetPivot()) })
		end
	end
	belts[model] = belt
end

local function addGear(part: Instance)
	if not part:IsA("BasePart") or gears[part] then
		return
	end
	gears[part] = { part = part, spin = part:GetAttribute("Spin") or 1, base = part.CFrame, angle = 0 }
end

local function watch(tag: string, add: (Instance) -> (), list: { [any]: any })
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(item)
		list[item] = nil
	end)
end

watch("ToyTrain", addTrain, trains)
watch("ConveyorBelt", addBelt, belts)
watch("SpinningGear", addGear, gears)

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < ACTIVE_DISTANCE
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for _, train in trains do
		if near(train.centre) then
			train.angle += train.speed * dt
			train.model:PivotTo(CFrame.new(train.centre) * CFrame.Angles(0, train.angle, 0) * train.base)
		end
	end
	for _, belt in belts do
		if near(belt.centre) then
			belt.travelled += belt.speed * dt
			for _, toy in belt.toys do
				if toy.model.Parent then
					toy.model:PivotTo(beltFrame(belt, toy.offset + belt.travelled) * toy.rel)
				end
			end
		end
	end
	for _, gear in gears do
		if near(gear.base.Position) then
			gear.angle += gear.spin * dt
			gear.part.CFrame = gear.base * CFrame.Angles(gear.angle, 0, 0)
		end
	end
end)
