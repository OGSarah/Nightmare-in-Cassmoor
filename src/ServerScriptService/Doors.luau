-- Doors: every door, gate and barn door in town that players can open and close.
-- Press E at a door to open it, and again to close it.
--
-- Works on every Model tagged "Door" (built in Studio). Inside it, each leaf is
-- a Model with a part named "Leaf"; everything else in that leaf Model (knobs,
-- windows, trim) is welded to the Leaf part when the game starts, so it moves
-- with it. Double doors are one Door with two leaves, so they open together.
--
-- The Leaf part's attributes say how it moves:
--   OpenAngle (degrees) and HingeSide (-1 = hinge on the leaf's -X edge,
--     1 = on its +X edge): the leaf swings around its hinge edge.
--   SlideOffset (Vector3, in the leaf's own space): the leaf slides by that
--     much instead (barn doors, the police station's glass doors, the garage).
--
-- Attributes on the Door Model:
--   Sound      "Wood" (default), "Glass", "Metal", "Barn", "Gate" or "Garage"
--   Label      what the prompt calls it (default "Door")
--   StartOpen  true if the leaves were built in their open position
--   PromptDistance  how close you need to be (default 8 studs)
--
-- The prompt sits on an invisible "Door_Prompt" part in the middle of the closed
-- doorway (made here if the door doesn't have one), so it stays put while the
-- door moves, and works from both sides. The sounds play from that part on the
-- server, so everyone nearby hears the door.
--
-- Doors.SetOpen(door, open) opens or closes one from a script (the North Pole
-- elves use it to let themselves in, and the sheepdog at the DOOOM house), and
-- Doors.IsOpen(door) says whether one is open.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Doors = {}

local TAG = "Door"
local HEARING_DISTANCE = 60 -- studs; door sounds fade out by this distance

-- each working door's open/close function, for Doors.SetOpen, and whether it's open
local controls: { [Model]: (boolean) -> () } = {}
local openNow: { [Model]: () -> boolean } = {}

type SoundSet = {
	open: string,
	close: string,
	time: number, -- seconds to open or close
	volume: number,
}

local SOUND_SETS: { [string]: SoundSet } = {
	Wood = {
		open = "rbxassetid://138380478466241", -- "Wooden Door Open"
		close = "rbxassetid://111763202035471", -- "door-close-wood"
		time = 0.9,
		volume = 0.7,
	},
	Glass = {
		open = "rbxassetid://9119205658", -- "Sliding Glass Door 6 (SFX)", Pro Sound Effects
		close = "rbxassetid://9119205658",
		time = 0.8,
		volume = 0.6,
	},
	Metal = {
		open = "rbxassetid://9120838740",
		close = "rbxassetid://5930776732", -- "door-metal-gate-close1"
		time = 1.0,
		volume = 0.7,
	},
	Barn = {
		open = "rbxassetid://9113969177", -- "Creaks And Squeaks 7 (SFX)", Pro Sound Effects
		close = "rbxassetid://9114129501",
		time = 1.8,
		volume = 0.8,
	},
	Gate = {
		open = "rbxassetid://9120838740",
		close = "rbxassetid://5930776732",
		time = 1.0,
		volume = 0.5,
	},
	Garage = {
		open = "rbxassetid://9119091557", -- "Shopping Cart Roll 6 (SFX)", Pro Sound Effects: a rumbly roll
		close = "rbxassetid://9119091557",
		time = 2.4,
		volume = 0.5,
	},
}

type Leaf = {
	part: BasePart,
	closed: CFrame,
	open: CFrame,
}

-- Where a leaf sits when the door is shut and when it's open. `authored` is
-- where it was built: the open position if the door has StartOpen.
local function leafPositions(leaf: BasePart, startOpen: boolean): (CFrame, CFrame)
	local authored = leaf.CFrame
	local slide = leaf:GetAttribute("SlideOffset")
	if typeof(slide) == "Vector3" then
		if startOpen then
			return authored * CFrame.new(-slide), authored
		end
		return authored, authored * CFrame.new(slide)
	end

	local side = leaf:GetAttribute("HingeSide") or 1
	local angle = math.rad(leaf:GetAttribute("OpenAngle") or 90)
	-- turning around the hinge edge keeps that edge in the same spot in the
	-- leaf's own space, so it can be found from either position
	local function swung(from: CFrame, by: number): CFrame
		local hinge = from * CFrame.new(side * leaf.Size.X / 2, 0, 0)
		return hinge * CFrame.Angles(0, by, 0) * hinge:ToObjectSpace(from)
	end
	if startOpen then
		return swung(authored, -angle), authored
	end
	return authored, swung(authored, angle)
end

-- Welds everything in a leaf Model to its Leaf part, so moving the Leaf moves it all.
local function weldLeaf(leafModel: Model, leaf: BasePart)
	leaf.Anchored = true
	for _, part in leafModel:GetDescendants() do
		if part:IsA("BasePart") and part ~= leaf then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = leaf
			weld.Part1 = part
			weld.Parent = part
			part.Anchored = false
		end
	end
end

local function makeSound(anchor: BasePart, emitter: AudioEmitter, name: string, asset: string, volume: number): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = asset
	player.Volume = volume
	player.Parent = anchor

	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = player
	return player
end

local function play(sound: AudioPlayer?)
	if sound then
		sound:Stop()
		sound.TimePosition = 0
		sound:Play()
	end
end

-- The invisible part the prompt and sounds live on, in the middle of the
-- closed doorway at about hand height.
local function makeAnchor(door: Model, leaves: { Leaf }): BasePart
	local existing = door:FindFirstChild("Door_Prompt")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local center = Vector3.zero
	local bottom = math.huge
	for _, leaf in leaves do
		center += leaf.closed.Position
		bottom = math.min(bottom, leaf.closed.Y - leaf.part.Size.Y / 2)
	end
	center /= #leaves

	local anchor = Instance.new("Part")
	anchor.Name = "Door_Prompt"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(center.X, math.min(center.Y, bottom + 4), center.Z)
	anchor.Parent = door
	return anchor
end

local function setupDoor(door: Instance)
	if not door:IsA("Model") or door:GetAttribute("DoorReady") then
		return
	end
	local startOpen = door:GetAttribute("StartOpen") == true

	local leaves: { Leaf } = {}
	for _, child in door:GetChildren() do
		local leaf = child:IsA("Model") and child:FindFirstChild("Leaf")
		if leaf and leaf:IsA("BasePart") then
			local closed, open = leafPositions(leaf, startOpen)
			weldLeaf(child, leaf)
			table.insert(leaves, { part = leaf, closed = closed, open = open })
		end
	end
	if #leaves == 0 then
		warn("[Doors] " .. door:GetFullName() .. " has no leaf Model with a part named Leaf")
		return
	end
	door:SetAttribute("DoorReady", true)

	local sounds = SOUND_SETS[door:GetAttribute("Sound") or "Wood"] or SOUND_SETS.Wood
	local anchor = makeAnchor(door, leaves)

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "DoorEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.6, [HEARING_DISTANCE] = 0 })
	emitter.Parent = anchor
	local openSound = makeSound(anchor, emitter, "DoorOpen", sounds.open, sounds.volume)
	local closeSound = makeSound(anchor, emitter, "DoorClose", sounds.close, sounds.volume)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorPrompt"
	prompt.ObjectText = door:GetAttribute("Label") or "Door"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = door:GetAttribute("PromptDistance") or 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	local isOpen = startOpen
	local busy = false
	local tweenInfo = TweenInfo.new(sounds.time, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

	local function refresh()
		prompt.ActionText = if isOpen then "Close" else "Open"
	end
	refresh()

	-- open or close the door; returns once it has finished moving
	local function setOpen(open: boolean)
		while busy do
			task.wait(0.1)
		end
		if isOpen == open then
			return
		end
		busy = true
		isOpen = open
		prompt.Enabled = false
		if isOpen then
			play(openSound)
		elseif sounds.open == sounds.close then
			play(closeSound) -- slides and rolls make the same sound both ways
		end

		local lastTween
		for _, leaf in leaves do
			lastTween = TweenService:Create(leaf.part, tweenInfo, { CFrame = if isOpen then leaf.open else leaf.closed })
			lastTween:Play()
		end
		lastTween.Completed:Wait()

		if isOpen then
			openSound:Stop()
		elseif sounds.open ~= sounds.close then
			play(closeSound) -- the thud as it shuts
		end
		refresh()
		prompt.Enabled = true
		busy = false
	end
	controls[door] = setOpen
	openNow[door] = function()
		return isOpen
	end

	prompt.Triggered:Connect(function()
		if not busy then
			setOpen(not isOpen)
		end
	end)
end

-- Opens (open = true) or closes a door from a script, the same as a player
-- pressing E, and returns once it has finished. Does nothing to a Model that
-- isn't a working door.
function Doors.SetOpen(door: Model, open: boolean)
	local setOpen = controls[door]
	if setOpen then
		setOpen(open)
	end
end

-- Whether a working door is open (or opening); nil for a Model that isn't one.
function Doors.IsOpen(door: Model): boolean?
	local isOpen = openNow[door]
	return if isOpen then isOpen() else nil
end

function Doors.Init()
	for _, door in CollectionService:GetTagged(TAG) do
		task.spawn(setupDoor, door)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(setupDoor)
end

return Doors
