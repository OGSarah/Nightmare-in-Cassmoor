-- CreepyOwls: the creepy owls in Frostbite Hollow, on each client.
-- Owls are Models tagged "CreepyOwl" (built in Studio), each with a Body, two
-- "Wing" parts and an "Owl_Head" Model. Their faces are on their -Z side.
--   * They turn their heads to watch you when you're within WATCH_RADIUS.
--   * Every so often in the creepy forest, the nearest perched owl hoots.
--   * When the server says a skittish owl has been scared off (OwlSystem sets
--     FlewAt and FlyYaw), it hoots, spreads its wings and flies up and away over
--     the trees, then stays hidden until the server lets it come back to its
--     branch. The other owls never fly; they just keep staring.
-- The flight is played here, on each client, so it's smooth.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local TAG = "CreepyOwl"
local WATCH_RADIUS = 70 -- owls turn their heads toward you this close
local MAX_TURN = math.rad(160) -- owls can turn their heads a long way round
local HOOT_RADIUS = 90
local FLIGHT_TIME = 6 -- seconds from take-off until it's out of sight
local HIDE_OFFSET = Vector3.new(0, -400, 0) -- where flown owls wait, out of sight
local CREEPY_FULL_Z = 2610 -- only creepy trees from here on
local FOREST_HALF_WIDTH = 260
local LAIR_DOOR_Z = 3357

local HOOTS = {
	"rbxassetid://9117181540", -- "Owl Hooting Reverberant Several 1 (SFX)", Pro Sound Effects
	"rbxassetid://9117181875", -- "Owl Hooting Reverberant Several 3 (SFX)"
	"rbxassetid://9117181886", -- "Owl Hooting Reverberant Several 2 (SFX)"
}
local WING_FLAPS = "rbxassetid://9120769674" -- "Wing Flaps 2 (SFX)", Pro Sound Effects

local random = Random.new()

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local function makeSpeaker(name: string): (BasePart, AudioEmitter)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Parent = workspace
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [30] = 0.7, [HOOT_RADIUS + 40] = 0 })
	emitter.Parent = part
	return part, emitter
end

