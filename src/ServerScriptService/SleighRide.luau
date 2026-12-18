-- SleighRide: the Christmas lights sleigh ride. Two horses in winter blankets pull
-- a red sleigh round every street with Christmas lights (the route is built by
-- SleighRoute.luau), driven by Mr. Pemberton in his coat and top hat, who talks
-- about each place on the way.
--
-- The sleigh waits at its stand at the west end of Market Crossroad, by the Town
-- Square shops (Greybox.Sleigh_Ride: the Sleigh model, tagged SleighRide, the
-- Sleigh_Park spot and the Sleigh_Ride_Stand sign). "Ride the sleigh" seats you
-- in the back; a moment later (or once both seats are full) it sets off slowly
-- on its own. In a one-player game the other boy (Buddy.luau) climbs in too.
--
-- While anyone is riding:
--   * the player attribute OnSleigh is set: night falls for them
--     (RitualAtmosphere.client), their screen shows the "Get off" panel and the
--     sleigh bells and hooves play (SleighRide.client), and nothing can catch
--     them (EnemyAI/Catch) or knock them over (PlowSystem);
--   * the workspace attribute SleighTour is set: Santa, Rudolph, the elves'
--     ghosts and the spirits all keep away (LairGiants, ElfGhosts, Spirits),
--     and the snow plows wait behind the sleigh instead of driving through it.
-- You can get off at any time (Get off, or jump): you're set down beside the
-- sleigh. Once nobody is left on it the sleigh stops, and is back at its stand
-- in a puff of sparkles. At the end of the tour it pulls up at the stand and
-- everyone climbs down.
--
-- The sleigh's root part is anchored and moved along the route every Heartbeat
-- (like the snow plows); everything else, riders included, is welded to it.
-- Model attributes for the clients: State (Parked, Boarding, Touring, Stopping),
-- Speed (studs per second) and Stop (the place it's passing).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local SleighRoute = require(ServerScriptService.SleighRoute)

local SleighRide = {}

local TAG = "SleighRide"
local ROOT_HEIGHT = 1.2 -- the root part's height above the ground
local BOARDING_SECONDS = 8 -- time for a second player to climb in
local BOARDING_FULL_SECONDS = 2.5 -- once both seats are taken
local ACCELERATION = 1.6 -- studs per second per second
local BRAKING = 2.6
local SPEECH_SECONDS = 7
local PASSENGER_SEATS = { "Passenger_Seat_1", "Passenger_Seat_2" }

-- Mr. Pemberton: a black tailcoat and suit trousers, a top hat, a moustache and a red scarf
local DRIVER_NAME = "Mr. Pemberton"
local DRIVER_LOOK = {
	accessories = {
		{ AssetId = 17229700427, AccessoryType = Enum.AccessoryType.Jacket, IsLayered = true, Order = 5 }, -- black tailcoat
		{ AssetId = 8998017382, AccessoryType = Enum.AccessoryType.Pants, IsLayered = true, Order = 2 }, -- suit trousers
		{ AssetId = 999863673, AccessoryType = Enum.AccessoryType.Hat, IsLayered = false }, -- top hat
		{ AssetId = 10648433228, AccessoryType = Enum.AccessoryType.Face, IsLayered = false }, -- moustache
		{ AssetId = 99860652, AccessoryType = Enum.AccessoryType.Neck, IsLayered = false }, -- red scarf
	},
	skin = Color3.fromRGB(234, 190, 160),
	suit = Color3.fromRGB(38, 38, 46),
}
local SIT_ANIMATION = "rbxassetid://2506281703"

local LINES = {
	parked = "Evening! Fancy a sleigh ride to see the Christmas lights?",
	boarding = "Climb aboard and get cosy under the rug. We'll be off in a moment!",
	stopping = "Whoa there! Off you hop, then. Merry Christmas!",
	arrived = "And here we are, back at the Town Square. Thank you for riding, boys, and Merry Christmas!",
}

type Rider = {
	player: Player,
	seat: Seat,
	connections: { RBXScriptConnection },
}

local sleigh: Model
local root: BasePart
local park: BasePart
local route
local state = "Parked"
local distance = 0
local speed = 0
local nextMark = 1
local stopping = false
local riders: { [Player]: Rider } = {}
local seats: { Seat } = {}
local prompt: ProximityPrompt
local driverHead: BasePart?
local speechToken = 0
local groundY: number
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false

local function setState(newState: string)
	state = newState
	sleigh:SetAttribute("State", newState)
	workspace:SetAttribute("SleighTour", if newState == "Parked" then nil else true)
	prompt.Enabled = newState == "Parked" or newState == "Boarding"
end

local function riderCount(): number
	local count = 0
	for _ in riders do
		count += 1
	end
	return count
end

---------------------------------------------------------------------------
-- The driver
---------------------------------------------------------------------------

local function say(text: string, seconds: number?)
	local head = driverHead
	if not head then
		return
	end
	speechToken += 1
	local token = speechToken
	local bubble = head:FindFirstChild("SpeechBubble") :: BillboardGui?
	if not bubble then
		local newBubble = Instance.new("BillboardGui")
		newBubble.Name = "SpeechBubble"
		newBubble.Size = UDim2.fromOffset(300, 70)
		newBubble.StudsOffset = Vector3.new(0, 3.6, 0)
		newBubble.MaxDistance = 90
		newBubble.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(255, 250, 238)
		label.BackgroundTransparency = 0.05
		label.TextColor3 = Color3.fromRGB(60, 24, 20)
		label.Font = Enum.Font.GothamMedium
		label.TextScaled = true
		label.TextWrapped = true
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(170, 30, 36)
		stroke.Thickness = 2
		stroke.Parent = label
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 10)
		padding.PaddingRight = UDim.new(0, 10)
		padding.PaddingTop = UDim.new(0, 5)
		padding.PaddingBottom = UDim.new(0, 5)
		padding.Parent = label
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 22
		limit.Parent = label
		label.Parent = newBubble
		newBubble.Parent = head
		bubble = newBubble
	end
	local label = (bubble :: BillboardGui):FindFirstChild("Text") :: TextLabel
	label.Text = text
	;(bubble :: BillboardGui).Enabled = true
	task.delay(seconds or SPEECH_SECONDS, function()
		if speechToken == token and bubble then
			bubble.Enabled = false
		end
	end)
