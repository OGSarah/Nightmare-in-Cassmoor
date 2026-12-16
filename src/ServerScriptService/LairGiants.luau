-- LairGiants: giant evil Santa and Rudolph wake up and hunt players.
-- Both sit huge in their lair (Models tagged "LairGiant", built in Studio, with a
-- GiantName attribute of "Santa" or "Rudolph"). When a player comes close they
-- wake up in a burst of red smoke, shrink to "hunting size" so they fit through
-- the tunnel and the door, and chase the nearest player:
--   * Closing the lair door (see LairDoor) shuts them in. A closing or closed door
--     stops them at the doorway, and if nobody is reachable they give up.
--   * If the door is left open they follow players out along the dirt path and
--     through the creepy forest, but never past CHASE_END_Z, where the pines
--     start mixing back in with the creepy trees. Players who escape that far are
--     safe, and the giants walk back home.
--   * A player who gets caught fades to black and respawns (no damage shown).
-- Back home they vanish in smoke and return to full size on their spots.
-- The model's GiantState attribute (Home, Waking, Chasing, Returning) and its
-- LastCatch attribute drive the sounds and voice lines in GiantChase.client.luau.
-- While hunting, every part is welded to one anchored Root part and only the Root
-- and the leg joints move, so very little has to be sent to clients.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local LairDoor = require(ServerScriptService.LairDoor)

local LairGiants = {}

local TAG = "LairGiant"

-- The lair (matches the map built in Studio)
local DOOR_Z = 2797 -- the door; inside the mountain is +Z
local DOOR_CLEARANCE = 4.5 -- a shut door keeps giants this far from its centre line
local LANDING_Z = 2782 -- the stone landing outside the door
local TUNNEL_MOUTH_Z = 2852 -- where the tunnel opens into the cavern
local TUNNEL_HALF_WIDTH = 2.5 -- how far off centre a giant can be in the tunnel
local CAVERN_HALF_WIDTH = 56
local CAVERN_BACK_Z = 2966
local LAIR_FLOOR_Y = 1.4

-- The chase
local CHASE_END_Z = 2050 -- the creepy-only forest starts here; the giants never go further
local FOREST_HALF_WIDTH = 240
local HUNT_HEIGHT = 23 -- studs tall while hunting (the door opening is 26 tall)
local GIVE_UP_TIME = 5 -- seconds with nobody to chase before walking home
local DOOR_WAIT_TIME = 6 -- seconds a giant waits at a shut door before giving up
local RETURN_TIME_LIMIT = 90 -- seconds; a giant still walking home after this vanishes home
local REWAKE_DELAY = 5 -- seconds back home before a giant can wake again
local CATCH_DISTANCE = 6
local CATCH_PAUSE = 3 -- seconds a giant stops (and laughs) after catching someone
local RESPAWN_DELAY = 1.6 -- seconds of black screen before a caught player respawns

local SETTINGS = {
	Santa = {
		wakeRadius = 72, -- studs from where he sits
		speed = 13.5, -- players walk at 16
		stride = 6, -- studs per step
		swing = math.rad(30), -- leg swing
		bob = 0.6,
		catchReach = 3, -- how far in front of his middle he grabs
		landingOffset = 8, -- he steps forward off the throne when he wakes
	},
	Rudolph = {
		wakeRadius = 58,
		speed = 15,
		stride = 4.5,
		swing = math.rad(28),
		bob = 0.45,
		catchReach = 5,
		landingOffset = 0,
	},
}

type Leg = { motor: Motor6D, baseC0: CFrame, phase: number }

type Giant = {
	name: string,
	model: Model,
	settings: typeof(SETTINGS.Santa),
	original: { [BasePart]: { cframe: CFrame, size: Vector3, canCollide: boolean, canQuery: boolean, canTouch: boolean } },
	originalPivot: CFrame,
	homeCenter: Vector3, -- middle of the giant where it sits, at floor level
	forward: Vector3, -- the way it faces at home
	homeSpot: Vector3, -- where it stands after waking, and walks back to
	state: string,
	root: BasePart?,
	legs: { Leg },
	joints: { Instance },
	position: Vector3, -- feet, on the ground
	facing: Vector3,
	walkPhase: number,
	swingAmount: number,
	lostSince: number?,
	blockedSince: number?,
	returnStarted: number,
	pauseUntil: number,
	homeSince: number,
}

