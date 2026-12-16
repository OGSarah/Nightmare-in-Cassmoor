-- Farm: the chickens in the hen house inside the barn at Maple Hollow Farm.
--   * Chickens are Models tagged "Chicken" (built in Studio, pivot on their
--     Root part, facing -Z, with the head parts in a "Head" model whose
--     PrimaryPart is the neck). They wander around the coop (its Chicken_Area
--     part), peck at the straw, eat at the feeder, drink at the waterer, hop up
--     onto the roost now and then, and cluck.
--   * Hens hop up into a nest box now and then, sit a while and lay an egg,
--     cackling about it. Hens with the BrownEggs attribute lay brown eggs. A nest
--     holds NEST_CAPACITY eggs; a hen won't sit in a full or busy nest.
--   * The rooster (attribute Rooster = true) doesn't lay. He crows instead.
--   * Players press E at a nest to collect its eggs into the egg basket on the
--     bench outside the coop; the chalkboard beside it counts every egg anyone
--     has collected since the server started.
-- The chickens only move while a player is close enough to see them. Their
-- sounds play on the server from each chicken, so everyone nearby hears them.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Farm = {}

local CHICKEN_TAG = "Chicken"
local ACTIVE_DISTANCE = 150 -- studs; chickens only move while a player is this close
local MOVE_RATE = 1 / 20 -- seconds between moves sent to players
local WALK_SPEED = 2.2 -- studs per second
local NEST_CAPACITY = 3
local BASKET_SHOWS = 12 -- eggs drawn in the basket (the count keeps going)
local LAY_EVERY = { 45, 110 } -- seconds between a hen's tries to lay
local SIT_TIME = { 7, 13 } -- seconds a hen sits in the nest before laying
local ROOST_TIME = { 8, 18 }
local CLUCK_EVERY = { 4, 11 }
local CROW_EVERY = { 35, 80 }
local HEARING_DISTANCE = 55
local CROW_DISTANCE = 160
local START_EGGS = { 2, 0, 1, 0 } -- eggs already in each nest when the server starts

local CLUCK_ASSETS = {
	"rbxassetid://77584650945481", -- "chicken cluck"
	"rbxassetid://125408037908664", -- "Cluck 1 Sound"
	"rbxassetid://101833869886488", -- "Chicken"
}
local CACKLE_ASSET = "rbxassetid://85843458426701" -- "CHICKEN CLUCKING Sound Effect"
local CROW_ASSET = "rbxassetid://118653062220935" -- "rooster_crowing"

local WHITE_EGG = Color3.fromRGB(246, 242, 232)
local BROWN_EGG = Color3.fromRGB(198, 148, 100)

type Chicken = {
	model: Model,
	rooster: boolean,
	brownEggs: boolean,
	scale: number,
	bodyParts: { BasePart },
	bodyRest: { CFrame },
	headParts: { BasePart },
	headRest: { CFrame },
	neck: CFrame,
	floorY: number, -- the pivot's height when standing on the straw
	footDrop: number, -- how far the pivot sits above the chicken's feet
	pos: Vector3, -- the pivot
	yaw: number,
	headPitch: number,
	bob: number,
	tilt: number,
	cluck: AudioPlayer,
	cackle: AudioPlayer,
	crow: AudioPlayer?,
	nextLay: number,
}

type Nest = {
	spot: BasePart,
	eggs: { BasePart },
	sitter: Chicken?,
	prompt: ProximityPrompt,
}

local chickens: { Chicken } = {}
local nests: { Nest } = {}
local area: BasePart? = nil
local avoid: { { at: Vector3, radius: number } } = {}
local roostBars: { BasePart } = {}
local feederAt: Vector3? = nil
local watererAt: Vector3? = nil
local basketSlots: BasePart? = nil
local basketEggs: { BasePart } = {}
local tallyLabel: TextLabel? = nil
local collected = 0
local active = false
local coopCenter = Vector3.zero

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local function makeEmitter(part: BasePart, reach: number): AudioEmitter
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [reach * 0.3] = 0.6, [reach] = 0 })
	emitter.Parent = part
	return emitter
end

local function makeSound(part: BasePart, emitter: AudioEmitter, name: string, asset: string, volume: number): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = asset
	player.Volume = volume
	player.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = player
	return player
end

local function play(sound: AudioPlayer?, speed: number?)
	if sound then
		sound:Stop()
		sound.PlaybackSpeed = speed or 1
		sound.TimePosition = 0
		sound:Play()
	end
end

