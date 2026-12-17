-- EvilReindeer: three shadow reindeer, the dark twins of Blitzen, Comet and
-- Cupid (black, with glowing red eyes), that run the streets of Cassmoor at
-- night.
--
-- They appear in puffs of smoke once the nightmare has started (workspace
-- attribute NightmareStarted) and trot loops of the town's roads
-- (Patrols.Reindeer). You hear them coming: their hooves thud on the snow,
-- louder and faster the quicker they go.
--
-- When one sees a player within NOTICE studs it stops, snorts and its eyes
-- flare (the warning), then dashes straight at them. A dash only turns a
-- little, so you can dodge it, and it stops short if anything is in the way, so
-- walls, fences and houses keep you safe. A reindeer that reaches you catches
-- you (EnemyAI.Catch: you respawn at your last checkpoint, keeping your items).
-- After a dash it gets its breath back, then trots back to its road.
--
-- They can't catch anyone riding a snowmobile or carrying the Pillow, and they
-- vanish in gold sparkles once Christmas is saved (ChristmasSaved).
--
-- The model is ServerStorage.Shadow_Reindeer_Template, built in Studio from a
-- barn reindeer: only Body is anchored and everything else is welded to it,
-- nothing collides or can be hit by raycasts, and its pivot is at the feet,
-- facing forward. The reindeer live in Workspace.Enemies.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Catch = require(ServerScriptService.EnemyAI.Catch)
local Patrols = require(ServerScriptService.EnemyAI.Patrols)

local EvilReindeer = {}

local TROT_SPEED = 13 -- studs a second along the road
local DASH_SPEED = 34
local NOTICE = 55 -- how far a reindeer can see you
local WARN_TIME = 0.9 -- the snort before a dash
local DASH_TIME = 2.4
local DASH_TURN = math.rad(55) -- how far a dash can turn a second
local TROT_TURN = math.rad(240)
local CATCH_RANGE = 5
local REST_TIME = 2.5
local RETURN_GIVE_UP = 12 -- seconds trying to walk back before it puffs back to the road
local LOOK_EVERY = 0.25
local ARRIVE = 3

local GALLOP = "rbxassetid://9114127078"
local SNORT = "rbxassetid://9113630536"
local CATCH_NAME = "A shadow reindeer"

type Reindeer = {
	name: string,
	model: Model,
	body: BasePart,
	offset: CFrame, -- Body relative to the pivot (at the feet)
	route: { Vector3 },
	routeIndex: number,
	position: Vector3, -- feet
	heading: Vector3, -- flat, unit
	state: string, -- Trot, Warn, Dash, Rest, Return
	stateEnds: number,
	target: Player?,
	nextLook: number,
	speed: number,
	gallop: AudioPlayer,
	eyeGlow: PointLight?,
	eyeBrightness: number,
	bob: number,
	stuck: number,
}

local herd: { Reindeer } = {}
local folder: Folder
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true
sightParams.IgnoreWater = true

local FLAT = Vector3.new(1, 0, 1)

local function updateFilters()
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = characters
end

local function groundY(position: Vector3): number
	local result = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -30, 0), groundParams)
	return if result then result.Position.Y else position.Y
end

local function emitter(part: BasePart, near: number, far: number): AudioEmitter
	local audioEmitter = Instance.new("AudioEmitter")
	audioEmitter:SetDistanceAttenuation({ [0] = 1, [near] = 0.5, [far] = 0 })
	audioEmitter.Parent = part
	return audioEmitter
end

local function audioPlayer(part: BasePart, target: AudioEmitter, asset: string, volume: number, looping: boolean): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.Looping = looping
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = target
	wire.Parent = audio
	return audio
end

local function snort(reindeer: Reindeer)
	local audioEmitter = reindeer.body:FindFirstChild("SnortEmitter") :: AudioEmitter
	local audio = audioPlayer(reindeer.body, audioEmitter, SNORT, 1.2, false)
	audio.PlaybackSpeed = 1.25 + math.random() * 0.2
	audio:Play()
	task.delay(6, audio.Destroy, audio)
end

