-- Vehicles: the things players can ride: the three Public Works snowmobiles,
-- the bicycle leaning on the Main House porch and the canoe at the woods pond.
-- Each one is a Model tagged "Snowmobile", "Bicycle" or "Canoe" (built in
-- Studio) with:
--   * "Hull": the invisible body everything else is welded to, holding the
--     "Drive" LinearVelocity and "Upright" AlignOrientation constraints,
--   * "Seat": a VehicleSeat with a "RidePrompt" ProximityPrompt.
-- Holding E on the prompt sits the player on it. The rider's own client then
-- drives it (VehicleDriver.client.luau), so this gives that client ownership of
-- its physics while they ride.
--   * Snowmobiles go three times running speed, with an engine and snow spray.
--     They are the only way to get away from Santa and Rudolph, who can never
--     catch a player riding one (see LairGiants).
--   * The bicycle is only a little faster than running, too slow to get away
--     from Santa and Rudolph. It rings its bell when you get on and you hear the
--     pedals and chain while you ride. A parked bicycle is held still (anchored),
--     so it stays leaning on the porch, or standing where you got off.
--   * The canoe floats on the water and can be paddled anywhere the creek goes
--     (VehicleDriver keeps it on the water). It and its paddler are in the
--     "Canoe" collision group, which doesn't collide with anything else, so it
--     slides under the low bridges. When you get out you're put on the nearest
--     dry land, so you aren't left swimming at the bottom of the gorge. A
--     parked canoe floats where you left it.
-- Anything left lying around with nobody on it goes back to its spot after a
-- while.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local Vehicles = {}

local RETURN_AFTER = 150 -- seconds left empty away from its spot before it goes home
local AT_HOME_DISTANCE = 8
local FALLEN_Y = -60 -- fell out of the world
local CANOE_GROUP = "Canoe"
local LANDING_SEARCH = 32 -- how far from the canoe to look for dry land when you get out

type Kind = {
	tag: string,
	sound: string, -- loops while it's ridden
	soundVolume: number,
	topSpeed: number, -- for the sound's pitch
	spray: boolean, -- kicks up snow
	parkAnchored: boolean, -- held still while nobody is riding it
	onSound: string?, -- played once when someone gets on
	silentWhenStill: boolean, -- the loop only plays while it's moving
	onWater: boolean, -- a boat: no collisions, and you get out onto dry land
}

local KINDS: { Kind } = {
	{
		tag = "Snowmobile",
		sound = "rbxassetid://9112787518", -- "Go Kart Engine Constant 2 (SFX)", Pro Sound Effects
		soundVolume = 0.9,
		topSpeed = 48,
		spray = true,
		parkAnchored = false,
		onSound = nil,
		silentWhenStill = false,
		onWater = false,
	},
	{
		tag = "Bicycle",
		sound = "rbxassetid://9113429966", -- "Bicycle Pedal 1 (SFX)", Pro Sound Effects
		soundVolume = 0.7,
		topSpeed = 21,
		spray = false,
		parkAnchored = true,
		onSound = "rbxassetid://9125390321", -- "Bicycle Bell Ringing Single Double One Deeper 1 (SFX)"
		silentWhenStill = true,
		onWater = false,
	},
	{
		tag = "Canoe",
		sound = "rbxassetid://9120609652", -- "Water Wading Walking Through Shallow Pool 2 (SFX)", Pro Sound Effects
		soundVolume = 0.5,
		topSpeed = 14,
		spray = false,
		parkAnchored = true,
		onSound = nil,
		silentWhenStill = true,
		onWater = true,
	},
}

type Vehicle = {
	kind: Kind,
	model: Model,
	hull: BasePart,
	seat: VehicleSeat,
	prompt: ProximityPrompt?,
	home: CFrame,
	loop: AudioPlayer,
	ring: AudioPlayer?,
	spray: ParticleEmitter?,
	beam: SpotLight?,
	leftAt: number?,
	rider: Player?,
}

local vehicles: { Vehicle } = {}

local function makeSound(hull: BasePart, name: string, asset: string, volume: number, looping: boolean): AudioPlayer
	local emitter = hull:FindFirstChild("VehicleEmitter") :: AudioEmitter?
	if not emitter then
		emitter = Instance.new("AudioEmitter")
		emitter.Name = "VehicleEmitter"
		emitter:SetDistanceAttenuation({ [0] = 1, [20] = 0.7, [70] = 0.25, [120] = 0 })
		emitter.Parent = hull
	end
	local sound = Instance.new("AudioPlayer")
	sound.Name = name
	sound.Asset = asset
	sound.Looping = looping
	sound.Volume = volume
	sound.Parent = hull
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = emitter
	wire.Parent = sound
	return sound
