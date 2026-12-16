-- CowSystem: cows moo when a player comes near, and players can tip them over.
-- Works on every Model in Workspace with the attribute AnimalInteractionReady = true.
-- Uses the animal's AnimalInteractionPrompt (built in Studio) if it has one.
-- Bulls (models named "Bull...") don't moo; they make the bull sound. They are
-- too heavy to tip: they rock, then chase the player who pushed them for a few
-- seconds, staying inside their pasture, and walk back to their spot.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local MOO_RADIUS = 18 -- studs; a cow moos when a player comes this close
local MOO_COOLDOWN = 6 -- seconds before the same cow can moo again
local CHECK_INTERVAL = 0.3 -- seconds between proximity checks

local FALL_TIME = 0.6
local LIE_TIME = 6 -- seconds a tipped cow stays down
local GET_UP_TIME = 1.2

local ROCK_AMOUNT = 0.12 -- how far a bull leans when someone tries to tip it (1 = fully over)
local ROCK_TIME = 0.25

local BULL_SOUND_ID = "rbxassetid://103577229356174" -- "Bull Sound"; bulls use this instead of a moo

local CHASE_TIME = 5 -- seconds a bull chases the player who pushed it
local CHASE_SPEED = 13 -- studs per second; players walk at 16, so they can outrun it
local RETURN_SPEED = 6 -- studs per second when walking back to its spot
local CATCH_DISTANCE = 8 -- studs from the bull's centre that counts as caught
local KNOCKBACK_SPEED = 45 -- how hard a caught player is thrown
local KNOCKBACK_LIFT = 30
local PEN_MARGIN = 6 -- studs the bull keeps away from the pasture edge

local CowSystem = {}

type Animal = {
	model: Model,
	moo: Sound?,
	prompt: ProximityPrompt,
	uprightPivot: CFrame,
	halfWidth: number,
	canTip: boolean,
	pen: BasePart?, -- the pasture ground the animal must stay on
	lastMoo: number,
	playerWasNear: boolean,
	tipped: boolean,
}

local animals: { Animal } = {}

-- Finds the sound an animal makes when a player comes near or tips it.
-- Cows moo; bulls get the bull sound. Animals missing a sound get one from
-- the CowMooTemplate in ReplicatedStorage.Assets.
local function findAnimalSound(model: Model, isBull: boolean, soundParent: BasePart): Sound?
	if isBull then
		local bullSound = Instance.new("Sound")
		bullSound.Name = "BullSound"
		bullSound.SoundId = BULL_SOUND_ID
		bullSound.Volume = 0.65
		bullSound.RollOffMaxDistance = 65
		bullSound.Parent = soundParent
		return bullSound
	end

	local moo = model:FindFirstChild("CowMoo", true)
	if moo and moo:IsA("Sound") then
		return moo
	end

	local template = ReplicatedStorage:FindFirstChild("Assets")
		and ReplicatedStorage.Assets:FindFirstChild("CowMooTemplate")
	if template and template:IsA("Sound") then
		local copy = template:Clone()
		copy.Name = "CowMoo"
		copy.Parent = soundParent
		return copy
	end
	return nil
end

local function moo(animal: Animal)
	if animal.moo then
		animal.moo:Play()
		animal.lastMoo = os.clock()
	end
end

-- Rotates the animal around the bottom edge of one side, so it rolls onto that side.
local function tippedPivot(animal: Animal, amount: number): CFrame
	local edge = CFrame.new(animal.halfWidth, 0, 0)
	return animal.uprightPivot * edge * CFrame.Angles(0, 0, -math.rad(90) * amount) * edge:Inverse()
end

local function animate(animal: Animal, from: number, to: number, duration: number, style: Enum.EasingStyle)
	local progress = Instance.new("NumberValue")
	progress.Value = from
	local connection = progress.Changed:Connect(function(value)
		animal.model:PivotTo(tippedPivot(animal, value))
	end)

	local tween = TweenService:Create(progress, TweenInfo.new(duration, style), { Value = to })
	tween:Play()
	tween.Completed:Wait()

	connection:Disconnect()
	progress:Destroy()
	animal.model:PivotTo(tippedPivot(animal, to))
end

-- Keeps a position inside the animal's pasture (if it has one), at its original height.
local function keepInPen(animal: Animal, position: Vector3): Vector3
	local height = animal.uprightPivot.Position.Y
	local pen = animal.pen
	if pen then
		local localPos = pen.CFrame:PointToObjectSpace(position)
		local halfX = math.max(pen.Size.X / 2 - PEN_MARGIN, 0)
		local halfZ = math.max(pen.Size.Z / 2 - PEN_MARGIN, 0)
		position = pen.CFrame:PointToWorldSpace(
			Vector3.new(math.clamp(localPos.X, -halfX, halfX), 0, math.clamp(localPos.Z, -halfZ, halfZ))
		)
	end
	return Vector3.new(position.X, height, position.Z)
end

-- Moves the animal one step towards a target, facing where it is going.
-- Returns the distance left to the target (ignoring height).
local function stepTowards(animal: Animal, target: Vector3, speed: number, dt: number): number
	local current = animal.model:GetPivot().Position
	local offset = Vector3.new(target.X - current.X, 0, target.Z - current.Z)
	local distance = offset.Magnitude
	if distance < 0.05 then
		return 0
	end

	local direction = offset.Unit
	local nextPosition = keepInPen(animal, current + direction * math.min(speed * dt, distance))
	animal.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + direction))
	return distance
