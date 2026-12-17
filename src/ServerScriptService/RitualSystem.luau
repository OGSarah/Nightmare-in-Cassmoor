-- RitualSystem: the ritual at the ritual site, and the Magic Key it makes.
-- The altar (Workspace.RitualSite.Ritual_Altar, built in Studio) stands in the
-- stone circle west of the centre stone, with five candle stands round it.
-- Hold E at the altar with the Black Book, all 5 Candles and the Lighter (the
-- Pillow isn't needed yet) and the ritual starts:
--   1. the black book lays itself open on the altar
--   2. the candles appear on their stands one by one, and the ritual waits until
--      someone throws the lighter at them (see ThrowSystem); the one it hits
--      catches fire and the flame runs round the rest
--   3. the runes round the circle blaze and the ground shakes
--   4. a whirling vortex opens in front of whoever started it
--   5. a giant golden Magic Key forms in the vortex and floats there, turning
-- "Take" puts the key in your hand (StoryTools, Magic_Key). Carry it to the
-- Underworld Gate at the far end of the creek (see Underworld) and use it there.
-- If whoever carries the key leaves the game before the gate is open, the key
-- floats back over the altar for someone else to take.
-- Workspace attributes: RitualDone (true once the ritual has been done) and
-- RitualPerforming (true while the ritual is happening, until a few seconds
-- after the key appears: RitualAtmosphere darkens the ritual site only then),
-- and AwaitingFlame (true while the candles wait for the lighter). The waiting
-- candles carry the RitualTarget tag.
-- Later, LairGiants calls RitualSystem.Flare when Santa and Rudolph are saved.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Inventory = require(ServerScriptService.Inventory)
local Story = require(ServerScriptService.Story)
local StoryTools = require(ServerScriptService.StoryTools)

local RitualSystem = {}

RitualSystem.CENTER = Vector3.new(-700, 50, -1560) -- the middle of the stone circle, on its top (in the courtyard of Castle Dreadmoor)
RitualSystem.RADIUS = 27

local NEEDED = { { id = "BlackBook", amount = 1, name = "the Black Book" }, { id = "Candle", amount = 5, name = "5 Candles" }, { id = "Lighter", amount = 1, name = "the Lighter" } }

local WHOOSH = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"
local DRONE = "rbxassetid://9119390925" -- "Space Pod Exterior Constant Rizzy Buzz 4 (SFX)"
local CHIME = "rbxassetid://138277374585498" -- "pickup"
local RUMBLE = "rbxassetid://9125879362" -- "Rock Scrape Deep Clunky Slides Rumbling Thunks 14 (SFX)"

local GOLD = Color3.fromRGB(255, 210, 110)
local PURPLE = Color3.fromRGB(190, 70, 255)

local site: Instance? = nil
local altar: Instance? = nil
local performing = false
local done = false
local awaitingFlame = false
local flameFrom: BasePart? = nil -- the candle the lighter hit
local keyDisplay: Model? = nil
local keyHome: CFrame = CFrame.new(RitualSystem.CENTER + Vector3.new(-14, 12, 0))

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

-- Plays a sound from a part for everyone nearby (sounds played on the server replicate).
local function playSound(part: BasePart, asset: string, volume: number, speed: number?, looped: boolean?): AudioPlayer
	local emitter = part:FindFirstChild("RitualEmitter") :: AudioEmitter?
	if not emitter then
		local newEmitter = Instance.new("AudioEmitter")
		newEmitter.Name = "RitualEmitter"
		newEmitter:SetDistanceAttenuation({ [0] = 1, [80] = 0.5, [260] = 0 })
		newEmitter.Parent = part
		emitter = newEmitter
	end
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed or 1
	audio.Looping = looped or false
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
	if not looped then
		task.delay(12, audio.Destroy, audio)
	end
	return audio
end

local function anchorPart(position: Vector3, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = position
	part.Parent = site
	return part
end

local function missingItems(): { string }
	local missing = {}
	for _, need in NEEDED do
		if Inventory.Count(need.id) < need.amount then
			table.insert(missing, need.name)
		end
	end
	return missing
end

-- The runes round the circle blaze in a colour, then settle back (or stay, if keep).
function RitualSystem.Flare(color: Color3, seconds: number, keep: boolean?)
	local runes = site and site:FindFirstChild("Runes")
	if not runes then
		return
	end
	for _, part in runes:GetDescendants() do
		if part:IsA("BasePart") then
			local original = part.Color
			part.Color = color
			if part.Name == "Inner_Glow" then
				part.Transparency = 0.6
				TweenService:Create(part, TweenInfo.new(seconds), { Transparency = 1 }):Play()
			end
			if not keep then
				TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = original }):Play()
			end
		elseif part:IsA("PointLight") then
			local brightness, range = part.Brightness, part.Range
			part.Color = color
			part.Brightness = brightness * 4
			part.Range = math.max(range, 40)
			TweenService:Create(part, TweenInfo.new(seconds), { Brightness = brightness, Range = range }):Play()
		end
	end
