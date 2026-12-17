-- Inventory: the items the team has collected.
-- The inventory is shared by everyone in the server, so it works the same in
-- single-player and co-op, and the ritual only has to check one list.
--
-- Collectibles are Models (or Parts) in Workspace tagged "Pickup" with an
-- ItemId attribute that matches a key in ReplicatedStorage.Modules.ItemConfig.
-- They are built in Studio (Workspace.Cassmoor.Greybox.Items). A part named
-- "Handle" is used for the prompt and pickup effect.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemConfig = require(ReplicatedStorage.Modules.ItemConfig)
local Story = require(script.Parent.Story)
local InventoryChanged = ReplicatedStorage.Remotes.InventoryChanged

local PICKUP_SOUND_ID = "rbxassetid://138277374585498" -- "pickup"

local Inventory = {}

local counts: { [string]: number } = {} -- [itemId] = how many the team has
local collectedCallbacks: { (itemId: string, player: Player) -> () } = {}

local function broadcast()
	InventoryChanged:FireAllClients(counts)
end

function Inventory.Count(itemId: string): number
	return counts[itemId] or 0
end

-- `player` is unused while the inventory is shared, but keeps calls such as
-- Inventory.Has(player, "Lighter") working if it becomes per-player later.
function Inventory.Has(_player: Player?, itemId: string, amount: number?): boolean
	return Inventory.Count(itemId) >= (amount or 1)
end

function Inventory.Remove(_player: Player?, itemId: string, amount: number?)
	counts[itemId] = math.max(Inventory.Count(itemId) - (amount or 1), 0)
	broadcast()
end

-- True once the team has every item the ritual needs.
function Inventory.HasEverything(): boolean
	for itemId, item in ItemConfig do
		if Inventory.Count(itemId) < item.Required then
			return false
		end
	end
	return true
end

local function add(itemId: string)
	counts[itemId] = Inventory.Count(itemId) + 1
	broadcast()
end

-- Calls back whenever a player picks something up (the Pillow gives a tool, see Underworld).
function Inventory.OnCollected(callback: (itemId: string, player: Player) -> ())
	table.insert(collectedCallbacks, callback)
end

-- A sparkle burst and sound where the item was, left behind after it's removed.
local function playPickupEffect(position: Vector3)
	local spot = Instance.new("Part")
	spot.Name = "PickupEffect"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(0.2, 0.2, 0.2)
	spot.Position = position
	spot.Parent = workspace

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Enabled = false
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140))
	sparkles.Size = NumberSequence.new(0.4, 0)
	sparkles.Lifetime = NumberRange.new(0.5, 0.9)
	sparkles.Speed = NumberRange.new(3, 6)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.LightEmission = 0.8
	sparkles.Parent = spot
	sparkles:Emit(20)

	local sound = Instance.new("Sound")
	sound.SoundId = PICKUP_SOUND_ID
	sound.Volume = 0.6
	sound.RollOffMaxDistance = 50
	sound.Parent = spot
	sound:Play()

	Debris:AddItem(spot, 3)
end

local function findHandle(item: Instance): BasePart?
	if item:IsA("BasePart") then
		return item
	end
	local handle = item:FindFirstChild("Handle", true)
	if handle and handle:IsA("BasePart") then
		return handle
	end
	return item:FindFirstChildWhichIsA("BasePart", true)
end

local function isAlive(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function setupPickup(item: Instance)
	if not item:IsDescendantOf(workspace) then
		return
	end
	local itemId = item:GetAttribute("ItemId")
	local config = ItemConfig[itemId]
	local handle = findHandle(item)
	if not (config and handle) then
		warn(`[Inventory] {item:GetFullName()} is tagged Pickup but has no valid ItemId or part`)
		return
	end

	local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PickupPrompt"
		prompt.ActionText = "Pick up"
		prompt.ObjectText = config.DisplayName
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = handle
	end

	local collected = false
	prompt.Triggered:Connect(function(player)
		-- Only once, and only by a living player (the prompt already checks distance).
		if collected or not item.Parent or not isAlive(player) then
			return
		end
		-- Candles and the lighter mean nothing until someone has found the black book.
		if config.NeedsBook and not workspace:GetAttribute("NightmareStarted") then
			Story.Notice(player, "It's just an ordinary " .. string.lower(config.DisplayName) .. "... for now.")
			return
		end
		collected = true
		add(itemId)
		playPickupEffect(handle.Position)
		item:Destroy()
		for _, callback in collectedCallbacks do
			task.spawn(callback, itemId, player)
		end
	end)
end

function Inventory.Init()
	-- A client asks for the current counts when its HUD loads.
	InventoryChanged.OnServerEvent:Connect(function(player)
		InventoryChanged:FireClient(player, counts)
	end)

	for _, item in CollectionService:GetTagged("Pickup") do
		setupPickup(item)
	end
	CollectionService:GetInstanceAddedSignal("Pickup"):Connect(setupPickup)
end

return Inventory
