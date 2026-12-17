-- VehicleDriver: drives the snowmobile, bicycle or canoe this player is riding (see
-- Vehicles). The VehicleSeat already reads the player's input (W/S and A/D or the
-- arrow keys, a gamepad stick, or the thumbstick on a phone) into ThrottleFloat and
-- SteerFloat. While riding, the server gives this client the vehicle's physics,
-- and every frame this script:
--   * speeds up towards its top speed (or a slow reverse): three times running
--     speed on a snowmobile, a little faster than running on the bicycle,
--   * turns it with the steering (the bicycle leans into its turns),
--   * floats it just above the ground (snow, roads, the dirt path), tilting it to
--     follow the slope, and lets it fall when it drives off something.
--   * a canoe instead floats on the creek's water and won't paddle onto land
--     (it probes the terrain ahead of its bow). Near the waterfalls it looks
--     higher up for water, so you can ride down them and paddle back up.
--     Invisible walls tagged CanoeBarrier stop it too (the Underworld Gate,
--     until it's opened).
-- It does this through the vehicle's "Drive" LinearVelocity and "Upright"
-- AlignOrientation constraints, which it switches on only while riding.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CreekLines = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CreekLines"))

type Handling = {
	topSpeed: number,
	reverseSpeed: number,
	acceleration: number, -- studs/s per second
	braking: number,
	coasting: number,
	turnRate: number, -- radians per second at speed
	hover: number, -- studs between the bottom of the hull and the ground
	lean: number, -- radians it leans into a full turn at top speed
	name: string,
	onWater: boolean?, -- a boat: floats on the water and stays off land
}

-- Players run at 16; Santa runs at 22 and Rudolph at 24.
local HANDLING: { [string]: Handling } = {
	Snowmobile = {
		topSpeed = 48, -- three times running speed, faster than Santa and Rudolph
		reverseSpeed = 14,
		acceleration = 28,
		braking = 70,
		coasting = 16,
		turnRate = math.rad(110),
		hover = 0.6,
		lean = 0,
		name = "drive",
	},
	Bicycle = {
		topSpeed = 21, -- a bit faster than running, but slower than Santa and Rudolph
		reverseSpeed = 4,
		acceleration = 12,
		braking = 40,
		coasting = 8,
		turnRate = math.rad(130),
		hover = 0.15,
		lean = math.rad(16),
		name = "ride",
	},
	Canoe = {
		topSpeed = 14, -- paddling, a bit slower than running
		reverseSpeed = 6,
		acceleration = 8,
		braking = 20,
		coasting = 5,
		turnRate = math.rad(75),
		hover = -0.15, -- sits a little down in the water
		lean = 0,
		name = "paddle",
		onWater = true,
	},
}
local GROUND_PROBE = 9
local FALL_RADIUS = 18 -- near a waterfall, look for water from above the top of it
local FALL_PROBE_ABOVE = 14 -- how far above a waterfall's middle to start looking
local SPLASH_BRAKING = 150 -- studs/s per second a falling boat can slow down at

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { workspace.Terrain }
waterParams.IgnoreWater = false

local barrierParams = RaycastParams.new()
barrierParams.FilterType = Enum.RaycastFilterType.Include

-- Is there a CanoeBarrier between here and `reach` studs along heading?
local function barrierAhead(position: Vector3, heading: Vector3, reach: number): boolean
	local barriers = CollectionService:GetTagged("CanoeBarrier")
	if #barriers == 0 then
		return false
	end
	barrierParams.FilterDescendantsInstances = barriers
	return workspace:Raycast(position, heading * reach, barrierParams) ~= nil
end

local function nearWaterfall(position: Vector3): Vector3?
	for _, fall in CreekLines.waterfalls do
		if Vector2.new(position.X - fall.X, position.Z - fall.Z).Magnitude < FALL_RADIUS then
			return fall
		end
	end
	return nil
end

-- What's below `position`: the height of the water's surface, or nil if it's
-- land (or the look-down starts inside the ground, which finds nothing). If
-- the boat has sunk a little under the surface it looks again from higher up,
-- since looking down from inside water doesn't find its surface.
local function waterBelow(position: Vector3, boatY: number): number?
	local fall = nearWaterfall(position)
	for _, above in { 3, 8 } do
		local fromY = if fall then math.max(boatY + above, fall.Y + FALL_PROBE_ABOVE) else boatY + above
		local hit = workspace:Raycast(Vector3.new(position.X, fromY, position.Z), Vector3.new(0, -60, 0), waterParams)
		if hit and hit.Material == Enum.Material.Water then
			return hit.Position.Y
		end
	end
	return nil
end

local player = Players.LocalPlayer

local riding: Model? = nil
local connection: RBXScriptConnection? = nil
local hint: ScreenGui? = nil

local function showHint(visible: boolean, verb: string?)
	if visible and not hint then
		local gui = Instance.new("ScreenGui")
		gui.Name = "VehicleHint"
		gui.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(0.5, 0, 1, -24)
		label.Size = UDim2.fromOffset(420, 30)
		label.BackgroundTransparency = 0.45
		label.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
		label.TextColor3 = Color3.fromRGB(235, 240, 245)
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
		local input = UserInputService.PreferredInput
		local go = verb or "drive"
		label.Text = if input == Enum.PreferredInput.Touch
			then "Use the thumbstick to " .. go .. " · Jump to get off"
			elseif input == Enum.PreferredInput.Gamepad then "Triggers to " .. go .. " · Left stick to steer · A to get off"
			else "W/S to " .. go .. " · A/D to steer · Space to get off"
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = label
		label.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		hint = gui
		task.delay(6, function()
			if hint == gui then
				gui:Destroy()
				hint = nil
			end
		end)
	elseif not visible and hint then
		hint:Destroy()
		hint = nil
	end
end

local function stopDriving()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if riding then
		local hull = riding:FindFirstChild("Hull")
		local drive = hull and hull:FindFirstChild("Drive")
		local upright = hull and hull:FindFirstChild("Upright")
		if drive and drive:IsA("LinearVelocity") then
			drive.Enabled = false
		end
		if upright and upright:IsA("AlignOrientation") then
			upright.Enabled = false
		end
	end
	riding = nil
	showHint(false)
end

local function startDriving(model: Model, seat: VehicleSeat, handling: Handling)
	stopDriving()
	local hull = model:FindFirstChild("Hull") :: BasePart?
	local drive = hull and hull:FindFirstChild("Drive") :: LinearVelocity?
	local upright = hull and hull:FindFirstChild("Upright") :: AlignOrientation?
	if not hull or not drive or not upright then
		return
	end
	riding = model
	showHint(true, handling.name)

	local look = hull.CFrame.LookVector * Vector3.new(1, 0, 1)
	local yaw = math.atan2(-look.X, -look.Z)
	local speed = 0
	local groundNormal = Vector3.yAxis
	local verticalSpeed = 0

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = false

	drive.Enabled = true
	upright.Enabled = true

	connection = RunService.PreSimulation:Connect(function(dt)
		if not hull.Parent or seat.Occupant == nil then
			stopDriving()
			return
		end
		local mass = hull.AssemblyMass
		drive.MaxForce = mass * 400
		upright.MaxTorque = mass * 4000
		upright.Responsiveness = 30

		-- speed and steering from the seat's input
		local throttle = seat.ThrottleFloat
		local steer = seat.SteerFloat
		local target = if throttle > 0 then throttle * handling.topSpeed elseif throttle < 0 then throttle * handling.reverseSpeed else 0
		local rate = if target == 0
			then handling.coasting
			elseif math.sign(target) ~= math.sign(speed) and speed ~= 0 then handling.braking
			else handling.acceleration
		if speed < target then
			speed = math.min(speed + rate * dt, target)
		else
			speed = math.max(speed - rate * dt, target)
		end
		-- ran into something: don't keep pushing at full speed
		local forwardNow = hull.AssemblyLinearVelocity:Dot(hull.CFrame.LookVector)
		if math.abs(speed) > 6 and math.abs(forwardNow) < math.abs(speed) * 0.3 then
			speed = forwardNow + math.sign(speed) * 6
		end

		local turning = math.clamp(math.abs(speed) / 10, 0.35, 1)
		local direction = if speed < -0.5 then -1 else 1
		yaw -= steer * handling.turnRate * turning * direction * dt

		if handling.onWater then
			-- a boat: stay on the water
			local heading = CFrame.Angles(0, yaw, 0).LookVector
			local here = hull.Position
			local surface = waterBelow(here, here.Y)
			if surface and math.abs(speed) > 0.05 and not nearWaterfall(here) then
				-- the bow (or the stern, going backwards) mustn't go onto land
				local reach = hull.Size.Z / 2 + 1 + math.abs(speed) * dt
				local tip = here + heading * reach * math.sign(speed)
				if not waterBelow(tip, here.Y) then
					speed = 0
				end
			end
			if math.abs(speed) > 0.05 and barrierAhead(here, heading * math.sign(speed), hull.Size.Z / 2 + 1.5 + math.abs(speed) * dt) then
				speed = 0
			end
			local halfHeight = hull.Size.Y / 2
			if surface then
				local gap = here.Y - (surface + halfHeight + handling.hover)
				if gap < 2.5 then
					verticalSpeed = math.clamp(-gap * 6, -30, 30)
				else
					-- over a waterfall: fall, but land on the water instead of diving under it
					-- (no faster than it can slow down again before it reaches the water)
					verticalSpeed = math.max(verticalSpeed - workspace.Gravity * dt, -80, -math.sqrt(2 * SPLASH_BRAKING * gap))
				end
			else
				verticalSpeed = 0 -- over a bank or a waterfall's lip: hold its height
			end
			drive.VectorVelocity = heading * speed + Vector3.new(0, verticalSpeed, 0)
			-- rocks gently on the water
			local t = os.clock()
			local rock = math.rad(2) * math.sin(t * 1.7) * math.clamp(math.abs(speed) / 4, 0.4, 1)
			upright.CFrame = CFrame.lookAt(Vector3.zero, heading) * CFrame.Angles(math.rad(1) * math.sin(t * 1.1), 0, rock)
			return
		end

		-- float above the ground
		local character = player.Character
		rayParams.FilterDescendantsInstances = if character then { model, character } else { model }
		local origin = hull.Position + Vector3.new(0, 1, 0)
		local hit = workspace:Raycast(origin, Vector3.new(0, -GROUND_PROBE, 0), rayParams)
		local halfHeight = hull.Size.Y / 2
		local grounded = false
		if hit then
			local wantedY = hit.Position.Y + halfHeight + handling.hover
			local gap = hull.Position.Y - wantedY
			if gap < 2.5 then
				grounded = true
				verticalSpeed = math.clamp(-gap * 12, -30, 30)
				groundNormal = groundNormal:Lerp(hit.Normal, math.min(dt * 8, 1)).Unit
			end
		end
		if not grounded then
			verticalSpeed = math.max(verticalSpeed - workspace.Gravity * dt, -120)
			groundNormal = groundNormal:Lerp(Vector3.yAxis, math.min(dt * 2, 1)).Unit
		end

		local heading = CFrame.Angles(0, yaw, 0).LookVector
		local forward = (heading - groundNormal * heading:Dot(groundNormal)).Unit
		local velocity = forward * speed
		drive.VectorVelocity = Vector3.new(velocity.X, (if grounded then velocity.Y else 0) + verticalSpeed, velocity.Z)

		local right = forward:Cross(groundNormal).Unit
		-- lean into the turn (bicycles only)
		local roll = -steer * handling.lean * math.clamp(math.abs(speed) / handling.topSpeed, 0, 1)
		upright.CFrame = CFrame.fromMatrix(Vector3.zero, right, groundNormal, -forward) * CFrame.Angles(0, 0, roll)
	end)
end

local function onSeated(active: boolean, seat: Instance?)
	if active and seat and seat:IsA("VehicleSeat") then
		local model = seat:FindFirstAncestorWhichIsA("Model")
		if model then
			for tag, handling in HANDLING do
				if CollectionService:HasTag(model, tag) then
					startDriving(model, seat, handling)
					return
				end
			end
		end
	end
	stopDriving()
end

local function onCharacter(character: Model)
	stopDriving()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(onSeated)
	humanoid.Died:Connect(stopDriving)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