local giants: { Giant } = {}
local caught: { [Player]: boolean } = {}
local random = Random.new()

---------------------------------------------------------------------------
-- Where things are
---------------------------------------------------------------------------

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- x of the middle of the winding dirt path at a given z (matches the path built in Studio)
local function pathX(z: number): number
	local wiggle = 14 * math.sin((z - 1560) / 30) * smoothstep(1556, 1575, z) * (1 - smoothstep(1700, 1760, z))
	local amplitude = 125 * smoothstep(1690, 1800, z) * (1 - smoothstep(2650, 2760, z))
	local x = wiggle + amplitude * (math.sin((z - 1700) / 80) + 0.25 * math.sin((z - 1700) / 31 + 0.7))
	return math.clamp(x, -160, 160)
end

local function region(position: Vector3): string
	if position.Z >= TUNNEL_MOUTH_Z then
		return "Lair"
	elseif position.Z >= LANDING_Z then
		return "Tunnel"
	end
	return "Outside"
end

local function isInside(position: Vector3): boolean
	return position.Z >= DOOR_Z
end

-- Can a giant hunt a player standing here?
local function isHuntable(position: Vector3): boolean
	if position.Z >= LANDING_Z then
		return math.abs(position.X) < CAVERN_HALF_WIDTH + 10 and position.Z < CAVERN_BACK_Z + 20 and position.Y < 70
	end
	return position.Z >= CHASE_END_Z and math.abs(position.X) <= FOREST_HALF_WIDTH
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundHeight(position: Vector3, currentY: number): number
	if position.Z >= LANDING_Z + 6 then
		return LAIR_FLOOR_Y
	end
	local result = workspace:Raycast(Vector3.new(position.X, currentY + 12, position.Z), Vector3.new(0, -40, 0), groundParams)
	return if result then result.Position.Y else currentY
end