end

local function makeDriver()
	local seat = sleigh:FindFirstChild("Driver_Seat") :: Seat?
	if not seat then
		return
	end
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = DRIVER_LOOK.skin
	description.LeftArmColor = DRIVER_LOOK.suit
	description.RightArmColor = DRIVER_LOOK.suit
	description.TorsoColor = DRIVER_LOOK.suit
	description.LeftLegColor = DRIVER_LOOK.suit
	description.RightLegColor = DRIVER_LOOK.suit
	description.HeightScale = 1.05
	description.WidthScale = 0.95
	description.DepthScale = 1
	local ok, result = pcall(function()
		description:SetAccessories(DRIVER_LOOK.accessories, true)
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[SleighRide] driver's outfit didn't load:", result)
		ok, result = pcall(function()
			description:SetAccessories({}, true)
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		if not ok then
			warn("[SleighRide] no driver:", result)
			return
		end
	end
	local driver = result :: Model
	driver.Name = "Sleigh_Driver"
	local humanoid = driver:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = DRIVER_NAME
	humanoid.NameDisplayDistance = 40
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	for _, part in driver:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
		end
	end
	driverHead = driver:FindFirstChild("Head") :: BasePart?
	driver:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
	driver.Parent = sleigh
	seat:Sit(humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local animation = Instance.new("Animation")
	animation.AnimationId = SIT_ANIMATION
	local track = (animator :: Animator):LoadAnimation(animation)
	track.Looped = true
	track:Play(0)
	-- back in his seat if he's ever knocked out of it
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not seat.Occupant and driver.Parent then
			task.wait(0.5)
			driver:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
			seat:Sit(humanoid)
		end
	end)
	groundParams:AddToFilter(driver)
end

---------------------------------------------------------------------------
-- Moving the sleigh
---------------------------------------------------------------------------

local function updateFilter()
	local filter: { Instance } = { sleigh }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(filter, player.Character)
		end
	end
	for _, name in { "Enemies", "Buddy" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(filter, folder)
		end
	end
	for _, plow in CollectionService:GetTagged("SnowPlow") do
		table.insert(filter, plow)
	end
	groundParams.FilterDescendantsInstances = filter
end

local function groundAt(position: Vector3, fallback: number): number
	local hit = workspace:Raycast(Vector3.new(position.X, fallback + 12, position.Z), Vector3.new(0, -30, 0), groundParams)
	return if hit then hit.Position.Y else fallback
end

-- the sleigh's root at this distance along the route
local function poseAt(at: number, dt: number): CFrame
	local here = route:At(at)
	local behind = route:At(at - 2)
	local ahead = route:At(at + 10) -- the horses lead the way round the bends
	local flatAhead = (ahead - behind)
	if flatAhead.Magnitude < 0.01 then
		flatAhead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	local y = groundAt(here, groundY)
	groundY = if dt > 0 then groundY + (y - groundY) * math.min(dt * 8, 1) else y
	local frontY = groundAt(here + flatAhead.Unit * 6, groundY)
	local slope = math.clamp((frontY - groundY) / 6, -0.25, 0.25)
	local position = Vector3.new(here.X, groundY + ROOT_HEIGHT, here.Z)
	local look = flatAhead.Unit + Vector3.new(0, slope, 0)
	return CFrame.lookAt(position, position + look)
end

-- how much to slow down for the bend ahead (1 = not at all)
local function bendFactor(at: number): number
	local a = route:At(at - 2)
	local b = route:At(at + 2)
	local c = route:At(at + 8)
	local d = route:At(at + 12)
	local first, second = b - a, d - c
	if first.Magnitude < 0.01 or second.Magnitude < 0.01 then
		return 1
	end
	local turn = math.acos(math.clamp(first.Unit:Dot(second.Unit), -1, 1))
	return math.clamp(1 - turn / math.pi * 1.5, 0.45, 1)
end

---------------------------------------------------------------------------
-- Riders
---------------------------------------------------------------------------

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

local function unseat(seat: Seat)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	local occupant = seat.Occupant
	if occupant then
		occupant.Sit = false
	end
end

-- sets a character down on the ground beside the sleigh, on the right (the
-- pavement side): the left-hand rider a little further forward
local function setDown(character: Model, seat: Seat)
	local left = root.CFrame:PointToObjectSpace(seat.Position).X < 0
	local spot = root.CFrame * Vector3.new(4.8, 0, if left then 3 else 6.5)
	local y = groundAt(spot, groundY)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local feet = Vector3.new(spot.X, y + 3, spot.Z)
	character:PivotTo(CFrame.lookAt(feet, feet + look))
	local characterRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if characterRoot then
		characterRoot.AssemblyLinearVelocity = Vector3.zero
	end
end

local endTour: (early: boolean) -> ()

local function leave(player: Player)
	local rider = riders[player]
	if not rider then
		return
	end
	riders[player] = nil
	for _, connection in rider.connections do
		connection:Disconnect()
	end
	player:SetAttribute("OnSleigh", nil)
	if rider.seat.Occupant and rider.seat.Occupant.Parent == player.Character then
		unseat(rider.seat)
	end
	local character = player.Character
	if character and character.Parent then
		task.defer(setDown, character, rider.seat)
	end
	if riderCount() == 0 and (state == "Boarding" or state == "Touring") then
		task.spawn(endTour, true)
	end
end

local function freeSeat(): Seat?
	for _, seat in seats do
		if not seat.Occupant then
			return seat
		end
	end
	return nil
end

local function seatsFull(): boolean
	return freeSeat() == nil
end

local startTour: () -> ()

local function board(player: Player)
	if riders[player] or not (state == "Parked" or state == "Boarding") then
		return
	end
	local humanoid = humanoidOf(player)
	local seat = freeSeat()
	if not humanoid or not seat then
		return
	end
	if humanoid.SeatPart then
		return -- already sitting somewhere else (a snowmobile, a log)
	end
	local rider: Rider = { player = player, seat = seat, connections = {} }
	riders[player] = rider
	player:SetAttribute("OnSleigh", true)
	seat:Sit(humanoid)
	table.insert(
		rider.connections,
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if seat.Occupant ~= humanoid then
				leave(player)
			end
		end)
	)
	table.insert(rider.connections, humanoid.Died:Connect(function()
		leave(player)
	end))
	table.insert(rider.connections, player.CharacterRemoving:Connect(function()
		leave(player)
	end))
	task.delay(1, function()
		if riders[player] == rider and seat.Occupant ~= humanoid then
			leave(player) -- couldn't sit down after all
		end
	end)
	if state == "Parked" then
		task.spawn(startTour)
	end
end

---------------------------------------------------------------------------
-- The tour
---------------------------------------------------------------------------

local function sparkles(cframe: CFrame)
	local holder = Instance.new("Part")
	holder.Name = "SleighSparkles"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(6, 5, 22)
	holder.CFrame = cframe * CFrame.new(0, 2, -3)
	local particles = Instance.new("ParticleEmitter")
	particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	particles.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 120, 120))
	particles.LightEmission = 1
	particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	particles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	particles.Lifetime = NumberRange.new(1.2, 2.2)
	particles.Speed = NumberRange.new(2, 6)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Shape = Enum.ParticleEmitterShape.Box
	particles.Rate = 0
	particles.Parent = holder
	holder.Parent = workspace
	particles:Emit(120)
	task.delay(3, holder.Destroy, holder)