-- A burst of particles (dark smoke or gold sparkles) at a spot.
local function burst(position: Vector3, gold: boolean)
	local holder = Instance.new("Part")
	holder.Name = if gold then "ReindeerSparkles" else "ReindeerSmoke"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(8, 8, 8)
	holder.Position = position
	local particles = Instance.new("ParticleEmitter")
	if gold then
		particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		particles.Color = ColorSequence.new(Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 255, 255))
		particles.LightEmission = 1
		particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		particles.Speed = NumberRange.new(3, 9)
		particles.Acceleration = Vector3.new(0, 4, 0)
	else
		particles.Texture = "rbxasset://textures/particles/smoke_main.dds"
		particles.Color = ColorSequence.new(Color3.fromRGB(60, 10, 15), Color3.fromRGB(5, 0, 5))
		particles.LightEmission = 0.1
		particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 7) })
		particles.Speed = NumberRange.new(3, 9)
		particles.Drag = 2
	end
	particles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	particles.Lifetime = NumberRange.new(1.2, 2)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Rotation = NumberRange.new(0, 360)
	particles.Shape = Enum.ParticleEmitterShape.Box
	particles.Rate = 0
	particles.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = if gold then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(200, 20, 20)
	light.Range = 18
	light.Brightness = 3
	light.Parent = holder
	holder.Parent = folder
	particles:Emit(60)
	task.delay(0.4, function()
		light.Enabled = false
	end)
	task.delay(3, holder.Destroy, holder)
end

-- Is this player somewhere the reindeer can see them?
local function canSee(reindeer: Reindeer, root: BasePart): boolean
	local eye = reindeer.position + Vector3.new(0, 6, 0)
	local toward = root.Position - eye
	if (toward * FLAT).Magnitude > NOTICE then
		return false
	end
	local result = workspace:Raycast(eye, toward, sightParams)
	return result == nil or result.Instance:IsDescendantOf(root.Parent :: Instance)
end

-- The nearest catchable player it can see, if any.
local function lookAround(reindeer: Reindeer): (Player?, BasePart?)
	local best, bestRoot, bestDistance = nil, nil, math.huge
	for _, candidate in Players:GetPlayers() do
		if Catch.CanCatch(candidate) then
			local root = Catch.Root(candidate) :: BasePart
			local distance = ((root.Position - reindeer.position) * FLAT).Magnitude
			if distance < bestDistance and canSee(reindeer, root) then
				best, bestRoot, bestDistance = candidate, root, distance
			end
		end
	end
	return best, bestRoot
end

-- Turns the heading toward a direction, by at most maxTurn radians.
local function turnTowards(heading: Vector3, toward: Vector3, maxTurn: number): Vector3
	local flat = toward * FLAT
	if flat.Magnitude < 0.01 then
		return heading
	end
	flat = flat.Unit
	local angle = math.acos(math.clamp(heading:Dot(flat), -1, 1))
	if angle <= maxTurn then
		return flat
	end
	local side = if heading:Cross(flat).Y > 0 then 1 else -1
	return (CFrame.Angles(0, side * maxTurn, 0) * heading).Unit
end

-- Is something solid in the way, just ahead?
local function blockedAhead(reindeer: Reindeer, distance: number): boolean
	local from = reindeer.position + Vector3.new(0, 3, 0)
	local result = workspace:Raycast(from, reindeer.heading * (distance + 3), groundParams)
	return result ~= nil and result.Normal.Y < 0.6
end

local function setState(reindeer: Reindeer, state: string, seconds: number?)
	reindeer.state = state
	reindeer.stateEnds = os.clock() + (seconds or 0)
	reindeer.model:SetAttribute("State", state)
end

local function place(reindeer: Reindeer, dt: number)
	local y = groundY(reindeer.position)
	reindeer.position = Vector3.new(reindeer.position.X, y, reindeer.position.Z)
	-- a gallop bob, bigger the faster it goes
	reindeer.bob += dt * (4 + reindeer.speed * 0.35)
	local lift = math.abs(math.sin(reindeer.bob)) * math.min(reindeer.speed / DASH_SPEED, 1) * 0.9
	local pitch = math.sin(reindeer.bob * 2) * math.min(reindeer.speed / DASH_SPEED, 1) * 0.06
	local pivot = CFrame.lookAt(reindeer.position, reindeer.position + reindeer.heading)
		* CFrame.new(0, lift, 0)
		* CFrame.Angles(pitch, 0, 0)
	reindeer.body.CFrame = pivot * reindeer.offset
	-- hooves: louder and quicker with speed
	local pace = reindeer.speed / TROT_SPEED
	reindeer.gallop.Volume = math.clamp(pace, 0, 2) * 0.9
	reindeer.gallop.PlaybackSpeed = 0.85 + math.clamp(pace, 0, 2.6) * 0.25