end

-- Powder snow kicked up behind a snowmobile's track.
local function makeSpray(hull: BasePart): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Name = "SprayAttachment"
	attachment.Position = Vector3.new(0, -0.9, 4.4)
	attachment.Parent = hull
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "SnowSpray"
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	spray.LightEmission = 0.15
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.6) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(0.5, 1)
	spray.Rate = 45
	spray.Speed = NumberRange.new(4, 9)
	spray.SpreadAngle = Vector2.new(30, 15)
	spray.Acceleration = Vector3.new(0, -12, 0)
	spray.EmissionDirection = Enum.NormalId.Back
	spray.Enabled = false
	spray.Parent = attachment
	return spray
end

-- Park it: snowmobiles just sit on their skis, bicycles are held still upright
-- (or leaning on the porch, at home).
local function park(vehicle: Vehicle, at: CFrame?)
	local hull = vehicle.hull
	if at then
		hull.Anchored = true
		vehicle.model:PivotTo(at)
		hull.AssemblyLinearVelocity = Vector3.zero
		hull.AssemblyAngularVelocity = Vector3.zero
	end
	if vehicle.kind.parkAnchored then
		hull.Anchored = true
	else
		hull.Anchored = false
		hull:SetNetworkOwner(nil)
	end
end

local function setGroup(model: Instance, group: string)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
end

-- The closest dry ground near `around` to step out onto: not water, not too
-- steep, and above the water.
local function dryLandNear(around: Vector3, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	for radius = 3, LANDING_SEARCH, 2.5 do
		local tries = math.max(8, math.floor(radius * 1.5))
		for i = 0, tries - 1 do
			local angle = i / tries * math.pi * 2
			local spot = around + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local hit = workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), params)
			if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.7 and hit.Position.Y > around.Y + 0.2 then
				return hit.Position
			end
		end
	end
	return nil
end

-- Out of the canoe: back to normal collisions, and onto the bank.
local function stepAshore(vehicle: Vehicle, player: Player)
	local character = player.Character
	if not character then
		return
	end
	setGroup(character, "Default")
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return
	end
	local land = dryLandNear(vehicle.hull.Position, { vehicle.model, character })
	if land then
		local standAt = land + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 + 0.2, 0)
		local facing = (land - vehicle.hull.Position) * Vector3.new(1, 0, 1)
		facing = if facing.Magnitude > 0.1 then facing.Unit else Vector3.new(0, 0, -1)
		character:PivotTo(CFrame.lookAt(standAt, standAt + facing))
	end
end

local function sendHome(vehicle: Vehicle)
	park(vehicle, vehicle.home)
	vehicle.leftAt = nil
end

local function onOccupantChanged(vehicle: Vehicle)
	local humanoid = vehicle.seat.Occupant
	local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
	if player then
		if vehicle.kind.parkAnchored then
			-- stand it up straight before riding off
			local pivot = vehicle.model:GetPivot()
			local look = pivot.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.1 then
				vehicle.model:PivotTo(CFrame.lookAt(pivot.Position + Vector3.new(0, 0.2, 0), pivot.Position + Vector3.new(0, 0.2, 0) + look.Unit))
			end
			vehicle.hull.Anchored = false
		end
		vehicle.hull:SetNetworkOwner(player)
		vehicle.leftAt = nil
		if vehicle.prompt then
			vehicle.prompt.Enabled = false
		end
		if not vehicle.kind.silentWhenStill then
			vehicle.loop.TimePosition = 0
			vehicle.loop:Play()
		end
		if vehicle.ring then
			vehicle.ring.TimePosition = 0
			vehicle.ring:Play()
			task.delay(1.6, function()
				if vehicle.ring then
					vehicle.ring:Stop() -- just the first ring-ring
				end
			end)
		end
		if vehicle.beam then
			vehicle.beam.Enabled = true
		end
		vehicle.model:SetAttribute("Rider", player.UserId)
		vehicle.rider = player
		if vehicle.kind.onWater and humanoid.Parent then
			setGroup(humanoid.Parent, CANOE_GROUP)
		end
	else
		local leaving = vehicle.rider
		vehicle.rider = nil
		if vehicle.kind.onWater and leaving then
			task.delay(0.15, function()
				stepAshore(vehicle, leaving)
			end)
		end
		vehicle.leftAt = os.clock()
		if vehicle.kind.parkAnchored then
			local pivot = vehicle.model:GetPivot()
			local look = pivot.LookVector * Vector3.new(1, 0, 1)
			if (pivot.Position - vehicle.home.Position).Magnitude < AT_HOME_DISTANCE then
				park(vehicle, vehicle.home) -- left back at its spot: lean it where it was
			else
				-- stand it where it stopped, upright
				park(vehicle, if look.Magnitude > 0.1 then CFrame.lookAt(pivot.Position, pivot.Position + look.Unit) else pivot)
			end
		else
			park(vehicle, nil)
		end
		if vehicle.prompt then
			vehicle.prompt.Enabled = true
		end
		vehicle.loop:Stop()
		if vehicle.spray then
			vehicle.spray.Enabled = false
		end
		if vehicle.beam then
			vehicle.beam.Enabled = false
		end
		vehicle.model:SetAttribute("Rider", nil)
	end
