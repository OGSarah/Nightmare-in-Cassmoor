-- ElfGhosts: the ghosts of Santa's three elves, Jingle, Twinkle and Pip. The
-- black book turned them into evil spirits, and they haunt the streets of
-- Cassmoor at night until the ritual sets them free.
--
-- Each ghost is the elf itself, see-through and floating: a copy of the elf
-- from ServerStorage.North_Pole_Elves, very transparent, hovering above the
-- road with its feet off the ground and a faint mist trailing under it.
--
-- They appear in puffs of dark smoke once the nightmare has started (workspace
-- attribute NightmareStarted) and float along loops of the town's roads
-- (Patrols.Elves). You hear them coming: a high, giggling whisper that gets
-- louder the faster they go.
--
-- When one sees a player within NOTICE studs it stops, giggles, a red glow
-- flares round its head and it taunts you (the warning), then swoops straight at you. A swoop
-- only turns a little, so you can dodge it, and it stops short of anything in
-- the way, so walls, fences and houses keep you safe. A ghost that reaches you
-- catches you (EnemyAI.Catch: you respawn at your last checkpoint, keeping
-- your items). After a swoop it hangs still for a moment, then drifts back to
-- its road, straight through anything in the way.
--
-- They can't catch anyone riding a snowmobile or carrying the Pillow.
--
-- When the ritual is done (RitualDone) they're good again: each ghost sinks to
-- the ground in gold sparkles and turns solid, the elf it always was, says
-- they're free in a speech bubble, and pops home in a burst of sparkles.
-- NorthPole then brings them in through the Santa's Village gate.
--
-- Every part of a ghost is anchored, and the whole elf is moved each Heartbeat
-- with BulkMoveTo. The ghosts are tagged "ElfSpirit" so Spirits.client fades
-- them in as you get near; the tag comes off when they turn solid. Everything
-- lives in Workspace.Enemies.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Catch = require(ServerScriptService.EnemyAI.Catch)
local Patrols = require(ServerScriptService.EnemyAI.Patrols)
local Story = require(ServerScriptService.Story)

local ElfGhosts = {}

local DRIFT_SPEED = 12 -- studs a second along the road
local SWOOP_SPEED = 32
local NOTICE = 55 -- how far a ghost can see you
local WARN_TIME = 0.9 -- the giggle before a swoop
local SWOOP_TIME = 2.4
local SWOOP_TURN = math.rad(55) -- how far a swoop can turn a second
local DRIFT_TURN = math.rad(240)
local CATCH_RANGE = 5
local REST_TIME = 2.5
local LOOK_EVERY = 0.25
local ARRIVE = 3
local FLOAT = 1.6 -- how far the ghost's feet float above the ground
local GHOST_SEEN = 0.22 -- how much of each part shows (0 is invisible, 1 is solid)
local TAUNT_EVERY = 20 -- seconds between taunts to the same player
local SOLID_TIME = 6 -- seconds the freed elves stand in town before going home

local GHOST_GROUP = "ElfGhosts" -- collides with nothing, so nobody bumps into a ghost

local WHISPER = "rbxassetid://9125440141"
local GIGGLE = "rbxassetid://9113784466" -- "Child Giggle 1 (SFX)", Pro Sound Effects
local GHOST_COLOR = Color3.fromRGB(190, 255, 215)
local GLOW_COLOR = Color3.fromRGB(255, 30, 30)
local GOLD = Color3.fromRGB(255, 220, 110)

local TAUNTS = {
	"Hee hee hee! Come and play with us!",
	"You're on the Naughty List now!",
	"No presents for you! Hee hee!",
	"We'll never go home... and neither will you!",
	"Santa doesn't need you. Santa needs US!",
}

local FREED_LINES = {
	"I'm me again! We're free!",
	"Thank you, thank you! Now we can go home!",
	"Off home to the North Pole! Mrs. Claus will be so worried!",
}

type Ghost = {
	name: string,
	model: Model,
	parts: { BasePart },
	offsets: { CFrame }, -- each part relative to the pivot
	solid: { [Instance]: number }, -- each part's and decal's own transparency
	feet: number, -- how far the pivot is above the feet
	route: { Vector3 },
	routeIndex: number,
	position: Vector3, -- the ground under it
	heading: Vector3, -- flat, unit
	state: string, -- Drift, Warn, Swoop, Rest, Return, Freed
	stateEnds: number,
	target: Player?,
	nextLook: number,
	speed: number,
	whisper: AudioPlayer,
	eyeGlow: PointLight,
	pivot: CFrame,
	phase: number,
}

