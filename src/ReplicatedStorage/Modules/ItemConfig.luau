-- ItemConfig: every collectible item. Shared by the server (Inventory) and the
-- client (InventoryController's HUD).
--   DisplayName: shown on the "Pick up" prompt
--   HudLabel:    shown in the HUD item list
--   Required:    how many the team needs for the ritual
--   Order:       position in the HUD list

export type Item = {
	DisplayName: string,
	HudLabel: string,
	Icon: string,
	Required: number,
	Order: number,
}

local ItemConfig: { [string]: Item } = {
	BlackBook = { DisplayName = "Strange Black Book", HudLabel = "Black Book", Icon = "📕", Required = 1, Order = 1 },
	Candle = { DisplayName = "Candle", HudLabel = "Candles", Icon = "🕯️", Required = 5, Order = 2 },
	Lighter = { DisplayName = "Lighter", HudLabel = "Lighter", Icon = "🔥", Required = 1, Order = 3 },
	Pillow = { DisplayName = "Pillow", HudLabel = "Pillow", Icon = "🛏️", Required = 1, Order = 4 },
}

return ItemConfig
