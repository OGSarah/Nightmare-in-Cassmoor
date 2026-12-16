-- LairDoor: the heavy wooden double door into Santa and Rudolph's lair.
-- Players hold E at the door to swing both leaves open into the tunnel, and
-- again to close them.
-- Works on every Model tagged "LairDoor" (built in Studio). Each leaf is a Model
-- whose part named "Leaf" has the attributes OpenAngle (degrees to swing) and
-- HingeSide (-1 = hinge on the leaf's -X edge, 1 = on its +X edge). Everything
-- else on the leaf is welded to that part, so it swings with it.
-- The door creaks as it swings and thuds shut when it closes. The sounds play
-- from the door's prompt part, and playing them on the server plays them for
-- every player nearby.
-- Once Santa and Rudolph wake up, LairGiants calls LairDoor.SetLocked(true): the
-- door bursts open (if it was shut) and nobody can close it until both giants are
-- back home, when LairGiants calls LairDoor.SetLocked(false). There is no hiding
-- behind the door; the only way to get away is on a snowmobile.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local LairDoor = {}

local TAG = "LairDoor"
local SWING_TIME = 2.2 -- seconds; slow, so the door feels heavy

local CREAK_ASSET = "rbxassetid://9120838740" -- "Wood Door Creak Squeak 1 (SFX)", Pro Sound Effects
local SLAM_ASSET = "rbxassetid://9114129501" -- "Door Bang Rattle 7 (SFX)", Pro Sound Effects
local HEARING_DISTANCE = 90 -- studs; the creak fades out by this distance

type Door = {
	swing: (open: boolean) -> (),
	isOpen: () -> boolean,
	isSwinging: () -> boolean,
	prompt: ProximityPrompt,
}

local doors: { Door } = {}
local locked = false

type Leaf = {
	part: BasePart,
	closed: CFrame,
	open: CFrame,
}

-- Builds AudioPlayer -> Wire -> AudioEmitter on the given part and returns the player.
local function makeDoorSound(part: BasePart, emitter: AudioEmitter, name: string, asset: string, volume: number): AudioPlayer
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

local function makeDoorSounds(door: Instance): (AudioPlayer?, AudioPlayer?)
	local soundPart = door:FindFirstChild("Door_Prompt")
	if not soundPart or not soundPart:IsA("BasePart") then
		return nil, nil
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "DoorEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [25] = 0.7, [HEARING_DISTANCE] = 0 })
	emitter.Parent = soundPart

	local creak = makeDoorSound(soundPart, emitter, "DoorCreak", CREAK_ASSET, 1.6)
	local slam = makeDoorSound(soundPart, emitter, "DoorSlam", SLAM_ASSET, 1.4)
	return creak, slam
end

local function setupDoor(door: Instance)
	local leaves: { Leaf } = {}
	for _, child in door:GetChildren() do
		local leaf = child:IsA("Model") and child:FindFirstChild("Leaf")
		if leaf and leaf:IsA("BasePart") then
			local side = leaf:GetAttribute("HingeSide") or 1
			local angle = math.rad(leaf:GetAttribute("OpenAngle") or 90)
			local closed = leaf.CFrame
			local hinge = closed * CFrame.new(side * leaf.Size.X / 2, 0, 0)
			local open = hinge * CFrame.Angles(0, angle, 0) * hinge:ToObjectSpace(closed)
			table.insert(leaves, { part = leaf, closed = closed, open = open })
		end
	end

	local prompt = door:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt or #leaves == 0 then
		warn("[LairDoor] " .. door:GetFullName() .. " needs a ProximityPrompt and at least one leaf")
		return
	end

	local creak, slam = makeDoorSounds(door)

	local isOpen = false
	local busy = false
	local tweenInfo = TweenInfo.new(SWING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

	-- Swings the leaves open or shut (waits for a swing already happening first).
	local function swing(open: boolean)
		while busy do
			task.wait(0.1)
		end
		if isOpen == open then
			return
		end
		busy = true
		isOpen = open
		prompt.Enabled = false

		if creak then
			creak.TimePosition = 0
			creak:Play()
		end

		local lastTween
		for _, leaf in leaves do
			lastTween = TweenService:Create(leaf.part, tweenInfo, { CFrame = if isOpen then leaf.open else leaf.closed })
			lastTween:Play()
		end
		lastTween.Completed:Wait()

		if creak then
			creak:Stop()
		end
		if not isOpen and slam then
			slam.TimePosition = 0
			slam:Play()
		end

		prompt.ActionText = if isOpen then "Close" else "Open"
		prompt.Enabled = not locked
		busy = false
	end

	prompt.Triggered:Connect(function()
		if not busy and not locked then
			swing(not isOpen)
		end
	end)

	table.insert(doors, {
		swing = swing,
		isOpen = function()
			return isOpen and not busy
		end,
		isSwinging = function()
			return busy
		end,
		prompt = prompt,
	})
end

-- Locks every lair door open while Santa and Rudolph are hunting (opening any
-- that are shut), or unlocks them again.
function LairDoor.SetLocked(lock: boolean)
	if locked == lock then
		return
	end
	locked = lock
	for _, door in doors do
		if lock then
			door.prompt.Enabled = false
			task.spawn(door.swing, true)
		elseif not door.isSwinging() then
			door.prompt.Enabled = true -- (a door still swinging re-enables it when done)
		end
	end
end

-- True if any lair door is fully open.
function LairDoor.IsOpen(): boolean
	for _, door in doors do
		if door.isOpen() then
			return true
		end
	end
	return false
end

function LairDoor.Init()
	for _, door in CollectionService:GetTagged(TAG) do
		setupDoor(door)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(setupDoor)
end

return LairDoor
