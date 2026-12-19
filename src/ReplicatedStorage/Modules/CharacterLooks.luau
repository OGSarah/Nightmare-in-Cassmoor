-- CharacterLooks: what Logan and Declan look like, as HumanoidDescription
-- settings, plus the words on their cards in the character menu.
--
-- Clothes are catalog items (any catalog item can be put on a character in a
-- game, owned or not). To change an outfit, swap an id here: find items in the
-- Roblox catalog (the number in an item's URL). Layered clothing (Jacket,
-- Sweater, Pants and so on) needs IsLayered and an Order (higher is worn on
-- top); classic Shirt and Pants are image clothing under the layered pieces.
--
-- Both boys have a player-avatar body instead of Roblox's default blocky one:
-- the ROBLOX Boy body (bundle 109), with the classic round head and a classic
-- face each (Face, a catalog face id).

local CharacterLooks = {}

export type Accessory = {
	AssetId: number,
	AccessoryType: Enum.AccessoryType,
	IsLayered: boolean,
	Order: number?,
}

export type Look = {
	Name: string,
	Blurb: string,
	Accessories: { Accessory },
	Face: number,
	Shirt: number?,
	Pants: number?,
	SkinColor: Color3,
	TorsoColor: Color3?, -- shows under an open jacket when there's no Shirt
	HeightScale: number,
	WidthScale: number,
	DepthScale: number,
}

local SKIN = Color3.fromRGB(234, 184, 146)

-- The body both boys use (catalog asset ids). Head stays 0, the classic head.
local BODY = {
	Torso = 376532000, -- ROBLOX Boy Torso
	LeftArm = 376530220, -- ROBLOX Boy Left Arm
	RightArm = 376531012, -- ROBLOX Boy Right Arm
	LeftLeg = 376531300, -- ROBLOX Boy Left Leg
	RightLeg = 376531703, -- ROBLOX Boy Right Leg
}
CharacterLooks.Body = BODY

CharacterLooks.Order = { "Logan", "Declan" }

CharacterLooks.Looks = {
	Logan = {
		Name = "Logan",
		Blurb = "Found the strange black book. Red adidas hoodie over a white tee, black jeans and green Crocs.",
		Accessories = {
			{ AssetId = 101672839637387, AccessoryType = Enum.AccessoryType.Sweater, IsLayered = true, Order = 3 }, -- adidas Trefoil Hoodie Red (adidas)
			{ AssetId = 109054873161250, AccessoryType = Enum.AccessoryType.LeftShoe, IsLayered = true, Order = 1 }, -- Crocs Classic Green, left (Wow Clothes)
			{ AssetId = 122890523541418, AccessoryType = Enum.AccessoryType.RightShoe, IsLayered = true, Order = 1 }, -- Crocs Classic Green, right (Wow Clothes)
			{ AssetId = 104354171199746, AccessoryType = Enum.AccessoryType.Hair, IsLayered = false }, -- Brown Hair Swoop v.2 (Olympia Pacific), a shorter swoop
		},
		Face = 7317793, -- Good Intentioned (Roblox)
		Shirt = 4578364967, -- White T-Shirt (Redbury Studio), under the hoodie
		Pants = 382538503, -- Black Jeans with Sneakers (Roblox); the Crocs cover the sneakers
		SkinColor = SKIN,
		HeightScale = 1,
		WidthScale = 1,
		DepthScale = 1,
	} :: Look,
	Declan = {
		Name = "Declan",
		Blurb = "Logan's partner against the nightmare. Blue glasses, sunglasses on his head, adidas hoodie, sweat pants and sneakers.",
		Accessories = {
			{ AssetId = 18203406673, AccessoryType = Enum.AccessoryType.Sweater, IsLayered = true, Order = 3 }, -- adidas Void Hoodie Blue over Yellow (adidas)
			{ AssetId = 138497114009397, AccessoryType = Enum.AccessoryType.Pants, IsLayered = true, Order = 2 }, -- Gray Sweatpants with Sneakers
			{ AssetId = 82740071505684, AccessoryType = Enum.AccessoryType.Face, IsLayered = false }, -- Light Blue Glasses
			{ AssetId = 84186729432525, AccessoryType = Enum.AccessoryType.Hair, IsLayered = false }, -- brown curly boy hair (WhoseTrade), short curls
			{ AssetId = 18167935068, AccessoryType = Enum.AccessoryType.Hat, IsLayered = false }, -- Black Sunglasses on Head (Rockerite Deluxe)
		},
		Face = 7699174, -- Silly Fun (Roblox)
		Shirt = 4578364967, -- White T-Shirt (Redbury Studio), under the hoodie
		SkinColor = SKIN,
		-- Declan is the shorter of the two.
		HeightScale = 0.88,
		WidthScale = 0.92,
		DepthScale = 0.92,
	} :: Look,
}

-- A new HumanoidDescription for one of the boys.
function CharacterLooks.Describe(name: string): HumanoidDescription
	local look: Look = CharacterLooks.Looks[name]
	assert(look, "No look called " .. tostring(name))
	local description = Instance.new("HumanoidDescription")
	local accessories = {}
	for _, accessory in look.Accessories do
		table.insert(accessories, table.clone(accessory))
	end
	description:SetAccessories(accessories, true)
	if look.Shirt then
		description.Shirt = look.Shirt
	end
	if look.Pants then
		description.Pants = look.Pants
	end
	for property, id in BODY do
		(description :: any)[property] = id
	end
	description.Face = look.Face
	description.HeadColor = look.SkinColor
	description.LeftArmColor = look.SkinColor
	description.RightArmColor = look.SkinColor
	description.LeftLegColor = look.SkinColor
	description.RightLegColor = look.SkinColor
	description.TorsoColor = look.TorsoColor or look.SkinColor
	description.HeightScale = look.HeightScale
	description.WidthScale = look.WidthScale
	description.DepthScale = look.DepthScale
	return description
end

-- Whether a humanoid is already wearing this look (checked by its accessories).
function CharacterLooks.IsWearing(humanoid: Humanoid, name: string): boolean
	local look: Look? = CharacterLooks.Looks[name]
	if not look then
		return false
	end
	local ok, applied = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not ok then
		return false
	end
	local wearing = {}
	for _, accessory in applied:GetAccessories(true) do
		wearing[accessory.AssetId] = true
	end
	for _, accessory in look.Accessories do
		if not wearing[accessory.AssetId] then
			return false
		end
	end
	return applied.Torso == BODY.Torso
		and applied.Face == look.Face
		and math.abs(applied.HeightScale - look.HeightScale) < 0.01
end

return CharacterLooks