end

-- Throws a player away from the bull. The player's own client simulates their
-- character, so this uses a short-lived LinearVelocity, which replicates to it.
local function knockBack(root: BasePart, fromPosition: Vector3)
	local away = Vector3.new(root.Position.X - fromPosition.X, 0, root.Position.Z - fromPosition.Z)
	away = if away.Magnitude > 0.01 then away.Unit else root.CFrame.LookVector * -1

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.MaxForce = math.huge
	push.VectorVelocity = away * KNOCKBACK_SPEED + Vector3.yAxis * KNOCKBACK_LIFT
	push.Parent = root

	Debris:AddItem(push, 0.2)
	Debris:AddItem(attachment, 0.2)
end

local function chase(animal: Animal, player: Player)
	local startTime = os.clock()
	while os.clock() - startTime < CHASE_TIME do
		local dt = RunService.Heartbeat:Wait()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid and humanoid.Health > 0) then
			return
		end

		local distance = stepTowards(animal, root.Position, CHASE_SPEED, dt)
		if distance <= CATCH_DISTANCE then
			moo(animal)
			knockBack(root, animal.model:GetPivot().Position)
			return
		end
	end
end

local function walkHome(animal: Animal)
	local home = animal.uprightPivot.Position
	local giveUpAt = os.clock() + 30 -- safety net in case home can't be reached
	while os.clock() < giveUpAt and stepTowards(animal, home, RETURN_SPEED, RunService.Heartbeat:Wait()) > 0.1 do
		-- keep walking
	end
	animal.model:PivotTo(animal.uprightPivot)
end

local function tipOver(animal: Animal, player: Player)
	if animal.tipped then
		return
	end
	animal.tipped = true
	animal.prompt.Enabled = false

	moo(animal)
	if animal.canTip then
		animate(animal, 0, 1, FALL_TIME, Enum.EasingStyle.Quad)
		task.wait(LIE_TIME)
		animate(animal, 1, 0, GET_UP_TIME, Enum.EasingStyle.Sine)
	else
		-- Too heavy: lean a little, settle back, then go after whoever pushed it.
		animate(animal, 0, ROCK_AMOUNT, ROCK_TIME, Enum.EasingStyle.Sine)
		animate(animal, ROCK_AMOUNT, 0, ROCK_TIME, Enum.EasingStyle.Bounce)
		chase(animal, player)
		walkHome(animal)
	end

	animal.model:PivotTo(animal.uprightPivot)
	animal.tipped = false
	animal.prompt.Enabled = true
end

-- The biggest part is the body, which is the best place for the prompt.
local function findBodyPart(model: Model): BasePart?
	local body, biggest = nil, 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local volume = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
			if volume > biggest then
				body, biggest = descendant, volume
			end
		end
	end
	return body
end

-- The pasture is the largest flat part next to the animal's folder
-- (e.g. Winter_Pasture_Field in CowPasture). Returns nil if there isn't one.
local function findPen(model: Model): BasePart?
	local container = model.Parent
	while container and container ~= workspace do
		local pen, biggestArea = nil, 400
		for _, child in container:GetChildren() do
			if child:IsA("BasePart") then
				local area = child.Size.X * child.Size.Z
				if area > biggestArea then
					pen, biggestArea = child, area
				end
			end
		end
		if pen then
			return pen
		end
		container = container.Parent
	end
	return nil
end

local function setUpAnimal(model: Model)
	local _, size = model:GetBoundingBox()
	local promptParent = findBodyPart(model)
	if not promptParent then
		return
	end

	local isBull = string.match(model.Name, "^Bull") ~= nil

	local prompt = model:FindFirstChild("AnimalInteractionPrompt", true)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AnimalInteractionPrompt"
		prompt.ActionText = if isBull then "Try to Tip" else "Tip"
		prompt.ObjectText = if isBull then "Bull" else "Cow"
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptParent
	end

	local animal: Animal = {
		model = model,
		moo = findAnimalSound(model, isBull, promptParent),
		prompt = prompt,
		uprightPivot = model:GetPivot(),
		halfWidth = size.X / 2,
		canTip = not isBull,
		pen = if isBull then findPen(model) else nil,
		lastMoo = -math.huge,
		playerWasNear = false,
		tipped = false,
	}
	table.insert(animals, animal)

	prompt.Triggered:Connect(function(player)
		tipOver(animal, player)
	end)
end

local function isPlayerNear(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude <= MOO_RADIUS then
			return true
		end
	end
	return false
end

local function checkForNearbyPlayers()
	local now = os.clock()
	for _, animal in animals do
		local near = isPlayerNear(animal.model:GetPivot().Position)
		-- Moo when a player first comes close, not continuously while they stand there.
		if near and not animal.playerWasNear and not animal.tipped and now - animal.lastMoo >= MOO_COOLDOWN then
			moo(animal)
		end
		animal.playerWasNear = near
	end
end

function CowSystem.Init()
	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute("AnimalInteractionReady") == true then
			setUpAnimal(descendant)
		end
	end

	task.spawn(function()
		while true do
			checkForNearbyPlayers()
			task.wait(CHECK_INTERVAL)
		end
	end)
end

return CowSystem