local function makeSound(emitter: AudioEmitter, asset: string, volume: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.Parent = emitter.Parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	return audio
end

local function playFromStart(audio: AudioPlayer)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

local hootSpeaker, hootEmitter = makeSpeaker("OwlHoot")
local hoots = {}
for _, asset in HOOTS do
	table.insert(hoots, makeSound(hootEmitter, asset, 1.3))
end

local flightSpeaker, flightEmitter = makeSpeaker("OwlFlight")
local wingFlaps = makeSound(flightEmitter, WING_FLAPS, 1.5)
local flightHoot = makeSound(flightEmitter, HOOTS[1], 1.1)
flightHoot.PlaybackSpeed = 1.25 -- a startled, higher hoot
local flightSoundOwl: Model? = nil

---------------------------------------------------------------------------
-- Owls
---------------------------------------------------------------------------

type Wing = { part: BasePart, hinge: CFrame, height: number, side: number }

type Owl = {
	model: Model,
	head: Model,
	perch: CFrame, -- the owl's pivot on its branch
	headOffset: CFrame, -- the head's pivot relative to the owl, looking ahead
	wings: { Wing },
	turn: number,
	flewAt: number?, -- server time it took off
	flyYaw: number,
	hidden: boolean,
}

local owls: { [Model]: Owl } = {}

local function resetOnPerch(owl: Owl)
	owl.model:PivotTo(owl.perch)
	for _, wing in owl.wings do
		wing.part.CFrame = owl.perch * wing.hinge * CFrame.new(0, -wing.height / 2, 0)
	end
	owl.head:PivotTo(owl.perch * owl.headOffset)
	owl.turn = 0
	owl.hidden = false
end

local function flightCFrame(owl: Owl, t: number): CFrame
	local direction = CFrame.Angles(0, owl.flyYaw, 0).LookVector
	-- drops off the branch, then climbs away faster and faster
	local along = 2 * t + 4 * t * t
	local up = 4 * t + 1.2 * t * t - 3 * math.sin(math.min(t / 0.8, 1) * math.pi)
	local position = owl.perch.Position + direction * along + Vector3.new(0, up, 0)
	local tilt = math.rad(-60) * math.min(t / 0.5, 1) -- leans forward into flight
	return CFrame.lookAt(position, position + direction) * CFrame.Angles(tilt, 0, 0)
end

local function showFlight(owl: Owl, t: number)
	local body = flightCFrame(owl, t)
	owl.model:PivotTo(body)
	local spread = math.min(t / 0.25, 1)
	local flap = math.rad(70) + math.rad(50) * math.sin(t * 18)
	for _, wing in owl.wings do
		wing.part.CFrame = body * wing.hinge * CFrame.Angles(0, 0, wing.side * flap * spread) * CFrame.new(0, -wing.height / 2, 0)
	end
	if flightSoundOwl == owl.model then
		flightSpeaker.Position = body.Position
	end
end

local function hide(owl: Owl)
	owl.model:PivotTo(owl.perch + HIDE_OFFSET)
	owl.hidden = true
end

local function onFlewAtChanged(owl: Owl)
	local flewAt = owl.model:GetAttribute("FlewAt")
	if flewAt then
		owl.flewAt = flewAt
		owl.flyYaw = owl.model:GetAttribute("FlyYaw") or 0
		if workspace:GetServerTimeNow() - flewAt < 1 then
			flightSoundOwl = owl.model
			flightSpeaker.Position = owl.perch.Position
			playFromStart(wingFlaps)
			playFromStart(flightHoot)
		end
	else
		owl.flewAt = nil
		resetOnPerch(owl)
	end
end

local function addOwl(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local head = model:FindFirstChild("Owl_Head")
	if not head or not head:IsA("Model") then
		return
	end
	local perch = model:GetPivot()
	local wings = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Wing" then
			local offset = perch:ToObjectSpace(child.CFrame)
			table.insert(wings, {
				part = child,
				hinge = offset * CFrame.new(0, child.Size.Y / 2, 0),
				height = child.Size.Y,
				side = if offset.Position.X < 0 then -1 else 1,
			})
		end
	end
	local owl: Owl = {
		model = model,
		head = head,
		perch = perch,
		headOffset = perch:ToObjectSpace(head:GetPivot()),
		wings = wings,
		turn = 0,
		flewAt = nil,
		flyYaw = 0,
		hidden = false,
	}
	owls[model] = owl
	model:GetAttributeChangedSignal("FlewAt"):Connect(function()
		onFlewAtChanged(owl)
	end)
	if model:GetAttribute("FlewAt") then
		owl.flewAt = model:GetAttribute("FlewAt")
		owl.flyYaw = model:GetAttribute("FlyYaw") or 0
	end
end

for _, model in CollectionService:GetTagged(TAG) do
	addOwl(model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addOwl)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
	owls[model] = nil
end)

local function watch(owl: Owl, dt: number, watchPosition: Vector3?)
	local target = 0
	if watchPosition and (watchPosition - owl.perch.Position).Magnitude < WATCH_RADIUS then
		local toPlayer = (owl.perch * owl.headOffset):PointToObjectSpace(watchPosition)
		-- the face is on the -Z side; angle round the vertical axis toward the player
		target = math.clamp(math.atan2(-toPlayer.X, -toPlayer.Z), -MAX_TURN, MAX_TURN)
	end
	local turn = owl.turn + (target - owl.turn) * math.min(dt * 2.5, 1)
	if math.abs(turn - owl.turn) > 0.0005 then
		owl.turn = turn
		owl.head:PivotTo(owl.perch * owl.headOffset * CFrame.Angles(0, turn, 0))
	end
end

local function hootFromNearestOwl(position: Vector3)
	local best, bestDistance = nil, HOOT_RADIUS
	for _, owl in owls do
		if not owl.flewAt then
			local distance = (owl.perch.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = owl, distance
			end
		end
	end
	if best then
		hootSpeaker.Position = best.perch.Position
		playFromStart(hoots[random:NextInteger(1, #hoots)])
	end
end

local nextHoot = os.clock() + 4

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local watchPosition = (head and head.Position) or (root and root.Position) or nil
	local serverNow = workspace:GetServerTimeNow()

	for model, owl in owls do
		if not model.Parent then
			owls[model] = nil
		elseif owl.flewAt then
			local t = serverNow - owl.flewAt
			if t < FLIGHT_TIME then
				showFlight(owl, math.max(t, 0))
			elseif not owl.hidden then
				hide(owl)
			end
		else
			watch(owl, dt, watchPosition)
		end
	end

	local position = root and root.Position
	if position and os.clock() >= nextHoot then
		local inCreepyForest = position.Z > CREEPY_FULL_Z
			and position.Z < LAIR_DOOR_Z
			and math.abs(position.X) < FOREST_HALF_WIDTH
		if inCreepyForest then
			nextHoot = os.clock() + random:NextNumber(7, 16)
			hootFromNearestOwl(position)
		end
	end
end)
