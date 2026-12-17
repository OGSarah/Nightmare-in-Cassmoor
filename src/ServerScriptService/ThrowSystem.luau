-- ThrowSystem: the lighter you throw to light the ritual candles.
-- Picking up the lighter puts ReplicatedStorage.Assets.Lighter_Tool (built in
-- Studio, StoryItem "Lighter") in your hand. With it out, ThrowController
-- (client) lets you hold to aim and let go to throw, and fires
-- Remotes.ThrowLighter (direction, strength). The server checks the lighter is
-- in your hand, takes it, and throws a real lighter along the same arc
-- (ThrowConfig). If it touches one of the candles waiting on the altar
-- (tagged RitualTarget by RitualSystem), they light and the ritual goes on.
-- Wherever it lands, "Pick up" gives it back. If it falls in water or off the
-- world, it comes back to the ritual altar after a while.
-- If whoever has the lighter leaves, it goes to the other player, or to the
-- next player to arrive.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Inventory = require(ServerScriptService.Inventory)
local RitualSystem = require(ServerScriptService.RitualSystem)
local Story = require(ServerScriptService.Story)
local StoryTools = require(ServerScriptService.StoryTools)
local ThrowConfig = require(ReplicatedStorage.Modules.ThrowConfig)

local ThrowSystem = {}

local STORY_ITEM = "Lighter"
local TOOL_NAME = "Lighter_Tool"
local HIT_RADIUS = 3 -- how close to a candle counts as a hit (generous: they're small)
local SETTLE_SPEED = 1.5
local MAX_FLIGHT = 8 -- seconds before a lighter that won't settle is left where it is
local RETURN_AFTER = 10 -- seconds before a lost lighter is back on the altar
local SWISH = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"
local CLINK = "rbxassetid://138277374585498" -- "pickup"
local ORANGE = Color3.fromRGB(255, 170, 70)

local lastThrow: { [Player]: number } = {}
local owed = false -- the lighter's holder left with nobody else here to take it
local resting: Model? = nil -- a lighter lying somewhere, waiting to be picked up

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function playSound(part: BasePart, asset: string, volume: number, speed: number?)
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.4, [120] = 0 })
	emitter.Parent = part
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed or 1
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
	task.delay(6, function()
		audio:Destroy()
		emitter:Destroy()
	end)
end

-- A copy of the lighter tool's parts as a loose model in the world.
local function makeLighter(at: CFrame): (Model, BasePart)
	local template = ReplicatedStorage.Assets:FindFirstChild(TOOL_NAME)
	local model = Instance.new("Model")
	model.Name = "Thrown_Lighter"
	local handle: BasePart
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			copy.Massless = false
			copy.CanCollide = true
			copy.Anchored = false
			-- grippy and dead, so it stops close to where the arc lands instead of skidding on
			copy.CustomPhysicalProperties = PhysicalProperties.new(2, 2, 0, 100, 100)
			copy.Parent = model
			if part.Name == "Handle" then
				handle = copy
			end
		end
	end
	model.PrimaryPart = handle
	model:PivotTo(at)
	return model, handle
end

local function holderOrNil(): Player?
	return StoryTools.Holder(STORY_ITEM)
end

local function give(player: Player)
	if holderOrNil() then
		return
	end
	StoryTools.Give(player, TOOL_NAME)
end

---------------------------------------------------------------------------
-- A lighter lying in the world
---------------------------------------------------------------------------

local function rest(model: Model, handle: BasePart)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
		end
	end
	if resting and resting ~= model then
		resting:Destroy()
	end
	resting = model
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickUpLighter"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = "Lighter"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	prompt.Triggered:Connect(function(player)
		if resting ~= model then
			return
		end
		resting = nil
		model:Destroy()
		give(player)
	end)
end

-- Puts the lighter back on the ritual altar.
local function returnToAltar()
	local spot = RitualSystem.AltarSpot()
	if not spot then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local start = spot + Vector3.new(1.5, 4, 0)
	local hit = workspace:Raycast(start, Vector3.new(0, -12, 0), params)
	local at = hit and hit.Position + Vector3.new(0, 0.3, 0) or spot
	local model, handle = makeLighter(CFrame.new(at) * CFrame.Angles(0, math.rad(30), 0))
	model.Parent = workspace
	rest(model, handle)
	Story.Caption(nil, "The lighter has found its way back to the ritual altar.", 5, ORANGE)
end

local function inWater(position: Vector3): boolean
	local region = Region3.new(position - Vector3.new(2, 2, 2), position + Vector3.new(2, 2, 2)):ExpandToGrid(4)
	local ok, materials, occupancies = pcall(function()
		return workspace.Terrain:ReadVoxels(region, 4)
	end)
	if not ok then
		return false
	end
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] > 0.5 then
					return true
				end
			end
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Throwing
---------------------------------------------------------------------------

