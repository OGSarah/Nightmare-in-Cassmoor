-- OwlSystem: some of the creepy owls in Frostbite Hollow fly away when you get
-- too close. Owls are Models tagged "CreepyOwl" (built in Studio). Only owls with
-- the Skittish attribute set to true ever fly; the rest stay on their branch and
-- keep staring at you. When a player, or giant Santa or Rudolph on the hunt,
-- comes within SCARE_RADIUS of a perched skittish owl, the
-- server marks it as flown: the FlewAt attribute (server time) and FlyYaw (the
-- direction it flies, away from whoever scared it). Each client animates the
-- flight and hides the owl afterwards (CreepyOwls.client.luau), so everyone
-- sees the same owl leave.
-- Owls come back to their branch after RETURN_DELAY, once nobody is nearby.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local OwlSystem = {}

local TAG = "CreepyOwl"
local GIANT_TAG = "LairGiant"
local SCARE_RADIUS = 22 -- studs
local RETURN_DELAY = 60 -- seconds before a flown owl comes back
local RETURN_CLEAR_RADIUS = 90 -- nobody may be this close when it comes back
local CHECK_INTERVAL = 0.2

local random = Random.new()

-- Everyone and everything that scares owls: players, and hunting giants.
local function scarers(): { Vector3 }
	local positions = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(positions, root.Position)
		end
	end
	for _, giant in CollectionService:GetTagged(GIANT_TAG) do
		local root = giant:IsA("Model") and giant.PrimaryPart
		if root then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

local function check()
	local positions = scarers()
	local now = workspace:GetServerTimeNow()
	for _, owl in CollectionService:GetTagged(TAG) do
		if not owl:IsA("Model") or owl:GetAttribute("Skittish") ~= true then
			continue
		end
		local perch = owl:GetPivot().Position
		local flewAt = owl:GetAttribute("FlewAt")
		if flewAt then
			if now - flewAt > RETURN_DELAY then
				local clear = true
				for _, position in positions do
					if (position - perch).Magnitude < RETURN_CLEAR_RADIUS then
						clear = false
						break
					end
				end
				if clear then
					owl:SetAttribute("FlewAt", nil)
					owl:SetAttribute("FlyYaw", nil)
				end
			end
		else
			for _, position in positions do
				local away = (perch - position) * Vector3.new(1, 0, 1)
				if (position - perch).Magnitude < SCARE_RADIUS then
					if away.Magnitude < 0.1 then
						away = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
					end
					local yaw = math.atan2(-away.X, -away.Z) + random:NextNumber(-0.5, 0.5)
					owl:SetAttribute("FlyYaw", yaw)
					owl:SetAttribute("FlewAt", now)
					break
				end
			end
		end
	end
end

function OwlSystem.Init()
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			check()
		end
	end)
end

return OwlSystem
