-- Playground: makes the Town Park playground move. Each client moves the rides
-- itself, so they look smooth and cost the server nothing.
-- Each ride is a Model tagged "PlaygroundRide" (built in Studio, streamed in
-- whole) with a RideType attribute. Swings, the seesaw, the spring riders and the
-- merry-go-round also have a "Pivot" CFrame attribute and a "Moving" model: the
-- parts in "Moving" turn around the pivot; the rest stays put.
--   * Swing: swings higher and higher with someone on it (press E to sit), then
--     slowly stops; empty swings sway a little in the wind. When the server sets
--     GhostUntil, it swings with nobody on it. The chains squeak.
--   * Seesaw: tips down on the side someone is sitting on, and bobs up and down
--     with someone on each end.
--   * Spring: the rocking reindeer and duck rock back and forth on their spring
--     with someone on them, with a boing when you get on.
--   * Roundabout: the merry-go-round turns from its last push (PlaygroundMotion),
--     so everyone sees the same thing. Standing on it carries you round with it.
--   * Slide: walk onto the top and you sit down and slide to the bottom along its
--     "Slide_Path" points (P01 at the top).
-- Players sitting on a ride are welded to its seat, so they move with it.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local PlaygroundMotion = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PlaygroundMotion"))

local TAG = "PlaygroundRide"
local ACTIVE_DISTANCE = 300 -- rides further than this from the camera aren't moved

local SWING_SPEED = 2.1 -- radians per second: back and forth in about 3 seconds
local SWING_HIGH = 0.8 -- how far (radians) it swings with someone on it
local SWING_GHOST = 0.55
local SWING_IDLE = 0.035
local SWING_RISE = 0.16 -- radians per second it builds up by
local SWING_FALL = 0.2

local SEESAW_TILT = 0.21 -- one end touches the ground
local SEESAW_SPEED = 1.9

local SPRING_ROCK = 0.2
local SPRING_SPEED = 4.4

local SLIDE_GRAVITY = 45
local SLIDE_START_RADIUS = 1.4
local SLIDE_SEAT_HEIGHT = 1.35 -- the middle of a sitting character, above the slide
local SLIDE_COOLDOWN = 1

local SQUEAK = "rbxassetid://9113969124" -- "Creaks And Squeaks 6 (SFX)", Pro Sound Effects
local BOING = "rbxassetid://8624429033" -- "Spring Boing Sound Effect"
local SPIN = "rbxassetid://9119078840" -- "Ships Wheel 1 (SFX)": a squeaky turn and spin
local WHOOSH = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"

local player = Players.LocalPlayer
local random = Random.new()

type Ride = {
	model: Model,
	kind: string,
	pivot: CFrame,
	moving: Instance?,
	parts: { BasePart },
	offsets: { CFrame },
	seats: { [string]: Seat },
	amount: number, -- swing height / seesaw tilt / spring rock / merry-go-round angle
	target: number,
	phase: number,
	lastSign: number,
	squeak: AudioPlayer?,
	path: { Vector3 }?,
	along: { number }?, -- distance along the slide to each path point
}

local rides: { [Model]: Ride } = {}

---------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------

local output = AudioMix.Output("Effects")