local function updateGroundFilter()
	local ignore: { Instance } = {}
	for _, giant in giants do
		table.insert(ignore, giant.model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local greybox = workspace:FindFirstChild("Cassmoor") and workspace.Cassmoor:FindFirstChild("Greybox")
	local forest = greybox and greybox:FindFirstChild("Lair_Forest")
	if forest then
		for _, name in { "Trees", "Owls", "Warning_Signs" } do
			local folder = forest:FindFirstChild(name)
			if folder then
				table.insert(ignore, folder)
			end
		end
	end
	local lair = greybox and greybox:FindFirstChild("Evil_Lair")
	local door = lair and lair:FindFirstChild("Secret_Door")
	if door then
		table.insert(ignore, door)
	end
	groundParams.FilterDescendantsInstances = ignore
end

-- The next point to head for on the way to goal: through the cavern, the
-- tunnel and the door, then along the dirt path (or straight at a close target).
local function nextWaypoint(position: Vector3, goal: Vector3): Vector3
	local from, to = region(position), region(goal)
	if from == "Lair" then
		if to == "Lair" then
			return goal
		elseif math.abs(position.X) > TUNNEL_HALF_WIDTH + 1 then
			return Vector3.new(0, 0, TUNNEL_MOUTH_Z + 6) -- line up with the tunnel first
		end
		return Vector3.new(0, 0, TUNNEL_MOUTH_Z - 10)
	elseif from == "Tunnel" then
		if to == "Lair" then
			return Vector3.new(0, 0, TUNNEL_MOUTH_Z + 10)
		elseif to == "Tunnel" then
			return Vector3.new(0, 0, goal.Z)
		end
		return Vector3.new(0, 0, LANDING_Z - 12)
	end

	-- outside
	if to ~= "Outside" then
		if position.Z > LANDING_Z - 50 and math.abs(position.X) < 30 then
			return Vector3.new(0, 0, DOOR_Z + 10)
		end
		local z = position.Z + 14
		return Vector3.new(pathX(z), 0, z)
	end
	local flat = (goal - position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 70 or math.abs(goal.X - pathX(goal.Z)) > 45 then
		return goal -- close, or off in the trees: straight at them
	end
	local z = position.Z + math.sign(goal.Z - position.Z) * 14
	return Vector3.new(pathX(z), 0, z)
end

---------------------------------------------------------------------------
-- Changing shape: full size and sitting at home <-> hunting size and walking
---------------------------------------------------------------------------

local function remember(giant: Giant)
	for _, part in giant.model:GetDescendants() do
		if part:IsA("BasePart") then
			giant.original[part] = {
				cframe = part.CFrame,
				size = part.Size,
				canCollide = part.CanCollide,
				canQuery = part.CanQuery,
				canTouch = part.CanTouch,
			}
		end
	end
	giant.originalPivot = giant.model:GetPivot()
end

local function namedParts(model: Model, name: string): { BasePart }
	local found = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name == name then
			table.insert(found, child)
		end
	end
	return found
end

local function addHip(part: BasePart, localPosition: Vector3)
	local hip = Instance.new("Attachment")
	hip.Name = "GiantHip"
	hip.Position = localPosition
	hip.Parent = part
end

-- Santa sits on his throne, so his legs have to be stood up: each thigh swings
-- down from the hip and the shin and boot move underneath it.
local function standSantaUp(giant: Giant): { [BasePart]: { BasePart } }
	local model = giant.model
	local torso = model:FindFirstChild("Torso") :: BasePart
	local lowerLegs: { [BasePart]: { BasePart } } = {}
	for _, thigh in namedParts(model, "Thigh") do
		local side = math.sign(thigh.Position.X - torso.Position.X)
		local function sameSide(name: string): BasePart?
			for _, part in namedParts(model, name) do
				if math.sign(part.Position.X - torso.Position.X) == side then
					return part
				end
			end
			return nil
		end
		local shin, boot, cuff = sameSide("Shin"), sameSide("Boot"), sameSide("Boot_Cuff")
		local length, thickness = thigh.Size.Z, thigh.Size.Y
		local hip = Vector3.new(thigh.Position.X, thigh.Position.Y, thigh.Position.Z + length / 2 - thickness / 2)
		thigh.CFrame = CFrame.new(hip - Vector3.new(0, length / 2 - thickness / 2, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		addHip(thigh, Vector3.new(0, 0, -(length / 2 - thickness / 2)))
		lowerLegs[thigh] = {}
		if shin then
			local knee = hip - Vector3.new(0, length - thickness / 2, 0)
			local newShin = Vector3.new(hip.X, knee.Y + 1.5 - shin.Size.Y / 2, hip.Z)
			local offset = newShin - shin.Position
			for _, part in { shin, boot, cuff } do
				if part then
					part.CFrame += offset
					table.insert(lowerLegs[thigh], part)
				end
			end
		end
	end
	return lowerLegs
end

-- Rudolph already stands: each Leg swings from its top, with its Hoof.
local function findRudolphLegs(giant: Giant): { [BasePart]: { BasePart } }
	local legs: { [BasePart]: { BasePart } } = {}
	local hooves = namedParts(giant.model, "Hoof")
	for _, leg in namedParts(giant.model, "Leg") do
		addHip(leg, Vector3.new(0, leg.Size.Y / 2 - leg.Size.X / 2, 0))
		legs[leg] = {}
		local nearest, nearestDistance = nil, math.huge
		for _, hoof in hooves do
			local distance = ((hoof.Position - leg.Position) * Vector3.new(1, 0, 1)).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = hoof, distance
			end
		end
		if nearest then
			table.insert(legs[leg], nearest)
		end
	end
	return legs
end

local function weld(part0: BasePart, part1: BasePart, joints: { Instance })
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Name = "GiantJoint"
	weldConstraint.Part0 = part0
	weldConstraint.Part1 = part1
	weldConstraint.Parent = part1
	table.insert(joints, weldConstraint)
end

local function becomeHunter(giant: Giant)
	local model = giant.model
	local legParts = if giant.name == "Santa" then standSantaUp(giant) else findRudolphLegs(giant)

	-- shrink around the point between its feet, so it stays standing on the floor
	local boxCFrame, boxSize = model:GetBoundingBox()
	local feet = Vector3.new(giant.homeCenter.X, boxCFrame.Position.Y - boxSize.Y / 2, giant.homeCenter.Z)
	model.WorldPivot = CFrame.lookAt(feet, feet + giant.forward)
	model:ScaleTo(HUNT_HEIGHT / boxSize.Y)

	local root = Instance.new("Part")
	root.Name = "GiantRoot"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = model.WorldPivot
	root.Parent = model
	model.PrimaryPart = root
	giant.root = root

	local joints: { Instance } = {}
	local isLowerLeg: { [BasePart]: boolean } = {}
	for _, lower in legParts do
		for _, part in lower do
			isLowerLeg[part] = true
		end
	end
	local rootRotation = root.CFrame.Rotation
	giant.legs = {}
	for legPart, lower in legParts do
		local hip = legPart:FindFirstChild("GiantHip") :: Attachment
		local hipCFrame = CFrame.new(hip.WorldPosition) * rootRotation
		local motor = Instance.new("Motor6D")
		motor.Name = "GiantJoint"
		motor.Part0 = root
		motor.Part1 = legPart
		motor.C0 = root.CFrame:ToObjectSpace(hipCFrame)
		motor.C1 = legPart.CFrame:ToObjectSpace(hipCFrame)
		motor.Parent = legPart
		table.insert(joints, motor)
		for _, part in lower do
			weld(legPart, part, joints)
		end
		-- Santa's legs swing left/right in turn; Rudolph's in diagonal pairs
		local localHip = root.CFrame:PointToObjectSpace(hip.WorldPosition)
		local left = localHip.X < 0
		local front = localHip.Z < 0
		local phase = if giant.name == "Santa" then (if left then 0 else math.pi) else (if left == front then 0 else math.pi)
		table.insert(giant.legs, { motor = motor, baseC0 = motor.C0, phase = phase })
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if not legParts[part] and not isLowerLeg[part] then
				weld(root, part, joints)
			end
			part.Anchored = false
		end
	end
	giant.joints = joints

	local start = feet + giant.forward * giant.settings.landingOffset
	giant.position = Vector3.new(start.X, LAIR_FLOOR_Y, start.Z)
	giant.facing = giant.forward
	giant.homeSpot = giant.position
	giant.walkPhase = 0
	giant.swingAmount = 0
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing)
end

local function goHome(giant: Giant)
	local model = giant.model
	for _, joint in giant.joints do
		joint:Destroy()
	end
	giant.joints = {}
	giant.legs = {}
	for _, hip in model:GetDescendants() do
		if hip:IsA("Attachment") and hip.Name == "GiantHip" then
			hip:Destroy()
		end
	end
	if giant.root then
		giant.root:Destroy()
		giant.root = nil
	end
	for part in giant.original do
		part.Anchored = true
	end
	model:ScaleTo(1)
	for part, saved in giant.original do
		part.Size = saved.size
		part.CFrame = saved.cframe
		part.CanCollide = saved.canCollide
		part.CanQuery = saved.canQuery
		part.CanTouch = saved.canTouch
	end
	model.WorldPivot = giant.originalPivot
end

-- A burst of dark red smoke that hides the giant changing size.
local function puffOfSmoke(position: Vector3, size: number)
	local holder = Instance.new("Part")
	holder.Name = "GiantSmoke"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(size, size, size)
	holder.Position = position

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 10, 10), Color3.fromRGB(20, 0, 0))
	smoke.LightEmission = 0.3
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(1, size * 0.7) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.5, 2.5)
	smoke.Rate = 120
	smoke.Speed = NumberRange.new(4, 12)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 2
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Shape = Enum.ParticleEmitterShape.Box
	smoke.Parent = holder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 40, 20)
	flash.Range = size * 1.5
	flash.Brightness = 4
	flash.Parent = holder

	holder.Parent = workspace
	task.delay(0.9, function()
		smoke.Enabled = false
		flash.Enabled = false
	end)
	task.delay(4, function()
		holder:Destroy()
	end)
