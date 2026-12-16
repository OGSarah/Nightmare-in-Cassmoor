-- CrayfishModel: the shape of a crayfish, built from parts. Shared by the
-- crayfish in the park creek (Crayfish.client.luau) and the one a player holds
-- after catching it (CrayfishCatch.luau).
-- Forward is -Z and the tail is at +Z. `size` scales the whole crayfish: its body
-- is about 1.4 times `size` long.

local CrayfishModel = {}

export type Piece = {
	part: BasePart,
	offset: CFrame, -- from the crayfish's own CFrame, which sits on the ground under it
	kind: string, -- Body, Head, Tail1-3, Arm, Claw, Pincer, Feeler, Leg or Eye
	side: number, -- -1 left, 1 right, 0 middle
}

CrayfishModel.SHELL = Color3.fromRGB(122, 52, 32)
CrayfishModel.DARK = Color3.fromRGB(70, 32, 22)
local EYE = Color3.fromRGB(15, 15, 15)

-- Makes the parts (anchored, not collidable) in `parent`.
function CrayfishModel.build(size: number, parent: Instance): { Piece }
	local pieces: { Piece } = {}
	local function add(kind: string, partSize: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?, side: number?)
		local part = Instance.new("Part")
		part.Name = "Crayfish_" .. kind
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		part.Size = partSize * size
		if shape then
			part.Shape = shape
		end
		part.Parent = parent
		table.insert(pieces, {
			part = part,
			offset = CFrame.new(offset.Position * size) * offset.Rotation,
			kind = kind,
			side = side or 0,
		})
	end
	local SHELL, DARK = CrayfishModel.SHELL, CrayfishModel.DARK
	add("Body", Vector3.new(0.42, 0.3, 0.6), CFrame.new(0, 0.16, -0.05), SHELL)
	add("Head", Vector3.new(0.32, 0.24, 0.3), CFrame.new(0, 0.15, -0.45), SHELL)
	add("Tail1", Vector3.new(0.34, 0.2, 0.22), CFrame.new(0, 0.12, 0.33), SHELL)
	add("Tail2", Vector3.new(0.28, 0.16, 0.2), CFrame.new(0, 0.1, 0.52), SHELL)
	add("Tail3", Vector3.new(0.4, 0.06, 0.22), CFrame.new(0, 0.08, 0.7), DARK)
	for _, side in { -1, 1 } do
		add("Arm", Vector3.new(0.08, 0.08, 0.38), CFrame.new(side * 0.2, 0.14, -0.62) * CFrame.Angles(0, -side * math.rad(25), 0), SHELL, nil, side)
		add("Claw", Vector3.new(0.18, 0.1, 0.32), CFrame.new(side * 0.3, 0.14, -0.9) * CFrame.Angles(0, -side * math.rad(10), 0), DARK, nil, side)
		add("Pincer", Vector3.new(0.06, 0.08, 0.22), CFrame.new(side * 0.36, 0.14, -1.08), DARK, nil, side)
		add("Feeler", Vector3.new(0.025, 0.025, 1.1), CFrame.new(side * 0.2, 0.22, -1.05) * CFrame.Angles(math.rad(8), -side * math.rad(18), 0), DARK, nil, side)
		for leg = 0, 3 do
			add("Leg", Vector3.new(0.3, 0.04, 0.04), CFrame.new(side * 0.3, 0.06, -0.25 + leg * 0.12) * CFrame.Angles(0, 0, side * math.rad(-25)), DARK, nil, side)
		end
		add("Eye", Vector3.new(0.06, 0.06, 0.06), CFrame.new(side * 0.09, 0.3, -0.58), EYE, Enum.PartType.Ball, side)
	end
	return pieces
end

return CrayfishModel
