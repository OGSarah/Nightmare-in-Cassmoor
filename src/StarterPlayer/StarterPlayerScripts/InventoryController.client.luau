-- InventoryController: shows the team's collected items in the HUD.
-- The HUD panel (HUD.ItemList with a hidden RowTemplate) is built in Studio;
-- this script makes one row per item in ItemConfig and keeps them up to date.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ItemConfig"))
local InventoryChanged = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InventoryChanged")

local DONE_COLOR = Color3.fromRGB(232, 196, 104) -- gold once an item is complete

local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("HUD")
local list = hud:WaitForChild("ItemList")
local template = list:WaitForChild("RowTemplate")
local todoColor = template.TextColor3

local rows: { [string]: TextLabel } = {}
for itemId, item in ItemConfig do
	local row = template:Clone()
	row.Name = itemId
	row.LayoutOrder = item.Order
	row.Visible = true
	row.Parent = list
	rows[itemId] = row
end

local function render(counts: { [string]: number })
	for itemId, item in ItemConfig do
		local have = math.min(counts[itemId] or 0, item.Required)
		local done = have >= item.Required
		local progress = if item.Required > 1 then `{have}/{item.Required}` elseif done then "✓" else "–"
		rows[itemId].Text = `{item.Icon} {item.HudLabel}  {progress}`
		rows[itemId].TextColor3 = if done then DONE_COLOR else todoColor
	end
end

render({})
InventoryChanged.OnClientEvent:Connect(render)
InventoryChanged:FireServer() -- ask the server for the current counts