end

local function moveTowards(reindeer: Reindeer, goal: Vector3, speed: number, dt: number): number
	local toward = (goal - reindeer.position) * FLAT
	reindeer.heading = turnTowards(reindeer.heading, toward, TROT_TURN * dt)
	local step = math.min(speed * dt, toward.Magnitude)
	reindeer.position += reindeer.heading * step
	reindeer.speed = step / dt
	return toward.Magnitude
end

local function flare(reindeer: Reindeer, on: boolean)
	if reindeer.eyeGlow then
		reindeer.eyeGlow.Brightness = if on then reindeer.eyeBrightness * 3 else reindeer.eyeBrightness
		reindeer.eyeGlow.Range = if on then 18 else 10
	end
end

local function step(reindeer: Reindeer, now: number, dt: number)
	local state = reindeer.state
	if state == "Trot" then
		local goal = reindeer.route[reindeer.routeIndex]
		if moveTowards(reindeer, goal, TROT_SPEED, dt) < ARRIVE then
			reindeer.routeIndex = reindeer.routeIndex % #reindeer.route + 1
		end
		if now >= reindeer.nextLook then
			reindeer.nextLook = now + LOOK_EVERY
			local target = lookAround(reindeer)
			if target then
				reindeer.target = target
				setState(reindeer, "Warn", WARN_TIME)
				flare(reindeer, true)
				snort(reindeer)
			end
		end
	elseif state == "Warn" then
		reindeer.speed = 0
		local root = reindeer.target and Catch.Root(reindeer.target)
		if root then
			reindeer.heading = turnTowards(reindeer.heading, root.Position - reindeer.position, math.rad(400) * dt)
		end
		if now >= reindeer.stateEnds then
			if root and Catch.CanCatch(reindeer.target :: Player) then
				setState(reindeer, "Dash", DASH_TIME)
			else
				flare(reindeer, false)
				setState(reindeer, "Return")
				reindeer.stateEnds = now + RETURN_GIVE_UP
			end
		end
	elseif state == "Dash" then
		local target = reindeer.target
		local root = target and Catch.Root(target)
		if root then
			reindeer.heading = turnTowards(reindeer.heading, root.Position - reindeer.position, DASH_TURN * dt)
		end
		local stride = DASH_SPEED * dt
		if blockedAhead(reindeer, stride) then
			reindeer.speed = 0
			flare(reindeer, false)
			setState(reindeer, "Rest", REST_TIME)
			return
		end
		reindeer.position += reindeer.heading * stride
		reindeer.speed = DASH_SPEED
		-- anyone it runs into is caught, not only the one it went for
		for _, other in Players:GetPlayers() do
			local otherRoot = Catch.Root(other)
			if otherRoot then
				local offset = otherRoot.Position - (reindeer.position + Vector3.new(0, 3, 0))
				if (offset * FLAT).Magnitude < CATCH_RANGE and math.abs(offset.Y) < 6 then
					if Catch.Player(other, CATCH_NAME) then
						snort(reindeer)
						flare(reindeer, false)
						setState(reindeer, "Rest", REST_TIME)
						return
					end
				end
			end
		end
		if now >= reindeer.stateEnds or not root then
			flare(reindeer, false)
			setState(reindeer, "Rest", REST_TIME)
		end
	elseif state == "Rest" then
		reindeer.speed = math.max(reindeer.speed - 60 * dt, 0)
		reindeer.position += reindeer.heading * reindeer.speed * dt
		if now >= reindeer.stateEnds then
			reindeer.target = nil
			reindeer.routeIndex = Patrols.Nearest(reindeer.route, reindeer.position)
			setState(reindeer, "Return", RETURN_GIVE_UP)
		end
	elseif state == "Return" then
		local goal = reindeer.route[reindeer.routeIndex]
		if blockedAhead(reindeer, 1) then
			reindeer.stuck += dt
			reindeer.speed = 0
			reindeer.heading = turnTowards(reindeer.heading, goal - reindeer.position, TROT_TURN * dt)
		else
			reindeer.stuck = 0
		end
		if reindeer.stuck > 0.8 or now >= reindeer.stateEnds then
			-- can't get back on foot: vanish in smoke and reappear on the road
			burst(reindeer.position + Vector3.new(0, 4, 0), false)
			reindeer.position = goal
			reindeer.stuck = 0
			burst(goal + Vector3.new(0, 4, 0), false)
			setState(reindeer, "Trot")
		elseif reindeer.stuck == 0 and moveTowards(reindeer, goal, TROT_SPEED, dt) < ARRIVE then
			setState(reindeer, "Trot")
		end
		reindeer.nextLook = now + 1.5 -- a moment's grace before it looks again
	end