-- The waiting candle closest to the path from a to b, if one is near enough.
local function candleNear(a: Vector3, b: Vector3): BasePart?
	local best, bestDistance = nil, HIT_RADIUS
	local segment = b - a
	local lengthSquared = segment:Dot(segment)
	for _, candle in CollectionService:GetTagged("RitualTarget") do
		if candle:IsA("BasePart") then
			local t = lengthSquared > 0 and math.clamp((candle.Position - a):Dot(segment) / lengthSquared, 0, 1) or 0
			local distance = (a + segment * t - candle.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = candle, distance
			end
		end
	end
	return best
end

local function hitLine(thrower: Player): string
	local humanoid = thrower.Character and thrower.Character:FindFirstChildOfClass("Humanoid")
	local who = humanoid and humanoid.DisplayName ~= "" and humanoid.DisplayName or thrower.DisplayName
	return who .. " hit the candles! The flame leaps from wick to wick..."
end

local function fly(thrower: Player, origin: Vector3, velocity: Vector3)
	local model, handle = makeLighter(CFrame.lookAt(origin, origin + velocity))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false -- clear of the thrower's own arms first
		end
	end
	model.Parent = workspace
	handle:SetNetworkOwner(nil) -- the server flies it, so the arc everyone sees is the same
	handle.AssemblyLinearVelocity = velocity
	handle.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
	playSound(handle, SWISH, 0.45, 1.8)

	local started = os.clock()
	local last = origin
	local hit = false
	local still = 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local age = os.clock() - started
		if not handle.Parent then
			connection:Disconnect()
			return
		end
		if age > 0.12 and not handle.CanCollide then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = true
				end
			end
		end
		local now = handle.Position

		if not hit then
			local candle = candleNear(last, now)
			if candle and RitualSystem.LightCandles(candle) then
				hit = true
				playSound(handle, CLINK, 0.8, 1.2)
				Story.Caption(nil, hitLine(thrower), 4, ORANGE)
			end
		end
		last = now

		-- lost in water or off the world
		if now.Y < workspace.FallenPartsDestroyHeight + 40 or (age > 0.3 and inWater(now)) then
			connection:Disconnect()
			model:Destroy()
			Story.Caption(thrower, "The lighter is lost... but it will find its way back to the ritual altar.", 5, ORANGE)
			task.delay(RETURN_AFTER, returnToAltar)
			return
		end

		-- landed
		if handle.AssemblyLinearVelocity.Magnitude < SETTLE_SPEED then
			still += dt
		else
			still = 0
		end
		if (age > 0.5 and still > 0.4) or age > MAX_FLIGHT then
			connection:Disconnect()
			rest(model, handle)
		end
	end)
end

local function onThrow(player: Player, direction: unknown, strength: unknown)
	if typeof(direction) ~= "Vector3" or type(strength) ~= "number" then
		return
	end
	local dir = direction :: Vector3
	local power = strength :: number
	if power ~= power or dir.Magnitude < 0.5 or dir.Magnitude > 2 or dir.X ~= dir.X then
		return
	end
	local now = os.clock()
	if lastThrow[player] and now - lastThrow[player] < ThrowConfig.COOLDOWN then
		return
	end
	local character = player.Character
	local tool = StoryTools.Find(player, STORY_ITEM)
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (tool and tool.Parent == character and head and humanoid and humanoid.Health > 0) then
		return
	end
	lastThrow[player] = now
	dir = dir.Unit
	power = math.clamp(power, 0, 1)
	StoryTools.Take(player, STORY_ITEM)
	fly(player, ThrowConfig.Origin(head, dir), dir * ThrowConfig.Speed(power))
end

---------------------------------------------------------------------------

function ThrowSystem.Init()
	if not ReplicatedStorage.Assets:FindFirstChild(TOOL_NAME) then
		warn("[ThrowSystem] ReplicatedStorage.Assets." .. TOOL_NAME .. " is missing")
		return
	end

	Inventory.OnCollected(function(itemId, player)
		if itemId ~= "Lighter" then
			return
		end
		give(player)
		Story.Caption(player, "The lighter is in your hand. Hold to aim and let go to throw it.", 6, ORANGE)
	end)

	ReplicatedStorage.Remotes.ThrowLighter.OnServerEvent:Connect(onThrow)

	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
		if not StoryTools.Has(player, STORY_ITEM) then
			return
		end
		StoryTools.Take(player, STORY_ITEM)
		for _, other in Players:GetPlayers() do
			if other ~= player and other.Character then
				give(other)
				Story.Caption(other, player.DisplayName .. " left, so the lighter is yours now.", 5, ORANGE)
				return
			end
		end
		owed = true
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			if owed then
				owed = false
				task.wait(1)
				give(player)
			end
		end)
	end)
end

return ThrowSystem
