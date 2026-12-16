-- VehicleDriver: drives the snowmobile or bicycle this player is riding (see
-- Vehicles). The VehicleSeat already reads the player's input (W/S and A/D or the
-- arrow keys, a gamepad stick, or the thumbstick on a phone) into ThrottleFloat and
-- SteerFloat. While riding, the server gives this client the vehicle's physics,
-- and every frame this script:
--   * speeds up towards its top speed (or a slow reverse): three times running
--     speed on a snowmobile, a little faster than running on the bicycle,
--   * turns it with the steering (the bicycle leans into its turns),
--   * floats it just above the ground (snow, roads, the dirt path), tilting it to
--     follow the slope, and lets it fall when it drives off something.
-- It does this through the vehicle's "Drive" LinearVelocity and "Upright"
-- AlignOrientation constraints, which it switches on only while riding.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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
}
local GROUND_PROBE = 9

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
