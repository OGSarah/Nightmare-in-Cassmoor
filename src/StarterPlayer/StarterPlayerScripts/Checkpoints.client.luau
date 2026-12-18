-- Checkpoints (client): lights the snowflake on your own checkpoint.
-- Every checkpoint pad (Workspace.Cassmoor.Greybox.Checkpoints.Checkpoint_<Place>)
-- carries a Checkpoint_Pad model built in Studio: a round stone pad with a snowy
-- rim and an ice snowflake inlay, with a Snowflake_Glow part (Snowflake_Light and
-- Lit_Sparkles) in the middle. The snowflakes glow a faint cold blue until one
-- becomes your checkpoint (the player attribute "Checkpoint", set by the server's
-- Checkpoints module); that one glows warm gold with a burst of sparkles, only on
-- your screen, so each player sees their own.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local DIM = {
	inlay = Color3.fromRGB(196, 222, 240),
	light = Color3.fromRGB(120, 160, 225),
	brightness = 0.5,
	range = 9,
}
local LIT = {
	inlay = Color3.fromRGB(255, 205, 120),
	light = Color3.fromRGB(255, 190, 110),
	brightness = 2.2,
	range = 16,
}
local FADE = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local folder = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Checkpoints", 60)
if not folder then
	return
end

local litName: string? = nil

local function setGlow(pad: Instance, look: typeof(DIM), burst: boolean)
	local model = pad:FindFirstChild("Checkpoint_Pad")
	if not model then
		return
	end
	for _, part in model:GetChildren() do
		if part.Name == "Snowflake_Inlay" and part:IsA("BasePart") then
			TweenService:Create(part, FADE, { Color = look.inlay }):Play()
		end
	end
	local glow = model:FindFirstChild("Snowflake_Glow")
	if not glow then
		return
	end
	local light = glow:FindFirstChild("Snowflake_Light")
	if light and light:IsA("PointLight") then
		TweenService:Create(light, FADE, { Color = look.light, Brightness = look.brightness, Range = look.range }):Play()
	end
	local sparkles = glow:FindFirstChild("Lit_Sparkles")
	if burst and sparkles and sparkles:IsA("ParticleEmitter") then
		sparkles:Emit(40)
	end
end

local function update(burst: boolean)
	local name = player:GetAttribute("Checkpoint")
	name = if typeof(name) == "string" then name else nil
	if name == litName then
		return
	end
	if litName then
		local old = folder:FindFirstChild(litName)
		if old then
			setGlow(old, DIM, false)
		end
	end
	litName = name
	local pad = name and folder:FindFirstChild(name)
	if pad then
		setGlow(pad, LIT, burst)
	end
end

player:GetAttributeChangedSignal("Checkpoint"):Connect(function()
	update(true)
end)
update(false)

-- With streaming, a pad far away comes back in its Studio (dim) look: light it
-- again when your checkpoint's snowflake streams back in.
folder.DescendantAdded:Connect(function(descendant)
	if descendant.Name ~= "Snowflake_Glow" and descendant.Name ~= "Snowflake_Inlay" then
		return
	end
	local pad = litName and folder:FindFirstChild(litName)
	if pad and descendant:IsDescendantOf(pad) then
		task.defer(setGlow, pad, LIT, false)
	end
end)
