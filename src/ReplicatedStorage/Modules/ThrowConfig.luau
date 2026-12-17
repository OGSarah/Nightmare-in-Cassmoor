-- ThrowConfig: how throwing the lighter works, shared by ThrowController (the
-- client draws the arc) and ThrowSystem (the server throws it), so the arc you
-- see is the path the lighter really takes.

local ThrowConfig = {}

ThrowConfig.MIN_SPEED = 40 -- studs/second for a quick tap
ThrowConfig.MAX_SPEED = 105 -- studs/second when fully charged (about 55 studs on flat ground)
ThrowConfig.CHARGE_SECONDS = 1.1 -- holding this long gives a full-strength throw
ThrowConfig.MIN_STRENGTH = 0.15 -- what a quick tap counts as
ThrowConfig.LIFT = 0.55 -- how much the aim is tipped upwards, so throws arc
ThrowConfig.COOLDOWN = 0.8

-- The speed a throw of this strength (0 to 1) leaves the hand at.
function ThrowConfig.Speed(strength: number): number
	strength = math.clamp(strength, 0, 1)
	return ThrowConfig.MIN_SPEED + (ThrowConfig.MAX_SPEED - ThrowConfig.MIN_SPEED) * strength
end

-- Where a throw starts: just in front of the thrower's head.
function ThrowConfig.Origin(head: BasePart, direction: Vector3): Vector3
	local flat = direction * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.05 then
		flat = head.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	return head.Position + Vector3.new(0, 0.3, 0) + flat.Unit * 2
end

-- Turns where you're looking into a throwing direction, tipped up into an arc.
function ThrowConfig.Aim(lookDirection: Vector3): Vector3
	local aimed = lookDirection.Unit + Vector3.new(0, ThrowConfig.LIFT, 0)
	return aimed.Unit
end

return ThrowConfig