local ghosts: { Ghost } = {}
local lastTaunt: { [Player]: number } = {}
local folder: Folder
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true

local FLAT = Vector3.new(1, 0, 1)

local function updateFilters()
	-- the ghosts themselves too: their Humanoid turns collisions back on for
	-- some body parts, which the ground check would otherwise land on
	local characters: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	-- and the buddy (the other boy, following a solo player)
	local buddyFolder = workspace:FindFirstChild("Buddy")
	if buddyFolder then
		table.insert(characters, buddyFolder)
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

local function giggle(ghost: Ghost)
	local root = ghost.model.PrimaryPart :: BasePart
	local audioEmitter = root:FindFirstChild("GiggleEmitter") :: AudioEmitter
	local audio = audioPlayer(root, audioEmitter, GIGGLE, 1.3, false)
	audio.PlaybackSpeed = 1.05 + math.random() * 0.25
	audio:Play()
	task.delay(6, audio.Destroy, audio)
end

-- A burst of particles (dark smoke or gold sparkles) at a spot.
local function burst(position: Vector3, gold: boolean)
	local holder = Instance.new("Part")
	holder.Name = if gold then "ElfSparkles" else "ElfGhostSmoke"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(6, 6, 6)
	holder.Position = position
	local particles = Instance.new("ParticleEmitter")
	if gold then
		particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		particles.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 255, 255))
		particles.LightEmission = 1
		particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		particles.Speed = NumberRange.new(3, 9)
		particles.Acceleration = Vector3.new(0, 4, 0)
	else
		particles.Texture = "rbxasset://textures/particles/smoke_main.dds"
		particles.Color = ColorSequence.new(Color3.fromRGB(40, 70, 55), Color3.fromRGB(5, 10, 8))
		particles.LightEmission = 0.1
		particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) })
		particles.Speed = NumberRange.new(3, 8)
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
	light.Color = if gold then GOLD else GHOST_COLOR
	light.Range = 16
	light.Brightness = 3
	light.Parent = holder
	holder.Parent = folder
	particles:Emit(50)
	task.delay(0.4, function()
		light.Enabled = false
	end)
	task.delay(3, holder.Destroy, holder)
end

-- Is this player somewhere the ghost can see them?
local function canSee(ghost: Ghost, root: BasePart): boolean
	local eye = ghost.position + Vector3.new(0, 5, 0)
	local toward = root.Position - eye
	if (toward * FLAT).Magnitude > NOTICE then
		return false
	end
	local result = workspace:Raycast(eye, toward, groundParams)
	return result == nil or result.Instance:IsDescendantOf(root.Parent :: Instance)
end

-- The nearest catchable player it can see, if any.
local function lookAround(ghost: Ghost): Player?
	local best, bestDistance = nil, math.huge
	for _, candidate in Players:GetPlayers() do
		if Catch.CanCatch(candidate) then
			local root = Catch.Root(candidate) :: BasePart
			local distance = ((root.Position - ghost.position) * FLAT).Magnitude
			if distance < bestDistance and canSee(ghost, root) then
				best, bestDistance = candidate, distance
			end
		end
	end
	return best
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
local function blockedAhead(ghost: Ghost, distance: number): boolean
	local from = ghost.position + Vector3.new(0, 3, 0)
	local result = workspace:Raycast(from, ghost.heading * (distance + 3), groundParams)
	return result ~= nil and result.Normal.Y < 0.6
end

local function setState(ghost: Ghost, state: string, seconds: number?)
	ghost.state = state
	ghost.stateEnds = os.clock() + (seconds or 0)
	ghost.model:SetAttribute("State", state)
end