end

local function setState(giant: Giant, state: string)
	giant.state = state
	giant.model:SetAttribute("GiantState", state)
end

local function wake(giant: Giant)
	if giant.state ~= "Home" then
		return
	end
	setState(giant, "Waking")
	local boxCFrame, boxSize = giant.model:GetBoundingBox()
	puffOfSmoke(boxCFrame.Position, math.max(boxSize.X, boxSize.Z) * 1.2)
	task.wait(0.7) -- the smoke has covered it
	becomeHunter(giant)
	giant.lostSince = nil
	giant.blockedSince = nil
	giant.pauseUntil = os.clock() + 1.2 -- a moment to glare before charging
	setState(giant, "Chasing")
end

local function vanishHome(giant: Giant)
	setState(giant, "Waking")
	if giant.root then
		puffOfSmoke(giant.root.Position + Vector3.new(0, HUNT_HEIGHT / 2, 0), HUNT_HEIGHT * 1.1)
	end
	task.wait(0.6)
	goHome(giant)
	giant.homeSince = os.clock()
	setState(giant, "Home")
end

local function startReturning(giant: Giant)
	setState(giant, "Returning")
	giant.returnStarted = os.clock()
	giant.lostSince = nil
	giant.blockedSince = nil
end

---------------------------------------------------------------------------
-- Hunting
---------------------------------------------------------------------------