---------------------------------------------------------------------------
-- Posing
---------------------------------------------------------------------------

local function pose(chicken: Chicken)
	local frame = CFrame.new(chicken.pos + Vector3.new(0, chicken.bob, 0))
		* CFrame.Angles(0, chicken.yaw, 0)
		* CFrame.Angles(0, 0, chicken.tilt)
	local parts, frames = {}, {}
	for i, part in chicken.bodyParts do
		table.insert(parts, part)
		table.insert(frames, frame * chicken.bodyRest[i])
	end
	local neck = frame * chicken.neck * CFrame.Angles(chicken.headPitch, 0, 0)
	for i, part in chicken.headParts do
		table.insert(parts, part)
		table.insert(frames, neck * chicken.headRest[i])
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Waits one frame (and longer while nobody is around to see).
local function frame(): number
	while not active do
		task.wait(1)
	end
	return RunService.Heartbeat:Wait()
end

local function approach(current: number, target: number, rate: number): number
	return current + (target - current) * math.min(rate, 1)
end

local function setHead(chicken: Chicken, pitch: number, seconds: number)
	local start = chicken.headPitch
	local t = 0
	while t < seconds do
		t += frame()
		local a = math.min(t / seconds, 1)
		chicken.headPitch = start + (pitch - start) * (a * a * (3 - 2 * a))
	end
end

local function peck(chicken: Chicken, times: number)
	for _ = 1, times do
		setHead(chicken, math.rad(-70), 0.12)
		setHead(chicken, math.rad(-10), 0.16)
		local pause = 0.15 + math.random() * 0.5
		local t = 0
		while t < pause do
			t += frame()
		end
	end
	setHead(chicken, 0, 0.2)
end

local function idle(chicken: Chicken, seconds: number)
	local t = 0
	while t < seconds do
		local dt = frame()
		t += dt
		chicken.bob = approach(chicken.bob, 0, dt * 8)
		chicken.tilt = approach(chicken.tilt, 0, dt * 8)
	end
end

local function faceTowards(chicken: Chicken, point: Vector3)
	local offset = Vector3.new(point.X - chicken.pos.X, 0, point.Z - chicken.pos.Z)
	if offset.Magnitude < 0.01 then
		return
	end
	local want = math.atan2(-offset.X, -offset.Z)
	for _ = 1, 30 do
		local dt = frame()
		local difference = (want - chicken.yaw + math.pi) % (2 * math.pi) - math.pi
		chicken.yaw += math.clamp(difference, -dt * 8, dt * 8)
		if math.abs(difference) < 0.05 then
			break
		end
	end
end

local function walkTo(chicken: Chicken, target: Vector3)
	local goal = Vector3.new(target.X, chicken.pos.Y, target.Z)
	faceTowards(chicken, goal)
	local phase = 0
	local giveUpAt = os.clock() + 20
	while os.clock() < giveUpAt do
		local dt = frame()
		local offset = goal - chicken.pos
		local distance = offset.Magnitude
		if distance < 0.05 then
			break
		end
		local direction = offset / distance
		chicken.yaw = math.atan2(-direction.X, -direction.Z)
		chicken.pos += direction * math.min(distance, WALK_SPEED * dt)
		phase += dt * 14
		chicken.bob = math.abs(math.sin(phase)) * 0.08 * chicken.scale
		chicken.tilt = math.sin(phase) * 0.12
		chicken.headPitch = math.sin(phase * 2) * 0.15 -- the head bobs as it walks
	end
	chicken.bob, chicken.tilt, chicken.headPitch = 0, 0, 0
end

-- A little flap-and-hop to `target` (where the pivot should end up).
local function hopTo(chicken: Chicken, target: Vector3)
	faceTowards(chicken, target)
	local start = chicken.pos
	local height = math.max(target.Y, start.Y) - math.min(target.Y, start.Y) + 0.6
	local t, duration = 0, 0.4
	while t < duration do
		t += frame()
		local a = math.min(t / duration, 1)
		chicken.pos = start:Lerp(target, a) + Vector3.new(0, math.sin(a * math.pi) * height * 0.5, 0)
		chicken.headPitch = 0.3
	end
	chicken.pos = target
	chicken.headPitch = 0
end

---------------------------------------------------------------------------
-- Where chickens can go
---------------------------------------------------------------------------