local function place(ghost: Ghost, dt: number)
	local y = groundY(ghost.position)
	ghost.position = Vector3.new(ghost.position.X, y, ghost.position.Z)
	ghost.phase += dt
	local bob = math.sin(ghost.phase * 2.2) * 0.4
	local sway = math.sin(ghost.phase * 1.3) * 0.08
	-- leans into a swoop
	local lean = -math.min(ghost.speed / SWOOP_SPEED, 1) * math.rad(25)
	local middle = ghost.position + Vector3.new(0, ghost.feet + FLOAT + bob, 0)
	local pivot = CFrame.lookAt(middle, middle + ghost.heading) * CFrame.Angles(lean, 0, sway)
	ghost.pivot = pivot
	local frames = table.create(#ghost.parts)
	for i, offset in ghost.offsets do
		frames[i] = pivot * offset
	end
	workspace:BulkMoveTo(ghost.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- the whisper: louder and quicker with speed
	local pace = ghost.speed / DRIFT_SPEED
	ghost.whisper.Volume = 0.5 + math.clamp(pace, 0, 2.6) * 0.45
	ghost.whisper.PlaybackSpeed = 1.3 + math.clamp(pace, 0, 2.6) * 0.12
end

local function moveTowards(ghost: Ghost, goal: Vector3, speed: number, dt: number): number
	local toward = (goal - ghost.position) * FLAT
	ghost.heading = turnTowards(ghost.heading, toward, DRIFT_TURN * dt)
	local stride = math.min(speed * dt, toward.Magnitude)
	ghost.position += ghost.heading * stride
	ghost.speed = stride / dt
	return toward.Magnitude
end

local function flare(ghost: Ghost, on: boolean)
	-- Spirits.client fades the light with the ghost, from this brightness
	ghost.eyeGlow:SetAttribute("Brightness", if on then 6 else 2)
	ghost.eyeGlow.Range = if on then 14 else 7
end

local function taunt(player: Player, now: number)
	if now < (lastTaunt[player] or 0) then
		return
	end
	lastTaunt[player] = now + TAUNT_EVERY
	Story.Caption(player, TAUNTS[math.random(#TAUNTS)], 3.5, GHOST_COLOR)
end

local function step(ghost: Ghost, now: number, dt: number)
	local state = ghost.state
	if state == "Drift" then
		local goal = ghost.route[ghost.routeIndex]
		if moveTowards(ghost, goal, DRIFT_SPEED, dt) < ARRIVE then
			ghost.routeIndex = ghost.routeIndex % #ghost.route + 1
		end
		if now >= ghost.nextLook then
			ghost.nextLook = now + LOOK_EVERY
			local target = lookAround(ghost)
			if target then
				ghost.target = target
				setState(ghost, "Warn", WARN_TIME)
				flare(ghost, true)
				giggle(ghost)
				taunt(target, now)
			end
		end
	elseif state == "Warn" then
		ghost.speed = 0
		local root = ghost.target and Catch.Root(ghost.target)
		if root then
			ghost.heading = turnTowards(ghost.heading, root.Position - ghost.position, math.rad(400) * dt)
		end
		if now >= ghost.stateEnds then
			if root and Catch.CanCatch(ghost.target :: Player) then
				setState(ghost, "Swoop", SWOOP_TIME)
			else
				flare(ghost, false)
				setState(ghost, "Return")
			end
		end
	elseif state == "Swoop" then
		local target = ghost.target
		local root = target and Catch.Root(target)
		if root then
			ghost.heading = turnTowards(ghost.heading, root.Position - ghost.position, SWOOP_TURN * dt)
		end
		local stride = SWOOP_SPEED * dt
		if blockedAhead(ghost, stride) then
			ghost.speed = 0
			flare(ghost, false)
			setState(ghost, "Rest", REST_TIME)
			return
		end
		ghost.position += ghost.heading * stride
		ghost.speed = SWOOP_SPEED
		-- anyone it swoops into is caught, not only the one it went for
		for _, other in Players:GetPlayers() do
			local otherRoot = Catch.Root(other)
			if otherRoot then
				local offset = otherRoot.Position - (ghost.position + Vector3.new(0, 3, 0))
				if (offset * FLAT).Magnitude < CATCH_RANGE and math.abs(offset.Y) < 6 then
					if Catch.Player(other, ghost.name .. "'s ghost") then
						giggle(ghost)
						flare(ghost, false)
						setState(ghost, "Rest", REST_TIME)
						return
					end
				end
			end
		end
		if now >= ghost.stateEnds or not root then
			flare(ghost, false)
			setState(ghost, "Rest", REST_TIME)
		end
	elseif state == "Rest" then
		ghost.speed = math.max(ghost.speed - 60 * dt, 0)
		ghost.position += ghost.heading * ghost.speed * dt
		if now >= ghost.stateEnds then
			ghost.target = nil
			ghost.routeIndex = Patrols.Nearest(ghost.route, ghost.position)
			setState(ghost, "Return")
		end
	elseif state == "Return" then
		-- a ghost: it drifts straight back to its road, through walls and all
		if moveTowards(ghost, ghost.route[ghost.routeIndex], DRIFT_SPEED, dt) < ARRIVE then
			setState(ghost, "Drift")
		end
		ghost.nextLook = now + 1.5 -- a moment's grace before it looks again
	end
end

-- Turns a copy of an elf into its ghost: everything anchored and untouchable,
-- very see-through, a red glow round its head and mist trailing under it.
-- Returns its parts, their offsets from the pivot, their own transparency and
-- the red glow.
local function makeGhost(model: Model): ({ BasePart }, { CFrame }, { [Instance]: number }, PointLight)
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag) -- not one of NorthPole's elves
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local pivot = model:GetPivot()
	local parts, offsets, solid = {}, {}, {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
			item.CollisionGroup = GHOST_GROUP
			solid[item] = item.Transparency
			item.Transparency = 1 - (1 - item.Transparency) * GHOST_SEEN
			table.insert(parts, item)
			table.insert(offsets, pivot:ToObjectSpace(item.CFrame))
		elseif item:IsA("Decal") then
			solid[item] = item.Transparency
			item.Transparency = 1 - (1 - item.Transparency) * GHOST_SEEN
		end
	end
	local head = (model:FindFirstChild("Head") or model.PrimaryPart) :: BasePart
	local glow = Instance.new("PointLight")
	glow.Name = "EyeGlow"
	glow.Color = GLOW_COLOR
	glow.Brightness = 2
	glow:SetAttribute("Brightness", 2)
	glow.Range = 7
	glow.Parent = head
	local root = model.PrimaryPart :: BasePart
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "Mist"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(GHOST_COLOR)
	mist.LightEmission = 0.4
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(1, 1.6)
	mist.Rate = 8
	mist.Speed = NumberRange.new(0.3, 1)
	mist.Acceleration = Vector3.new(0, -1, 0)
	mist.EmissionDirection = Enum.NormalId.Bottom
	mist.Parent = root
	return parts, offsets, solid, glow
end

local function spawnOne(entry: { name: string, route: { Vector3 } }, slot: number)
	local storage = ServerStorage:FindFirstChild("North_Pole_Elves")
	local template = storage and storage:FindFirstChild(entry.name)
	if not (template and template:IsA("Model") and template.PrimaryPart) then
		warn("[ElfGhosts] ServerStorage.North_Pole_Elves." .. entry.name .. " is missing")
		return
	end
	local model = template:Clone()
	model.Name = entry.name .. "_Ghost"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local boxFrame, boxSize = model:GetBoundingBox()
	local feet = model:GetPivot().Position.Y - (boxFrame.Position.Y - boxSize.Y / 2)
	local parts, offsets, solid, glow = makeGhost(model)
	model:SetAttribute("Elf", entry.name)
	CollectionService:AddTag(model, "ElfSpirit")
	local root = model.PrimaryPart :: BasePart
	local index = math.clamp(math.floor(#entry.route * (slot - 1) / 3) + 1, 1, #entry.route)
	local start = entry.route[index]
	local nextPoint = entry.route[index % #entry.route + 1]
	local heading = ((nextPoint - start) * FLAT)
	heading = if heading.Magnitude > 0.01 then heading.Unit else Vector3.new(0, 0, -1)

	local whisperEmitter = emitter(root, 40, 110)
	whisperEmitter.Name = "WhisperEmitter"
	local giggleEmitter = emitter(root, 30, 80)
	giggleEmitter.Name = "GiggleEmitter"
	local whisper = audioPlayer(root, whisperEmitter, WHISPER, 0.5, true)
	whisper.Name = "Whisper"
	whisper.TimePosition = math.random() * 15

	local ghost: Ghost = {
		name = entry.name,
		model = model,
		parts = parts,
		offsets = offsets,
		solid = solid,
		feet = feet,
		route = entry.route,
		routeIndex = index % #entry.route + 1,
		position = start,
		heading = heading,
		state = "Drift",
		stateEnds = 0,
		target = nil,
		nextLook = os.clock() + 3,
		speed = 0,
		whisper = whisper,
		eyeGlow = glow,
		pivot = model:GetPivot(),
		phase = math.random() * 6,
	}
	model:SetAttribute("State", "Drift")
	place(ghost, 1 / 60)
	burst(start + Vector3.new(0, 4, 0), false)
	model.Parent = folder
	whisper:Play()
	table.insert(ghosts, ghost)
end

-- A speech bubble over a freed elf's head.
local function speak(head: BasePart, text: string)
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "SpeechBubble"
	bubble.Size = UDim2.fromOffset(240, 60)
	bubble.StudsOffset = Vector3.new(0, 2.6, 0)
	bubble.MaxDistance = 80
	bubble.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.new(1, 1, 1)
	label.BackgroundTransparency = 0.1
	label.TextColor3 = Color3.fromRGB(30, 30, 40)
	label.Font = Enum.Font.GothamMedium
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = label
	label.Parent = bubble
	bubble.Parent = head
end

-- The ghost sinks to the ground and turns solid: the elf it always was.
local function free(ghost: Ghost, index: number)
	setState(ghost, "Freed")
	ghost.speed = 0
	ghost.whisper:Stop()
	ghost.eyeGlow:Destroy()
	local root = ghost.model.PrimaryPart :: BasePart
	local mist = root:FindFirstChild("Mist")
	if mist then
		mist:Destroy()
	end
	-- Spirits.client lets go of it, so it shows fully from anywhere
	CollectionService:RemoveTag(ghost.model, "ElfSpirit")
	burst(ghost.position + Vector3.new(0, 2.5, 0), true)

	local SETTLE = 1.5
	local turnSolid = TweenInfo.new(SETTLE, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	for item, transparency in ghost.solid do
		TweenService:Create(item :: any, turnSolid, { Transparency = transparency }):Play()
	end
	-- sink gently down onto the ground, standing upright
	local from = ghost.pivot
	local stand = ghost.position + Vector3.new(0, ghost.feet, 0)
	local to = CFrame.lookAt(stand, stand + ghost.heading)
	local started = os.clock()
	local settling
	settling = RunService.Heartbeat:Connect(function()
		local t = math.min((os.clock() - started) / SETTLE, 1)
		local eased = 1 - (1 - t) * (1 - t)
		local pivot = from:Lerp(to, eased)
		local frames = table.create(#ghost.parts)
		for i, offset in ghost.offsets do
			frames[i] = pivot * offset
		end
		workspace:BulkMoveTo(ghost.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		if t >= 1 then
			settling:Disconnect()
		end
	end)

	task.delay(SETTLE, function()
		local head = ghost.model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			speak(head, FREED_LINES[(index - 1) % #FREED_LINES + 1])
		end
		task.delay(SOLID_TIME, function()
			burst(ghost.position + Vector3.new(0, 2.5, 0), true)
			ghost.model:Destroy()
		end)
	end)
end

local function freeAll()
	for index, ghost in ghosts do
		free(ghost, index)
	end
	table.clear(ghosts)
	Story.Notice(nil, "The elves' ghosts have turned back into elves! They're on their way home.")
end

function ElfGhosts.Init()
	folder = workspace:FindFirstChild("Enemies") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Enemies"
		folder.Parent = workspace
	end

	if not PhysicsService:IsCollisionGroupRegistered(GHOST_GROUP) then
		PhysicsService:RegisterCollisionGroup(GHOST_GROUP)
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(GHOST_GROUP, group.name, false)
	end

	Players.PlayerAdded:Connect(function(newPlayer)
		newPlayer.CharacterAdded:Connect(updateFilters)
	end)
	for _, existing in Players:GetPlayers() do
		existing.CharacterAdded:Connect(updateFilters)
	end
	Players.PlayerRemoving:Connect(function(leaving)
		lastTaunt[leaving] = nil
		task.defer(updateFilters)
	end)
	updateFilters()

	task.spawn(function()
		while not workspace:GetAttribute("NightmareStarted") do
			workspace:GetAttributeChangedSignal("NightmareStarted"):Wait()
		end
		if workspace:GetAttribute("RitualDone") then
			return -- already free and at home
		end
		for slot, entry in Patrols.Elves do
			spawnOne(entry, slot)
			task.wait(0.4)
		end

		local heartbeat
		local hidden = false
		heartbeat = RunService.Heartbeat:Connect(function(dt)
			if workspace:GetAttribute("RitualDone") then
				heartbeat:Disconnect()
				freeAll()
				return
			end
			-- they keep out of sight while the Christmas lights sleigh ride is out (SleighRide.luau)
			local touring = workspace:GetAttribute("SleighTour") == true
			if touring ~= hidden then
				hidden = touring
				for _, ghost in ghosts do
					burst(ghost.position + Vector3.new(0, ghost.feet, 0), false)
					ghost.target = nil
					ghost.model.Parent = if touring then nil else folder
				end
			end
			if hidden then
				return
			end
			dt = math.min(dt, 0.1)
			local now = os.clock()
			for _, ghost in ghosts do
				step(ghost, now, dt)
				place(ghost, dt)
			end
		end)
	end)
end

return ElfGhosts
