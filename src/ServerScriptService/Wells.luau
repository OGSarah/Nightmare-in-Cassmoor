-- Wells: the wells in the Main House backyard and behind the farmhouse.
-- A well is a Model tagged "Well" (built in Studio) with:
--   Crank: a Model holding the "Axle" (a cylinder along the well's X axis), the
--     rope drum and the crank handle, which all turn together
--   Bucket: a Model that hangs from the rope, with a "Bucket_Water" part that
--     shows when the bucket comes up full
--   Rope: the part between the drum and the bucket's handle
--   WaterY attribute: how high above the well's base the bucket's bottom stops
-- Pressing "Draw Water" (E) winds the bucket down into the well with a creak,
-- it splashes in, and is wound back up full. It empties again after a while.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Wells = {}

local TAG = "Well"
local LOWER_TIME = 2.4
local RAISE_TIME = 2.8
local SOAK_TIME = 0.9 -- seconds the bucket sits in the water
local FULL_FOR = 6 -- seconds the bucket stays full at the top
local PROMPT_DISTANCE = 8
local DRUM_RADIUS = 0.6 -- the rope winds round a drum this thick, so it turns this fast

local CREAK = "rbxassetid://9120829478" -- "Wood Creak 1 (SFX)": a rickety wooden creak
local SPLASH = "rbxassetid://9117942473" -- "Puddle Impact Big Puddle Splash 20 (SFX)"

type Piece = { part: BasePart, rest: CFrame }

local function pieces(model: Instance): { Piece }
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(list, { part = part, rest = part.CFrame })
		end
	end
	return list
end

local function sound(parent: BasePart, asset: string, volume: number, looping: boolean): AudioPlayer
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [10] = 0.7, [25] = 0.3, [45] = 0 })
	emitter.Parent = parent
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Volume = volume
	player.Looping = looping
	player.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = player
	return player
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function addWell(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local crank = model:FindFirstChild("Crank")
	local bucket = model:FindFirstChild("Bucket")
	local rope = model:FindFirstChild("Rope")
	local axle = crank and crank:FindFirstChild("Axle")
	local water = bucket and bucket:FindFirstChild("Bucket_Water")
	if not (crank and bucket and axle and axle:IsA("BasePart") and rope and rope:IsA("BasePart")) then
		warn("[Wells] " .. model:GetFullName() .. " is missing its Crank, Axle, Bucket or Rope")
		return
	end

	local crankPieces = pieces(crank)
	local bucketPieces = pieces(bucket)
	local ropeRest = rope.CFrame
	local ropeLength = rope.Size.Y
	local axleCenter = axle.Position
	local axis = axle.CFrame.RightVector -- the cylinder's length

	local bottom = math.huge
	for _, piece in bucketPieces do
		bottom = math.min(bottom, piece.part.Position.Y - piece.part.Size.Y / 2)
	end
	-- the well's base is the bottom of its bounding box (the ground)
	local boxCFrame, boxSize = model:GetBoundingBox()
	local ground = boxCFrame.Position.Y - boxSize.Y / 2
	local drop = math.max(bottom - (ground + (model:GetAttribute("WaterY") or 0.7)), 0.5)

	local creak = sound(axle, CREAK, 0.6, true)
	local splash = sound(axle, SPLASH, 0.9, false)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "WellPrompt"
	prompt.ActionText = "Draw Water"
	prompt.ObjectText = "Well"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = axle

	-- puts the bucket `depth` studs down the well, the crank turned to match
	local function pose(depth: number)
		local turn = CFrame.new(axleCenter) * CFrame.fromAxisAngle(axis, -depth / DRUM_RADIUS) * CFrame.new(-axleCenter)
		local parts, cframes = {}, {}
		for _, piece in crankPieces do
			table.insert(parts, piece.part)
			table.insert(cframes, turn * piece.rest)
		end
		local down = Vector3.new(0, -depth, 0)
		for _, piece in bucketPieces do
			table.insert(parts, piece.part)
			table.insert(cframes, piece.rest + down)
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		rope.Size = Vector3.new(rope.Size.X, ropeLength + depth, rope.Size.Z)
		rope.CFrame = ropeRest + down / 2
	end

	local function wind(from: number, to: number, seconds: number)
		local start = os.clock()
		creak:Play()
		while true do
			local t = (os.clock() - start) / seconds
			pose(from + (to - from) * smooth(t))
			if t >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		creak:Stop()
	end

	local busy = false
	prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if busy or not (root and root:IsA("BasePart")) then
			return
		end
		if (root.Position - axle.Position).Magnitude > PROMPT_DISTANCE + 4 then
			return
		end
		busy = true
		prompt.Enabled = false
		if water and water:IsA("BasePart") then
			water.Transparency = 1
		end
		wind(0, drop, LOWER_TIME)
		splash:Play()
		task.wait(SOAK_TIME)
		if water and water:IsA("BasePart") then
			water.Transparency = 0.2
		end
		wind(drop, 0, RAISE_TIME)
		prompt.Enabled = true
		busy = false
		task.delay(FULL_FOR, function()
			if not busy and water and water:IsA("BasePart") then
				water.Transparency = 1
			end
		end)
	end)
end

function Wells.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		task.spawn(addWell, model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addWell)
end

return Wells