local function wire(source: Instance, target: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = source
end

local function makeSound(part: BasePart, asset: string, volume: number, hearing: number): AudioPlayer
	local emitter = part:FindFirstChild("PlaygroundEmitter") :: AudioEmitter?
	if not emitter then
		emitter = Instance.new("AudioEmitter")
		emitter.Name = "PlaygroundEmitter"
		emitter:SetDistanceAttenuation({ [0] = 1, [hearing / 3] = 0.6, [hearing] = 0 })
		emitter.Parent = part
	end
	local sound = Instance.new("AudioPlayer")
	sound.Asset = asset
	sound.Volume = volume
	sound.Parent = part
	wire(sound, emitter)
	return sound
end

local function play(sound: AudioPlayer?, volume: number?, speed: number?)
	if not sound then
		return
	end
	if volume then
		sound.Volume = volume
	end
	if speed then
		sound.PlaybackSpeed = speed
	end
	sound.TimePosition = 0
	sound:Play()
end

local whoosh = Instance.new("AudioPlayer")
whoosh.Name = "SlideWhoosh"
whoosh.Asset = WHOOSH
whoosh.Volume = 0.45
whoosh.PlaybackSpeed = 1.25
whoosh.Parent = SoundService
wire(whoosh, output)

---------------------------------------------------------------------------
-- Finding the rides (they stream in and out)
---------------------------------------------------------------------------

local function addSlide(model: Model)
	local folder = model:FindFirstChild("Slide_Path")
	if not folder then
		return
	end
	local points = folder:GetChildren()
	table.sort(points, function(a, b)
		return a.Name < b.Name
	end)
	local path, along = {}, {}
	for _, point in points do
		if point:IsA("BasePart") then
			local position = point.Position
			table.insert(along, if #path == 0 then 0 else along[#along] + (position - path[#path]).Magnitude)
			table.insert(path, position)
		end
	end
	if #path < 3 then
		return
	end
	rides[model] = {
		model = model,
		kind = "Slide",
		pivot = CFrame.new(path[1]),
		parts = {},
		offsets = {},
		seats = {},
		amount = 0,
		target = 0,
		phase = 0,
		lastSign = 0,
		path = path,
		along = along,
	}
end

local function addRide(model: Instance)
	if not model:IsA("Model") or rides[model] then
		return
	end
	local kind = model:GetAttribute("RideType")
	if kind == "Slide" then
		addSlide(model)
		return
	end
	local pivot = model:GetAttribute("Pivot")
	local moving = model:FindFirstChild("Moving")
	if typeof(pivot) ~= "CFrame" or not moving then
		return
	end
	local ride: Ride = {
		model = model,
		kind = kind,
		pivot = pivot,
		moving = moving,
		parts = {},
		offsets = {},
		seats = {},
		amount = if kind == "Roundabout" then PlaygroundMotion.spin(model, workspace:GetServerTimeNow()) else 0,
		target = 0,
		phase = model:GetAttribute("Phase") or random:NextNumber(0, 6),
		lastSign = 0,
	}
	for _, part in moving:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(ride.parts, part)
			table.insert(ride.offsets, pivot:ToObjectSpace(part.CFrame))
			if part:IsA("Seat") then
				ride.seats[part.Name] = part
			end
		end
	end

	if kind == "Swing" and ride.seats.Seat then
		ride.squeak = makeSound(ride.seats.Seat, SQUEAK, 0.3, 60)
	elseif kind == "Seesaw" then
		local axle = model:FindFirstChild("Axle")
		if axle and axle:IsA("BasePart") then
			ride.squeak = makeSound(axle, SQUEAK, 0.3, 50)
		end
	elseif kind == "Spring" then
		local base = model:FindFirstChild("Base")
		local seat = ride.seats.Seat
		if base and base:IsA("BasePart") and seat then
			ride.squeak = makeSound(base, SQUEAK, 0.15, 40)
			local boing = makeSound(base, BOING, 0.5, 50)
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				if seat.Occupant then
					play(boing)
				end
			end)
		end
	elseif kind == "Roundabout" then
		local spot = model:FindFirstChild("PushPoint")
		if spot and spot:IsA("BasePart") then
			local spin = makeSound(spot, SPIN, 0.6, 60)
			model:GetAttributeChangedSignal("T0"):Connect(function()
				play(spin, nil, random:NextNumber(0.9, 1.1))
			end)
		end
	end
	rides[model] = ride
end

local function removeRide(model: Instance)
	rides[model :: Model] = nil
end

for _, model in CollectionService:GetTagged(TAG) do
	task.defer(addRide, model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
	task.defer(addRide, model)
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeRide)

---------------------------------------------------------------------------
-- The slide
---------------------------------------------------------------------------

type Slide = { ride: Ride, distance: number, speed: number }
local sliding: Slide? = nil
local slideReadyAt = 0

-- position and direction at `distance` along the slide
local function alongSlide(ride: Ride, distance: number): (Vector3, Vector3)
	local path, along = ride.path :: { Vector3 }, ride.along :: { number }
	for i = 2, #path do
		if distance <= along[i] or i == #path then
			local a, b = path[i - 1], path[i]
			local t = math.clamp((distance - along[i - 1]) / (along[i] - along[i - 1]), 0, 1)
			return a:Lerp(b, t), (b - a).Unit
		end
	end
	return path[#path], (path[#path] - path[#path - 1]).Unit
end

local function tryStartSlide(ride: Ride, root: BasePart, humanoid: Humanoid, now: number)
	local path = ride.path :: { Vector3 }
	local start = path[2]
	local offset = root.Position - start
	if (offset * Vector3.new(1, 0, 1)).Magnitude > SLIDE_START_RADIUS or offset.Y < 0 or offset.Y > 6 then
		return
	end
	if humanoid.SeatPart or humanoid.Health <= 0 or now < slideReadyAt then
		return
	end
	sliding = { ride = ride, distance = (ride.along :: { number })[2], speed = 5 }
	humanoid.Sit = true
	play(whoosh)
end

local function updateSlide(slide: Slide, dt: number, character: Model, root: BasePart, humanoid: Humanoid)
	local ride = slide.ride
	local path, along = ride.path :: { Vector3 }, ride.along :: { number }
	local position, direction = alongSlide(ride, slide.distance)
	local drop = math.max(path[1].Y - position.Y, 0)
	slide.speed = math.max(slide.speed, 4 + math.sqrt(2 * SLIDE_GRAVITY * drop) * 0.75)
	slide.distance += slide.speed * dt

	local finished = slide.distance >= along[#along]
	if finished or not humanoid.Sit or humanoid.Health <= 0 then
		-- off the end (or jumped off): stand up and carry on forwards a little
		sliding = nil
		slideReadyAt = os.clock() + SLIDE_COOLDOWN
		humanoid.Sit = false
		local flat = (direction * Vector3.new(1, 0, 1)).Unit
		root.AssemblyLinearVelocity = flat * slide.speed * 0.6 + Vector3.new(0, 6, 0)
		return
	end
	position, direction = alongSlide(ride, slide.distance)
	character:PivotTo(CFrame.lookAt(position, position + direction) * CFrame.new(0, SLIDE_SEAT_HEIGHT, 0))
	root.AssemblyLinearVelocity = direction * slide.speed
end

---------------------------------------------------------------------------
-- Moving the rides
---------------------------------------------------------------------------

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include

local function place(ride: Ride, turn: CFrame)
	local frame = ride.pivot * turn
	for i, part in ride.parts do
		table.insert(moveParts, part)
		table.insert(moveCFrames, frame * ride.offsets[i])
	end
end

-- squeak each time a swinging thing turns round at the end of a swing
local function squeakAtEnds(ride: Ride, sign: number, loud: number, speed: number)
	if sign ~= ride.lastSign and ride.lastSign ~= 0 and loud > 0 then
		play(ride.squeak, loud, speed * random:NextNumber(0.92, 1.08))
	end
	ride.lastSign = sign
end

local function updateSwing(ride: Ride, dt: number, now: number)
	local seat = ride.seats.Seat
	local target = SWING_IDLE
	if seat and seat.Occupant then
		target = SWING_HIGH
	elseif (ride.model:GetAttribute("GhostUntil") or 0) > now then
		target = SWING_GHOST
	end
	ride.amount += math.clamp(target - ride.amount, -SWING_FALL * dt, SWING_RISE * dt)
	local wave = SWING_SPEED * now + ride.phase
	local angle = ride.amount * math.sin(wave)
	squeakAtEnds(ride, math.sign(math.cos(wave)), if ride.amount > 0.2 then 0.1 + ride.amount * 0.3 else 0, 1.5)
	place(ride, CFrame.Angles(angle, 0, 0))
end

local function updateSeesaw(ride: Ride, dt: number, now: number)
	local a = ride.seats.Seat_A and ride.seats.Seat_A.Occupant
	local b = ride.seats.Seat_B and ride.seats.Seat_B.Occupant
	if a and b then
		ride.target = SEESAW_TILT * math.sin(SEESAW_SPEED * now)
	elseif a then
		ride.target = SEESAW_TILT -- the A end (-X) goes down
	elseif b then
		ride.target = -SEESAW_TILT
	end -- nobody on it: it stays where it was left
	ride.amount += (ride.target - ride.amount) * math.min(dt * 5, 1)
	local sign = if ride.amount > SEESAW_TILT * 0.85 then 1 elseif ride.amount < -SEESAW_TILT * 0.85 then -1 else ride.lastSign
	squeakAtEnds(ride, sign, 0.3, 0.75)
	place(ride, CFrame.Angles(0, 0, ride.amount))
end

local function updateSpring(ride: Ride, dt: number, now: number)
	local seat = ride.seats.Seat
	ride.target = if seat and seat.Occupant then SPRING_ROCK else 0
	ride.amount += (ride.target - ride.amount) * math.min(dt * 3, 1)
	if ride.amount < 0.002 and ride.target == 0 then
		if ride.lastSign ~= 2 then
			ride.lastSign = 2
			place(ride, CFrame.identity)
		end
		return
	end
	local wave = SPRING_SPEED * now + ride.phase
	local rock = ride.amount * math.sin(wave)
	local sway = ride.amount * 0.3 * math.sin(wave * 0.5)
	squeakAtEnds(ride, math.sign(math.cos(wave)), if ride.amount > 0.08 then 0.15 else 0, 1.9)
	place(ride, CFrame.Angles(rock, 0, sway))
end

local function updateRoundabout(ride: Ride, now: number, character: Model?, root: BasePart?, humanoid: Humanoid?)
	local angle = PlaygroundMotion.spin(ride.model, now)
	local turned = angle - ride.amount
	ride.amount = angle
	if math.abs(turned) < 1e-5 and ride.lastSign == 1 then
		return -- standing still
	end
	ride.lastSign = 1
	-- carry the local player round if they're standing on it
	if character and root and humanoid and not humanoid.SeatPart and math.abs(turned) > 1e-5 then
		groundParams.FilterDescendantsInstances = { ride.moving :: Instance }
		local reach = humanoid.HipHeight + root.Size.Y / 2 + 1.5
		if workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), groundParams) then
			local centre = ride.pivot.Position
			local spin = CFrame.new(centre) * CFrame.Angles(0, turned, 0) * CFrame.new(-centre)
			character:PivotTo(spin * character:GetPivot())
		end
	end
	place(ride, CFrame.Angles(0, angle, 0))
end

RunService.Heartbeat:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.Focus.Position else Vector3.zero
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if sliding then
		if character and root and humanoid and sliding.ride.model.Parent then
			updateSlide(sliding, dt, character, root, humanoid)
		else
			sliding = nil
		end
	end

	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, ride in rides do
		if (ride.pivot.Position - eye).Magnitude > ACTIVE_DISTANCE then
			continue
		end
		local kind = ride.kind
		if kind == "Slide" then
			if not sliding and root and humanoid then
				tryStartSlide(ride, root, humanoid, os.clock())
			end
		elseif kind == "Swing" then
			updateSwing(ride, dt, now)
		elseif kind == "Seesaw" then
			updateSeesaw(ride, dt, now)
		elseif kind == "Spring" then
			updateSpring(ride, dt, now)
		elseif kind == "Roundabout" then
			updateRoundabout(ride, now, character, root, humanoid)
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
