-- PlaygroundMotion: how the merry-go-round turns. Shared by the server
-- (Playground.luau, which pushes it) and every client (Playground.client.luau,
-- which turns it), so everyone sees it at the same angle.
-- The merry-go-round Model keeps the last push in its attributes: Angle0 (where
-- it was), Omega0 (how fast it was turning just after the push, in radians per
-- second) and T0 (when, in workspace:GetServerTimeNow() time). After that it
-- slows down by itself.

local PlaygroundMotion = {}

PlaygroundMotion.SPIN_DRAG = 0.16 -- the spin dies away as e^(-drag * seconds)

-- The merry-go-round's angle and spin speed at server time `now`.
function PlaygroundMotion.spin(model: Instance, now: number): (number, number)
	local angle0 = model:GetAttribute("Angle0") or 0
	local omega0 = model:GetAttribute("Omega0") or 0
	local t0 = model:GetAttribute("T0") or 0
	local decay = math.exp(-PlaygroundMotion.SPIN_DRAG * math.max(now - t0, 0))
	return angle0 + omega0 / PlaygroundMotion.SPIN_DRAG * (1 - decay), omega0 * decay
end

return PlaygroundMotion