end

local function parkNow()
	distance = 0
	speed = 0
	nextMark = 1
	stopping = false
	sleigh:SetAttribute("Speed", 0)
	sleigh:SetAttribute("Stop", nil)
	groundY = park.Position.Y
	root.CFrame = park.CFrame * CFrame.new(0, ROOT_HEIGHT, 0)
	setState("Parked")
end

startTour = function()
	setState("Boarding")
	say(LINES.boarding, BOARDING_SECONDS)
	local started = os.clock()
	while os.clock() - started < BOARDING_SECONDS do
		task.wait(0.25)
		if state ~= "Boarding" then
			return -- everyone got off again
		end
		if seatsFull() and os.clock() - started > BOARDING_FULL_SECONDS then
			break
		end
	end
	if state ~= "Boarding" or riderCount() == 0 then
		return
	end
	distance = 0
	speed = 0
	nextMark = 1
	groundY = park.Position.Y
	setState("Touring")
end

endTour = function(early: boolean)
	if state == "Stopping" or state == "Parked" then
		return
	end
	local wasBoarding = state == "Boarding"
	setState("Stopping")
	stopping = true
	if wasBoarding then
		parkNow()
		return
	end
	if early then
		say(LINES.stopping, 5)
		local waited = 0
		while speed > 0.05 and waited < 8 do
			waited += task.wait(0.1)
		end
		task.wait(2.5)
	else
		say(LINES.arrived, 6)
		task.wait(1.5)
	end
	-- everyone climbs down
	for player in riders do
		leave(player)
	end
	for _, seat in seats do
		if seat.Occupant then
			unseat(seat)
		end
	end
	if early then
		task.wait(1.5)
		sparkles(root.CFrame)
		task.wait(0.3)
		parkNow()
		sparkles(root.CFrame)
	else
		task.wait(2)
		parkNow()
	end