end

---------------------------------------------------------------------------
-- The key
---------------------------------------------------------------------------

-- An anchored copy of the key tool that floats and turns, with a Take prompt.
local function showKey(at: CFrame)
	if keyDisplay then
		keyDisplay:Destroy()
	end
	local template = ReplicatedStorage.Assets:FindFirstChild("Magic_Key")
	if not template then
		warn("[RitualSystem] ReplicatedStorage.Assets.Magic_Key is missing")
		return
	end
	local model = Instance.new("Model")
	model.Name = "Magic_Key_Floating"
	local handle: BasePart? = nil
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.Parent = model
			if part.Name == "Handle" then
				handle = copy
			end
		end
	end
	if not handle then
		model:Destroy()
		return
	end
	model.PrimaryPart = handle
	-- stand it up, bit at the bottom, bigger than in your hand
	model:ScaleTo(1.6)
	model:PivotTo(at * CFrame.Angles(math.rad(-90), 0, 0))
	local glow = Instance.new("PointLight")
	glow.Color = GOLD
	glow.Range = 22
	glow.Brightness = 2
	glow.Parent = handle
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TakeKey"
	prompt.ActionText = "Take"
	prompt.ObjectText = "Magic Key"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	model.Parent = site
	keyDisplay = model

	-- float and turn
	local base = at
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if not model.Parent then
			connection:Disconnect()
			return
		end
		local t = os.clock() - started
		model:PivotTo(base * CFrame.new(0, math.sin(t * 1.6) * 0.6, 0) * CFrame.Angles(0, t * 0.9, 0) * CFrame.Angles(math.rad(-90), 0, 0))
	end)

	prompt.Triggered:Connect(function(player)
		if keyDisplay ~= model then
			return
		end
		keyDisplay = nil
		model:Destroy()
		playSound(handle, CHIME, 1)
		StoryTools.Give(player, "Magic_Key")
		workspace:SetAttribute("KeyCarried", true)
		Story.Caption(player, "You took the Magic Key! Carry it to the great doors at the end of the creek, in the mountains past Frostbite Hollow.", 7, GOLD)
	end)
end

-- If the key's carrier leaves the game before the gate is open, the key comes back.
local function onPlayerRemoving(player: Player)
	if workspace:GetAttribute("UnderworldOpen") then
		return
	end
	if StoryTools.Has(player, "MagicKey") then
		StoryTools.Take(player, "MagicKey")
		workspace:SetAttribute("KeyCarried", false)
		showKey(keyHome)
		Story.Caption(nil, "The Magic Key has floated back to the ritual altar.", 5, GOLD)
	end
end

---------------------------------------------------------------------------
-- The ritual
---------------------------------------------------------------------------