local function randomSpot(chicken: Chicken): Vector3
	local box = area :: BasePart
	for _ = 1, 20 do
		local point = box.CFrame:PointToWorldSpace(Vector3.new(
			(math.random() - 0.5) * (box.Size.X - 1),
			0,
			(math.random() - 0.5) * (box.Size.Z - 1)
		))
		local ok = true
		for _, thing in avoid do
			if (Vector3.new(point.X, 0, point.Z) - Vector3.new(thing.at.X, 0, thing.at.Z)).Magnitude < thing.radius then
				ok = false
				break
			end
		end
		if ok then
			return Vector3.new(point.X, chicken.floorY, point.Z)
		end
	end
	return chicken.pos
end

local function beside(chicken: Chicken, center: Vector3, radius: number): Vector3
	local angle = math.random() * math.pi * 2
	return Vector3.new(center.X + math.cos(angle) * radius, chicken.floorY, center.Z + math.sin(angle) * radius)
end

---------------------------------------------------------------------------
-- Eggs
---------------------------------------------------------------------------

local EGG_PLACES = { Vector3.new(-0.3, 0, -0.35), Vector3.new(0.25, 0, 0.05), Vector3.new(-0.2, 0, 0.42) }

local function makeEgg(color: Color3): BasePart
	local egg = Instance.new("Part")
	egg.Name = "Egg"
	egg.Size = Vector3.new(0.34, 0.44, 0.34)
	egg.Color = color
	egg.Material = Enum.Material.SmoothPlastic
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanTouch = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	return egg
end

local function refreshNest(nest: Nest)
	nest.prompt.Enabled = #nest.eggs > 0
	nest.prompt.ActionText = if #nest.eggs == 1 then "Collect Egg" else "Collect Eggs"
end

