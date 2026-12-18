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
-- ChristmasSaved, set by LairGiants), once Santa is home (SantaHome) and on
-- Christmas morning (ChristmasMorning).
--
-- Santa comes home (NorthPole.SantaComesHome, called by Homecoming once the
-- giants have left the stone circle): Good Santa (ServerStorage.
-- Good_Santa_Template, an R15 rig built in Studio from Mrs. Claus's) flies
-- home in his sleigh. Santas_Sleigh is away (in ServerStorage) until then. It
-- swoops in from the east over the village with sleigh bells ringing and a
-- trail of sparkles, Rudolph in front with his nose glowing, turns over the
-- snow north of the house and lands in its place at the end of the runway.
-- Santa climbs out and walks up to the house. Mrs. Claus hears the bells,
-- stops what she's doing and hurries out onto the porch to meet him, they
-- talk, Rudolph trots off in a puff of sparkles and appears in his empty stall
-- in the Reindeer Barn (a copy of Blitzen with a glowing red nose, and the
-- "Gone missing" sign on his stall says "Welcome home"), and SantaHome is set.
-- (If the sleigh is missing, Santa appears at the gate and walks in.) Then
-- Santa goes in and sits in his armchair by the fire, and Mrs. Claus carries on
-- with her day. Press E (Talk) near Santa: the first time, he thanks you and
-- sends you home to bed, and Homecoming starts Christmas morning.
--
-- She walks with PathfindingService and plays Roblox's default R15 idle, walk
-- and sit animations from the server, which replicate to everyone.
--
-- The three elves (Jingle, Twinkle and Pip: small R15 Models tagged
-- "NorthPoleElf", built in Studio and kept in ServerStorage.North_Pole_Elves,
-- each with a Bed attribute 1-3) are away until the ritual is done (workspace
-- attribute RitualDone, set by RitualSystem). Then, no longer spirits, they
-- appear in a burst of sparkles just inside the Santa's Village gate, walk up
-- the boulevard, let themselves into Santa's House (Doors.SetOpen) and go to
-- their bedroom. From then on they live there: they sleep in their own beds
-- (Zzz), play checkers together at the little table, rummage in the toy chest
-- and straighten their hats on the hat hooks. Press E (Talk) near one and it
-- says something to you. ElvesHome is set on workspace once they are home.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CharacterSelect = require(script.Parent.CharacterSelect)
local Doors = require(script.Parent.Doors)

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

local TALK_ELVES_HOME = {
	"Our three elves came home! They're tucked up in their room, bless them.",
	"Something dark has come over Cassmoor. I fear it still has hold of Santa and dear Rudolph.",
	"The elves say you set them free. Thank you, dear!",
	"If anyone can bring Santa home now, it's you. Do be careful!",
	"Would you like a gingerbread cookie? Take two, you look cold.",
}

local TALK_SAVED = {
	"You saved Christmas! Santa and Rudolph are good and jolly again. Thank you, dear!",
	"He'll be home before the cocoa gets cold, I just know it.",
	"Rudolph's stall is all ready, with a fresh carrot waiting.",
	"Merry Christmas, sweetheart! Ho ho ho, as Santa would say.",
	"And our elves are home safe too. What a Christmas!",
	"The workshop will be humming again by morning!",
}

local TALK_SANTA_HOME = {
	"Santa's home! Sitting in his own chair by the fire, just as it should be.",
	"Thank you for bringing him home, dear. I'll never forget it.",
	"Have you said hello to Rudolph? He's in his stall, nose glowing like a lantern.",
	"Go and talk to Santa, sweetheart. He's been asking about you.",
}

local TALK_MORNING = {
	"Merry Christmas, dear! Did you find your presents?",
	"Santa's fast asleep in his chair. He's earned it.",
	"Cocoa and gingerbread for breakfast, it's Christmas!",
	"The elves are already back at work in the workshop. Busy, busy!",
}

local TALK_SANTA_MORNING = {
	"Ho ho ho! Merry Christmas, %s!",
	"I hope you liked what you found under the tree.",
	"Rudolph says thank you too. Well, he snorted. That means thank you.",
	"Next Christmas Eve, I'll stay well away from strange black books. Ho ho ho!",
}

type Npc = {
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
	routineThread: thread?,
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

local function say(claus: Npc, text: string, seconds: number?)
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

local function face(claus: Npc, direction: Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 or claus.humanoid.Sit then
		return
	end
	local position = claus.root.Position
	claus.root.CFrame = CFrame.lookAt(position, position + flat.Unit)
end

local function setWalking(claus: Npc, walking: boolean)
	local tracks = claus.tracks
	if walking then
		if tracks.walk and not tracks.walk.IsPlaying then
			tracks.walk:Play(0.2)
		end
	elseif tracks.walk and tracks.walk.IsPlaying then
		tracks.walk:Stop(0.2)
	end
end

local function waitWhilePaused(claus: Npc)
	while os.clock() < claus.pausedUntil do
		task.wait(0.25)
	end
end

-- walk to a point, step by step along a path; gives up on a step after a while
local function moveStep(claus: Npc, target: Vector3): boolean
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

local function walkTo(claus: Npc, target: Vector3)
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

local function sitIn(claus: Npc, seatName: string, seconds: number)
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

local function routine(claus: Npc)
	local random = Random.new()
	local index = 0
	while claus.model.Parent do
		index = index % #SPOTS + 1
		local spot = SPOTS[index]
		walkTo(claus, spot.position)
		face(claus, spot.look)
		local stay = random:NextNumber(spot.stay.Min, spot.stay.Max)
		local lines = spot.lines
		if workspace:GetAttribute("SantaHome") and spot.name == "Window" then
			lines = { "What a night... and he's home safe and sound.", "Snow's falling. Perfect for Christmas morning." }
		elseif workspace:GetAttribute("ChristmasSaved") and spot.name == "Window" then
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

local mrsClaus: Npc? = nil

local function talk(claus: Npc, player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	claus.pausedUntil = os.clock() + TALK_PAUSE
	if root and root:IsA("BasePart") then
		face(claus, root.Position - claus.root.Position)
	end
	local lines = if workspace:GetAttribute("ChristmasMorning")
		then TALK_MORNING
		elseif workspace:GetAttribute("SantaHome") then TALK_SANTA_HOME
		elseif workspace:GetAttribute("ChristmasSaved") then TALK_SAVED
		elseif workspace:GetAttribute("ElvesHome") then TALK_ELVES_HOME
		else TALK_WAITING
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
	local claus: Npc = {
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

	Players.PlayerRemoving:Connect(function(player)
		claus.talkIndex[player] = nil
	end)

	mrsClaus = claus
	claus.routineThread = task.spawn(routine, claus)
end


---------------------------------------------------------------------------
-- The elves
---------------------------------------------------------------------------

local ELF_TAG = "NorthPoleElf"
local ELF_HOME_DELAY = 9 -- seconds after the ritual before they appear at the gate (ElfGhosts shows them freed in town first)
local ELF_STAGGER = 1.6 -- seconds between each elf setting off

local GATE_INSIDE = Vector3.new(446, 2, -1420)
local PORCH = Vector3.new(597, 2, -1420)
local KITCHEN_BY_DOOR = Vector3.new(639, 2, -1455)
local BEDROOM_IN = Vector3.new(651, 2, -1455)

-- each elf's bed (by its Bed attribute): where it lies and where it stands up
local BEDS = {
	{ x = 651, chair = 1 },
	{ x = 665, chair = 2 },
	{ x = 679, chair = 3 },
}
local BED_HEAD_Z = -1471.4 -- the head end, by the pillow
local BED_TOP_Y = 4.15
local BED_SIDE_Z = -1463.5 -- standing at the foot of the bed

local TOY_CHEST = Vector3.new(678.5, 2, -1449)
local HAT_HOOKS = Vector3.new(649, 2, -1444.5)

local ELF_LINES = {
	Jingle = {
		"Thank you for setting us free! It was so cold being a spirit.",
		"I can't wait to get back to the workshop. Those toys won't build themselves!",
		"Mrs. Claus made our beds up for us. Isn't she the best?",
	},
	Twinkle = {
		"We were spirits... and not nice ones. I'm so sorry if we scared you!",
		"King me! ...Oh, you're not playing? Never mind.",
		"Home sweet home. I missed my patchwork quilt!",
	},
	Pip = {
		"Shh, I'm the smallest, but I'm the best at wrapping!",
		"Have you seen Santa? I hope he's coming home too.",
		"Thanks for bringing us home. You're on the Nice List for sure!",
	},
}
local SLEEP_LINES = { "Zzz...", "Zzz... five more minutes...", "Zzz... candy canes... Zzz..." }
local CHECKERS_LINES = { "Your move!", "King me!", "No fair, you jumped two!", "Best of three?" }
local CHEST_LINES = { "Where did I put my yo-yo?", "Ooh, a spinning top!", "Everything's just where we left it." }
local HAT_LINES = { "Bell's a bit dull... there, shiny!", "Hat straight? Hat straight." }

type Elf = Npc & { bed: number, sleeping: boolean, wantSeat: boolean }

local elves: { Elf } = {}
local houseFolder: Instance? = nil

local function house(): Instance?
	if not houseFolder then
		for _, model in CollectionService:GetTagged("MrsClaus") do
			houseFolder = model.Parent and model.Parent:FindFirstChild("Santas_House")
		end
	end
	return houseFolder
end

local function door(name: string): Model?
	local h = house()
	local doors = h and h:FindFirstChild("Doors")
	local d = doors and doors:FindFirstChild(name)
	return if d and d:IsA("Model") then d else nil
end

local function bedroom(): Instance?
	local h = house()
	local interior = h and h:FindFirstChild("Interior")
	return interior and interior:FindFirstChild("Elves_Bedroom")
end

-- the three little chairs round the checkers table, nearest the table first
local function chairs(): { Seat }
	local list = {}
	local room = bedroom()
	if room then
		for _, child in room:GetChildren() do
			if child:IsA("Seat") then
				table.insert(list, child)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.Position.Z > b.Position.Z
	end)
	return list
end

local function sparkle(position: Vector3)
	local part = Instance.new("Part")
	part.Name = "Elf_Sparkle"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(4, 4, 4)
	part.Position = position + Vector3.new(0, 2, 0)
	part.Parent = workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(180, 255, 200))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = part
	emitter:Emit(60)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 235, 170)
	light.Brightness = 3
	light.Range = 14
	light.Parent = part

	local emitterSound = Instance.new("AudioEmitter")
	emitterSound:SetDistanceAttenuation({ [0] = 1, [20] = 0.5, [70] = 0 })
	emitterSound.Parent = part
	local audio = Instance.new("AudioPlayer")
	audio.Asset = "rbxassetid://138277374585498" -- chime
	audio.Volume = 0.6
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitterSound
	wire.Parent = audio
	audio:Play()

	task.delay(3, function()
		part:Destroy()
	end)
end

local function standUp(elf: Elf, at: Vector3)
	elf.root.Anchored = false
	elf.humanoid.PlatformStand = false
	elf.sleeping = false
	local height = elf.humanoid.HipHeight + elf.root.Size.Y / 2
	elf.root.CFrame = CFrame.new(at.X, 1.7 + height, at.Z)
	if elf.tracks.idle then
		elf.tracks.idle:Play(0.3)
	end
	task.wait(0.3)
end

local function getOutOfSeat(elf: Elf)
	if elf.humanoid.SeatPart then
		elf.humanoid.Sit = false
		elf.humanoid.Jump = true
		task.wait(0.5)
	end
end

local function sleep(elf: Elf, seconds: number)
	local spot = BEDS[elf.bed]
	local room = bedroom()
	local bed = room and room:FindFirstChild("Elf_Bed_" .. elf.bed)
	local seat = bed and bed:FindFirstChildWhichIsA("Seat")
	if seat and seat.Occupant then
		task.wait(seconds / 3) -- someone is sitting on the bed: try again later
		return
	end
	walkTo(elf, Vector3.new(spot.x + 3.2, 2, BED_SIDE_Z))
	-- lie on the bed on its back, head on the pillow
	if elf.tracks.idle then
		elf.tracks.idle:Stop(0.2)
	end
	elf.sleeping = true
	elf.humanoid.PlatformStand = true
	elf.root.Anchored = true
	local headToRoot = (elf.head.Position - elf.root.Position).Magnitude
	local position = Vector3.new(spot.x, BED_TOP_Y + 0.45, BED_HEAD_Z + headToRoot)
	elf.root.CFrame = CFrame.lookAt(position, position + Vector3.yAxis, Vector3.new(0, 0, -1))
	local started = os.clock()
	while os.clock() - started < seconds do
		if os.clock() >= elf.pausedUntil then
			say(elf, SLEEP_LINES[math.random(#SLEEP_LINES)], 4)
		end
		task.wait(math.random(7, 11))
	end
	waitWhilePaused(elf)
	standUp(elf, Vector3.new(spot.x + 3.2, 2, BED_SIDE_Z))
end

local function playCheckers(elf: Elf, seconds: number)
	local seat = chairs()[BEDS[elf.bed].chair]
	if not seat then
		task.wait(seconds)
		return
	end
	walkTo(elf, seat.Position + (seat.Position - Vector3.new(663, seat.Position.Y, -1446)).Unit * 1.5)
	if seat.Occupant then
		face(elf, Vector3.new(663, 0, -1446) - elf.root.Position)
		task.wait(seconds) -- a player has the chair: watch the game instead
		return
	end
	elf.wantSeat = true
	seat:Sit(elf.humanoid)
	if elf.tracks.sit then
		elf.tracks.sit:Play(0.3)
	end
	local started = os.clock()
	while os.clock() - started < seconds do
		task.wait(math.random(5, 9))
		if os.clock() >= elf.pausedUntil and math.random() < 0.6 then
			say(elf, CHECKERS_LINES[math.random(#CHECKERS_LINES)], 3)
		end
	end
	waitWhilePaused(elf)
	if elf.tracks.sit then
		elf.tracks.sit:Stop(0.3)
	end
	elf.wantSeat = false
	getOutOfSeat(elf)
end

local function visit(elf: Elf, position: Vector3, look: Vector3, lines: { string }, seconds: number)
	walkTo(elf, position + Vector3.new(0, 0, (elf.bed - 2) * 2.2))
	face(elf, look)
	task.delay(1, function()
		if os.clock() >= elf.pausedUntil then
			say(elf, lines[math.random(#lines)], 3.5)
		end
	end)
	task.wait(seconds)
	waitWhilePaused(elf)
end

local function homeRoutine(elf: Elf)
	local random = Random.new(elf.bed * 7919)
	while elf.model.Parent do
		-- the three play checkers together, then each does its own thing, then bed
		playCheckers(elf, random:NextNumber(25, 40))
		if random:NextNumber() < 0.5 then
			visit(elf, TOY_CHEST, Vector3.new(1, 0, 0), CHEST_LINES, random:NextNumber(8, 14))
		else
			visit(elf, HAT_HOOKS, Vector3.new(-1, 0, 0), HAT_LINES, random:NextNumber(6, 10))
		end
		sleep(elf, random:NextNumber(45, 75))
	end
end

local function elfTalk(elf: Elf, player: Player)
	elf.pausedUntil = os.clock() + TALK_PAUSE
	if elf.sleeping then
		say(elf, "Mmm... Zzz... hello... Zzz...", TALK_PAUSE)
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		face(elf, root.Position - elf.root.Position)
	end
	local lines = ELF_LINES[elf.model.Name] or ELF_LINES.Jingle
	local n = (elf.talkIndex[player] or 0) % #lines + 1
	elf.talkIndex[player] = n
	say(elf, lines[n], TALK_PAUSE)
end

-- put an elf from ServerStorage into the world and get it ready to walk
local function wakeElf(template: Model, folder: Instance, at: Vector3): Elf?
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if not (humanoid and root and root:IsA("BasePart") and head and head:IsA("BasePart")) then
		warn("[NorthPole] elf " .. template.Name .. " needs a Humanoid, HumanoidRootPart and Head")
		return nil
	end
	local height = humanoid.HipHeight + root.Size.Y / 2
	model:PivotTo(CFrame.lookAt(at + Vector3.new(0, height - 2 + 0.4, 0), PORCH + Vector3.new(0, height, 0)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local gui, label = makeBubble(head)
	gui.Size = UDim2.new(7, 0, 2.2, 0)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	local elf: Elf = {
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
		bed = model:GetAttribute("Bed") or (#elves + 1),
		sleeping = false,
		wantSeat = false,
	}
	if elf.tracks.idle then
		elf.tracks.idle:Play()
	end
	-- walking past a little chair would sit them down: get straight back up
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		if humanoid.SeatPart and not elf.wantSeat then
			task.defer(function()
				humanoid.Sit = false
				humanoid.Jump = true
			end)
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk_Prompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = humanoid.DisplayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		elfTalk(elf, player)
	end)
	table.insert(elves, elf)
	return elf
end

local function comeHome(instantly: boolean)
	if workspace:GetAttribute("ElvesHome") or #elves > 0 then
		return
	end
	local storage = ServerStorage:FindFirstChild("North_Pole_Elves")
	local folder = house() and (house() :: Instance).Parent
	if not (storage and folder) then
		warn("[NorthPole] the elves or Santa's House are missing")
		return
	end
	local templates = {}
	for _, template in storage:GetChildren() do
		if template:IsA("Model") and template:HasTag(ELF_TAG) then
			table.insert(templates, template)
		end
	end
	table.sort(templates, function(a, b)
		return (a:GetAttribute("Bed") or 0) < (b:GetAttribute("Bed") or 0)
	end)

	if instantly then
		-- the ritual was already done: they are simply at home
		for _, template in templates do
			local bed = template:GetAttribute("Bed") or 1
			local elf = wakeElf(template, folder, Vector3.new(BEDS[bed].x + 3.2, 2, BED_SIDE_Z))
			if elf then
				task.spawn(homeRoutine, elf)
			end
		end
		workspace:SetAttribute("ElvesHome", true)
		return
	end

	task.wait(ELF_HOME_DELAY)
	local arrived = 0
	for i, template in templates do
		local start = GATE_INSIDE + Vector3.new(0, 0, (i - 2) * 3)
		sparkle(start)
		local elf = wakeElf(template, folder, start)
		if elf then
			task.spawn(function()
				task.wait(0.5)
				say(elf, if i == 1 then "We're home! We're really home!" else "Hooray! Home at last!", 4)
				walkTo(elf, PORCH + Vector3.new(0, 0, (i - 2) * 2.5))
				if i == 1 then
					local front = door("Front_Door")
					if front then
						Doors.SetOpen(front, true)
					end
				end
				task.wait(0.4 + i * 0.6)
				walkTo(elf, KITCHEN_BY_DOOR)
				if i == 1 then
					local elvesDoor = door("Elves_Door")
					if elvesDoor then
						Doors.SetOpen(elvesDoor, true)
					end
					say(elf, "Our beds! Mrs. Claus made them up for us!", 4)
				end
				walkTo(elf, BEDROOM_IN)
				arrived += 1
				if arrived == #templates then
					-- all in: close up behind them
					task.wait(2)
					for _, name in { "Front_Door", "Elves_Door" } do
						local d = door(name)
						if d then
							task.spawn(Doors.SetOpen, d, false)
						end
					end
					workspace:SetAttribute("ElvesHome", true)
				end
				homeRoutine(elf)
			end)
		end
		task.wait(ELF_STAGGER)
	end
end

---------------------------------------------------------------------------
-- Santa comes home
---------------------------------------------------------------------------

local SANTA_MEET = Vector3.new(586, 2, -1420) -- on the walk in front of the porch
local CLAUS_MEET = Vector3.new(592, 2, -1420) -- at the foot of the porch steps
local SANTA_WALK_SPEED = 11
local RUDOLPH_STALL_X = 540 -- the empty stall between Vixen and Comet
local SLEIGH_BELLS = "rbxassetid://6974173557" -- "Sleigh Bells" (CC0)

local santa: Npc? = nil
local santaThanked = false

-- Stops Mrs. Claus's day where she is (getting her up if she's sitting).
local function stopRoutine(claus: Npc)
	if claus.routineThread then
		pcall(task.cancel, claus.routineThread)
		claus.routineThread = nil
	end
	claus.humanoid:MoveTo(claus.root.Position)
	setWalking(claus, false)
	if claus.humanoid.Sit then
		if claus.tracks.sit then
			claus.tracks.sit:Stop(0.3)
		end
		claus.humanoid.Sit = false
		claus.humanoid.Jump = true
		task.wait(0.6)
	end
end

local function jingle(position: Vector3)
	local part = Instance.new("Part")
	part.Name = "Sleigh_Bells"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = position + Vector3.new(0, 4, 0)
	part.Parent = workspace
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [60] = 0.5, [220] = 0 })
	emitter.Parent = part
	local audio = Instance.new("AudioPlayer")
	audio.Asset = SLEIGH_BELLS
	audio.Volume = 1.2
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
	task.delay(12, part.Destroy, part)
end

local function reindeerHerd(): (Instance?, Model?)
	local northPole = house() and (house() :: Instance).Parent
	local barn = northPole and northPole:FindFirstChild("Reindeer_Barn")
	local herd = barn and barn:FindFirstChild("Reindeer")
	local blitzen = herd and herd:FindFirstChild("Blitzen")
	return herd, if blitzen and blitzen:IsA("Model") then blitzen else nil
end

-- A copy of Blitzen with Rudolph's glowing red nose (not parented).
local function makeRudolph(blitzen: Model): Model
	local rudolph = blitzen:Clone()
	rudolph.Name = "Rudolph"
	local nose = rudolph:FindFirstChild("Nose")
	if nose and nose:IsA("BasePart") then
		nose.Color = Color3.fromRGB(255, 30, 30)
		nose.Material = Enum.Material.Neon
		nose.Size *= 1.25
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 50, 40)
		glow.Range = 14
		glow.Brightness = 2.5
		glow.Parent = nose
	end
	return rudolph
end

---------------------------------------------------------------------------
-- Santa's sleigh
---------------------------------------------------------------------------

local SLEIGH_FLIGHT = 16 -- seconds from appearing in the sky to stopping in its place
local SLEIGH_FORWARD = Vector3.xAxis -- the sleigh faces east, down the runway
-- The flight, as offsets from where the sleigh rests (x east, y up, z south):
-- in high from the east over the village, a turn over the snow north of the
-- house, clear of the barn, and down onto its spot.
local SLEIGH_PATH = {
	Vector3.new(380, 170, 90),
	Vector3.new(210, 100, 50),
	Vector3.new(80, 50, 32),
	Vector3.new(12, 30, 30),
	Vector3.new(-22, 19, 15),
	Vector3.new(-20, 6, -1),
	Vector3.new(-9, 0.5, 0),
	Vector3.new(0, 0, 0),
}
local SAMPLES = 400
local SLEIGH_STEP_OUT = Vector3.new(628, 2, -1341) -- beside the sleigh, on the house side
local GOLD_SPARKLES = ColorSequence.new(Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 250, 220))

type SavedPart = { part: BasePart, cframe: CFrame, anchored: boolean, collide: boolean, touch: boolean, massless: boolean }

local sleigh: Model? = nil
local sleighHome: Instance? = nil
local sleighRest: CFrame? = nil
local harnessedRudolph: Model? = nil

-- Santa's away, so his sleigh is too: it waits in ServerStorage until he flies home.
local function stowSleigh()
	local h = house()
	local model = h and h.Parent and h.Parent:FindFirstChild("Santas_Sleigh")
	if not (model and model:IsA("Model")) then
		return
	end
	sleigh = model
	sleighHome = model.Parent
	sleighRest = model:GetPivot()
	model.Parent = ServerStorage
end

local function catmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

-- Points along the flight, spaced evenly by distance, in world space.
local function flightPoints(rest: Vector3): { Vector3 }
	local raw = {}
	local n = #SLEIGH_PATH
	for i = 1, n - 1 do
		local p0 = SLEIGH_PATH[math.max(i - 1, 1)]
		local p1, p2 = SLEIGH_PATH[i], SLEIGH_PATH[i + 1]
		local p3 = SLEIGH_PATH[math.min(i + 2, n)]
		for step = 0, 39 do
			table.insert(raw, rest + catmullRom(p0, p1, p2, p3, step / 40))
		end
	end
	table.insert(raw, rest + SLEIGH_PATH[n])
	local lengths = { 0 }
	for i = 2, #raw do
		lengths[i] = lengths[i - 1] + (raw[i] - raw[i - 1]).Magnitude
	end
	local total = lengths[#raw]
	local points = {}
	local j = 1
	for k = 0, SAMPLES do
		local want = total * k / SAMPLES
		while j < #raw - 1 and lengths[j + 1] < want do
			j += 1
		end
		local span = lengths[j + 1] - lengths[j]
		local alpha = if span > 0 then (want - lengths[j]) / span else 0
		table.insert(points, raw[j]:Lerp(raw[j + 1], math.clamp(alpha, 0, 1)))
	end
	return points
end

-- The sleigh's base frame (looking where it's going) at sample `k`, banking into turns.
local function flightFrame(points: { Vector3 }, k: number): CFrame
	local i = math.clamp(math.floor(k), 1, #points)
	local nextIndex = math.min(i + 3, #points)
	local prevIndex = math.max(i - 3, 1)
	local position = points[i]:Lerp(points[math.min(i + 1, #points)], k - math.floor(k))
	local ahead = points[nextIndex] - points[prevIndex]
	local direction = Vector3.new(ahead.X, ahead.Y * 0.5, ahead.Z)
	if direction.Magnitude < 1e-3 or i >= #points - 4 then
		direction = SLEIGH_FORWARD
	end
	-- bank: how fast the heading is turning
	local later = points[math.min(i + 12, #points)] - points[i]
	local roll = 0
	if later.Magnitude > 1 and ahead.Magnitude > 1e-3 then
		local a = math.atan2(ahead.X, ahead.Z)
		local b = math.atan2(later.X, later.Z)
		local turn = (b - a + math.pi) % (2 * math.pi) - math.pi
		roll = math.clamp(turn * 0.8, -0.35, 0.35)
	end
	return CFrame.lookAt(position, position + direction.Unit) * CFrame.Angles(0, 0, roll)
end

local function trail(parent: BasePart): (ParticleEmitter, AudioPlayer)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = GOLD_SPARKLES
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Lifetime = NumberRange.new(1.2, 2.2)
	sparkles.Speed = NumberRange.new(0.5, 2)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rate = 70
	sparkles.Parent = parent

	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [80] = 0.5, [300] = 0 })
	emitter.Parent = parent
	local bells = Instance.new("AudioPlayer")
	bells.Asset = SLEIGH_BELLS
	bells.Volume = 1.3
	bells.Looping = true
	bells.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = bells
	wire.TargetInstance = emitter
	wire.Parent = bells
	bells:Play()
	return sparkles, bells
end

-- Flies the sleigh home with Santa in it and Rudolph in front. `onOverhead` runs
-- when it's about halfway. Yields until it has stopped in its place; returns
-- false (doing nothing) if the sleigh isn't there.
local function flySleighHome(npc: Npc, onOverhead: () -> ()): boolean
	local model, home, rest = sleigh, sleighHome, sleighRest
	if not (model and home and rest) then
		return false
	end
	local restFrame = CFrame.lookAt(rest.Position, rest.Position + SLEIGH_FORWARD)
	local sleighOffset = restFrame:ToObjectSpace(rest)

	-- how every part sits at rest, to put it back exactly afterwards
	local saved: { SavedPart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(saved, {
				part = part,
				cframe = part.CFrame,
				anchored = part.Anchored,
				collide = part.CanCollide,
				touch = part.CanTouch,
				massless = part.Massless,
			})
		end
	end
	local prompts = {}
	for _, prompt in model:GetDescendants() do
		if prompt:IsA("ProximityPrompt") and prompt.Enabled then
			prompt.Enabled = false
			table.insert(prompts, prompt)
		end
	end

	-- the root everything is welded to, so only it has to move
	local root = Instance.new("Part")
	root.Name = "Sleigh_Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = restFrame
	root.Parent = model

	-- Rudolph in harness, in front of the sleigh, nose glowing
	local _, blitzen = reindeerHerd()
	local _, size = model:GetBoundingBox()
	if blitzen then
		local rudolph = makeRudolph(blitzen)
		rudolph.Name = "Rudolph_Harnessed"
		local pivot = rudolph:GetPivot()
		local nose = rudolph:FindFirstChild("Nose")
		local toNose = if nose and nose:IsA("BasePart") then (nose.Position - pivot.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local noseLocal = if toNose.Magnitude > 0.1 then pivot:VectorToObjectSpace(toNose).Unit else Vector3.new(0, 0, -1)
		local facing = CFrame.lookAt(Vector3.zero, noseLocal):Inverse()
		rudolph:PivotTo(CFrame.lookAt(rest.Position, rest.Position + SLEIGH_FORWARD) * facing)
		local box, deerSize = rudolph:GetBoundingBox()
		local length = math.max(deerSize.X, deerSize.Z)
		local sleighBottom = rest.Position.Y - size.Y / 2
		local wantCenter = rest.Position + SLEIGH_FORWARD * (size.X / 2 + 1 + length / 2)
		local shift = Vector3.new(wantCenter.X - box.Position.X, sleighBottom + deerSize.Y / 2 - box.Position.Y, wantCenter.Z - box.Position.Z)
		rudolph:PivotTo(rudolph:GetPivot() + shift)
		rudolph.Parent = model
		harnessedRudolph = rudolph
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "Flight_Weld"
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			part.Anchored = false
			part.CanCollide = false
			part.CanTouch = false
			part.Massless = true
		end
	end

	-- into the world and off to the start of the flight in the same step, so
	-- nobody sees it at rest (welds only carry parts along in the Workspace)
	local points = flightPoints(restFrame.Position)
	model.Parent = home
	root.CFrame = flightFrame(points, 1)

	-- Santa in the driver's seat
	local seats = {}
	for _, seat in model:GetDescendants() do
		if seat:IsA("Seat") then
			table.insert(seats, seat)
		end
	end
	table.sort(seats, function(a, b)
		return a.Position.Z < b.Position.Z
	end)
	local seat = seats[1]
	if seat then
		npc.model:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
		seat:Sit(npc.humanoid)
		if npc.tracks.sit then
			npc.tracks.sit:Play(0)
		end
	end

	local sparkles, bells = trail(root)
	local started = os.clock()
	local overhead = false
	while true do
		local t = math.min((os.clock() - started) / SLEIGH_FLIGHT, 1)
		local eased = 1 - (1 - t) * (1 - t) -- quick in the sky, slowing to a stop
		root.CFrame = flightFrame(points, 1 + eased * SAMPLES)
		if not overhead and t > 0.45 then
			overhead = true
			task.spawn(onOverhead)
		end
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	root.CFrame = restFrame
	sparkles.Rate = 0

	-- Santa climbs out
	task.wait(0.8)
	if npc.tracks.sit then
		npc.tracks.sit:Stop(0.2)
	end
	npc.humanoid.Sit = false
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	local height = npc.humanoid.HipHeight + npc.root.Size.Y / 2
	npc.model:PivotTo(CFrame.lookAt(SLEIGH_STEP_OUT + Vector3.new(0, height - 2 + 0.4, 0), SANTA_MEET + Vector3.new(0, height - 2, 0)))
	sparkle(SLEIGH_STEP_OUT)

	-- the sleigh is home: back to how it was built
	for _, item in saved do
		local weld = item.part:FindFirstChild("Flight_Weld")
		if weld then
			weld:Destroy()
		end
		item.part.Anchored = item.anchored
		item.part.CFrame = item.cframe
		item.part.CanCollide = item.collide
		item.part.CanTouch = item.touch
		item.part.Massless = item.massless
	end
	if harnessedRudolph then
		for _, part in harnessedRudolph:GetDescendants() do
			if part:IsA("BasePart") then
				local weld = part:FindFirstChild("Flight_Weld")
				if weld then
					weld:Destroy()
				end
				part.Anchored = true
				part.CanCollide = true
				part.CanTouch = true
				part.Massless = false
			end
		end
	end
	if not model.PrimaryPart then
		model.WorldPivot = rest
	end
	for _, prompt in prompts do
		prompt.Enabled = true
	end
	task.delay(4, function()
		bells:Stop()
		root:Destroy()
	end)
	return true
end

-- Rudolph appears in his stall in the Reindeer Barn: a copy of Blitzen with a
-- glowing red nose. If he pulled the sleigh home, he leaves it in a puff of sparkles.
local function rudolphHome()
	local herd, blitzen = reindeerHerd()
	if harnessedRudolph then
		sparkle(harnessedRudolph:GetPivot().Position - Vector3.new(0, 3, 0))
		harnessedRudolph:Destroy()
		harnessedRudolph = nil
	end
	if not (herd and blitzen) or herd:FindFirstChild("Rudolph") then
		return
	end
	local rudolph = makeRudolph(blitzen)
	local pivot = blitzen:GetPivot()
	rudolph:PivotTo(pivot + Vector3.new(RUDOLPH_STALL_X - pivot.Position.X, 0, 0))
	rudolph.Parent = herd
	sparkle(rudolph:GetPivot().Position - Vector3.new(0, 3, 0))
	-- the "Gone missing... Come home soon, Rudolph!" sign on his stall
	local barn = herd.Parent
	local interior = barn and barn:FindFirstChild("Interior")
	local sign = interior and interior:FindFirstChild("Rudolph_Sign")
	local label = sign and sign:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		label.Text = "Welcome home,\nRudolph! ♥"
	end
end

-- Walks someone through Santa's front door, opening it first if it's shut.
local function throughFrontDoor(npc: Npc, target: Vector3)
	local front = door("Front_Door")
	if front then
		Doors.SetOpen(front, true)
	end
	walkTo(npc, target)
end

local function armchair(): Seat?
	local h = house()
	local chair = h and h:FindFirstChild("Santas_Armchair", true)
	local seat = chair and chair:FindFirstChildWhichIsA("Seat")
	return seat
end

local function santaTalk(player: Player, onFirstTalk: (Player) -> ())
	local npc = santa
	if not npc or not workspace:GetAttribute("SantaHome") then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	npc.pausedUntil = os.clock() + TALK_PAUSE
	if root and root:IsA("BasePart") then
		face(npc, root.Position - npc.root.Position)
	end
	local name = CharacterSelect.NameOf(player)
	if not santaThanked and not workspace:GetAttribute("ChristmasMorning") then
		santaThanked = true
		say(npc, "Ho ho ho! " .. name .. "! You saved Christmas, you and your friend!", 4.5)
		task.delay(4.5, function()
			say(npc, "Now, off home to bed with you. When you wake up... it will be Christmas morning!", 5.5)
		end)
		task.delay(8, onFirstTalk, player)
		return
	end
	local lines = TALK_SANTA_MORNING
	if not workspace:GetAttribute("ChristmasMorning") then
		lines = { "Ho ho ho! Off to bed now, Christmas morning is nearly here!" }
	end
	local n = (npc.talkIndex[player] or 0) % #lines + 1
	npc.talkIndex[player] = n
	say(npc, string.format(lines[n], name), TALK_PAUSE)
end

-- Santa comes home (see the top of this file). Yields until he's in his chair.
-- onFirstTalk is called the first time someone talks to him there.
function NorthPole.SantaComesHome(onFirstTalk: (Player) -> ())
	if santa then
		return
	end
	local template = ServerStorage:FindFirstChild("Good_Santa_Template")
	local folder = house() and (house() :: Instance).Parent
	if not (template and template:IsA("Model") and folder) then
		warn("[NorthPole] ServerStorage.Good_Santa_Template or Santa's House is missing")
		workspace:SetAttribute("SantaHome", true)
		return
	end

	-- he flies home in his sleigh (or, if it's missing, appears just inside the
	-- gate with a jingle of sleigh bells)
	local bySleigh = sleigh ~= nil and sleighRest ~= nil
	local model = template:Clone()
	model.Name = "Santa"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	local height = humanoid.HipHeight + root.Size.Y / 2
	local start = if bySleigh then (sleighRest :: CFrame).Position + SLEIGH_PATH[1] else GATE_INSIDE
	model:PivotTo(CFrame.lookAt(start + Vector3.new(0, height - 2 + 0.4, 0), SANTA_MEET + Vector3.new(0, height - 2, 0)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	humanoid.DisplayName = "Santa"
	humanoid.WalkSpeed = SANTA_WALK_SPEED
	if not bySleigh then
		sparkle(GATE_INSIDE)
		jingle(GATE_INSIDE)
	end
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local gui, label = makeBubble(head)
	local npc: Npc = {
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
	santa = npc
	if npc.tracks.idle then
		npc.tracks.idle:Play()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk_Prompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = "Santa"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		santaTalk(player, onFirstTalk)
	end)
	Players.PlayerRemoving:Connect(function(player)
		npc.talkIndex[player] = nil
	end)

	-- Mrs. Claus hears the bells and hurries out to meet him
	local claus = mrsClaus
	local clausReady = claus == nil
	local function clausComesOut()
		if not claus then
			return
		end
		stopRoutine(claus)
		say(claus, "Sleigh bells...? Could it be...? SANTA!", 4)
		throughFrontDoor(claus, PORCH)
		walkTo(claus, CLAUS_MEET)
		face(claus, SANTA_MEET - CLAUS_MEET)
		clausReady = true
	end
	if not (bySleigh and flySleighHome(npc, clausComesOut)) then
		if bySleigh then
			model:PivotTo(CFrame.lookAt(GATE_INSIDE + Vector3.new(0, height - 2 + 0.4, 0), SANTA_MEET + Vector3.new(0, height - 2, 0)))
		end
		task.spawn(clausComesOut)
	end
	if npc.tracks.idle then
		npc.tracks.idle:Play()
	end
	task.wait(0.6)
	say(npc, "Ho ho ho! Home at last!", 4)
	task.wait(1)
	walkTo(npc, SANTA_MEET)
	face(npc, CLAUS_MEET - SANTA_MEET)
	local waited = os.clock()
	while not clausReady and os.clock() - waited < 25 do
		task.wait(0.25)
	end

	-- the welcome home
	local function line(who: Npc?, text: string, seconds: number)
		if who then
			say(who, text, seconds + 0.5)
		end
		task.wait(seconds)
	end
	line(claus, "Oh, my dear! You're home! I was so worried about you.", 4.5)
	line(npc, "Two brave boys broke that wicked spell, my love. Logan and Declan!", 5)
	line(claus, "And Rudolph? Is he all right?", 3.5)
	rudolphHome()
	line(npc, "Right as rain, and already in his stall with a carrot. Ho ho ho!", 5)
	line(claus, "Come in out of the cold. The cocoa's hot and your chair's by the fire.", 4.5)
	workspace:SetAttribute("SantaHome", true)

	-- in they go: Santa to his armchair, Mrs. Claus back to her day
	if claus then
		task.spawn(function()
			task.wait(1.5)
			walkTo(claus, PORCH)
			throughFrontDoor(claus, KITCHEN_BY_DOOR)
			claus.routineThread = task.spawn(routine, claus)
		end)
	end
	walkTo(npc, PORCH)
	throughFrontDoor(npc, KITCHEN_BY_DOOR)
	local seat = armchair()
	if seat then
		walkTo(npc, seat.Position + seat.CFrame.LookVector * 3 + Vector3.new(0, -2, 0))
		task.wait(1.5) -- Mrs. Claus is through the door by now
		local front = door("Front_Door")
		if front then
			task.spawn(Doors.SetOpen, front, false)
		end
		if not seat.Occupant then
			seat:Sit(humanoid)
			if npc.tracks.sit then
				npc.tracks.sit:Play(0.3)
			end
		end
	end
	prompt.Enabled = true
	say(npc, "Ahh... there's no place like home.", 5)
end

function NorthPole.Init()
	for _, model in CollectionService:GetTagged("MrsClaus") do
		setUp(model)
	end
	CollectionService:GetInstanceAddedSignal("MrsClaus"):Connect(setUp)
	if not workspace:GetAttribute("SantaHome") then
		stowSleigh()
	end

	Players.PlayerRemoving:Connect(function(player)
		for _, elf in elves do
			elf.talkIndex[player] = nil
		end
	end)

	-- the elves come home once the ritual is done
	if workspace:GetAttribute("RitualDone") then
		task.spawn(comeHome, true)
	else
		local connection
		connection = workspace:GetAttributeChangedSignal("RitualDone"):Connect(function()
			if workspace:GetAttribute("RitualDone") then
				connection:Disconnect()
				comeHome(false)
			end
		end)
	end
end

return NorthPole
