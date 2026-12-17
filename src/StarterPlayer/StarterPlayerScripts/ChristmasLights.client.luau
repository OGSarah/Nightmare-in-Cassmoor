-- ChristmasLights: animated Christmas light strings, on each client.
-- A light string is a Folder or Model tagged "ChaseLights" holding parts named
-- "Bulb". Each bulb has a LitColor attribute (its colour when on) and, for the
-- Chase and Blink modes, a Step attribute (0 .. Steps-1). The string's
-- attributes say how it moves:
--   Mode = "Chase": one step at a time lights up brighter in turn, so the light
--     seems to run along the string (the pasture fence, the gate arch, the light
--     tunnel in the park)
--   Mode = "Blink": the steps take turns being on, like hazard flashers (the
--     Public Works roofline)
--   Mode = "Twinkle": bulbs fade in and out at random (the picnic shelter)
--   Steps: how many steps there are (Chase and Blink)
--   Interval: seconds between changes
-- Bulbs that are off stay coloured but dim, so the string still looks strung.
-- Only bulbs near the camera are updated.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "ChaseLights"
local ACTIVE_DISTANCE = 260
local DIM = 0.6 -- how much darker an off bulb is
local CHASE_BRIGHT = 2 -- how many steps are lit at once when chasing

type Bulb = { part: BasePart, step: number, lit: Color3, dim: Color3, on: boolean? }
type String = {
	holder: Instance,
	mode: string,
	steps: number,
	interval: number,
	bulbs: { Bulb },
	nextAt: number,
	tick: number,
	center: Vector3,
	reach: number,
	dirty: boolean, -- bulbs streamed in or out since the last collect
}

local strings: { [Instance]: String } = {}
local random = Random.new()

local function setBulb(bulb: Bulb, on: boolean)
	if bulb.on == on then
		return
	end
	bulb.on = on
	bulb.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	bulb.part.Color = if on then bulb.lit else bulb.dim
end

local function collect(lights: String)
	local bulbs = {}
	local sum, count = Vector3.zero, 0
	for _, part in lights.holder:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Bulb" then
			local lit = part:GetAttribute("LitColor")
			if typeof(lit) ~= "Color3" then
				lit = part.Color
			end
			table.insert(bulbs, {
				part = part,
				step = part:GetAttribute("Step") or 0,
				lit = lit,
				dim = lit:Lerp(Color3.new(0, 0, 0), DIM),
				on = nil,
			})
			sum += part.Position
			count += 1
		end
	end
	lights.bulbs = bulbs
	lights.center = if count > 0 then sum / count else Vector3.zero
	local reach = 0
	for _, bulb in bulbs do
		reach = math.max(reach, (bulb.part.Position - lights.center).Magnitude)
	end
	lights.reach = reach
end

local function addString(holder: Instance)
	if strings[holder] then
		return
	end
	local lights: String = {
		holder = holder,
		mode = holder:GetAttribute("Mode") or "Chase",
		steps = math.max(holder:GetAttribute("Steps") or 4, 1),
		interval = holder:GetAttribute("Interval") or 0.3,
		bulbs = {},
		nextAt = 0,
		tick = 0,
		center = Vector3.zero,
		reach = 0,
		dirty = false,
	}
	strings[holder] = lights
	collect(lights)
	-- with streaming, bulbs arrive and leave as you move about
	local function changed(part: Instance)
		if part:IsA("BasePart") and part.Name == "Bulb" then
			lights.dirty = true
		end
	end
	holder.DescendantAdded:Connect(changed)
	holder.DescendantRemoving:Connect(changed)
end

local function removeString(holder: Instance)
	strings[holder] = nil
end

local function update(lights: String, focus: Vector3)
	if (lights.center - focus).Magnitude > ACTIVE_DISTANCE + lights.reach then
		return
	end
	lights.tick += 1
	local tick = lights.tick
	for _, bulb in lights.bulbs do
		if (bulb.part.Position - focus).Magnitude < ACTIVE_DISTANCE then
			local on
			if lights.mode == "Twinkle" then
				on = if bulb.on == nil then random:NextNumber() < 0.7 else (if bulb.on then random:NextNumber() > 0.12 else random:NextNumber() < 0.45)
			elseif lights.mode == "Blink" then
				on = bulb.step == tick % lights.steps
			else
				-- chase: a couple of neighbouring steps lit, moving along
				local offset = (bulb.step - tick) % lights.steps
				on = offset < math.min(CHASE_BRIGHT, lights.steps - 1)
			end
			setBulb(bulb, on)
		end
	end
end

for _, holder in CollectionService:GetTagged(TAG) do
	addString(holder)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addString)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeString)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local focus = camera and camera.Focus.Position or Vector3.zero
	for _, lights in strings do
		if now >= lights.nextAt then
			lights.nextAt = now + lights.interval
			if lights.dirty then
				lights.dirty = false
				collect(lights)
			end
			update(lights, focus)
		end
	end
end)
