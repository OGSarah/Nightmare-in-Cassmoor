-- Playground: the seats and the merry-go-round in the Town Park playground.
-- Each ride is a Model tagged "PlaygroundRide" (built in Studio) with a
-- RideType attribute: Swing, Seesaw, Spring (the rocking reindeer and duck),
-- Roundabout (the merry-go-round) or Slide. Every client moves the rides itself
-- (Playground.client.luau), so the server only has to:
--   * sit players down when they use a seat's "RidePrompt" (press E), and hide
--     the prompt while the seat is taken,
--   * spin the merry-go-round when someone uses its "PushPrompt", by writing
--     the push into its attributes (see PlaygroundMotion),
--   * every few minutes, set one empty swing swinging by itself for a little
--     while (its GhostUntil attribute), for anyone watching.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaygroundMotion = require(ReplicatedStorage.Modules.PlaygroundMotion)

local Playground = {}

local TAG = "PlaygroundRide"
local SIT_DISTANCE = 14 -- how far from a seat you can be when you use its prompt
local SPIN_PUSH = 1.3 -- radians per second each push adds
local SPIN_MAX = 4
local PUSH_COOLDOWN = 0.35
local GHOST_EVERY = { 150, 330 } -- seconds between ghost swings
local GHOST_FOR = 14

local swings: { Model } = {}
local lastPush: { [Player]: number } = {}

local function sitOn(seat: Seat, player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if seat.Occupant or not character or not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit then
		return
	end
	if (root.Position - seat.Position).Magnitude > SIT_DISTANCE then
		return
	end
	-- line the player up with the seat so they sit facing the right way
	character:PivotTo(seat.CFrame * CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + 1, 0))
	seat:Sit(humanoid)
end

local function addSeat(seat: Seat)
	local prompt = seat:FindFirstChild("RidePrompt")
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	prompt.Triggered:Connect(function(player)
		sitOn(seat, player)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

local function push(model: Model, player: Player)
	local now = workspace:GetServerTimeNow()
	if now - (lastPush[player] or 0) < PUSH_COOLDOWN then
		return
	end
	lastPush[player] = now
	local angle, omega = PlaygroundMotion.spin(model, now)
	model:SetAttribute("Angle0", angle % (math.pi * 2))
	model:SetAttribute("Omega0", math.min(omega + SPIN_PUSH, SPIN_MAX))
	model:SetAttribute("T0", now)
end

local function addRide(model: Instance)
	if not model:IsA("Model") then
		return
	end
	for _, seat in model:GetDescendants() do
		if seat:IsA("Seat") then
			addSeat(seat)
		end
	end
	local kind = model:GetAttribute("RideType")
	if kind == "Swing" then
		table.insert(swings, model)
	elseif kind == "Roundabout" then
		local prompt = model:FindFirstChild("PushPrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player)
				push(model, player)
			end)
		end
	end
end

-- Now and then an empty swing starts swinging with nobody on it.
local function ghostSwings()
	local random = Random.new()
	while true do
		task.wait(random:NextNumber(GHOST_EVERY[1], GHOST_EVERY[2]))
		local empty = {}
		for _, swing in swings do
			local seat = swing:FindFirstChildWhichIsA("Seat", true)
			if seat and not seat.Occupant then
				table.insert(empty, swing)
			end
		end
		if #empty > 0 then
			empty[random:NextInteger(1, #empty)]:SetAttribute("GhostUntil", workspace:GetServerTimeNow() + GHOST_FOR)
		end
	end
end

function Playground.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		addRide(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addRide)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastPush[player] = nil
	end)
	task.spawn(ghostSwings)
end

return Playground
