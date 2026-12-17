-- TownShops: the interactive bits inside the Town Square shops (the grocery
-- store, hardware store, library, gas station and martial arts dojo).
--
-- Things you can take: Models tagged "ShopItem" (built in Studio) with a part
-- named "Handle" and these attributes:
--   ItemName   what it's called ("Apple", "Hot Cocoa", "Hammer"...)
--   Use        what it does in your hand: "Eat", "Drink", "Hammer" or "Swing"
--   ActionText the prompt's text ("Take Apple")
-- Taking one gives you a copy as a Tool; the shelf keeps its stock. Eat and Drink
-- items are used up after a few bites or sips. You can only carry one of each.
--
-- Things you can do: parts tagged "ShopAction" with an Action attribute
-- (and ActionText/ObjectText for the prompt, Message for what you're told):
--   Register     beeps, rings up and slides the Drawer part out (DrawerOut)
--   Bell         a desk bell ding
--   Gong         a big gong that shakes
--   PunchBag     a thump that swings the part's model about SwingFrom
--                (a world position) by SwingAngle degrees (default 12)
--   BoardBreak   snaps the Board in two (Board_Half_L / Board_Half_R)
--   PaintShaker  rattles the paint shaker's model for a few seconds
--   KeyCutter    grinds a "House Key" for you
--   FuelPump     runs the pump and counts up the "Readout" labels on it
--   Mister       mists the produce (ParticleEmitters named "Mist" in its model)
--   Globe        spins the Globe_* parts of the globe
--   Read         opens a book (Title and Text attributes) on your screen
--   Message      just tells you the Message (with an optional Sound)
-- Messages go through Remotes.Camp ("Say"), books through Remotes.Shop
-- ("Read", title, text). Sounds use the Audio API (AudioPlayer -> Wire -> AudioEmitter).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TownShops = {}

local ITEM_TAG = "ShopItem"
local ACTION_TAG = "ShopAction"
local PROMPT_DISTANCE = 7
local USE_DISTANCE = PROMPT_DISTANCE + 5
local MAX_ITEMS = 8 -- shop things one player can carry at once
local BITES = 3

local SOUNDS = {
	Beep = "rbxassetid://9118777437",
	Cash = "rbxassetid://134810204798705",
	Bell = "rbxassetid://9114058905",
	Gong = "rbxassetid://9125585534",
	Punch = "rbxassetid://9117969420",
	Eat = "rbxassetid://71176202794572",
	Drink = "rbxassetid://9114172109",
	Hammer = "rbxassetid://175233098",
	Crack = "rbxassetid://9120805690",
	Page = "rbxassetid://9118835414",
	Mist = "rbxassetid://9119522706",
	Rattle = "rbxassetid://9117853226",
	Pump = "rbxassetid://9116978711",
	Grind = "rbxassetid://128627846749518",
}

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local campRemote = remotes:WaitForChild("Camp")
local shopRemote = remotes:WaitForChild("Shop")

local function say(player: Player, text: string?)
	if text and text ~= "" then
		campRemote:FireClient(player, "Say", text)
	end
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function near(player: Player, part: BasePart): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= USE_DISTANCE
end

-- one AudioPlayer per (part, sound), made the first time it's needed
local function play(part: BasePart, name: string, volume: number?, looping: boolean?): AudioPlayer?
	local asset = SOUNDS[name]
	if not asset then
		return nil
	end
	local key = "ShopSound_" .. name
	local player = part:FindFirstChild(key)
	if not player then
		local emitter = part:FindFirstChild("ShopEmitter")
		if not emitter then
			emitter = Instance.new("AudioEmitter")
			emitter.Name = "ShopEmitter"
			emitter:SetDistanceAttenuation({ [0] = 1, [12] = 0.6, [30] = 0.2, [50] = 0 })
			emitter.Parent = part
		end
		player = Instance.new("AudioPlayer")
		player.Name = key
		player.Asset = asset
		player.Parent = part
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = player
	end
	player.Volume = volume or 0.8
	player.Looping = looping == true
	player.TimePosition = 0
	player:Play()
	return player
end

type Piece = { part: BasePart, rest: CFrame }

local function pieces(root: Instance): { Piece }
	local list = {}
	if root:IsA("BasePart") then
		table.insert(list, { part = root, rest = root.CFrame })
	end
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(list, { part = part, rest = part.CFrame })
		end
	end
	return list
end

local function moveAll(list: { Piece }, transform: (CFrame) -> CFrame)
	local parts, cframes = {}, {}
	for _, piece in list do
		table.insert(parts, piece.part)
		table.insert(cframes, transform(piece.rest))
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- runs step(t) every frame for `seconds` (t goes 0..1), then step(1)
local function animate(seconds: number, step: (number) -> ())
	local start = os.clock()
	while true do
		local t = math.min((os.clock() - start) / seconds, 1)
		step(t)
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

local function makePrompt(parent: BasePart, actionText: string, objectText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShopPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

---------------------------------------------------------------------------
-- Things you can take
---------------------------------------------------------------------------

local function carried(player: Player): { Tool }
	local list = {}
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, tool in holder:GetChildren() do
				if tool:IsA("Tool") and tool:GetAttribute("ShopItem") then
					table.insert(list, tool)
				end
			end
		end
	end
	return list
end

-- a Tool made from a copy of the model, with every part welded to the Handle
local function makeTool(model: Model, name: string): Tool?
	local copy = model:Clone()
	local handle = copy:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		copy:Destroy()
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = true
	tool.RequiresHandle = true
	tool:SetAttribute("ShopItem", true)
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = part ~= handle
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Parent = tool
			if part ~= handle then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = handle
				weld.Part1 = part
				weld.Parent = part
			end
		elseif part:IsA("ProximityPrompt") then
			part:Destroy()
		end
	end
	copy:Destroy()
	return tool
end

local function useMessage(use: string, name: string, done: boolean): string
	local lower = string.lower(name)
	if use == "Eat" then
		return done and ("Yum! You finished the " .. lower .. ".") or "Crunch! Tasty."
	elseif use == "Drink" then
		return done and ("Ahh! You finished the " .. lower .. ".") or "Sip... warm and cozy."
	end
	return ""
end

local function hookUse(tool: Tool, use: string, name: string)
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local left = BITES
	local cooling = false
	tool.Activated:Connect(function()
		if cooling then
			return
		end
		cooling = true
		task.delay(0.6, function()
			cooling = false
		end)
		local owner = Players:GetPlayerFromCharacter(tool.Parent)
		if use == "Eat" or use == "Drink" then
			play(handle, use, 0.9)
			left -= 1
			if owner then
				say(owner, useMessage(use, name, left <= 0))
			end
			if left <= 0 then
				task.delay(0.4, function()
					tool:Destroy()
				end)
			end
		elseif use == "Hammer" then
			play(handle, "Hammer", 0.8)
		elseif use == "Swing" then
			play(handle, "Punch", 0.4)
			if owner then
				say(owner, "Scrape! You shovel a path through the snow.")
			end
		elseif use == "Key" then
			if owner then
				say(owner, "A shiny new key. It doesn't seem to fit anything around here...")
			end
		end
	end)
end

local function give(player: Player, tool: Tool, use: string, name: string)
	hookUse(tool, use, name)
	tool.Parent = player:FindFirstChildOfClass("Backpack")
end

local function addItem(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local handle = model:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		warn("[TownShops] " .. model:GetFullName() .. " has no Handle")
		return
	end
	local name = model:GetAttribute("ItemName") or model.Name
	local use = model:GetAttribute("Use") or "Eat"
	local prompt = makePrompt(handle, model:GetAttribute("ActionText") or "Take", name)
	prompt.Triggered:Connect(function(player)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not backpack or not near(player, handle) then
			return
		end
		local have = carried(player)
		for _, tool in have do
			if tool.Name == name then
				say(player, "You already have a " .. string.lower(name) .. ".")
				return
			end
		end
		if #have >= MAX_ITEMS then
			say(player, "Your hands are full! Finish something first.")
			return
		end
		local tool = makeTool(model, name)
		if tool then
			give(player, tool, use, name)
			say(player, "You took the " .. string.lower(name) .. ".")
		end
	end)
end

---------------------------------------------------------------------------
-- Things you can do
---------------------------------------------------------------------------

local busy: { [Instance]: boolean } = {}

local function owningModel(part: BasePart): Instance
	return part:FindFirstAncestorOfClass("Model") or part
end

local function houseKey(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "House Key"
	tool.CanBeDropped = true
	tool:SetAttribute("ShopItem", true)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.12, 0.25, 0.9)
	handle.Color = Color3.fromRGB(220, 190, 90)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Parent = tool
	local bow = Instance.new("Part")
	bow.Name = "Bow"
	bow.Shape = Enum.PartType.Cylinder
	bow.Size = Vector3.new(0.12, 0.55, 0.55)
	bow.Color = handle.Color
	bow.Material = Enum.Material.Metal
	bow.CanCollide = false
	bow.Massless = true
	bow.CFrame = handle.CFrame * CFrame.new(0, 0, 0.6)
	bow.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = bow
	weld.Parent = bow
	return tool
end

local ACTIONS: { [string]: (Player, BasePart) -> () } = {}

ACTIONS.Register = function(player, part)
	local model = part.Parent
	local drawer = model and model:FindFirstChild("Drawer")
	play(part, "Beep", 0.6)
	task.wait(0.35)
	play(part, "Beep", 0.6)
	task.wait(0.35)
	play(part, "Cash", 0.8)
	say(player, part:GetAttribute("Message"))
	if drawer and drawer:IsA("BasePart") then
		local out = part:GetAttribute("DrawerOut") or drawer.CFrame.LookVector * -0.7
		local rest = drawer.CFrame
		animate(0.25, function(t)
			drawer.CFrame = rest + out * t
		end)
		task.wait(1.4)
		animate(0.25, function(t)
			drawer.CFrame = rest + out * (1 - t)
		end)
	end
end

ACTIONS.Bell = function(player, part)
	play(part, "Bell", 0.9)
	say(player, part:GetAttribute("Message"))
	task.wait(0.6)
end

ACTIONS.Gong = function(player, part)
	play(part, "Gong", 1)
	say(player, part:GetAttribute("Message"))
	local rest = part.CFrame
	animate(2.0, function(t)
		local wobble = math.sin(t * 40) * (1 - t) * math.rad(4)
		part.CFrame = rest * CFrame.Angles(wobble, 0, 0)
	end)
end

ACTIONS.PunchBag = function(player, part)
	local root = rootOf(player)
	local model = owningModel(part)
	local pivot = part:GetAttribute("SwingFrom") or (part.Position + Vector3.new(0, part.Size.Y / 2, 0))
	local angle = math.rad(part:GetAttribute("SwingAngle") or 12)
	play(part, "Punch", 0.9)
	local away = root and (part.Position - root.Position) or part.CFrame.LookVector
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.01 then
		away = Vector3.xAxis
	end
	-- swinging away from you means turning about the horizontal axis across your punch
	local axis = Vector3.yAxis:Cross(away.Unit)
	local list = pieces(model)
	animate(1.6, function(t)
		local a = math.sin(t * math.pi * 3) * (1 - t) * angle
		local turn = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, a) * CFrame.new(-pivot)
		moveAll(list, function(rest)
			return turn * rest
		end)
	end)
	moveAll(list, function(rest)
		return rest
	end)
end

ACTIONS.BoardBreak = function(player, part)
	local model = part.Parent
	local left = model and model:FindFirstChild("Board_Half_L")
	local right = model and model:FindFirstChild("Board_Half_R")
	play(part, "Crack", 1)
	say(player, part:GetAttribute("Message"))
	local boardT = part.Transparency
	part.Transparency = 1
	part.CanCollide = false
	local halves = {}
	for i, half in { left, right } do
		if half and half:IsA("BasePart") then
			local side = i == 1 and 1 or -1
			table.insert(halves, { part = half, rest = half.CFrame, side = side })
			half.Transparency = 0
		end
	end
	animate(0.2, function(t)
		for _, h in halves do
			h.part.CFrame = h.rest * CFrame.new(0, -0.25 * t, 0) * CFrame.Angles(0, 0, math.rad(-25 * h.side * t))
		end
	end)
	task.wait(3)
	for _, h in halves do
		h.part.CFrame = h.rest
		h.part.Transparency = 1
	end
	part.Transparency = boardT
	part.CanCollide = true
end

ACTIONS.PaintShaker = function(player, part)
	local list = pieces(part.Parent or part)
	local rattle = play(part, "Rattle", 0.7, true)
	animate(3, function(t)
		local jig = Vector3.new(math.sin(t * 160) * 0.06, math.sin(t * 130) * 0.04, 0)
		moveAll(list, function(rest)
			return rest + (t < 1 and jig or Vector3.zero)
		end)
	end)
	if rattle then
		rattle:Stop()
	end
	say(player, part:GetAttribute("Message"))
end

ACTIONS.KeyCutter = function(player, part)
	local wheel = part.Parent and part.Parent:FindFirstChild("Cutting_Wheel")
	local grind = play(part, "Grind", 0.7, true)
	local rest = wheel and wheel:IsA("BasePart") and wheel.CFrame
	animate(2.5, function(t)
		if rest then
			(wheel :: BasePart).CFrame = rest * CFrame.Angles(t * 60, 0, 0)
		end
	end)
	if grind then
		grind:Stop()
	end
	if rest then
		(wheel :: BasePart).CFrame = rest
	end
	for _, tool in carried(player) do
		if tool.Name == "House Key" then
			say(player, "You already have a new key.")
			return
		end
	end
	say(player, part:GetAttribute("Message"))
	if player:FindFirstChildOfClass("Backpack") then
		give(player, houseKey(), "Key", "House Key")
	end
end

ACTIONS.FuelPump = function(player, part)
	local labels = {}
	for _, label in owningModel(part):GetDescendants() do
		if label:IsA("TextLabel") and label.Name == "Readout" then
			table.insert(labels, label)
		end
	end
	local total = math.random(2400, 5200) / 100
	local motor = play(part, "Pump", 0.6, true)
	animate(4, function(t)
		local text = string.format("$%.2f", total * t)
		for _, label in labels do
			label.Text = text
		end
	end)
	if motor then
		motor:Stop()
	end
	say(player, part:GetAttribute("Message"))
	task.delay(8, function()
		for _, label in labels do
			label.Text = "$0.00"
		end
	end)
end

ACTIONS.Mister = function(player, part)
	local emitters = {}
	for _, e in owningModel(part):GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == "Mist" then
			table.insert(emitters, e)
			e.Enabled = true
		end
	end
	local hiss = play(part, "Mist", 0.6, true)
	say(player, part:GetAttribute("Message"))
	task.wait(3)
	for _, e in emitters do
		e.Enabled = false
	end
	if hiss then
		hiss:Stop()
	end
end

ACTIONS.Globe = function(player, part)
	local model = part.Parent
	local list = {}
	for _, p in (model or part):GetChildren() do
		if p:IsA("BasePart") and (p.Name:sub(1, 6) == "Globe_" or p.Name == "Meridian") then
			table.insert(list, { part = p, rest = p.CFrame })
		end
	end
	local center = part.Position
	local spin = math.pi * 2 * 3
	animate(3, function(t)
		local eased = 1 - (1 - t) * (1 - t)
		local turn = CFrame.new(center) * CFrame.Angles(0, spin * eased, 0) * CFrame.new(-center)
		moveAll(list, function(rest)
			return turn * rest
		end)
	end)
	say(player, "Whirr... you give the globe a good spin.")
end

ACTIONS.Read = function(player, part)
	play(part, "Page", 0.8)
	shopRemote:FireClient(player, "Read", part:GetAttribute("Title") or "A Book", part:GetAttribute("Text") or "")
	task.wait(0.5)
end

ACTIONS.Message = function(player, part)
	local sound = part:GetAttribute("Sound")
	if sound then
		play(part, sound, 0.6)
	end
	say(player, part:GetAttribute("Message"))
	task.wait(0.8)
end

local function addAction(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local action = part:GetAttribute("Action")
	local run = action and ACTIONS[action]
	if not run then
		warn("[TownShops] " .. part:GetFullName() .. " has an unknown Action: " .. tostring(action))
		return
	end
	local prompt = makePrompt(part, part:GetAttribute("ActionText") or action, part:GetAttribute("ObjectText") or "")
	-- one thing at a time per model (both sides of a pump share it, a lane's register...)
	local key = action == "PunchBag" and owningModel(part) or part
	prompt.Triggered:Connect(function(player)
		if busy[key] or not near(player, part) then
			return
		end
		busy[key] = true
		prompt.Enabled = false
		local ok, err = pcall(run, player, part)
		if not ok then
			warn("[TownShops] " .. action .. " failed: " .. tostring(err))
		end
		prompt.Enabled = true
		busy[key] = nil
	end)
end

function TownShops.Init()
	for _, model in CollectionService:GetTagged(ITEM_TAG) do
		task.spawn(addItem, model)
	end
	CollectionService:GetInstanceAddedSignal(ITEM_TAG):Connect(addItem)
	for _, part in CollectionService:GetTagged(ACTION_TAG) do
		task.spawn(addAction, part)
	end
	CollectionService:GetInstanceAddedSignal(ACTION_TAG):Connect(addAction)
end

return TownShops
