-- NorthPole: Mrs. Claus at home in Santa's Village, waiting for Santa.
--
-- Mrs. Claus is an R15 character (a Model tagged "MrsClaus", built in Studio
-- inside Workspace.Cassmoor.Greybox.North_Pole) in Santa's House. She is always
-- kind. She goes about the great room and the kitchen: she keeps going back to
-- the front window to look out for Santa's sleigh, warms her hands at the fire,
-- checks the Nice List, knits in the rocking chair by the tree, stirs the cocoa
-- on the stove and rolls out gingerbread at the island. Now and then she says
-- something to herself in a speech bubble.
--
-- Press E (Talk) near her and she stops, turns to you and says something.
-- What she says changes once Christmas is saved (workspace attribute
-- ChristmasSaved, set by LairGiants).
--
-- She walks with PathfindingService and plays Roblox's default R15 idle, walk
-- and sit animations from the server, which replicate to everyone.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")

local NorthPole = {}

local IDLE_ANIM = "rbxassetid://507766388"
local WALK_ANIM = "rbxassetid://507777826"
local SIT_ANIM = "rbxassetid://2506281703"

local TALK_PAUSE = 6 -- seconds she stays turned to you after you talk to her
local BUBBLE_TIME = 5

-- Places she goes in Santa's House. `look` is the way she faces when she gets
-- there. The window comes up most often: she is waiting for Santa.
type Spot = { name: string, position: Vector3, look: Vector3, stay: NumberRange, seat: string?, lines: { string } }

local SPOTS: { Spot } = {
	{
		name = "Window",
		position = Vector3.new(610.5, 4.7, -1405),
		look = Vector3.new(-1, 0, 0),
		stay = NumberRange.new(14, 22),
		lines = {
			"Any sign of that sleigh yet...?",
			"He's never been gone this long before.",
			"I'll leave the porch light on for you, dear.",
			"Was that a sleigh bell? ...No, just the wind.",
		},
	},
	{
		name = "Fireplace",
		position = Vector3.new(625, 4.7, -1376),
		look = Vector3.new(0, 0, 1),
		stay = NumberRange.new(8, 12),
		lines = { "There. A nice warm fire for when he gets home.", "Five stockings, all hung with care." },
	},
	{
		name = "Nice_List",
		position = Vector3.new(633.5, 4.7, -1420),
		look = Vector3.new(1, 0, 0),
		stay = NumberRange.new(8, 12),
		lines = { "Let me see... nice, nice, very nice!", "So many good children this year." },
	},
	{
		name = "Rocking_Chair",
		position = Vector3.new(614.5, 4.7, -1385),
		look = Vector3.new(0, 0, 1),
		stay = NumberRange.new(16, 24),
		seat = "Rocking_Seat",
		lines = { "Knit one, purl two... a new scarf for Santa.", "A little rest by the tree." },
	},
	{
		name = "Window",
		position = Vector3.new(610.5, 4.7, -1405),
		look = Vector3.new(-1, 0, 0),
		stay = NumberRange.new(14, 22),
		lines = { "Come home soon, my love.", "The reindeer miss you too, you know." },
	},
	{
		name = "Stove",
		position = Vector3.new(625, 4.7, -1465),
		look = Vector3.new(0, 0, -1),
		stay = NumberRange.new(9, 13),
		lines = { "Cocoa's on! Extra marshmallows for Santa.", "Mmm, that smells just right." },
	},
	{
		name = "Baking_Island",
		position = Vector3.new(621, 4.7, -1449.5),
		look = Vector3.new(0, 0, -1),
		stay = NumberRange.new(9, 13),
		lines = { "Gingerbread for the elves, when they come home.", "One for the tray... and one for me!" },
	},
}

local TALK_WAITING = {
	"Oh, hello dear! Have you seen Santa? He went out and never came back.",
	"Something dark has come over Cassmoor. I fear it has taken hold of Santa and dear Rudolph.",
	"Our three elves went missing too. Their beds are made up and waiting for them.",
	"If anyone can bring Santa home, it's you. Do be careful!",
	"Would you like a gingerbread cookie? Take two, you look cold.",
	"I keep watching that window. He always comes home for Christmas.",
}

local TALK_SAVED = {
	"You saved Christmas! Santa and Rudolph are good and jolly again. Thank you, dear!",
	"He'll be home before the cocoa gets cold, I just know it.",
	"Rudolph's stall is all ready, with a fresh carrot waiting.",
	"Merry Christmas, sweetheart! Ho ho ho, as Santa would say.",
	"The workshop will be humming again by morning!",
}

type Claus = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart,
	tracks: { idle: AnimationTrack?, walk: AnimationTrack?, sit: AnimationTrack? },
	bubble: TextLabel,
	bubbleGui: BillboardGui,
	bubbleToken: number,
	pausedUntil: number,
	talkIndex: { [Player]: number },
}