local function characterRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") and not caught[player] then
		return root
	end
	return nil
end

-- The player to chase: the closest one it can reach, else the closest one at all
-- (it then waits at the shut door for them).
local function pickTarget(giant: Giant): (Player?, Vector3?)
	local doorOpen = LairDoor.IsOpen()
	local best, bestPosition, bestScore = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = characterRoot(player)
		if root and isHuntable(root.Position) then
			local score = ((root.Position - giant.position) * Vector3.new(1, 0, 1)).Magnitude
			if not doorOpen and isInside(root.Position) ~= isInside(giant.position) then
				score += 10000 -- behind a shut door
			end
			if score < bestScore then
				best, bestPosition, bestScore = player, root.Position, score
			end
		end
	end
	return best, bestPosition
end

local function catchPlayer(giant: Giant, player: Player)
	caught[player] = true
	player:SetAttribute("CaughtBy", giant.name)
	giant.model:SetAttribute("LastCatch", workspace:GetServerTimeNow())
	giant.pauseUntil = os.clock() + CATCH_PAUSE
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
	end
	task.delay(RESPAWN_DELAY, function()
		if player.Parent then
			player:LoadCharacter()
			task.wait(0.5)
			player:SetAttribute("CaughtBy", nil)
		end
		caught[player] = nil
	end)
end

local function animateLegs(giant: Giant, moved: number, dt: number)
	local settings = giant.settings
	local walking = moved > 0.01
	giant.swingAmount += ((if walking then 1 else 0) - giant.swingAmount) * math.min(dt * 6, 1)
	giant.walkPhase += moved / settings.stride * math.pi
	for _, leg in giant.legs do
		local angle = math.sin(giant.walkPhase + leg.phase) * settings.swing * giant.swingAmount
		leg.motor.C0 = leg.baseC0 * CFrame.Angles(angle, 0, 0)
	end
end