end

local function addVehicle(kind: Kind, model: Instance)
	if not model:IsA("Model") then
		return
	end
	local hull = model:FindFirstChild("Hull")
	local seat = model:FindFirstChild("Seat")
	if not hull or not hull:IsA("BasePart") or not seat or not seat:IsA("VehicleSeat") then
		warn("[Vehicles] " .. model:GetFullName() .. " needs a Hull part and a VehicleSeat named Seat")
		return
	end
	local prompt = seat:FindFirstChildWhichIsA("ProximityPrompt")
	local headlight = model:FindFirstChild("Headlight")
	local vehicle: Vehicle = {
		kind = kind,
		model = model,
		hull = hull,
		seat = seat,
		prompt = prompt,
		home = model:GetPivot(),
		loop = makeSound(hull, "Loop", kind.sound, kind.soundVolume, true),
		ring = if kind.onSound then makeSound(hull, "Ring", kind.onSound, 0.8, false) else nil,
		spray = if kind.spray then makeSpray(hull) else nil,
		beam = headlight and headlight:FindFirstChildWhichIsA("SpotLight"),
		leftAt = nil,
	}
	table.insert(vehicles, vehicle)
	if kind.onWater then
		setGroup(model, CANOE_GROUP)
	end
	park(vehicle, nil)

	if prompt then
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if seat.Occupant or not humanoid or humanoid.Health <= 0 or humanoid.Sit or not character then
				return
			end
			-- line the player up with the seat first; otherwise sitting down swings
			-- the vehicle round to face the way the player was facing
			local seatTop = seat.CFrame * CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + 1, 0)
			character:PivotTo(CFrame.new(seatTop.Position) * seat.CFrame.Rotation)
			seat:Sit(humanoid)
		end)
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupantChanged(vehicle)
	end)
end

-- Sounds and snow spray follow the speed; abandoned vehicles go home.
local function update()
	while true do
		task.wait(0.2)
		local now = os.clock()
		for _, vehicle in vehicles do
			local kind = vehicle.kind
			local speed = (vehicle.hull.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
			if vehicle.seat.Occupant then
				vehicle.loop.PlaybackSpeed = 0.7 + math.min(speed / kind.topSpeed, 1.2) * 0.8
				if kind.silentWhenStill then
					if speed > 2 and not vehicle.loop.IsPlaying then
						vehicle.loop:Play()
					elseif speed <= 2 and vehicle.loop.IsPlaying then
						vehicle.loop:Stop()
					end
				end
				if vehicle.spray then
					vehicle.spray.Enabled = speed > 8
				end
			elseif vehicle.hull.Position.Y < FALLEN_Y then
				sendHome(vehicle)
			elseif vehicle.leftAt and now - vehicle.leftAt > RETURN_AFTER then
				if (vehicle.hull.Position - vehicle.home.Position).Magnitude > AT_HOME_DISTANCE then
					sendHome(vehicle)
				else
					vehicle.leftAt = nil
				end
			end
		end
	end
end

function Vehicles.Init()
	-- boats slide under bridges and over rocks: they don't collide with anything
	if not PhysicsService:IsCollisionGroupRegistered(CANOE_GROUP) then
		PhysicsService:RegisterCollisionGroup(CANOE_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(CANOE_GROUP, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(CANOE_GROUP, CANOE_GROUP, false)
	for _, kind in KINDS do
		for _, model in CollectionService:GetTagged(kind.tag) do
			addVehicle(kind, model)
		end
		CollectionService:GetInstanceAddedSignal(kind.tag):Connect(function(model)
			addVehicle(kind, model)
		end)
	end
	task.spawn(update)
end

return Vehicles