local function layEgg(nest: Nest, color: Color3)
	if #nest.eggs >= NEST_CAPACITY then
		return
	end
	local egg = makeEgg(color)
	local place = EGG_PLACES[#nest.eggs + 1]
	-- lying on its side in the straw
	egg.CFrame = nest.spot.CFrame * CFrame.new(place.X, -0.02, place.Z)
		* CFrame.Angles(math.rad(90), math.random() * math.pi * 2, 0)
	egg.Parent = nest.spot.Parent
	table.insert(nest.eggs, egg)
	refreshNest(nest)
end

local function addToBasket(color: Color3)
	collected += 1
	if tallyLabel then
		tallyLabel.Text = "EGGS\n" .. collected
	end
	if not basketSlots or #basketEggs >= BASKET_SHOWS then
		return
	end
	local egg = makeEgg(color)
	local i = #basketEggs
	local layer = math.floor(i / 6)
	local angle = (i % 6) / 6 * math.pi * 2 + layer * 0.5
	local radius = if layer == 0 then 0.42 else 0.22
	egg.CFrame = basketSlots.CFrame
		* CFrame.new(math.cos(angle) * radius, layer * 0.25, math.sin(angle) * radius)
		* CFrame.Angles(math.rad(70), angle, 0)
	egg.Parent = basketSlots.Parent
	table.insert(basketEggs, egg)
end

local function collectEggs(nest: Nest)
	for _, egg in nest.eggs do
		addToBasket(egg.Color)
		egg:Destroy()
	end
	table.clear(nest.eggs)
	refreshNest(nest)
end

---------------------------------------------------------------------------
-- What chickens do
---------------------------------------------------------------------------

local function eatOrDrink(chicken: Chicken, at: Vector3?, drinking: boolean)
	if not at then
		return
	end
	walkTo(chicken, beside(chicken, at, 1.5))
	faceTowards(chicken, at)
	if drinking then
		for _ = 1, math.random(2, 4) do
			setHead(chicken, math.rad(-60), 0.2)
			setHead(chicken, math.rad(35), 0.35) -- tips its head back to swallow
			idle(chicken, 0.3)
		end
		setHead(chicken, 0, 0.2)
	else
		peck(chicken, math.random(4, 9))
	end
end

local function roost(chicken: Chicken)
	if #roostBars == 0 then
		return
	end
	local bar = roostBars[math.random(#roostBars)]
	local alongBar = (math.random() - 0.5) * (bar.Size.Z - 1.2)
	local top = bar.Position.Y + bar.Size.Y / 2
	local on = Vector3.new(bar.Position.X, top + chicken.footDrop, bar.Position.Z + alongBar)
	walkTo(chicken, Vector3.new(bar.Position.X + 1.2, chicken.floorY, on.Z))
	hopTo(chicken, on)
	chicken.yaw = math.rad(if math.random() < 0.5 then 90 else -90) -- sits along the bar
	idle(chicken, between(ROOST_TIME))
	hopTo(chicken, Vector3.new(bar.Position.X + 1.4, chicken.floorY, on.Z))
end

local function layInNest(chicken: Chicken)
	local choices = {}
	for _, nest in nests do
		if not nest.sitter and #nest.eggs < NEST_CAPACITY then
			table.insert(choices, nest)
		end
	end
	if #choices == 0 then
		return
	end
	local nest = choices[math.random(#choices)]
	nest.sitter = chicken
	local spot = nest.spot.Position
	-- the nest boxes open to the west, above a perch
	local inFront = Vector3.new(spot.X - 2.1, chicken.floorY, spot.Z)
	walkTo(chicken, inFront)
	hopTo(chicken, Vector3.new(spot.X - 1.4, 1.15 + chicken.footDrop, spot.Z))
	hopTo(chicken, Vector3.new(spot.X + 0.05, spot.Y - 0.15 + chicken.footDrop - 0.25, spot.Z))
	chicken.yaw = math.rad(90) -- facing out of the box
	local t, sit = 0, between(SIT_TIME)
	while t < sit do
		local dt = frame()
		t += dt
		chicken.bob = approach(chicken.bob, -0.1, dt * 4) -- settles down into the straw
	end
	play(chicken.cackle, 1 + math.random() * 0.15)
	layEgg(nest, if chicken.brownEggs then BROWN_EGG else WHITE_EGG)
	idle(chicken, 0.8)
	hopTo(chicken, inFront)
	nest.sitter = nil
	chicken.nextLay = os.clock() + between(LAY_EVERY)
end

local function crow(chicken: Chicken)
	setHead(chicken, math.rad(40), 0.3)
	chicken.bob = 0.12
	play(chicken.crow)
	idle(chicken, 2.2)
	chicken.bob = 0
	setHead(chicken, 0, 0.3)
end

local function live(chicken: Chicken)
	local nextCrow = os.clock() + between(CROW_EVERY)
	while true do
		local now = os.clock()
		local roll = math.random()
		if chicken.rooster and now >= nextCrow then
			crow(chicken)
			nextCrow = now + between(CROW_EVERY)
		elseif not chicken.rooster and now >= chicken.nextLay then
			layInNest(chicken)
			chicken.nextLay = math.max(chicken.nextLay, os.clock() + 20)
		elseif roll < 0.35 then
			peck(chicken, math.random(2, 5))
		elseif roll < 0.7 then
			walkTo(chicken, randomSpot(chicken))
		elseif roll < 0.8 then
			eatOrDrink(chicken, feederAt, false)
		elseif roll < 0.88 then
			eatOrDrink(chicken, watererAt, true)
		elseif roll < 0.93 then
			roost(chicken)
		else
			idle(chicken, 1 + math.random() * 2)
		end
		idle(chicken, 0.2 + math.random() * 0.8)
	end
end

local function chatter(chicken: Chicken)
	task.wait(math.random() * 5)
	while true do
		task.wait(between(CLUCK_EVERY))
		if active then
			chicken.cluck.Asset = CLUCK_ASSETS[math.random(#CLUCK_ASSETS)]
			play(chicken.cluck, (if chicken.rooster then 0.8 else 1) * (0.9 + math.random() * 0.3))
		end
	end
end

---------------------------------------------------------------------------
-- Setting up
---------------------------------------------------------------------------

local function setUpChicken(model: Model)
	local root = model.PrimaryPart
	local head = model:FindFirstChild("Head")
	local neckPart = head and head:IsA("Model") and head.PrimaryPart
	if not (root and neckPart) then
		warn("[Farm] " .. model:GetFullName() .. " needs a PrimaryPart and a Head model with a PrimaryPart (its neck)")
		return
	end
	local rest = model:GetPivot()
	local scale = root.Size.X / 0.4
	local neck = rest:ToObjectSpace(neckPart.CFrame)

	local chicken = {
		model = model,
		rooster = model:GetAttribute("Rooster") == true,
		brownEggs = model:GetAttribute("BrownEggs") == true,
		scale = scale,
		bodyParts = {},
		bodyRest = {},
		headParts = {},
		headRest = {},
		neck = neck,
		floorY = rest.Y,
		footDrop = 0.19 * scale,
		pos = rest.Position,
		yaw = math.atan2(-rest.LookVector.X, -rest.LookVector.Z),
		headPitch = 0,
		bob = 0,
		tilt = 0,
		nextLay = os.clock() + between(LAY_EVERY) * math.random(),
	} :: Chicken
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part:IsDescendantOf(head) then
				table.insert(chicken.headParts, part)
				table.insert(chicken.headRest, neckPart.CFrame:ToObjectSpace(part.CFrame))
			else
				table.insert(chicken.bodyParts, part)
				table.insert(chicken.bodyRest, rest:ToObjectSpace(part.CFrame))
			end
		end
	end

	local body = model:FindFirstChild("Body")
	local soundPart = if body and body:IsA("BasePart") then body else root
	local emitter = makeEmitter(soundPart, HEARING_DISTANCE)
	chicken.cluck = makeSound(soundPart, emitter, "Cluck", CLUCK_ASSETS[1], 0.5)
	chicken.cackle = makeSound(soundPart, emitter, "Cackle", CACKLE_ASSET, 0.7)
	if chicken.rooster then
		local far = makeEmitter(soundPart, CROW_DISTANCE)
		chicken.crow = makeSound(soundPart, far, "Crow", CROW_ASSET, 0.9)
	end

	table.insert(chickens, chicken)
	task.spawn(live, chicken)
	task.spawn(chatter, chicken)
end

local function setUpNest(nestModel: Instance, startEggs: number)
	local spot = nestModel:FindFirstChild("Egg_Spot")
	if not (spot and spot:IsA("BasePart")) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EggPrompt"
	prompt.ObjectText = "Nest"
	prompt.ActionText = "Collect Eggs"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot

	local nest: Nest = { spot = spot, eggs = {}, sitter = nil, prompt = prompt }
	table.insert(nests, nest)
	prompt.Triggered:Connect(function()
		collectEggs(nest)
	end)
	for i = 1, startEggs do
		layEgg(nest, if i % 2 == 0 then BROWN_EGG else WHITE_EGG)
	end
	refreshNest(nest)
end

local function watchForPlayers()
	while true do
		local near = false
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - coopCenter).Magnitude <= ACTIVE_DISTANCE then
				near = true
				break
			end
		end
		active = near
		task.wait(1)
	end
end

function Farm.Init()
	local coop = workspace:FindFirstChild("Chicken_Coop", true)
	if not coop then
		return
	end
	local chickenArea = coop:FindFirstChild("Chicken_Area")
	if not (chickenArea and chickenArea:IsA("BasePart")) then
		warn("[Farm] the chicken coop needs a Chicken_Area part")
		return
	end
	area = chickenArea
	coopCenter = chickenArea.Position

	local feeder = coop:FindFirstChild("Feeder")
	if feeder and feeder:IsA("Model") then
		feederAt = feeder:GetBoundingBox().Position
		table.insert(avoid, { at = feederAt :: Vector3, radius = 1.6 })
	end
	local waterer = coop:FindFirstChild("Waterer")
	if waterer and waterer:IsA("Model") then
		watererAt = waterer:GetBoundingBox().Position
		table.insert(avoid, { at = watererAt :: Vector3, radius = 1.5 })
	end
	local roostModel = coop:FindFirstChild("Roost")
	if roostModel then
		local cf, size = roostModel:GetBoundingBox()
		table.insert(avoid, { at = cf.Position, radius = math.max(size.X, size.Z) / 2 + 0.3 })
		for _, bar in roostModel:GetChildren() do
			if bar:IsA("BasePart") and bar.Name == "Roost_Bar" then
				table.insert(roostBars, bar)
			end
		end
	end

	local nestFolder = coop:FindFirstChild("Nests")
	if nestFolder then
		local nestModels = nestFolder:GetChildren()
		table.sort(nestModels, function(a, b)
			return a.Name < b.Name
		end)
		for i, nestModel in nestModels do
			setUpNest(nestModel, START_EGGS[i] or 0)
		end
	end

	local basket = coop:FindFirstChild("Egg_Basket")
	local slots = basket and basket:FindFirstChild("Egg_Slots")
	if slots and slots:IsA("BasePart") then
		basketSlots = slots
	end
	local tally = coop:FindFirstChild("Egg_Tally", true)
	local label = tally and tally:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		tallyLabel = label
		label.Text = "EGGS\n0"
	end

	for _, model in CollectionService:GetTagged(CHICKEN_TAG) do
		if model:IsA("Model") then
			setUpChicken(model)
		end
	end

	task.spawn(watchForPlayers)
	-- one loop moves every chicken, a few times a second
	task.spawn(function()
		while true do
			task.wait(MOVE_RATE)
			if active then
				for _, chicken in chickens do
					pose(chicken)
				end
			end
		end
	end)
end

return Farm
