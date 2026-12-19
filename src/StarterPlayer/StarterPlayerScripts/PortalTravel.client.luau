-- PortalTravel: walk through a portal and come out of the one it links to.
-- Portals are Models tagged "Portal" (built in Studio, Persistent so the far end
-- is always known) with these attributes and children:
--   PortalId (string), LinksTo (string): the PortalId of the portal you come out of
--   Surface: the swirling disc you walk through (a Cylinder part)
--   Exit: an Attachment on the ground in front of the ring, facing away from it
-- There is one in the hayloft of the farm barn and one in a hidden grove deep in
-- the woods of Frostbite Hollow, linked to each other, and one in the Elysian Fields
-- linked to one beside the Underworld Gate pool.
-- A portal with an Enabled attribute of false is dark and can't be used (the
-- Underworld Gate's, until the gate is opened; see Underworld).
-- The screen flashes icy white while you travel, a whoosh plays and each portal
-- hums when you're near it. You can't go through while sitting on a vehicle.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local TAG = "Portal"
local THICKNESS = 1.8 -- how close to the disc (either side) your middle has to be
local COOLDOWN = 2 -- seconds before you can go through again
local FLASH_IN = 0.25
local FLASH_OUT = 0.7
local HUM_VOLUME = 0.35
local HUM_DISTANCE = 45

local HUM = "rbxassetid://9119390925" -- "Space Pod Exterior Constant Rizzy Buzz 4 (SFX)": an airy, ominous drone
local WHOOSH = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"

local player = Players.LocalPlayer

type Portal = { model: Model, surface: BasePart, hum: AudioPlayer }

local GLOW_PARTS = { Surface = true, Surface_Glow = true, Sparkle_Volume = true, Mist_Volume = true }

local portals: { [Model]: Portal } = {}
local busy = false
local readyAt = 0

---------------------------------------------------------------------------
-- Sound and the flash
---------------------------------------------------------------------------

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end

local output = AudioMix.Output("Effects")

local whoosh = Instance.new("AudioPlayer")
whoosh.Name = "PortalWhoosh"
whoosh.Asset = WHOOSH
whoosh.Volume = 0.8
whoosh.Parent = SoundService
connect(whoosh, output)

local gui = Instance.new("ScreenGui")
gui.Name = "PortalFlash"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(214, 236, 255)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Parent = gui

local function fade(to: number, time: number)
	local tween = TweenService:Create(flash, TweenInfo.new(time, Enum.EasingStyle.Quad), { BackgroundTransparency = to })
	tween:Play()
	return tween
end

---------------------------------------------------------------------------
-- Portals
---------------------------------------------------------------------------

local function addPortal(model: Instance)
	if not model:IsA("Model") or portals[model] then
		return
	end
	local surface = model:WaitForChild("Surface", 10)
	if not (surface and surface:IsA("BasePart")) or not model.Parent then
		return
	end

	-- a low hum from the swirling surface
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "PortalHum"
	emitter:SetDistanceAttenuation({ [0] = 1, [HUM_DISTANCE * 0.3] = 0.6, [HUM_DISTANCE] = 0 })
	emitter.Parent = surface
	local hum = Instance.new("AudioPlayer")
	hum.Name = "PortalHum"
	hum.Asset = HUM
	hum.Looping = true
	hum.Volume = HUM_VOLUME
	hum.PlaybackSpeed = 0.85
	hum.Parent = surface
	connect(hum, emitter)
	portals[model] = { model = model, surface = surface, hum = hum }

	-- dark and silent while switched off
	local function update()
		local enabled = model:GetAttribute("Enabled") ~= false
		for _, part in model:GetChildren() do
			if GLOW_PARTS[part.Name] and part:IsA("BasePart") then
				part.LocalTransparencyModifier = if enabled then 0 else 1
				for _, effect in part:GetDescendants() do
					if effect:IsA("ParticleEmitter") or effect:IsA("Light") or effect:IsA("Sparkles") then
						effect.Enabled = enabled
					end
				end
			end
		end
		if enabled then
			hum:Play()
		else
			hum:Stop()
		end
	end
	model:GetAttributeChangedSignal("Enabled"):Connect(update)
	update()
end

local function removePortal(model: Instance)
	portals[model :: Model] = nil
end

local function findPortal(id: string): Model?
	for model in portals do
		if model:GetAttribute("PortalId") == id then
			return model
		end
	end
	return nil
end

local function travel(from: Model, character: Model, root: BasePart, humanoid: Humanoid)
	local target = findPortal(from:GetAttribute("LinksTo"))
	local exit = target and target:FindFirstChild("Exit", true)
	if not (exit and exit:IsA("Attachment")) then
		return
	end
	busy = true
	whoosh.TimePosition = 0
	whoosh:Play()
	fade(0, FLASH_IN).Completed:Wait()

	-- load the far end before arriving (streaming also pauses until it's ready)
	pcall(function()
		player:RequestStreamAroundAsync(exit.WorldPosition, 4)
	end)
	if character.Parent and humanoid.Health > 0 then
		local standHeight = humanoid.HipHeight + root.Size.Y / 2
		character:PivotTo(exit.WorldCFrame + Vector3.new(0, standHeight + 0.2, 0))
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end

	task.wait(0.15)
	fade(1, FLASH_OUT)
	readyAt = os.clock() + COOLDOWN
	busy = false
end

RunService.Heartbeat:Connect(function()
	if busy or os.clock() < readyAt then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) or humanoid.Health <= 0 or humanoid.SeatPart then
		return
	end
	for model, portal in portals do
		if model:GetAttribute("Enabled") == false then
			continue
		end
		-- the Surface cylinder's X axis points through the ring
		local surface = portal.surface
		local here = surface.CFrame:PointToObjectSpace(root.Position)
		local radius = surface.Size.Y / 2 - 0.3
		if math.abs(here.X) < THICKNESS and here.Y * here.Y + here.Z * here.Z < radius * radius then
			task.spawn(travel, model, character :: Model, root :: BasePart, humanoid)
			return
		end
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
	task.spawn(addPortal, model)
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removePortal)
for _, model in CollectionService:GetTagged(TAG) do
	task.spawn(addPortal, model)
end
