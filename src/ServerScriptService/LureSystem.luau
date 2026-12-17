-- LureSystem: the Pillow's trail, for Santa and Rudolph to follow (read by LairGiants).
-- Whoever carries the Pillow (StoryTools, StoryItem "Pillow") leaves a trail of
-- points behind them as they move. The giants walk along that trail rather than
-- straight at the carrier, so they follow the same roads, bridges and tunnels.
-- A gap between two points bigger than JUMP_DISTANCE means the carrier jumped
-- (a portal, or a respawn); the giants vanish in smoke and reappear across it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local StoryTools = require(ServerScriptService.StoryTools)

local LureSystem = {}

local SPACING = 4 -- studs between trail points
local JUMP_DISTANCE = 60

export type Point = { position: Vector3, jump: boolean }

local holder: Player? = nil
local trail: { Point } = {}
local generation = 0 -- goes up each time the trail starts again

function LureSystem.Holder(): Player?
	return holder
end

-- The carrier's HumanoidRootPart, if they are alive.
function LureSystem.HolderRoot(): BasePart?
	local character = holder and holder.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

function LureSystem.Point(index: number): Point?
	return trail[index]
end

function LureSystem.LastIndex(): number
	return #trail
end

-- Changes whenever the trail is started again (a new carrier), so followers know
-- their place in it is gone.
function LureSystem.Generation(): number
	return generation
end

-- Distance along the trail from point index to the newest point.
function LureSystem.LengthFrom(index: number): number
	local length = 0
	for i = math.max(index, 1), #trail - 1 do
		if not trail[i + 1].jump then
			length += (trail[i + 1].position - trail[i].position).Magnitude
		end
	end
	return length
end

local function findHolder(): Player?
	if holder and holder.Parent and StoryTools.Has(holder, "Pillow") then
		return holder
	end
	return StoryTools.Holder("Pillow")
end

function LureSystem.Init()
	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + 0.5
			local newHolder = findHolder()
			if newHolder ~= holder then
				holder = newHolder
				trail = {}
				generation += 1
			end
		end
		local hrp = LureSystem.HolderRoot()
		if not hrp then
			return
		end
		local humanoid = hrp.Parent:FindFirstChildOfClass("Humanoid") :: Humanoid
		-- the ground under the carrier: their feet, or the water under a canoe
		local feet = hrp.Position - Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2, 0)
		local last = trail[#trail]
		if not last then
			table.insert(trail, { position = feet, jump = false })
			return
		end
		local distance = (feet - last.position).Magnitude
		if distance >= JUMP_DISTANCE then
			table.insert(trail, { position = feet, jump = true })
		elseif distance >= SPACING then
			table.insert(trail, { position = feet, jump = false })
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player == holder then
			holder = nil
			trail = {}
			generation += 1
		end
	end)
end

return LureSystem
