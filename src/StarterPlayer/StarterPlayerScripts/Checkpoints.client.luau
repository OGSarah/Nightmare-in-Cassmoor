-- Checkpoints (client): lights the lantern on your own checkpoint.
-- Every checkpoint pad (Workspace.Cassmoor.Greybox.Checkpoints.Checkpoint_<Place>)
-- carries a Lantern_Post model built in Studio: a stone pad with an ice snowflake,
-- an iron lamp post with a holly wreath and a hanging lantern. The lanterns burn a
-- faint cold blue until one becomes your checkpoint (the player attribute
-- "Checkpoint", set by the server's Checkpoints module); that one is lit warm gold
-- with a burst of sparkles, only on your screen, so each player sees their own.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local DIM = {
	flame = Color3.fromRGB(95, 130, 175),
	glass = Color3.fromRGB(150, 170, 195),
	light = Color3.fromRGB(120, 160, 225),
	brightness = 0.5,
	range = 9,
	transparency = 0.3,
}
local LIT = {
	flame = Color3.fromRGB(255, 190, 90),
	glass = Color3.fromRGB(255, 215, 150),
	light = Color3.fromRGB(255, 190, 110),
	brightness = 2.2,
	range = 20,
	transparency = 0,
}
local FADE = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local folder = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Checkpoints", 60)
if not folder then
	return
end

local litName: string? = nil

local function setLantern(pad: Instance, look: typeof(DIM), burst: boolean)
	local post = pad:FindFirstChild("Lantern_Post")
	local flame = post and post:FindFirstChild("Lantern_Flame")
	local glass = post and post:FindFirstChild("Lantern_Glass")
	if not (flame and flame:IsA("BasePart")) then
		return
	end
	TweenService:Create(flame, FADE, { Color = look.flame, Transparency = look.transparency }):Play()
	if glass and glass:IsA("BasePart") then
		TweenService:Create(glass, FADE, { Color = look.glass }):Play()
	end
	local light = flame:FindFirstChild("Lantern_Light")
	if light and light:IsA("PointLight") then
		TweenService:Create(light, FADE, { Color = look.light, Brightness = look.brightness, Range = look.range }):Play()
	end
	local sparkles = flame:FindFirstChild("Lit_Sparkles")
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
			setLantern(old, DIM, false)
		end
	end
	litName = name
	local pad = name and folder:FindFirstChild(name)
	if pad then
		setLantern(pad, LIT, burst)
	end
end

player:GetAttributeChangedSignal("Checkpoint"):Connect(function()
	update(true)
end)
update(false)

-- With streaming, a lantern far away comes back in its Studio (dim) look: light
-- it again when your checkpoint's flame or glass streams back in.
folder.DescendantAdded:Connect(function(descendant)
	if descendant.Name ~= "Lantern_Flame" and descendant.Name ~= "Lantern_Glass" then
		return
	end
	local pad = litName and folder:FindFirstChild(litName)
	if pad and descendant:IsDescendantOf(pad) then
		task.defer(setLantern, pad, LIT, false)
	end
end)