end

local function drive(dt: number)
	local length = route.length
	local _, routeSpeed = route:At(distance)
	local wanted = if stopping then 0 else routeSpeed * bendFactor(distance)
	-- pull up gently at the end
	wanted = math.min(wanted, math.sqrt(2 * BRAKING * math.max(length - distance - 0.2, 0)))
	if wanted > speed then
		speed = math.min(speed + ACCELERATION * dt, wanted)
	else
		speed = math.max(speed - BRAKING * dt, wanted)
	end
	distance = math.min(distance + speed * dt, length)
	root.CFrame = poseAt(distance, dt)

	local marks = route.marks
	while nextMark <= #marks and distance >= marks[nextMark].distance do
		local mark = marks[nextMark]
		sleigh:SetAttribute("Stop", mark.name)
		say(mark.line)
		nextMark += 1
	end

	if not stopping and distance >= length - 0.3 and speed < 0.4 then
		task.spawn(endTour, false)
	end
end

---------------------------------------------------------------------------
-- Set up
---------------------------------------------------------------------------

function SleighRide.Init()
	local greybox = workspace:FindFirstChild("Cassmoor") and workspace.Cassmoor:FindFirstChild("Greybox")
	local folder = greybox and greybox:FindFirstChild("Sleigh_Ride")
	local model = folder and folder:FindFirstChild("Sleigh")
	local parkPart = folder and folder:FindFirstChild("Sleigh_Park")
	if not (model and model:IsA("Model") and model.PrimaryPart and parkPart and parkPart:IsA("BasePart")) then
		warn("[SleighRide] Greybox.Sleigh_Ride is missing its Sleigh or Sleigh_Park")
		return
	end
	sleigh = model
	root = model.PrimaryPart :: BasePart
	park = parkPart
	root.Anchored = true
	CollectionService:AddTag(sleigh, TAG)
	for _, name in PASSENGER_SEATS do
		local seat = sleigh:FindFirstChild(name)
		if seat and seat:IsA("Seat") then
			table.insert(seats, seat)
		end
	end
	route = SleighRoute.Build(park.Position)

	-- climbing in
	local attachment = Instance.new("Attachment")
	attachment.Name = "BoardAttachment"
	attachment.Position = Vector3.new(0, 1.5, 5)
	attachment.Parent = root
	prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RidePrompt"
	prompt.ActionText = "Ride the sleigh"
	prompt.ObjectText = "Christmas Lights Tour"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = attachment
	prompt.Triggered:Connect(board)

	-- getting off
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SleighRide") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player, request)
		if request == "Leave" then
			leave(player)
		end
	end)
	Players.PlayerRemoving:Connect(leave)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(updateFilter)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(updateFilter)
	end
	updateFilter()

	parkNow()
	task.spawn(makeDriver)

	-- a friendly word for anyone who walks up while it's waiting
	local greeted: { [Player]: number } = {}
	task.spawn(function()
		while true do
			task.wait(1)
			if state == "Parked" then
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local characterRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if characterRoot and (characterRoot.Position - root.Position).Magnitude < 22 then
						if os.clock() - (greeted[player] or -math.huge) > 60 then
							greeted[player] = os.clock()
							say(LINES.parked, 6)
						end
					end
				end
			end
		end
	end)

	-- Studio only, for testing: setting the sleigh's DebugDistance attribute
	-- jumps it that far along the route.
	if RunService:IsStudio() then
		sleigh:GetAttributeChangedSignal("DebugDistance"):Connect(function()
			local jump = sleigh:GetAttribute("DebugDistance")
			if typeof(jump) == "number" and state == "Touring" then
				distance = math.clamp(jump, 0, route.length)
				while nextMark <= #route.marks and route.marks[nextMark].distance < distance - 30 do
					nextMark += 1
				end
			end
		end)
	end

	RunService.Heartbeat:Connect(function(dt)
		if state == "Touring" or (state == "Stopping" and speed > 0) then
			drive(math.min(dt, 0.1))
			sleigh:SetAttribute("Speed", math.floor(speed * 10 + 0.5) / 10)
		end
	end)
end

return SleighRide
