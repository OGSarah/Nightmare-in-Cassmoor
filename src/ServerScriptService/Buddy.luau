-- Buddy: in a 1-player game, the boy you didn't pick tags along with you.
-- When exactly one player has picked a boy and nobody has the other one, the
-- other boy appears beside them as an NPC (dressed by CharacterLooks, his name
-- over his head) in Workspace.Buddy, and follows them everywhere:
--   * he walks after you, running to catch up when you get ahead, and stops a
--     few steps behind you; he goes round walls and through doorways on a
--     PathfindingService path when he can't walk straight at you;
--   * if you walk into him he steps out of your way;
--   * if he's left far behind, stuck, or you've gone somewhere he can't walk
--     (a portal, a respawn at a checkpoint, the tree house), he pops up behind
--     you;
--   * while you ride a snowmobile, the bicycle or the canoe he waits out of
--     sight, and is back beside you when you get off;
--   * nothing can catch him (the enemies only hunt players).
-- When a second player picks the other boy, the buddy goes away (that player is
-- him now); if they leave again, he comes back.
-- The default R15 animations are played from here (the description's Animate
-- LocalScript can't run on an NPC).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterLooks = require(ReplicatedStorage.Modules.CharacterLooks)

local Buddy = {}

local THINK_EVERY = 0.15
local START_FOLLOWING = 9 -- starts walking once you're further than this
local STOP_AT = 5 -- ...and stops this close
local BEHIND = 4 -- where he aims for, behind you
local TOO_CLOSE = 2.6 -- closer than this and he steps out of your way
local RUN_AT = 18 -- further than this and he hurries
local HURRY = 1.3 -- times your walk speed when hurrying
local CATCH_UP = 70 -- further than this (or this high above/below) and he pops up behind you
local CATCH_UP_HEIGHT = 22
local STUCK_TIME = 2.5 -- no progress for this long while walking and he pops up behind you
local REPATH_EVERY = 1
local REPATH_MOVE = 4 -- recompute the path once you've moved this far from its end

local ANIMATIONS = { -- the default R15 animations
	idle = "rbxassetid://507766388",
	walk = "rbxassetid://507777826",
	run = "rbxassetid://913376220",
	jump = "rbxassetid://507765000",
	fall = "rbxassetid://507767968",
	climb = "rbxassetid://507765644",
	sit = "rbxassetid://2506281703",
	swim = "rbxassetid://913384386",
	swimidle = "rbxassetid://913389285",
}

type State = {
	name: string,
	leader: Player,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	tracks: { [string]: AnimationTrack },
	playing: string?,
	hidden: boolean,
	waypoints: { PathWaypoint }?,
	waypointIndex: number,
	pathGoal: Vector3?,
	lastPath: number,
	computing: boolean,
	moving: boolean,
	lastProgress: number,
	lastSpot: Vector3,
}

local folder: Folder
local buddy: State? = nil
local spawning = false
local wanted: { name: string, leader: Player }? = nil

local FLAT = Vector3.new(1, 0, 1)

local function rootOf(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

-- Who should have a buddy, and which boy: one player has picked, and nobody
-- has the other boy.
local function whoNeedsOne(): (Player?, string?)
	local picked: { [string]: Player } = {}
	local count = 0
	for _, player in Players:GetPlayers() do
		local name = player:GetAttribute("Character")
		if typeof(name) == "string" and CharacterLooks.Looks[name] then
			picked[name] = player
			count += 1
		end
	end
	if count ~= 1 then
		return nil, nil
	end
	for _, name in CharacterLooks.Order do
		if not picked[name] then
			local other = if name == "Logan" then "Declan" else "Logan"
			return picked[other], name
		end
	end
	return nil, nil
end

---------------------------------------------------------------------------
-- Placing him
---------------------------------------------------------------------------

local function groundParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

-- Somewhere to stand just behind (or beside) the leader, on the same floor.
local function spotNear(leaderRoot: BasePart, leaderHumanoid: Humanoid): CFrame
	local feetY = leaderRoot.Position.Y - leaderHumanoid.HipHeight - leaderRoot.Size.Y / 2
	local params = groundParams()
	local look = leaderRoot.CFrame.LookVector * FLAT
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local side = look:Cross(Vector3.yAxis)
	for _, offset in { -look * BEHIND, -look * BEHIND + side * 2.5, side * 3, -side * 3, -look * 2 } do
		local above = leaderRoot.Position + offset + Vector3.new(0, 2, 0)
		-- nothing solid between the leader and that spot
		local blocked = workspace:Raycast(leaderRoot.Position, offset, params)
		if not blocked then
			local hit = workspace:Raycast(above, Vector3.new(0, -10, 0), params)
			if hit and math.abs(hit.Position.Y - feetY) < 3 then
				return CFrame.lookAt(hit.Position, hit.Position + look)
			end
		end
	end
	-- nowhere better: right behind them
	local spot = Vector3.new(leaderRoot.Position.X, feetY, leaderRoot.Position.Z) - look * 1.5
	return CFrame.lookAt(spot, spot + look)
end

local function standAt(state: State, feet: CFrame)
	local height = state.humanoid.HipHeight + state.root.Size.Y / 2
	state.model:PivotTo(feet + Vector3.new(0, height + 0.1, 0))
	state.root.AssemblyLinearVelocity = Vector3.zero
	state.waypoints = nil
	state.pathGoal = nil
	state.moving = false
	state.lastSpot = state.root.Position
	state.lastProgress = os.clock()
end

local function popUp(state: State)
	local leaderHumanoid, leaderRoot = rootOf(state.leader)
	if leaderHumanoid and leaderRoot then
		standAt(state, spotNear(leaderRoot, leaderHumanoid))
	end
end

---------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------

local function play(state: State, name: string, speed: number?)
	if state.playing ~= name then
		local old = state.playing and state.tracks[state.playing]
		if old then
			old:Stop(0.2)
		end
		local track = state.tracks[name]
		if track then
			track:Play(0.2)
		end
		state.playing = name
	end
	local track = state.tracks[name]
	if track and speed then
		track:AdjustSpeed(speed)
	end
end

local function animate(state: State)
	local humanoid = state.humanoid
	local s = humanoid:GetState()
	local speed = (state.root.AssemblyLinearVelocity * FLAT).Magnitude
	if s == Enum.HumanoidStateType.Freefall then
		play(state, "fall")
	elseif s == Enum.HumanoidStateType.Jumping then
		play(state, "jump")
	elseif s == Enum.HumanoidStateType.Climbing then
		play(state, "climb", math.max(0.3, math.abs(state.root.AssemblyLinearVelocity.Y) / 6))
	elseif s == Enum.HumanoidStateType.Seated then
		play(state, "sit")
	elseif s == Enum.HumanoidStateType.Swimming then
		if speed > 1 then
			play(state, "swim", speed / 12)
		else
			play(state, "swimidle")
		end
	elseif speed > 17 then
		play(state, "run", speed / 16)
	elseif speed > 0.6 then
		play(state, "walk", speed / 10)
	else
		play(state, "idle")
	end
end

---------------------------------------------------------------------------
-- Following
---------------------------------------------------------------------------

local function clearLine(state: State, to: Vector3): boolean
	local from = state.root.Position
	local hit = workspace:Raycast(from, to - from, groundParams())
	return hit == nil
end

local function computePath(state: State, goal: Vector3)
	state.computing = true
	state.lastPath = os.clock()
	local path = PathfindingService:CreatePath({
		AgentRadius = 1.8,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 4,
	})
	local ok = pcall(function()
		path:ComputeAsync(state.root.Position, goal)
	end)
	state.computing = false
	if buddy ~= state then
		return
	end
	if ok and path.Status == Enum.PathStatus.Success then
		local waypoints = path:GetWaypoints()
		table.remove(waypoints, 1) -- where he is now
		state.waypoints = waypoints
		state.waypointIndex = 1
		state.pathGoal = goal
	else
		state.waypoints = nil
		state.pathGoal = nil
	end
end

local function walkTo(state: State, goal: Vector3)
	if not state.moving then
		state.moving = true
		state.lastSpot = state.root.Position
		state.lastProgress = os.clock()
	end
	state.humanoid:MoveTo(goal)
end

local function stop(state: State)
	if state.moving then
		state.moving = false
		state.humanoid:MoveTo(state.root.Position)
		state.waypoints = nil
		state.pathGoal = nil
	end
end

local function think(state: State)
	local leaderHumanoid, leaderRoot = rootOf(state.leader)
	if not (leaderHumanoid and leaderRoot) then
		stop(state)
		return
	end

	-- on the Christmas lights sleigh ride (SleighRide.luau): sit beside them, and
	-- get off with them
	local seat = leaderHumanoid.SeatPart
	local sleigh = seat and seat:FindFirstAncestorWhichIsA("Model")
	if sleigh and CollectionService:HasTag(sleigh, "SleighRide") then
		if not state.humanoid.SeatPart then
			for _, name in { "Passenger_Seat_1", "Passenger_Seat_2" } do
				local other = sleigh:FindFirstChild(name, true)
				if other and other:IsA("Seat") and not other.Occupant then
					stop(state)
					state.model.Parent = folder
					state.hidden = false
					standAt(state, other.CFrame)
					other:Sit(state.humanoid)
					break
				end
			end
		end
		return
	end
	local mySeat = state.humanoid.SeatPart
	if mySeat and mySeat:FindFirstAncestorWhichIsA("Model") and CollectionService:HasTag(mySeat:FindFirstAncestorWhichIsA("Model") :: Model, "SleighRide") then
		local weld = mySeat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		state.humanoid.Sit = false
		popUp(state)
		return
	end

	-- riding: wait out of sight, and be back beside them when they get off
	local riding = seat ~= nil and seat:IsA("VehicleSeat")
	if riding ~= state.hidden then
		state.hidden = riding
		if riding then
			stop(state)
			state.model.Parent = nil
		else
			state.model.Parent = folder
			popUp(state)
			pcall(function()
				state.root:SetNetworkOwner(nil)
			end)
		end
	end
	if state.hidden then
		return
	end

	local here = state.root.Position
	local there = leaderRoot.Position
	local flatDistance = ((there - here) * FLAT).Magnitude
	if flatDistance > CATCH_UP or math.abs(there.Y - here.Y) > CATCH_UP_HEIGHT or here.Y < workspace.FallenPartsDestroyHeight + 50 then
		popUp(state)
		return
	end

	-- keep pace: your walk speed, faster when you've got ahead
	local pace = math.max(leaderHumanoid.WalkSpeed, 12)
	state.humanoid.WalkSpeed = if flatDistance > RUN_AT then pace * HURRY else pace

	if flatDistance < TOO_CLOSE then
		-- out of your way
		local away = (here - there) * FLAT
		if away.Magnitude < 0.1 then
			away = -leaderRoot.CFrame.LookVector * FLAT
		end
		walkTo(state, here + away.Unit * 4)
		return
	end

	local leaderMoving = (leaderRoot.AssemblyLinearVelocity * FLAT).Magnitude > 1
	if flatDistance < STOP_AT or (flatDistance < START_FOLLOWING and not state.moving and not leaderMoving) then
		stop(state)
		return
	end

	-- aim a few steps behind them
	local look = leaderRoot.CFrame.LookVector * FLAT
	local goal = there - (if look.Magnitude > 0.1 then look.Unit else Vector3.zero) * BEHIND
	if clearLine(state, there) then
		state.waypoints = nil
		walkTo(state, goal)
	else
		local now = os.clock()
		local stale = state.pathGoal == nil or ((goal - state.pathGoal) * FLAT).Magnitude > REPATH_MOVE
		if stale and not state.computing and now - state.lastPath > REPATH_EVERY then
			task.spawn(computePath, state, goal)
		end
		local waypoints = state.waypoints
		if waypoints then
			local waypoint = waypoints[state.waypointIndex]
			while waypoint and ((waypoint.Position - here) * FLAT).Magnitude < 2 do
				state.waypointIndex += 1
				waypoint = waypoints[state.waypointIndex]
			end
			if waypoint then
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					state.humanoid.Jump = true
				end
				walkTo(state, waypoint.Position)
			else
				state.waypoints = nil
				walkTo(state, goal)
			end
		else
			walkTo(state, goal)
		end
	end

	-- stuck? (no closer for a while)
	if state.moving then
		local now = os.clock()
		if (state.root.Position - state.lastSpot).Magnitude > 1.5 then
			state.lastSpot = state.root.Position
			state.lastProgress = now
		elseif now - state.lastProgress > STUCK_TIME then
			popUp(state)
		end
	end
end

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

local function despawn()
	local state = buddy
	buddy = nil
	if state then
		state.model:Destroy()
	end
end

local function spawnBuddy(leader: Player, name: string)
	spawning = true
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(CharacterLooks.Describe(name), Enum.HumanoidRigType.R15)
	end)
	spawning = false
	if not ok or not model then
		warn("[Buddy] couldn't make " .. name .. ": " .. tostring(model))
		return
	end
	-- things may have changed while he was being made
	local nowLeader, nowName = whoNeedsOne()
	if nowLeader ~= leader or nowName ~= name then
		model:Destroy()
		return
	end
	local leaderHumanoid, leaderRoot = rootOf(leader)
	if not (leaderHumanoid and leaderRoot) then
		model:Destroy()
		return
	end

	model.Name = name
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayName = name
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid

	local state: State = {
		name = name,
		leader = leader,
		model = model,
		humanoid = humanoid,
		root = root,
		tracks = {},
		playing = nil,
		hidden = false,
		waypoints = nil,
		waypointIndex = 1,
		pathGoal = nil,
		lastPath = 0,
		computing = false,
		moving = false,
		lastProgress = os.clock(),
		lastSpot = root.Position,
	}
	model.Parent = folder
	standAt(state, spotNear(leaderRoot, leaderHumanoid))
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	for key, id in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local loaded, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if loaded and track then
			track.Priority = if key == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			track.Looped = key ~= "jump"
			state.tracks[key] = track
		end
	end
	buddy = state
end

-- Makes the buddy match who's playing: spawn him, move him to a new leader,
-- or send him away.
local function refresh()
	local leader, name = whoNeedsOne()
	if leader and name then
		wanted = { name = name, leader = leader }
	else
		wanted = nil
	end
	local state = buddy
	if state and (not wanted or state.leader ~= wanted.leader or state.name ~= wanted.name) then
		despawn()
	end
	if wanted and not buddy and not spawning and wanted.leader.Character then
		task.spawn(spawnBuddy, wanted.leader, wanted.name)
	end
end

function Buddy.Init()
	folder = Instance.new("Folder")
	folder.Name = "Buddy"
	folder.Parent = workspace

	local function watch(player: Player)
		player:GetAttributeChangedSignal("Character"):Connect(refresh)
		player.CharacterAdded:Connect(function()
			task.defer(refresh)
		end)
	end
	Players.PlayerAdded:Connect(function(player)
		watch(player)
		refresh()
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	refresh()

	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		local state = buddy
		if not state then
			return
		end
		if state.model.Parent ~= nil or state.hidden then
			timer += dt
			if timer >= THINK_EVERY then
				timer = 0
				think(state)
			end
			if not state.hidden then
				animate(state)
			end
		end
	end)
end

return Buddy
