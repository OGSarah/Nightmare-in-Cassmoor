-- SingingFish: the singing bass on the wall of Declan's room.
-- The fish is a Model tagged "SingingFish" (built in Studio) with a red Button
-- part holding a "SingPrompt" ProximityPrompt (press E). When someone presses
-- it, the server writes the time the song started into the model's SongStart
-- attribute, so every player hears and sees the same song from the same point
-- (HomeLife.client.luau plays the song and moves the fish). Pressing it again
-- while it's still singing does nothing.
--
-- The farmhouse pump organ works the same way: it's a Model tagged
-- "PlayableMusic" with a SingPrompt on its keys, and HomeLife plays its Song
-- (Jingle Bells) and presses its keys.

local CollectionService = game:GetService("CollectionService")

local SingingFish = {}

local TAGS = { "SingingFish", "PlayableMusic" }
local PRESS_DISTANCE = 12 -- how far from the button you can be when you press it
local DEFAULT_LENGTH = 12.3 -- seconds, if the model has no SongLength attribute

local function addFish(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local prompt = model:FindFirstChild("SingPrompt", true)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	local button = prompt.Parent
	prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and button and button:IsA("BasePart")) then
			return
		end
		if (root.Position - button.Position).Magnitude > PRESS_DISTANCE then
			return
		end
		local now = workspace:GetServerTimeNow()
		local length = model:GetAttribute("SongLength") or DEFAULT_LENGTH
		local started = model:GetAttribute("SongStart") or 0
		if now < started + length then
			return
		end
		model:SetAttribute("SongStart", now)
	end)
end

function SingingFish.Init()
	for _, tag in TAGS do
		for _, model in CollectionService:GetTagged(tag) do
			addFish(model)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(addFish)
	end
end

return SingingFish