end

local function spawnOne(template: Model, entry: { name: string, route: { Vector3 } }, slot: number)
	local model = template:Clone()
	model.Name = "Shadow_" .. entry.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local body = model.PrimaryPart :: BasePart
	local index = math.clamp(math.floor(#entry.route * (slot - 1) / 3) + 1, 1, #entry.route)
	local start = entry.route[index]
	local nextPoint = entry.route[index % #entry.route + 1]
	local heading = ((nextPoint - start) * FLAT)
	heading = if heading.Magnitude > 0.01 then heading.Unit else Vector3.new(0, 0, -1)

	local hooves = emitter(body, 40, 110)
	hooves.Name = "HoofEmitter"
	local snortEmitter = emitter(body, 30, 80)
	snortEmitter.Name = "SnortEmitter"
	local gallop = audioPlayer(body, hooves, GALLOP, 0.9, true)
	gallop.Name = "Gallop"

	local head = model:FindFirstChild("Head")
	local eyeGlow = head and head:FindFirstChild("EyeGlow") :: PointLight?

	local reindeer: Reindeer = {
		name = entry.name,
		model = model,
		body = body,
		offset = model:GetPivot():ToObjectSpace(body.CFrame),
		route = entry.route,
		routeIndex = index % #entry.route + 1,
		position = start,
		heading = heading,
		state = "Trot",
		stateEnds = 0,
		target = nil,
		nextLook = os.clock() + 3,
		speed = 0,
		gallop = gallop,
		eyeGlow = eyeGlow,
		eyeBrightness = if eyeGlow then eyeGlow.Brightness else 1,
		bob = math.random() * 3,
		stuck = 0,
	}
	model:SetAttribute("State", "Trot")
	place(reindeer, 1 / 60)
	burst(start + Vector3.new(0, 4, 0), false)
	model.Parent = folder
	gallop:Play()
	table.insert(herd, reindeer)
end

local function vanishAll()
	for _, reindeer in herd do
		burst(reindeer.position + Vector3.new(0, 4, 0), true)
		reindeer.model:Destroy()
	end
	table.clear(herd)
end

function EvilReindeer.Init()
	local template = ServerStorage:FindFirstChild("Shadow_Reindeer_Template")
	if not template then
		warn("[EvilReindeer] ServerStorage.Shadow_Reindeer_Template is missing")
		return
	end
	folder = workspace:FindFirstChild("Enemies") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Enemies"
		folder.Parent = workspace
	end

	Players.PlayerAdded:Connect(function(newPlayer)
		newPlayer.CharacterAdded:Connect(updateFilters)
	end)
	for _, existing in Players:GetPlayers() do
		existing.CharacterAdded:Connect(updateFilters)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(updateFilters)
	end)
	updateFilters()

	task.spawn(function()
		while not workspace:GetAttribute("NightmareStarted") do
			workspace:GetAttributeChangedSignal("NightmareStarted"):Wait()
		end
		if workspace:GetAttribute("ChristmasSaved") then
			return
		end
		for slot, entry in Patrols.Reindeer do
			spawnOne(template :: Model, entry, slot)
			task.wait(0.4)
		end

		local heartbeat
		heartbeat = RunService.Heartbeat:Connect(function(dt)
			if workspace:GetAttribute("ChristmasSaved") then
				heartbeat:Disconnect()
				vanishAll()
				return
			end
			dt = math.min(dt, 0.1)
			local now = os.clock()
			for _, reindeer in herd do
				step(reindeer, now, dt)
				place(reindeer, dt)
			end
		end)
	end)
end

return EvilReindeer
