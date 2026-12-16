-- PetSystem: the porch pets at the Main House.
-- Works on every Model in Workspace with a PetKind attribute ("Dog" or "Cat").
-- When a player is near the house, each pet walks up to them and stays close.
-- When nobody is near, the pet walks back to its spot. Players can pet them.
-- The models are built in Studio (Workspace.Cassmoor.Greybox.Pets); their pivot
-- is at their feet and they face their LookVector.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local NOTICE_RADIUS = 40 -- studs from the pet's spot; closer than this counts as "near the house"
local CHECK_INTERVAL = 0.25 -- seconds between looking for the nearest player
local PET_COOLDOWN = 1.5 -- seconds before the same pet can be petted again

type Kind = {
	displayName: string,
	speed: number, -- studs per second
	stopDistance: number, -- how close it comes to the player
	soundId: string,
	hopHeight: number,
	-- Each pet gets its own key, so both "Pet" prompts can show at once, and
	-- neither uses E (X on gamepad), which item pickups and the cows use.
	-- (Roblox only shows one prompt per key, and it isn't always the nearest.)
	key: Enum.KeyCode,
	gamepadKey: Enum.KeyCode,
}

local KINDS: { [string]: Kind } = {
	Dog = {
		displayName = "German Shepherd",
		speed = 12,
		stopDistance = 4,
		soundId = "rbxassetid://99723552215501", -- "Dog bark"
		hopHeight = 0.6,
		key = Enum.KeyCode.G,
		gamepadKey = Enum.KeyCode.ButtonB,
	},
	Cat = {
		displayName = "Cat",
		speed = 8,
		stopDistance = 3,
		soundId = "rbxassetid://134699420140804", -- "cat-meow short"
		hopHeight = 0.3,
		key = Enum.KeyCode.F,
		gamepadKey = Enum.KeyCode.ButtonY,
	},
}

local PetSystem = {}

type Pet = {
	model: Model,
	kind: Kind,
	home: CFrame,
	tail: BasePart?,
	tailRest: CFrame?, -- tail CFrame relative to the pivot
	sound: Sound,
	sparkles: ParticleEmitter,
	target: BasePart?, -- the HumanoidRootPart it is walking to
	busyUntil: number, -- paused while being petted
	lastPetted: number,
}

local pets: { Pet } = {}

-- Ground height under a point, ignoring pets, players and parts you can walk
-- through (such as the invisible spawn pad on the porch).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function refreshGroundFilter()
	local ignore = {}
	for _, pet in pets do
		table.insert(ignore, pet.model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
end

local function groundHeight(position: Vector3, fallback: number): number
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), groundParams)
	return if hit then hit.Position.Y else fallback
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Moves the pet one step towards a point and faces where it is going.
-- Returns true once it is within stopDistance.
local function walkTowards(pet: Pet, goal: Vector3, stopDistance: number, dt: number): boolean
	local current = pet.model:GetPivot()
	local offset = flat(goal - current.Position)
	local distance = offset.Magnitude
	if distance <= stopDistance + 0.01 then -- small allowance for rounding
		return true
	end

	local direction = offset.Unit
	local step = math.min(pet.kind.speed * dt, distance - stopDistance)
	local nextXZ = current.Position + direction * step
	local y = groundHeight(nextXZ, current.Position.Y)
	local nextPosition = Vector3.new(nextXZ.X, y, nextXZ.Z)
	pet.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + direction))
	return false
end

-- Turns the pet in place to face a point.
local function face(pet: Pet, point: Vector3)
	local position = pet.model:GetPivot().Position
	local direction = flat(point - position)
	if direction.Magnitude > 0.1 then
		pet.model:PivotTo(CFrame.lookAt(position, position + direction.Unit))
	end
end

local function wagTail(pet: Pet)
	local tail, rest = pet.tail, pet.tailRest
	if not (tail and rest) then
		return
	end
	-- Rotate around the end of the tail that joins the body.
	local base = CFrame.new(0, 0, -tail.Size.Z / 2)
	for i = 1, 8 do
		local angle = math.rad(if i % 2 == 0 then 30 else -30)
		tail.CFrame = pet.model:GetPivot() * rest * base * CFrame.Angles(0, angle, 0) * base:Inverse()
		task.wait(0.08)
	end
	tail.CFrame = pet.model:GetPivot() * rest