local function vortex(at: Vector3): BasePart
	local core = anchorPart(at, "Ritual_Vortex")
	local swirl = Instance.new("ParticleEmitter")
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new(PURPLE, GOLD)
	swirl.LightEmission = 1
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime = NumberRange.new(1.2, 1.8)
	swirl.Rate = 140
	swirl.Speed = NumberRange.new(10, 14)
	swirl.Shape = Enum.ParticleEmitterShape.Sphere
	swirl.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	swirl.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	swirl.RotSpeed = NumberRange.new(-200, 200)
	swirl.Drag = 3
	swirl.Parent = core
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(90, 30, 140))
	smoke.LightEmission = 0.4
	smoke.Size = NumberSequence.new(3, 7)
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1, 2)
	smoke.Rate = 30
	smoke.RotSpeed = NumberRange.new(150, 300)
	smoke.Speed = NumberRange.new(1, 2)
	smoke.Parent = core
	local light = Instance.new("PointLight")
	light.Color = PURPLE
	light.Range = 30
	light.Brightness = 4
	light.Parent = core
	local orb = Instance.new("Part")
	orb.Name = "Vortex_Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Material = Enum.Material.ForceField
	orb.Color = PURPLE
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.Size = Vector3.new(0.5, 0.5, 0.5)
	orb.Position = at
	orb.Parent = core
	TweenService:Create(orb, TweenInfo.new(2.5, Enum.EasingStyle.Back), { Size = Vector3.new(9, 9, 9) }):Play()
	return core
end

local RITUAL_DARK_AFTER = 4 -- seconds the sky stays dark after the key appears

