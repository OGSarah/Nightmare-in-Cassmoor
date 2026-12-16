-- CowSystem: cows moo when a player comes near, and players can tip them over.
-- Works on every Model in Workspace with the attribute AnimalInteractionReady = true.
-- Uses the animal's AnimalInteractionPrompt (built in Studio) if it has one.
-- Bulls (models named "Bull...") don't moo; they make the bull sound. They are
-- too heavy to tip: they rock but stay standing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local CowSystem = {}

type Animal = {
	model: Model,
	moo: Sound?,
	prompt: ProximityPrompt,
	uprightPivot: CFrame,
	halfWidth: number,
	canTip: boolean,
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

local function tipOver(animal: Animal)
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
		-- Too heavy: lean a little, then settle back.
		animate(animal, 0, ROCK_AMOUNT, ROCK_TIME, Enum.EasingStyle.Sine)
		animate(animal, ROCK_AMOUNT, 0, ROCK_TIME, Enum.EasingStyle.Bounce)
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
		lastMoo = -math.huge,
		playerWasNear = false,
		tipped = false,
	}
	table.insert(animals, animal)

	prompt.Triggered:Connect(function()
		tipOver(animal)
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