local function loadTrack(animator: Animator, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn("[NorthPole] could not load animation " .. id .. ": " .. tostring(track))
		return nil
	end
	track.Priority = priority
	track.Looped = true
	return track
end

local function makeBubble(head: BasePart): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Speech_Bubble"
	gui.Size = UDim2.new(9, 0, 2.6, 0)
	gui.StudsOffset = Vector3.new(0, 2.8, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = head

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	frame.BackgroundTransparency = 0.05
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(180, 30, 40)
	stroke.Thickness = 2
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(120, 20, 30)
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = ""
	label.Parent = frame
	return gui, label
end

local function say(claus: Claus, text: string, seconds: number?)
	claus.bubbleToken += 1
	local token = claus.bubbleToken
	claus.bubble.Text = text
	claus.bubbleGui.Enabled = true
	task.delay(seconds or BUBBLE_TIME, function()
		if claus.bubbleToken == token then
			claus.bubbleGui.Enabled = false
		end
	end)
end

local function face(claus: Claus, direction: Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 or claus.humanoid.Sit then
		return
	end
	local position = claus.root.Position
	claus.root.CFrame = CFrame.lookAt(position, position + flat.Unit)
end

local function setWalking(claus: Claus, walking: boolean)
	local tracks = claus.tracks
	if walking then
		if tracks.walk and not tracks.walk.IsPlaying then
			tracks.walk:Play(0.2)
		end
	elseif tracks.walk and tracks.walk.IsPlaying then
		tracks.walk:Stop(0.2)
	end
end

local function waitWhilePaused(claus: Claus)
	while os.clock() < claus.pausedUntil do
		task.wait(0.25)
	end
end

-- walk to a point, step by step along a path; gives up on a step after a while
local function moveStep(claus: Claus, target: Vector3): boolean
	local humanoid = claus.humanoid
	local reached = false
	local connection = humanoid.MoveToFinished:Connect(function(ok)
		reached = ok
	end)
	humanoid:MoveTo(target)
	local started = os.clock()
	while not reached and os.clock() - started < 6 do
		if os.clock() < claus.pausedUntil then
			-- someone is talking to her: stop where she is, then carry on
			humanoid:MoveTo(claus.root.Position)
			setWalking(claus, false)
			waitWhilePaused(claus)
			setWalking(claus, true)
			humanoid:MoveTo(target)
			started = os.clock()
		end
		task.wait(0.1)
	end
	connection:Disconnect()
	return reached
end

local function walkTo(claus: Claus, target: Vector3)
	local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 5.5, AgentCanJump = false })
	local ok = pcall(function()
		path:ComputeAsync(claus.root.Position, target)
	end)
	setWalking(claus, true)
	if ok and path.Status == Enum.PathStatus.Success then
		for i, waypoint in path:GetWaypoints() do
			if i > 1 and not moveStep(claus, waypoint.Position) then
				break
			end
		end
	else
		moveStep(claus, target)
	end
	setWalking(claus, false)
end

local function sitIn(claus: Claus, seatName: string, seconds: number)
	local seat = claus.model.Parent and claus.model.Parent:FindFirstChild("Santas_House")
	seat = seat and seat:FindFirstChild(seatName, true)
	if not (seat and seat:IsA("Seat")) or seat.Occupant then
		task.wait(seconds) -- someone else is in her chair: she just waits by it
		return
	end
	seat:Sit(claus.humanoid)
	if claus.tracks.sit then
		claus.tracks.sit:Play(0.3)
	end
	task.wait(seconds)
	waitWhilePaused(claus)
	if claus.tracks.sit then
		claus.tracks.sit:Stop(0.3)
	end
	claus.humanoid.Sit = false
	claus.humanoid.Jump = true
	task.wait(0.6)
end

local function routine(claus: Claus)
	local random = Random.new()
	local index = 0
	while claus.model.Parent do
		index = index % #SPOTS + 1
		local spot = SPOTS[index]
		walkTo(claus, spot.position)
		face(claus, spot.look)
		local stay = random:NextNumber(spot.stay.Min, spot.stay.Max)
		local lines = spot.lines
		if workspace:GetAttribute("ChristmasSaved") and spot.name == "Window" then
			lines = { "I can feel it... he's on his way home!", "The sky looks merrier already." }
		end
		task.delay(random:NextNumber(1, 3), function()
			if os.clock() >= claus.pausedUntil then
				say(claus, lines[random:NextInteger(1, #lines)], BUBBLE_TIME)
			end
		end)
		if spot.seat then
			sitIn(claus, spot.seat, stay)
		else
			task.wait(stay)
			waitWhilePaused(claus)
		end
	end
end

local function talk(claus: Claus, player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	claus.pausedUntil = os.clock() + TALK_PAUSE
	if root and root:IsA("BasePart") then
		face(claus, root.Position - claus.root.Position)
	end
	local lines = if workspace:GetAttribute("ChristmasSaved") then TALK_SAVED else TALK_WAITING
	local n = (claus.talkIndex[player] or 0) % #lines + 1
	claus.talkIndex[player] = n
	say(claus, lines[n], TALK_PAUSE)
end

local function setUp(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if not (humanoid and root and root:IsA("BasePart") and head and head:IsA("BasePart")) then
		warn("[NorthPole] " .. model:GetFullName() .. " needs a Humanoid, HumanoidRootPart and Head")
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	pcall(function()
		root:SetNetworkOwner(nil) -- the server walks her, not a nearby player
	end)

	local gui, label = makeBubble(head)
	local claus: Claus = {
		model = model,
		humanoid = humanoid,
		root = root,
		head = head,
		tracks = {
			idle = loadTrack(animator, IDLE_ANIM, Enum.AnimationPriority.Idle),
			walk = loadTrack(animator, WALK_ANIM, Enum.AnimationPriority.Movement),
			sit = loadTrack(animator, SIT_ANIM, Enum.AnimationPriority.Action),
		},
		bubble = label,
		bubbleGui = gui,
		bubbleToken = 0,
		pausedUntil = 0,
		talkIndex = {},
	}
	if claus.tracks.idle then
		claus.tracks.idle:Play()
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk_Prompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = "Mrs. Claus"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		talk(claus, player)
	end)

	game:GetService("Players").PlayerRemoving:Connect(function(player)
		claus.talkIndex[player] = nil
	end)

	task.spawn(routine, claus)
end

function NorthPole.Init()
	for _, model in CollectionService:GetTagged("MrsClaus") do
		setUp(model)
	end
	CollectionService:GetInstanceAddedSignal("MrsClaus"):Connect(setUp)
end

return NorthPole
