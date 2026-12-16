-- Snowmobiles: the three Public Works snowmobiles players can ride.
-- Each one is a Model tagged "Snowmobile" (built in Studio) with:
--   * "Hull": the invisible, unanchored body everything else is welded to, holding
--     the "Drive" LinearVelocity and "Upright" AlignOrientation constraints,
--   * "Seat": a VehicleSeat with a "RidePrompt" ProximityPrompt.
-- Holding E on the prompt sits the player on it. The rider's own client then
-- drives it (SnowmobileDriver.client.luau) at three times running speed, so this
-- gives that client ownership of its physics while they ride.
-- Snowmobiles are the only way to get away from Santa and Rudolph, who can never
-- catch a player riding one (see LairGiants).
-- One left lying around with nobody on it goes back to its spot in the garage
-- after a while.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Snowmobiles = {}

local TAG = "Snowmobile"
local RETURN_AFTER = 150 -- seconds left empty away from its spot before it goes home
local AT_HOME_DISTANCE = 8
local FALLEN_Y = -60 -- fell out of the world

local ENGINE_ASSET = "rbxassetid://9112787518" -- "Go Kart Engine Constant 2 (SFX)", Pro Sound Effects

type Sled = {
	model: Model,
	hull: BasePart,
	seat: VehicleSeat,
	prompt: ProximityPrompt?,
	home: CFrame,
	engine: AudioPlayer,
	spray: ParticleEmitter,
	beam: SpotLight?,
	leftAt: number?,
}

local sleds: { Sled } = {}

local function makeEngine(hull: BasePart): AudioPlayer
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "EngineEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [20] = 0.7, [70] = 0.25, [120] = 0 })
	emitter.Parent = hull
	local engine = Instance.new("AudioPlayer")
	engine.Name = "Engine"
	engine.Asset = ENGINE_ASSET
	engine.Looping = true
	engine.Volume = 0.9
	engine.Parent = hull
	local wire = Instance.new("Wire")
	wire.SourceInstance = engine
	wire.TargetInstance = emitter
	wire.Parent = engine
	return engine
end

-- Powder snow kicked up behind the track.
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

local function sendHome(sled: Sled)
	local hull = sled.hull
	hull.Anchored = true
	sled.model:PivotTo(sled.home)
	hull.AssemblyLinearVelocity = Vector3.zero
	hull.AssemblyAngularVelocity = Vector3.zero
	hull.Anchored = false
	hull:SetNetworkOwner(nil)
	sled.leftAt = nil
end

local function onOccupantChanged(sled: Sled)
	local humanoid = sled.seat.Occupant
	local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
	if player then
		sled.hull:SetNetworkOwner(player)
		sled.leftAt = nil
		if sled.prompt then
			sled.prompt.Enabled = false
		end
		sled.engine.TimePosition = 0
		sled.engine:Play()
		if sled.beam then
			sled.beam.Enabled = true
		end
		sled.model:SetAttribute("Rider", player.UserId)
	else
		sled.hull:SetNetworkOwner(nil) -- the server parks it
		sled.leftAt = os.clock()
		if sled.prompt then
			sled.prompt.Enabled = true
		end
		sled.engine:Stop()
		sled.spray.Enabled = false
		if sled.beam then
			sled.beam.Enabled = false
		end
		sled.model:SetAttribute("Rider", nil)
	end
end

local function addSled(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local hull = model:FindFirstChild("Hull")
	local seat = model:FindFirstChild("Seat")
	if not hull or not hull:IsA("BasePart") or not seat or not seat:IsA("VehicleSeat") then
		warn("[Snowmobiles] " .. model:GetFullName() .. " needs a Hull part and a VehicleSeat named Seat")
		return
	end
	local prompt = seat:FindFirstChildWhichIsA("ProximityPrompt")
	local headlight = model:FindFirstChild("Headlight")
	local sled: Sled = {
		model = model,
		hull = hull,
		seat = seat,
		prompt = prompt,
		home = model:GetPivot(),
		engine = makeEngine(hull),
		spray = makeSpray(hull),
		beam = headlight and headlight:FindFirstChildWhichIsA("SpotLight"),
		leftAt = nil,
	}
	table.insert(sleds, sled)
	hull:SetNetworkOwner(nil)

	if prompt then
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if seat.Occupant or not humanoid or humanoid.Health <= 0 or humanoid.Sit or not character then
				return
			end
			-- line the player up with the seat first; otherwise sitting down swings
			-- the snowmobile round to face the way the player was facing
			local seatTop = seat.CFrame * CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + 1, 0)
			character:PivotTo(CFrame.new(seatTop.Position) * seat.CFrame.Rotation)
			seat:Sit(humanoid)
		end)
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupantChanged(sled)
	end)
end

-- Engine pitch and snow spray follow the speed; abandoned snowmobiles go home.
local function update()
	while true do
		task.wait(0.2)
		local now = os.clock()
		for _, sled in sleds do
			local speed = (sled.hull.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
			if sled.seat.Occupant then
				sled.engine.PlaybackSpeed = 0.7 + math.min(speed / 48, 1.2) * 0.8
				sled.spray.Enabled = speed > 8
			elseif sled.hull.Position.Y < FALLEN_Y then
				sendHome(sled)
			elseif sled.leftAt and now - sled.leftAt > RETURN_AFTER then
				if (sled.hull.Position - sled.home.Position).Magnitude > AT_HOME_DISTANCE then
					sendHome(sled)
				else
					sled.leftAt = nil
				end
			end
		end
	end
end

function Snowmobiles.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		addSled(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addSled)
	task.spawn(update)
end

return Snowmobiles
