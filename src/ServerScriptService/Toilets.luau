-- Toilets: sit on a toilet and it farts.
-- Every Model tagged "Toilet" (the Main House's upstairs bathroom and the
-- farmhouse's pull-chain toilet, built in Studio) gets an invisible Seat here,
-- laid on its seat part (the first part whose name starts with "Seat", or else
-- "Bowl") and facing away from its "Tank". A "Sit" prompt (E) sits you down;
-- jump to get up. Sitting down plays a fart with a puff of green stink, and
-- another follows every 5 to 11 seconds for as long as you stay sat there.

local CollectionService = game:GetService("CollectionService")

local Toilets = {}

local TAG = "Toilet"
local SIT_DISTANCE = 10
local AGAIN = { 5, 11 } -- seconds between farts while you stay sat down
local FARTS = {
	"rbxassetid://140185787227440", -- short bubbling fart
	"rbxassetid://138132180123464",
	"rbxassetid://140335089989960",
}

local function worldHalfHeight(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	return 0.5 * (math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z)
end

local function seatPartOf(model: Model): BasePart?
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name:sub(1, 4) == "Seat" then
			return part
		end
	end
	return model:FindFirstChild("Bowl", true) :: BasePart?
end

local function fart(seat: Seat)
	local audio = Instance.new("AudioPlayer")
	audio.Asset = FARTS[math.random(#FARTS)]
	audio.Volume = 1.4
	audio.PlaybackSpeed = 0.9 + math.random() * 0.25
	audio.Parent = seat
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = seat:FindFirstChild("FartEmitter")
	wire.Parent = audio
	audio:Play()
	task.delay(8, audio.Destroy, audio)

	local stink = seat:FindFirstChild("Stink") :: ParticleEmitter?
	if stink then
		stink:Emit(10)
	end
end

local function makeSeat(model: Model)
	local seatPart = seatPartOf(model)
	if not seatPart then
		warn("[Toilets] " .. model:GetFullName() .. " has no Seat or Bowl part")
		return
	end
	local top = seatPart.Position + Vector3.new(0, worldHalfHeight(seatPart), 0)
	local tank = model:FindFirstChild("Tank", true) :: BasePart?
	local facing = Vector3.new(0, 0, -1)
	if tank then
		local away = (top - tank.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.05 then
			facing = away.Unit
		end
	end

	local seat = Instance.new("Seat")
	seat.Name = "ToiletSeat"
	seat.Size = Vector3.new(1.8, 0.2, 1.6)
	seat.CFrame = CFrame.lookAt(top, top + facing) * CFrame.new(0, -0.1, 0)
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false -- only the prompt sits you down, not walking past
	seat.CanQuery = false
	seat.Transparency = 1
	seat.Parent = model

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "FartEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [15] = 0.5, [60] = 0 })
	emitter.Parent = seat

	local stink = Instance.new("ParticleEmitter")
	stink.Name = "Stink"
	stink.Enabled = false
	stink.Texture = "rbxasset://textures/particles/smoke_main.dds"
	stink.Color = ColorSequence.new(Color3.fromRGB(150, 175, 70), Color3.fromRGB(110, 120, 60))
	stink.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	stink.Size = NumberSequence.new(0.6, 2.2)
	stink.Lifetime = NumberRange.new(1.2, 2)
	stink.Speed = NumberRange.new(1, 2.5)
	stink.SpreadAngle = Vector2.new(60, 60)
	stink.Acceleration = Vector3.new(0, 1.5, 0)
	stink.Rotation = NumberRange.new(0, 360)
	stink.RotSpeed = NumberRange.new(-40, 40)
	stink.LightEmission = 0
	stink.Parent = seat

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SitPrompt"
	prompt.ActionText = "Sit"
	prompt.ObjectText = "Toilet"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or seat.Occupant or humanoid.Sit or humanoid.Health <= 0 then
			return
		end
		if (root.Position - seat.Position).Magnitude > SIT_DISTANCE then
			return
		end
		character:PivotTo(seat.CFrame * CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + 1, 0))
		seat:Sit(humanoid)
	end)

	local sitting = 0 -- bumps each time someone sits, so an old fart loop knows to stop
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
		sitting += 1
		local occupant = seat.Occupant
		if not occupant then
			return
		end
		local mine = sitting
		task.delay(0.35, function()
			while sitting == mine and seat.Occupant == occupant do
				fart(seat)
				task.wait(AGAIN[1] + math.random() * (AGAIN[2] - AGAIN[1]))
			end
		end)
	end)
end

function Toilets.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		if model:IsA("Model") then
			makeSeat(model)
		end
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
		if model:IsA("Model") and not model:FindFirstChild("ToiletSeat") then
			makeSeat(model)
		end
	end)
end

return Toilets