local function step(giant: Giant, dt: number, now: number)
	local root = giant.root
	if not root then
		return
	end
	local settings = giant.settings
	local goal: Vector3? = nil

	if giant.state == "Chasing" then
		local target, targetPosition = pickTarget(giant)
		if target and targetPosition then
			goal = targetPosition
			giant.lostSince = nil
		else
			giant.lostSince = giant.lostSince or now
			if now - giant.lostSince > GIVE_UP_TIME then
				startReturning(giant)
				return
			end
		end
	elseif giant.state == "Returning" then
		goal = giant.homeSpot
		local _, targetPosition = pickTarget(giant)
		local reachable = targetPosition
			and (LairDoor.IsOpen() or isInside(targetPosition) == isInside(giant.position))
		if reachable and (targetPosition - giant.position).Magnitude < 50 then
			setState(giant, "Chasing") -- someone came too close on the way home
		elseif now - giant.returnStarted > RETURN_TIME_LIMIT then
			task.spawn(vanishHome, giant)
			return
		elseif ((giant.homeSpot - giant.position) * Vector3.new(1, 0, 1)).Magnitude < 2 then
			task.spawn(vanishHome, giant) -- back on its spot
			return
		end
	end

	local position = giant.position
	local moved = 0
	if goal and now >= giant.pauseUntil then
		local waypoint = nextWaypoint(position, goal)
		local toWaypoint = (waypoint - position) * Vector3.new(1, 0, 1)
		local distance = toWaypoint.Magnitude
		if distance > 0.5 then
			local direction = toWaypoint.Unit
			local newPosition = position + direction * math.min(settings.speed * dt, distance)

			-- stay inside the tunnel and the cavern
			if newPosition.Z >= LANDING_Z + 4 and newPosition.Z < TUNNEL_MOUTH_Z then
				local x = math.clamp(newPosition.X, -TUNNEL_HALF_WIDTH, TUNNEL_HALF_WIDTH)
				newPosition = Vector3.new(position.X + (x - position.X) * math.min(dt * 8, 1), newPosition.Y, newPosition.Z)
			elseif newPosition.Z >= TUNNEL_MOUTH_Z then
				newPosition = Vector3.new(
					math.clamp(newPosition.X, -CAVERN_HALF_WIDTH, CAVERN_HALF_WIDTH),
					newPosition.Y,
					math.min(newPosition.Z, CAVERN_BACK_Z)
				)
			end
			-- never past the edge of the creepy forest
			newPosition = Vector3.new(
				math.clamp(newPosition.X, -FOREST_HALF_WIDTH, FOREST_HALF_WIDTH),
				newPosition.Y,
				math.max(newPosition.Z, CHASE_END_Z)
			)

			-- a shut door blocks the way
			local blocked = false
			if not LairDoor.IsOpen() then
				if isInside(position) and newPosition.Z < DOOR_Z + DOOR_CLEARANCE then
					newPosition = Vector3.new(newPosition.X, newPosition.Y, math.max(position.Z, DOOR_Z + DOOR_CLEARANCE))
					blocked = true
				elseif not isInside(position) and newPosition.Z > DOOR_Z - DOOR_CLEARANCE then
					newPosition = Vector3.new(newPosition.X, newPosition.Y, math.min(position.Z, DOOR_Z - DOOR_CLEARANCE))
					blocked = true
				end
			end
			if blocked then
				giant.blockedSince = giant.blockedSince or now
				if now - giant.blockedSince > DOOR_WAIT_TIME then
					if isInside(position) then
						startReturning(giant)
					else
						task.spawn(vanishHome, giant) -- shut out: it gives up and vanishes home
					end
					return
				end
			else
				giant.blockedSince = nil
			end

			moved = ((newPosition - position) * Vector3.new(1, 0, 1)).Magnitude
			position = newPosition
			if moved > 0.01 then
				local turn = math.min(dt * 5, 1)
				giant.facing = (giant.facing + (direction - giant.facing) * turn) * Vector3.new(1, 0, 1)
				if giant.facing.Magnitude < 0.01 then
					giant.facing = direction
				end
				giant.facing = giant.facing.Unit
			end
		end
	end

	-- keep Santa and Rudolph from walking through each other
	for _, other in giants do
		if other ~= giant and other.root then
			local apart = (position - other.position) * Vector3.new(1, 0, 1)
			if apart.Magnitude < 9 and apart.Magnitude > 0.01 then
				position += apart.Unit * (9 - apart.Magnitude) * math.min(dt * 4, 1)
			end
		end
	end

	local groundY = groundHeight(position, giant.position.Y)
	local y = giant.position.Y + (groundY - giant.position.Y) * math.min(dt * 10, 1)
	giant.position = Vector3.new(position.X, y, position.Z)

	animateLegs(giant, moved, dt)
	local bob = math.abs(math.cos(giant.walkPhase)) * settings.bob * giant.swingAmount
	root.CFrame = CFrame.lookAt(giant.position, giant.position + giant.facing) + Vector3.new(0, bob, 0)

	-- grab anyone within reach
	if now >= giant.pauseUntil then
		local hands = giant.position + giant.facing * settings.catchReach
		for _, player in Players:GetPlayers() do
			local playerRoot = characterRoot(player)
			if playerRoot then
				local offset = playerRoot.Position - hands
				if (offset * Vector3.new(1, 0, 1)).Magnitude < CATCH_DISTANCE and math.abs(offset.Y) < HUNT_HEIGHT then
					catchPlayer(giant, player)
					break
				end
			end
		end
	end