end

local function hop(pet: Pet)
	local start = pet.model:GetPivot()
	local frames = 10
	for i = 1, frames do
		local height = math.sin(i / frames * math.pi) * pet.kind.hopHeight
		pet.model:PivotTo(start + Vector3.new(0, height, 0))
		task.wait(0.025)
	end
	pet.model:PivotTo(start)
end

local function onPetted(pet: Pet, player: Player)
	local now = os.clock()
	if now - pet.lastPetted < PET_COOLDOWN then
		return
	end
	pet.lastPetted = now
	pet.busyUntil = now + 1.2

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		face(pet, root.Position)
	end

	pet.sound:Play()
	pet.sparkles:Emit(12)
	task.spawn(wagTail, pet)
	hop(pet)
end

-- Whether the pet could see the player from its spot, so it never walks
-- through the house to reach someone on the other side of a wall.
local function canSeeFromHome(pet: Pet, root: BasePart): boolean
	local eye = pet.home.Position + Vector3.new(0, 1.5, 0)
	local hit = workspace:Raycast(eye, root.Position - eye, groundParams)
	return hit == nil
end

-- The nearest visible player whose character is within NOTICE_RADIUS of the pet's spot.
local function nearestPlayerRoot(pet: Pet): BasePart?
	local best, bestDistance = nil, NOTICE_RADIUS
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local distance = flat(root.Position - pet.home.Position).Magnitude
			if distance <= bestDistance and canSeeFromHome(pet, root) then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function setUpPet(model: Model)
	local kind = KINDS[model:GetAttribute("PetKind")]
	local head = model:FindFirstChild("Head")
	if not (kind and head and head:IsA("BasePart")) then
		warn(`[PetSystem] {model:GetFullName()} needs a PetKind of Dog or Cat and a Head part`)
		return
	end

	local home = model:GetPivot()

	local sound = Instance.new("Sound")
	sound.Name = "PetSound"
	sound.SoundId = kind.soundId
	sound.Volume = 0.6
	sound.RollOffMaxDistance = 60
	sound.Parent = head

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "PetSparkles"
	sparkles.Enabled = false
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 120, 170))
	sparkles.Size = NumberSequence.new(0.35, 0)
	sparkles.Lifetime = NumberRange.new(0.6, 1)
	sparkles.Speed = NumberRange.new(2, 4)
	sparkles.SpreadAngle = Vector2.new(40, 40)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.LightEmission = 0.6
	sparkles.Parent = head

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PetPrompt"
	prompt.ActionText = "Pet"
	prompt.ObjectText = kind.displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = kind.key
	prompt.GamepadKeyCode = kind.gamepadKey
	prompt.Parent = head

	local tail = model:FindFirstChild("Tail")
	local pet: Pet = {
		model = model,
		kind = kind,
		home = home,
		tail = if tail and tail:IsA("BasePart") then tail else nil,
		tailRest = if tail and tail:IsA("BasePart") then home:ToObjectSpace(tail.CFrame) else nil,
		sound = sound,
		sparkles = sparkles,
		target = nil,
		busyUntil = 0,
		lastPetted = -math.huge,
	}
	table.insert(pets, pet)

	prompt.Triggered:Connect(function(player)
		onPetted(pet, player)
	end)
end

local function update(dt: number)
	local now = os.clock()
	for _, pet in pets do
		if now < pet.busyUntil then
			continue
		end

		local target = pet.target
		if target and target.Parent then
			-- Walk up to the player, then keep facing them.
			if walkTowards(pet, target.Position, pet.kind.stopDistance, dt) then
				face(pet, target.Position)
			end
		elseif walkTowards(pet, pet.home.Position, 0.1, dt) then
			-- Back on its spot: settle into its original pose.
			if pet.model:GetPivot() ~= pet.home then
				pet.model:PivotTo(pet.home)
			end
		end
	end
end

function PetSystem.Init()
	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute("PetKind") ~= nil then
			setUpPet(descendant)
		end
	end
	if #pets == 0 then
		return
	end

	task.spawn(function()
		while true do
			refreshGroundFilter()
			for _, pet in pets do
				pet.target = nearestPlayerRoot(pet)
			end
			task.wait(CHECK_INTERVAL)
		end
	end)

	RunService.Heartbeat:Connect(update)
end

return PetSystem