local function perform(player: Player)
	performing = true
	workspace:SetAttribute("RitualPerforming", true)
	local altarPart = altar:FindFirstChild("Altar_Prompt") :: BasePart
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?

	Story.Caption(nil, "The ritual has begun...", 3, PURPLE)

	-- 1. the book
	local book = altar:FindFirstChild("Altar_Book")
	if book then
		for _, part in book:GetDescendants() do
			if part:IsA("BasePart") then
				TweenService:Create(part, TweenInfo.new(1.5), { Transparency = 0 }):Play()
			end
		end
	end
	playSound(altarPart, WHOOSH, 0.7, 0.6)
	task.wait(2)

	-- 2. the candles, then their flames
	local stands = altar:FindFirstChild("Candle_Stands")
	local standList = stands and stands:GetChildren() or {}
	table.sort(standList, function(a, b)
		return a.Name < b.Name
	end)
	for _, stand in standList do
		local candle = stand:FindFirstChild("Candle")
		if candle and candle:IsA("BasePart") then
			TweenService:Create(candle, TweenInfo.new(0.5), { Transparency = 0 }):Play()
			playSound(candle, CHIME, 0.5, 0.8)
		end
		task.wait(0.45)
	end
	task.wait(0.6)

	-- the candles wait for the lighter
	for _, stand in standList do
		local candle = stand:FindFirstChild("Candle")
		if candle and candle:IsA("BasePart") then
			CollectionService:AddTag(candle, "RitualTarget")
		end
	end
	flameFrom = nil
	awaitingFlame = true
	workspace:SetAttribute("AwaitingFlame", true)
	Story.Caption(nil, "The candles are waiting... Throw the lighter at them to light them!", 6, PURPLE)
	local waited = 0
	while awaitingFlame do
		task.wait(0.25)
		waited += 0.25
		if waited % 45 == 0 then
			Story.Caption(nil, "Throw the lighter at the candles round the altar!", 5, PURPLE)
		end
	end
	workspace:SetAttribute("AwaitingFlame", false)
	for _, stand in standList do
		local candle = stand:FindFirstChild("Candle")
		if candle then
			CollectionService:RemoveTag(candle, "RitualTarget")
		end
	end

	-- the flame runs round the circle from the candle that was hit
	local first = 1
	for i, stand in standList do
		if flameFrom and flameFrom:IsDescendantOf(stand) then
			first = i
		end
	end
	for step = 0, #standList - 1 do
		local stand = standList[(first - 1 + step) % #standList + 1]
		local flame = stand:FindFirstChild("Flame")
		if flame then
			for _, child in flame:GetChildren() do
				if child:IsA("Fire") or child:IsA("PointLight") then
					child.Enabled = true
				end
			end
			if flame:IsA("BasePart") then
				playSound(flame, WHOOSH, 0.35, 1.6)
			end
		end
		task.wait(0.35)
	end
	Story.Caption(nil, "The candles blaze into life...", 3, PURPLE)
	task.wait(1.5)

	-- 3. the runes blaze and the ground shakes
	RitualSystem.Flare(Color3.fromRGB(255, 120, 255), 4)
	playSound(altarPart, RUMBLE, 1.6, 0.5)
	for _, other in Players:GetPlayers() do
		local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if otherRoot and (otherRoot.Position - RitualSystem.CENTER).Magnitude < 160 then
			Story.Shake(other, 0.5, 2.5)
		end
	end
	task.wait(2)

	-- 4. the vortex, in front of whoever began it
	local at = RitualSystem.CENTER + Vector3.new(-14, 10, 0)
	if root and root.Parent then
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.1 then
			at = Vector3.new(root.Position.X, RitualSystem.CENTER.Y + 10, root.Position.Z) + flat.Unit * 8
		end
	end
	local core = vortex(at)
	local drone = playSound(core, DRONE, 1.2, 0.6, true)
	playSound(core, WHOOSH, 1.2, 0.8)
	task.wait(3.5)

	-- 5. the key forms
	Story.Flash(nil, GOLD, 1.5)
	playSound(core, CHIME, 1.2, 0.6)
	keyHome = CFrame.new(at + Vector3.new(0, 2, 0))
	showKey(keyHome)
	drone:Stop()
	for _, emitter in core:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = false
		end
	end
	local orb = core:FindFirstChild("Vortex_Orb")
	if orb then
		TweenService:Create(orb, TweenInfo.new(1.2), { Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }):Play()
	end
	task.delay(3, core.Destroy, core)

	done = true
	performing = false
	workspace:SetAttribute("RitualDone", true)
	task.delay(RITUAL_DARK_AFTER, function()
		workspace:SetAttribute("RitualPerforming", false)
	end)
	Story.Caption(nil, "A giant Magic Key has appeared from the vortex!", 5, GOLD)
end

-- True while the candles are on the altar waiting for the lighter.
function RitualSystem.AwaitingFlame(): boolean
	return awaitingFlame
end

-- Called by ThrowSystem when a thrown lighter hits one of the waiting candles.
-- Returns true if that lit them.
function RitualSystem.LightCandles(candle: BasePart): boolean
	if not awaitingFlame then
		return false
	end
	flameFrom = candle
	awaitingFlame = false
	return true
end

-- Where a lost lighter comes back to: on top of the altar.
function RitualSystem.AltarSpot(): Vector3?
	local promptPart = altar and altar:FindFirstChild("Altar_Prompt") :: BasePart?
	return promptPart and promptPart.Position
end

function RitualSystem.Init()
	site = workspace:WaitForChild("RitualSite", 30)
	altar = site and site:WaitForChild("Ritual_Altar", 30)
	if not altar then
		warn("[RitualSystem] Workspace.RitualSite.Ritual_Altar is missing")
		return
	end
	local promptPart = altar:WaitForChild("Altar_Prompt") :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RitualPrompt"
	prompt.ActionText = "Perform the Ritual"
	prompt.ObjectText = "Ritual Altar"
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPart

	prompt.Triggered:Connect(function(player)
		if performing or done then
			return
		end
		local missing = missingItems()
		if #missing > 0 then
			Story.Caption(player, "The altar is cold. You still need " .. table.concat(missing, ", ") .. ".", 5, PURPLE)
			return
		end
		prompt.Enabled = false
		perform(player)
	end)

	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

return RitualSystem
