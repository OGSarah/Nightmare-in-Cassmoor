-- MoatGators (client): brings the moat's alligators to life (see MoatGators.luau,
-- which moves them). For each model tagged "MoatGator" near the camera it turns
-- the skinned alligator's bones every frame (Bone.Transform, which only this
-- client sees):
--   * the tail swishes side to side: lazily when it swims ("Swim"), harder
--     when it's after someone ("Stalk", "Attack"), barely at all asleep ("Doze");
--   * a snap (attribute SnapAt, the server's time it happened): the head comes
--     up and the jaws gape open, then SNAP shut;
--   * their eyes shine orange in the dark (the "Eyeshine" BillboardGuis on
--     attachments under the head bone): on at night (once the black book is
--     found, NightmareStarted, or whenever the clock says night; the castle's
--     stormy sky keeps its clock at dusk), off by day and while they're asleep
--     ("Doze").
-- The bone axes are worked out once from the rest pose, relative to the model's
-- Root (which faces the snout), so "up" and "right" are the alligator's own.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local NEAR = 220 -- only animate alligators this close to the camera
local TAIL = { "BN_Tail_01", "BN_Tail_02", "BN_Tail_03", "BN_Tail_04", "BN_Tail_05" }
local SWISH = { -- [mood] = { degrees, swishes a second }
	Swim = { 9, 0.35 },
	Stalk = { 14, 0.6 },
	Attack = { 22, 1.1 },
	Doze = { 3, 0.12 },
}
local SNAP_TIME = 0.9
local HEAD_UP = math.rad(12) -- each of the neck and the head
local JAW_OPEN = math.rad(-38)

type Joint = { bone: Bone, up: Vector3, right: Vector3 }
type Gator = {
	model: Model,
	root: BasePart,
	tail: { Joint },
	neck: Joint?,
	head: Joint?,
	jaw: Joint?,
	eyes: { BillboardGui },
	phase: number,
	swish: number, -- smoothed swish strength (degrees)
	speed: number, -- smoothed swish rate
}

local gators: { [Model]: Gator } = {}

local function joint(root: BasePart, body: Instance, name: string): Joint?
	local bone = body:FindFirstChild(name, true)
	if not (bone and bone:IsA("Bone")) then
		return nil
	end
	bone.Transform = CFrame.identity
	-- the alligator's own up and right, in the bone's space
	local relative = root.CFrame:ToObjectSpace(bone.WorldCFrame)
	return {
		bone = bone,
		up = relative:VectorToObjectSpace(Vector3.yAxis),
		right = relative:VectorToObjectSpace(Vector3.xAxis),
	}
end

local function track(model: Instance)
	if not model:IsA("Model") or gators[model] then
		return
	end
	local root = model.PrimaryPart or model:WaitForChild("Root", 10)
	local body = model:WaitForChild("Body", 10)
	if not (root and root:IsA("BasePart") and body) then
		return
	end
	local gator: Gator = {
		model = model,
		root = root,
		tail = {},
		neck = joint(root, body, "Bip01-Neck"),
		head = joint(root, body, "Bip01-Head"),
		jaw = joint(root, body, "BN_Jaw"),
		eyes = {},
		phase = math.random() * 10,
		swish = 9,
		speed = 0.35,
	}
	for _, name in TAIL do
		local tailJoint = joint(root, body, name)
		if tailJoint then
			table.insert(gator.tail, tailJoint)
		end
	end
	for _, gui in body:GetDescendants() do
		if gui:IsA("BillboardGui") and gui.Name == "Eyeshine" then
			table.insert(gator.eyes, gui)
		end
	end
	gators[model] = gator
end

local function isNight(): boolean
	if workspace:GetAttribute("ChristmasMorning") then
		return false
	end
	local hour = Lighting.ClockTime
	return workspace:GetAttribute("NightmareStarted") == true or hour < 6.5 or hour > 17.5
end

local function untrack(model: Instance)
	gators[model :: Model] = nil
end

-- 0..1: how far the jaws are open, t seconds into a snap
local function gape(t: number): number
	if t < 0 or t > SNAP_TIME then
		return 0
	elseif t < 0.25 then
		return math.sin(t / 0.25 * math.pi / 2) -- open up
	elseif t < 0.55 then
		return 1 -- hold, mouth wide
	elseif t < 0.62 then
		return 1 - (t - 0.55) / 0.07 -- SNAP
	end
	return 0
end

local function turn(j: Joint?, axis: "up" | "right", angle: number)
	if j then
		j.bone.Transform = CFrame.fromAxisAngle(j[axis], angle)
	end
end

CollectionService:GetInstanceAddedSignal("MoatGator"):Connect(function(model)
	task.spawn(track, model)
end)
CollectionService:GetInstanceRemovedSignal("MoatGator"):Connect(untrack)
for _, model in CollectionService:GetTagged("MoatGator") do
	task.spawn(track, model)
end

-- eyeshine: at night, while awake
local eyeTimer = 0
local function updateEyes(dt: number)
	eyeTimer -= dt
	if eyeTimer > 0 then
		return
	end
	eyeTimer = 1
	local night = isNight()
	for model, gator in gators do
		local shine = night and model:GetAttribute("Mood") ~= "Doze"
		for _, gui in gator.eyes do
			gui.Enabled = shine
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	updateEyes(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local serverNow = workspace:GetServerTimeNow()
	for model, gator in gators do
		if not model.Parent then
			gators[model] = nil
			continue
		end
		if (gator.root.Position - eye).Magnitude > NEAR then
			continue
		end

		-- tail: a wave running down it, stronger towards the tip
		local swish = SWISH[model:GetAttribute("Mood") :: string] or SWISH.Swim
		local blend = math.min(1, dt * 2)
		gator.swish += (swish[1] - gator.swish) * blend
		gator.speed += (swish[2] - gator.speed) * blend
		gator.phase += dt * gator.speed * math.pi * 2
		for index, tailJoint in gator.tail do
			local wave = math.sin(gator.phase - index * 0.75)
			turn(tailJoint, "up", math.rad(gator.swish) * wave * (0.5 + index * 0.15))
		end

		-- the snap
		local snapAt = model:GetAttribute("SnapAt")
		local open = if typeof(snapAt) == "number" then gape(serverNow - snapAt) else 0
		turn(gator.neck, "right", HEAD_UP * open)
		turn(gator.head, "right", HEAD_UP * open)
		turn(gator.jaw, "right", JAW_OPEN * open)
	end
end)