end

-- Wake both giants when a player comes close to either of them at home.
local function checkForIntruders(now: number)
	for _, giant in giants do
		if giant.state == "Home" and now - giant.homeSince > REWAKE_DELAY then
			for _, player in Players:GetPlayers() do
				local root = characterRoot(player)
				if root and region(root.Position) == "Lair" then
					local distance = ((root.Position - giant.homeCenter) * Vector3.new(1, 0, 1)).Magnitude
					if distance < giant.settings.wakeRadius then
						for index, other in giants do
							if other.state == "Home" then
								task.delay((index - 1) * 0.8, wake, other)
							end
						end
						return
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Set up
---------------------------------------------------------------------------

local function addGiant(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local name = model:GetAttribute("GiantName")
	local settings = SETTINGS[name]
	if not settings then
		warn("[LairGiants] " .. model:GetFullName() .. " needs a GiantName attribute of Santa or Rudolph")
		return
	end
	local body = model:FindFirstChild(if name == "Santa" then "Torso" else "Body")
	local nose = model:FindFirstChild("Nose")
	if not body or not body:IsA("BasePart") or not nose or not nose:IsA("BasePart") then
		warn("[LairGiants] " .. model:GetFullName() .. " is missing its body or nose part")
		return
	end
	local forward = (nose.Position - body.Position) * Vector3.new(1, 0, 1)
	local giant: Giant = {
		name = name,
		model = model,
		settings = settings,
		original = {},
		originalPivot = model:GetPivot(),
		homeCenter = Vector3.new(body.Position.X, LAIR_FLOOR_Y, body.Position.Z),
		forward = forward.Unit,
		homeSpot = Vector3.zero,
		state = "Home",
		root = nil,
		legs = {},
		joints = {},
		position = Vector3.zero,
		facing = forward.Unit,
		walkPhase = 0,
		swingAmount = 0,
		lostSince = nil,
		blockedSince = nil,
		returnStarted = 0,
		pauseUntil = 0,
		homeSince = -math.huge,
	}
	remember(giant)
	setState(giant, "Home")
	table.insert(giants, giant)
	updateGroundFilter()
end

function LairGiants.Init()
	for _, model in CollectionService:GetTagged(TAG) do
		addGiant(model)
	end
	Players.PlayerRemoving:Connect(function(player)
		caught[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(updateGroundFilter)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(updateGroundFilter)
	end

	local nextIntruderCheck = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now >= nextIntruderCheck then
			nextIntruderCheck = now + 0.25
			checkForIntruders(now)
		end
		for _, giant in giants do
			if giant.state == "Chasing" or giant.state == "Returning" then
				step(giant, dt, now)
			end
		end
	end)
end

return LairGiants
