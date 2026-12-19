-- MapSystem: each player's map of Cassmoor (drawn by Map.client.luau), which
-- fills in as they explore.
--   * A place (the Main House, the Log Cabin, the Town Park...) only goes on
--     your map once you've actually been there: walked into its area.
--   * Roads, paths, snowmobile trails and the creek go on piece by piece as you pass within sight
--     of them (SEE_DISTANCE).
-- The server works out what to draw from the map itself (the client can't: with
-- streaming it only has the parts near the player), sends it to each client
-- once, then tells them about each new discovery. Discoveries are saved in the
-- "MapDiscoveries" data store under "User_<UserId>", so your map is still
-- there next time you play.
--
-- Remote "Map" (RemoteEvent):
--   client -> server: "Ready"
--   server -> client: "Map", { world, places, pieces }   (what can be drawn)
--                     "Found", { places = {ids}, pieces = {ids} }, quiet
--                     (quiet is true for what was already found before)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreekLines = require(ReplicatedStorage.Modules.CreekLines)
local SnowmobileTrails = require(script.Parent.SnowmobileTrails)

local MapSystem = {}

local WORLD = { x1 = -1550, z1 = -1830, x2 = 1150, z2 = 5210 }
local CHECK_EVERY = 0.4
local SEE_DISTANCE = 80 -- roads, paths and the creek this close go on your map
local PIECE_LENGTH = 60 -- long roads and the creek are split into pieces this long
local CELL = 100 -- size of the grid used to find the pieces near a player
local SAVE_EVERY = 120
local STORE_NAME = "MapDiscoveries"

-- Shapes, drawn in this order:
--   from = a path under Workspace.Cassmoor.Greybox (or Workspace for "RitualSite...")
--   rect = { x1, z1, x2, z2 }, circle = { x, z, radius },
--   line = { x1, z1, x2, z2, width }
-- Kinds (colours are in Map.client.luau): forest, darkForest, mountains, cave, park, lot,
-- field, meadow, clearing, water, pit, island, plaza, lava, tunnel, fence, building.
type ShapeSpec = { kind: string, from: string?, rect: { number }?, circle: { number }?, line: { number }? }
type PlaceSpec = {
	id: string,
	name: string,
	region: { number }, -- x1, z1, x2, z2: walk in here to discover it
	maxY: number?, -- and be below this height (the creek tunnel)
	label: { number }?, -- where the name goes (defaults to the middle of the region)
	minor: boolean?, -- its name is hidden when the full map is zoomed far out
	shapes: { ShapeSpec },
}

local TUNNEL_START = CreekLines.TUNNEL_CENTRE + CreekLines.TUNNEL_DIRECTION * CreekLines.TUNNEL_FROM
local TUNNEL_END = CreekLines.TUNNEL_CENTRE + CreekLines.TUNNEL_DIRECTION * CreekLines.TUNNEL_TO

local PLACES: { PlaceSpec } = {
	{
		id = "main_house",
		name = "Main House",
		region = { -258, -903, 14, -723 },
		label = { -78, -858 },
		shapes = {
			{ kind = "lot", rect = { -252, -880, 14, -753 } },
			{ kind = "water", from = "Houses.Main_House.Backyard.Pool" },
			{ kind = "building", from = "Houses.Main_House.House_Shell" },
			{ kind = "building", from = "Houses.Main_House.Upstairs" },
			{ kind = "building", from = "Houses.Main_House.Patio" },
			{ kind = "building", from = "Houses.Main_House.Backyard.Pole_Barn" },
		},
	},
	{
		id = "ny_pizzeria",
		minor = true,
		name = "NY Pizzeria",
		region = { 40, -925, 97, -875 },
		label = { 75, -930 },
		shapes = {
			{ kind = "lot", from = "Houses.NY_Pizzeria.Patio" },
			{ kind = "building", from = "Houses.NY_Pizzeria.Shell" },
		},
	},
	{
		id = "vet_clinic",
		minor = true,
		name = "Animal Clinic",
		region = { 30, -572, 120, -476 },
		label = { 80, -470 },
		shapes = {
			{ kind = "lot", from = "Vet_Clinic.Lot.Parking_Lot" },
			{ kind = "building", from = "Vet_Clinic.Building" },
		},
	},
	{
		id = "fox_hollow_road",
		name = "Fox Hollow Road",
		region = { -1160, -190, -640, 830 },
		label = { -870, 300 },
		shapes = {
			{ kind = "building", from = "West_Hills.Homes.Home_Singlewide" },
			{ kind = "building", from = "West_Hills.Homes.Home_Log" },
			{ kind = "building", from = "West_Hills.Homes.Home_Colonial" },
			{ kind = "building", from = "West_Hills.Scenery.Farm_Stand" },
		},
	},
	{
		id = "fox_hollow_farm",
		name = "Fox Hollow Farm",
		region = { -820, -5, -690, 170 },
		label = { -760, 170 },
		minor = true,
		shapes = {
			{ kind = "building", from = "West_Hills.Homes.Home_Farmhouse" },
			{ kind = "building", from = "West_Hills.Scenery.Barn" },
		},
	},
	{
		id = "pumpkin_patch",
		name = "Pumpkin Patch",
		region = { -775, 165, -660, 250 },
		label = { -712, 162 },
		minor = true,
		shapes = {
			{ kind = "field", rect = { -736, 168, -664, 244 } },
			{ kind = "lot", rect = { -774, 194, -746, 234 } },
			{ kind = "building", from = "West_Hills.Farmland.Pumpkin_Farm.Pumpkin_Stand" },
		},
	},
	{
		id = "corn_maze",
		name = "Corn Maze",
		region = { -760, 250, -655, 470 },
		label = { -708, 366 },
		shapes = {
			{ kind = "field", rect = { -756, 262, -660, 358 } },
			{ kind = "field", rect = { -756, 372, -660, 470 } },
		},
	},
	{
		id = "north_fields",
		name = "North Fields",
		region = { -1050, -705, -810, -595 },
		minor = true,
		shapes = { { kind = "field", rect = { -1050, -705, -810, -595 } } },
	},
	{
		id = "millers_pond",
		name = "Miller's Pond",
		region = { -785, 500, -710, 576 },
		minor = true,
		shapes = { { kind = "water", circle = { -747, 538, 20 } } },
	},
	{
		id = "sugarbush_lane",
		name = "Sugarbush Lane",
		region = { -1110, -350, -790, -170 },
		label = { -955, -330 },
		minor = true,
		shapes = {
			{ kind = "forest", circle = { -977, -313, 46 } },
			{ kind = "building", from = "West_Hills.Homes.Home_Sugarbush_Cape" },
			{ kind = "building", from = "West_Hills.Homes.Home_Sugarbush_Ranch" },
			{ kind = "building", from = "West_Hills.Scenery.Sugar_Shack" },
		},
	},
	{
		id = "birch_court",
		name = "Birch Court",
		region = { -1110, 440, -880, 705 },
		label = { -960, 690 },
		minor = true,
		shapes = {
			{ kind = "building", from = "West_Hills.Homes.Home_Birch_Colonial" },
			{ kind = "building", from = "West_Hills.Homes.Home_Birch_Cape" },
			{ kind = "building", from = "West_Hills.Homes.Home_Birch_Ranch" },
			{ kind = "field", rect = { -1075, 715, -925, 815 } },
		},
	},
	{
		id = "tamarack_court",
		name = "Tamarack Court",
		region = { -935, 755, -660, 1020 },
		label = { -805, 1005 },
		minor = true,
		shapes = {
			{ kind = "building", from = "West_Hills.Homes.Home_Tamarack_Ranch" },
			{ kind = "building", from = "West_Hills.Homes.Home_Tamarack_Doublewide" },
			{ kind = "building", from = "West_Hills.Homes.Home_Tamarack_Farmhouse" },
		},
	},
	{
		id = "hemlock_road",
		name = "Hemlock Road",
		region = { -680, -580, -480, 1095 },
		label = { -665, 250 },
		shapes = {},
	},
	{
		id = "cow_pasture",
		minor = true,
		name = "Cow Pasture",
		region = { 280, -990, 600, -640 },
		shapes = { { kind = "field", from = "CowPasture.Winter_Pasture_Field" } },
	},
	{
		id = "farm",
		name = "Maple Hollow Farm",
		region = { 600, -805, 726, -586 },
		label = { 668, -812 },
		shapes = {
			{ kind = "lot", rect = { 632, -742, 702, -586 } },
			{ kind = "building", from = "Farm.Barn.Shell" },
			{ kind = "building", from = "Farm.Silo" },
		},
	},
	{
		id = "farmhouse",
		minor = true,
		name = "Farmhouse",
		region = { 718, -712, 803, -630 },
		label = { 765, -716 },
		shapes = {
			{ kind = "building", from = "Farm.Farmhouse.Shell" },
			{ kind = "building", from = "Farm.Farmhouse.Porch" },
			{ kind = "building", from = "Farm.Farmhouse.Back_Porch" },
		},
	},
	{
		id = "modern_house",
		minor = true,
		name = "Modern House",
		region = { 14, -369, 108, -318 },
		label = { 70, -376 },
		shapes = {
			{ kind = "lot", from = "Houses.Modern_House.Yard" },
			{ kind = "building", from = "Houses.Modern_House.Living_Room" },
			{ kind = "building", from = "Houses.Modern_House.Upper_Floor" },
			{ kind = "building", from = "Houses.Modern_House.Garage" },
		},
	},
	{
		id = "cassmoor_woods",
		minor = true,
		name = "Cassmoor Woods",
		region = { -205, 115, -52, 230 },
		label = { -118, 135 },
		shapes = {
			{ kind = "forest", rect = { -205, 115, -52, 230 } },
			{ kind = "water", circle = { -118, 182, 33 } },
			{ kind = "building", from = "Cassmoor_Woods.Dock" },
		},
	},
	{
		id = "town_square",
		name = "Town Square",
		region = { -40, 215, 40, 280 },
		label = { 0, 205 },
		shapes = { { kind = "plaza", from = "Roads.Town_Square_Paving" } },
	},
	-- the Town Square shops: three on the north-west corner, two on the south-east
	{
		id = "library",
		minor = true,
		name = "Library",
		region = { -94, 258, -46, 312 },
		label = { -70, 288 },
		shapes = {
			{ kind = "plaza", rect = { -192, 260, -46, 268 } }, -- the sidewalk
			{ kind = "building", rect = { -92, 268, -48, 308 } },
		},
	},
	{
		id = "hardware_store",
		minor = true,
		name = "Hardware Store",
		region = { -146, 258, -96, 312 },
		label = { -121, 288 },
		shapes = {
			{ kind = "lot", rect = { -192, 314, -46, 366 } }, -- parking behind the three
			{ kind = "lot", rect = { -46, 331, -38, 349 } },
			{ kind = "building", rect = { -144, 268, -98, 308 } },
		},
	},
	{
		id = "dojo",
		minor = true,
		name = "Martial Arts Dojo",
		region = { -194, 258, -148, 312 },
		label = { -170, 288 },
		shapes = { { kind = "building", rect = { -190, 268, -150, 308 } } },
	},
	{
		id = "gas_station",
		minor = true,
		name = "Gas & Go",
		region = { 41, 160, 104, 234 },
		label = { 70, 214 },
		shapes = {
			{ kind = "lot", rect = { 38, 200, 102, 234 } }, -- the forecourt
			{ kind = "lot", rect = { 38, 160, 50, 200 } },
			{ kind = "building", rect = { 52, 170, 92, 196 } },
			{ kind = "building", rect = { 44, 204, 96, 228 } }, -- the canopy
		},
	},
	{
		id = "grocery_store",
		minor = true,
		name = "Fresh Market",
		region = { 104, 168, 200, 234 },
		label = { 142, 203 },
		shapes = {
			{ kind = "lot", rect = { 38, 106, 178, 166 } }, -- parking behind the two
			{ kind = "lot", rect = { -4, 128, 38, 146 } },
			{ kind = "plaza", rect = { 106, 226, 178, 234 } },
			{ kind = "lot", rect = { 181, 192, 197, 224 } }, -- the Christmas tree lot
			{ kind = "building", rect = { 106, 180, 178, 226 } },
		},
	},
	{
		id = "creek_tunnel",
		minor = true,
		name = "Creek Tunnel",
		region = { -103, 157, 72, 349 },
		maxY = -6,
		label = { 30, 300 },
		shapes = {
			{ kind = "tunnel", line = { TUNNEL_START.X, TUNNEL_START.Z, TUNNEL_END.X, TUNNEL_END.Z, 30 } },
		},
	},
	{
		id = "school",
		minor = true,
		name = "CassMoor School",
		region = { -110, 563, -28, 627 },
		label = { -69, 552 },
		shapes = {
			{ kind = "lot", from = "Houses.Cassmoor_School.School_Grounds" },
			{ kind = "building", from = "Houses.Cassmoor_School.School_Shell" },
		},
	},
	{
		id = "log_cabin",
		name = "Log Cabin",
		region = { 2, 761, 117, 864 },
		shapes = {
			{ kind = "lot", from = "Houses.Log_Cabin.Front_Yard" },
			{ kind = "building", from = "Houses.Log_Cabin.Log_Walls" },
			{ kind = "building", from = "Houses.Log_Cabin.Porch" },
		},
	},
	{
		id = "doctors_office",
		minor = true,
		name = "Doctor's Office",
		region = { 14, 925, 100, 1040 },
		label = { 64, 925 },
		shapes = {
			{ kind = "lot", from = "Doctor_Office.Lot.Parking_Lot" },
			{ kind = "building", from = "Doctor_Office.Building" },
		},
	},
	{
		id = "police_station",
		minor = true,
		name = "Police Station",
		region = { -98, 1108, -14, 1185 },
		label = { -56, 1100 },
		shapes = {
			{ kind = "lot", from = "Houses.Cassmoor_Police_Station.Grounds" },
			{ kind = "building", from = "Houses.Cassmoor_Police_Station.Building" },
			{ kind = "building", from = "Houses.Cassmoor_Police_Station.Entrance" },
		},
	},
	{
		id = "holly_berry_lane",
		minor = true,
		name = "Holly Berry Lane",
		region = { -275, 380, -37, 560 },
		label = { -150, 530 },
		shapes = {
			{ kind = "road", circle = { -268, 418, 20 } },
			{ kind = "building", from = "Neighborhoods.Holly_Berry_Lane.House_12.House" },
			{ kind = "building", from = "Neighborhoods.Holly_Berry_Lane.House_17.House" },
			{ kind = "building", from = "Neighborhoods.Holly_Berry_Lane.House_24.House" },
			{ kind = "building", from = "Neighborhoods.Holly_Berry_Lane.House_31.House" },
		},
	},
	{
		id = "cedar_bend_road",
		minor = true,
		name = "Cedar Bend Road",
		region = { -258, 770, -13, 1020 },
		label = { -150, 865 },
		shapes = {
			{ kind = "road", circle = { -172, 976, 20 } },
			{ kind = "building", from = "Neighborhoods.Cedar_Bend_Road.House_8.House" },
			{ kind = "building", from = "Neighborhoods.Cedar_Bend_Road.House_15.House" },
			{ kind = "building", from = "Neighborhoods.Cedar_Bend_Road.House_22.House" },
			{ kind = "building", from = "Neighborhoods.Cedar_Bend_Road.House_29.House" },
		},
	},
	{
		id = "juniper_court",
		minor = true,
		name = "Juniper Court",
		region = { 10, 1250, 140, 1395 },
		label = { 55, 1285 },
		shapes = {
			{ kind = "road", circle = { 100, 1345, 18 } },
			{ kind = "park", circle = { 100, 1345, 8.5 } },
			{ kind = "building", from = "Neighborhoods.Juniper_Court.House_3.House" },
			{ kind = "building", from = "Neighborhoods.Juniper_Court.House_6.House" },
			{ kind = "building", from = "Neighborhoods.Juniper_Court.House_9.House" },
		},
	},
	{
		id = "frostbite_pass",
		name = "Frostbite Pass",
		region = { -250, 1440, 250, 2016 },
		label = { 40, 1560 },
		shapes = {
			{ kind = "mountains", rect = { -250, 1440, 250, 2016 } },
			-- the brick wall across town in front of it, open where the pass road goes through
			{ kind = "building", line = { -248, 1435, -69.7, 1435, 4 } },
			{ kind = "building", line = { -25.7, 1435, 248, 1435, 4 } },
		},
	},
	{
		id = "frostbite_cabin",
		minor = true,
		name = "The DOOOM House",
		region = { -190, 1688, -90, 1835 },
		label = { -140, 1690 },
		shapes = {
			{ kind = "forest", circle = { -140, 1748, 92 } },
			{ kind = "clearing", rect = { -186, 1694, -94, 1806 } },
			{ kind = "path", line = { -134, 1792, -122, 1834, 8 } },
			{ kind = "building", from = "DOOOM_House.Cabin" },
		},
	},
	{
		id = "frostbite_hollow",
		name = "Frostbite Hollow",
		region = { -250, 2016, 250, 3324 },
		label = { 0, 2200 },
		shapes = {
			{ kind = "darkForest", rect = { -250, 2120, 250, 3360 } },
			{ kind = "clearing", circle = { 0, 2068, 52 } },
			-- the wrought iron fence round the Hollow, from the archway
			{ kind = "fence", line = { -246, 2087, -15, 2119.5, 2 } },
			{ kind = "fence", line = { 20, 2124.5, 246, 2156.3, 2 } },
			{ kind = "fence", line = { -246, 2087, -246, 3856, 2 } },
			{ kind = "fence", line = { 246, 2156.3, 246, 3856, 2 } },
			{ kind = "fence", line = { -246, 3856, 246, 3856, 2 } },
		},
	},
	{
		id = "santas_lair",
		name = "Santa's Lair",
		region = { -64, 3324, 64, 3536 },
		label = { 0, 3550 },
		shapes = { { kind = "building", from = "Evil_Lair.Lair_Interior" } },
	},
	{
		id = "river_acheron",
		name = "River Acheron",
		region = { 70, 3296, 150, 3880 },
		maxY = 112,
		label = { 175, 3600 },
		minor = true,
		shapes = {
			{ kind = "building", line = { 73, 3296, 120, 3296, 4 } }, -- the Gate of the Underworld
			{ kind = "tunnel", line = { 92, 3292, 100, 3380, 30 } },
			{ kind = "tunnel", line = { 100, 3380, 122, 3510, 30 } },
			{ kind = "tunnel", line = { 122, 3510, 126, 3590, 30 } },
			{ kind = "tunnel", line = { 126, 3590, 122, 3750, 30 } },
			{ kind = "tunnel", line = { 122, 3750, 120, 3912, 30 } },
		},
	},
	{
		id = "river_styx",
		name = "River Styx",
		region = { -232, 3880, 232, 4200 },
		maxY = 230,
		label = { -120, 3960 },
		shapes = {
			{ kind = "cave", rect = { -232, 3880, 232, 4200 } },
			{ kind = "building", rect = { -46, 3977, -34, 3999 } }, -- Charon's docks
			{ kind = "building", rect = { -46, 4055, -34, 4077 } },
			{ kind = "building", rect = { -28, 4194, 28, 4202 } }, -- Cerberus's gate
		},
	},
	{
		id = "asphodel_meadows",
		name = "Asphodel Meadows",
		region = { -232, 4200, 232, 4560 },
		maxY = 230,
		label = { 40, 4380 },
		shapes = {
			{ kind = "tunnel", rect = { -22, 4200, 22, 4244 } },
			{ kind = "meadow", rect = { -232, 4244, 232, 4560 } },
			{ kind = "water", circle = { -152, 4410, 70 } }, -- the pool of Lethe
		},
	},
	{
		id = "phlegethon",
		name = "River Phlegethon",
		region = { -232, 4560, 232, 4644 },
		maxY = 230,
		label = { 120, 4585 },
		minor = true,
		shapes = {
			{ kind = "cave", rect = { -232, 4560, 232, 4644 } },
			{ kind = "lava", line = { -232, 4601, -120, 4591, 28 } },
			{ kind = "lava", line = { -120, 4591, -40, 4603, 28 } },
			{ kind = "lava", line = { -40, 4603, 60, 4609, 28 } },
			{ kind = "lava", line = { 60, 4609, 150, 4594, 28 } },
			{ kind = "lava", line = { 150, 4594, 232, 4591, 28 } },
			{ kind = "road", line = { 0, 4578, 0, 4639, 10 } }, -- the bronze bridge
		},
	},
	{
		id = "tartarus",
		name = "Tartarus",
		region = { -232, 4644, -16, 5156 },
		maxY = 230,
		label = { -124, 5040 },
		shapes = {
			{ kind = "cave", rect = { -232, 4644, -16, 5156 } },
			{ kind = "pit", circle = { -124, 4900, 84 } },
		},
	},
	{
		id = "palace_of_hades",
		name = "Palace of Hades",
		region = { 16, 4644, 232, 4848 },
		maxY = 230,
		label = { 175, 4700 },
		shapes = {
			{ kind = "cave", rect = { 16, 4644, 232, 4848 } },
			{ kind = "plaza", rect = { 90, 4650, 150, 4832 } },
			{ kind = "building", line = { 16, 4841, 104, 4841, 14 } },
			{ kind = "building", line = { 136, 4841, 232, 4841, 14 } },
		},
	},
	{
		id = "elysian_fields",
		name = "Elysian Fields",
		region = { 16, 4848, 232, 5156 },
		maxY = 230,
		label = { 120, 5120 },
		shapes = {
			{ kind = "park", rect = { 16, 4848, 232, 5156 } },
			{ kind = "building", circle = { 170, 5090, 13 } }, -- the Pillow's shrine
		},
	},
	{
		id = "public_works",
		name = "Public Works",
		region = { 400, -236, 640, 72 },
		label = { 520, -80 },
		shapes = {
			{ kind = "plaza", from = "Public_Works.Parking_Lot" },
			{ kind = "building", from = "Public_Works.Facility_Building" },
		},
	},
	{
		id = "snowmobile_trailhead",
		minor = true,
		name = "Snowmobile Trailhead",
		region = { 640, -125, 700, -70 },
		label = { 668, -78 },
		shapes = { { kind = "building", from = "Snowmobile_Trails.Signs.Trailhead_Kiosk" } },
	},
	{
		id = "summit_overlook",
		minor = true,
		name = "Summit Overlook",
		region = { 660, 1000, 720, 1060 },
		label = { 690, 1022 },
		shapes = {},
	},
	{
		id = "town_park",
		name = "Town Park",
		region = { 408, 415, 825, 952 },
		label = { 560, 640 },
		shapes = {
			{ kind = "park", rect = { 408, 415, 825, 952 } },
			{ kind = "plaza", from = "Town_Park.Park_Lot" },
			{ kind = "field", from = "Town_Park.Baseball_Field" },
			{ kind = "lot", from = "Town_Park.Playground" },
			{ kind = "building", from = "Town_Park.Picnic_Shelter" },
		},
	},
	{
		id = "pine_forest",
		name = "Pine Forest",
		region = { -495, -1022, -290, -588 },
		label = { -400, -1000 },
		shapes = { { kind = "forest", rect = { -495, -1022, -290, -588 } } },
	},
	{
		id = "campsite",
		minor = true,
		name = "Campsite",
		region = { -362, -817, -322, -771 },
		shapes = { { kind = "clearing", circle = { -342, -794, 20 } } },
	},
	{
		id = "tree_house",
		minor = true,
		name = "Tree House",
		region = { -434, -682, -386, -645 },
		label = { -410, -696 },
		shapes = { { kind = "building", from = "Pine_Forest.Tree_House" } },
	},
	{
		id = "creek_spring",
		minor = true,
		name = "Creek Spring",
		-- the pond the creek runs out of (where the ritual site used to be), with
		-- the gazebo on its island and the footbridge over to it
		region = { 100, -1335, 215, -1215 },
		label = { 157, -1345 },
		shapes = {
			{ kind = "water", circle = { 157, -1277, 52 } },
			{ kind = "snow", circle = { 157, -1273, 30 } },
			{ kind = "path", rect = { 86, -1275.5, 143, -1270.5 } },
			{ kind = "building", circle = { 157, -1273, 12.5 } },
		},
	},
	{
		id = "castle_dreadmoor",
		name = "Castle Dreadmoor",
		-- the hilltop, from the top of Boulder Run in
		region = { -915, -1775, -480, -1345 },
		label = { -700, -1765 },
		shapes = {
			{ kind = "mountains", circle = { -700, -1560, 205 } }, -- the hill
			{ kind = "path", line = { -510, -1560, -262, -1560, 24 } }, -- Boulder Run
			{ kind = "water", rect = { -835, -1695, -565, -1425 } }, -- the moat
			{ kind = "clearing", rect = { -805, -1665, -595, -1455 } },
			{ kind = "plaza", rect = { -775, -1635, -625, -1485 } }, -- the courtyard
			{ kind = "path", line = { -595, -1560, -561, -1560, 18 } }, -- the drawbridge
			{ kind = "building", rect = { -785, -1645, -615, -1635 } }, -- the walls
			{ kind = "building", rect = { -785, -1485, -615, -1475 } },
			{ kind = "building", rect = { -785, -1645, -775, -1475 } },
			{ kind = "building", rect = { -625, -1645, -615, -1582 } },
			{ kind = "building", rect = { -625, -1538, -615, -1475 } },
			{ kind = "building", rect = { -632, -1582, -603, -1570 } }, -- the gatehouse
			{ kind = "building", rect = { -632, -1550, -603, -1538 } },
			{ kind = "building", circle = { -785, -1645, 15 } }, -- the corner towers
			{ kind = "building", circle = { -615, -1645, 15 } },
			{ kind = "building", circle = { -785, -1475, 15 } },
			{ kind = "building", circle = { -615, -1475, 15 } },
			{ kind = "building", circle = { -606, -1588, 10 } }, -- the gate towers
			{ kind = "building", circle = { -606, -1532, 10 } },
			{ kind = "building", rect = { -775, -1588, -752, -1532 } }, -- the keep
		},
	},
	{
		id = "ritual_site",
		minor = true,
		name = "Ritual Site",
		-- the stone circle in the castle courtyard
		region = { -760, -1620, -640, -1500 },
		label = { -700, -1530 },
		shapes = { { kind = "island", circle = { -700, -1560, 26 } } },
	},
	{
		id = "north_pole",
		name = "North Pole",
		-- only through the village gate (x 434) to the far side of the moat, so the
		-- path through the forest doesn't give away where it leads
		region = { 432, -1610, 760, -1230 },
		label = { 570, -1600 },
		shapes = {
			-- the dense forest round the moat, and the wedge the candy-cane path winds through
			{ kind = "forest", circle = { 570, -1420, 262 } },
			{ kind = "forest", rect = { 254, -1498, 332, -1342 } },
			{ kind = "road", circle = { 236, -1420, 17 } }, -- the turnaround at the end of North Pole Lane
			{ kind = "water", circle = { 570, -1420, 190 } }, -- the moat
			{ kind = "snow", circle = { 570, -1420, 150 } }, -- the island
			{ kind = "road", line = { 374, -1420, 428, -1420, 10 } }, -- the candy-cane bridge
			{ kind = "plaza", circle = { 520, -1420, 28 } },
		},
	},
	-- the North Pole's buildings, each found on its own
	{
		id = "santas_house",
		minor = true,
		name = "Santa's House",
		region = { 596, -1478, 688, -1362 },
		label = { 645, -1420 },
		shapes = { { kind = "building", from = "North_Pole.Santas_House.Shell" } },
	},
	{
		id = "elf_workshop",
		minor = true,
		name = "Elf Workshop",
		region = { 487, -1544, 603, -1476 },
		label = { 545, -1510 },
		shapes = { { kind = "building", from = "North_Pole.Elf_Workshop.Shell" } },
	},
	{
		id = "reindeer_barn",
		minor = true,
		name = "Reindeer Barn",
		region = { 486, -1362, 592, -1303 },
		label = { 540, -1332 },
		shapes = { { kind = "building", from = "North_Pole.Reindeer_Barn.Shell" } },
	},
}

-- Roads, paths and the creek: { folder, names to use (nil = every part), kind }
local PIECE_SOURCES: { { any } } = {
	{ "Roads", { "Main_Street", "Main_Street_Segment_02", "Main_Street_Segment_03", "Main_Street_Segment_04", "Main_Street_Segment_05", "Main_Street_Segment_06", "Market_Crossroad" }, "road" },
	{ "Roads.Wraithwood_Road", { "Dirt" }, "path" },
	{ "Roads.East_Roads", { "Asphalt", "Asphalt_Wedge" }, "road" },
	{ "Roads.Side_Streets", { "Asphalt" }, "road" },
	{ "Roads.Frostbite_Pass.Asphalt", { "Asphalt" }, "road" },
	{ "Houses.Main_House.Backyard.Driveway", { "Gravel", "Gravel_Apron" }, "gravel" },
	{ "Farm.Farm_Lane", { "Lane" }, "gravel" },
	{ "Cassmoor_Woods.Woods_Trail", { "Path" }, "path" },
	{ "Pine_Forest.Tree_House_Trail", { "Path" }, "path" },
	{ "Town_Park.Footpaths", { "Path" }, "path" },
	{ "Lair_Forest.Dirt_Path", { "Path" }, "path" },
	{ "Roads.North_Pole_Lane", { "Lane" }, "road" },
	{ "North_Pole.Candy_Cane_Path", { "Path" }, "path" },
	{ "North_Pole.Village_Grounds", { "Boulevard", "Workshop_Walk", "Barn_Walk" }, "path" },
	{ "Roads.Hemlock_Road.Surface", { "Asphalt" }, "road" },
	{ "Roads.Fox_Hollow_Road.Surface", { "Asphalt" }, "road" },
	{ "Roads.Sugarbush_Lane.Surface", { "Asphalt" }, "road" },
	{ "Roads.Birch_Court.Surface", { "Asphalt" }, "road" },
	{ "Roads.Tamarack_Court.Surface", { "Asphalt" }, "road" },
	{ "West_Hills.Yards", { "Gravel" }, "gravel" },
}
local CREEK_WIDTH = 14
local TRAIL_WIDTH = 9
local TRAIL_STEP = 4 -- trail points (8 studs apart) per straight strip on the map
local GORGE_WIDTH = 18

type Shape = { k: string, x: number, z: number, w: number, h: number, r: number, round: boolean? }
type Place = {
	id: string,
	name: string,
	region: { number },
	maxY: number?,
	lx: number,
	lz: number,
	minor: boolean?,
	shapes: { Shape },
}
type Piece = Shape & { id: string, reach: number }
type State = {
	places: { [string]: boolean },
	pieces: { [string]: boolean },
	ready: boolean,
	loaded: boolean,
	sent: boolean,
	dirty: boolean,
}

local remote: RemoteEvent
local places: { Place } = {}
local pieces: { Piece } = {}
local piecesById: { [string]: Piece } = {}
local grid: { [string]: { Piece } } = {}
local states: { [Player]: State } = {}
local store: DataStore? = nil
local warnedSave = false

local greybox = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox")

local function find(path: string): Instance?
	local node: Instance? = if path:sub(1, 10) == "RitualSite" then workspace else greybox
	for name in path:gmatch("[^%.]+") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- A flat rectangle covering `cf`/`size` seen from above: the box itself if it's
-- upright, or the box around all its corners if it's tipped over.
local function flatten(cf: CFrame, size: Vector3): (number, number, number, number, number)
	if math.abs(cf.UpVector.Y) > 0.95 then
		local right = cf.RightVector
		return cf.Position.X, cf.Position.Z, size.X, size.Z, math.deg(math.atan2(right.Z, right.X))
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, sx in { -0.5, 0.5 } do
		for _, sy in { -0.5, 0.5 } do
			for _, sz in { -0.5, 0.5 } do
				local corner = cf * (size * Vector3.new(sx, sy, sz))
				lo, hi = lo:Min(corner), hi:Max(corner)
			end
		end
	end
	return (lo.X + hi.X) / 2, (lo.Z + hi.Z) / 2, hi.X - lo.X, hi.Z - lo.Z, 0
end

-- (nothing if it has no parts)
local function footprint(instance: Instance): (number?, number?, number?, number?, number?)
	if instance:IsA("BasePart") then
		return flatten(instance.CFrame, instance.Size)
	elseif instance:IsA("Model") then
		local cf, size = instance:GetBoundingBox()
		return flatten(cf, size)
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in instance:GetDescendants() do
		if part:IsA("BasePart") then
			lo, hi = lo:Min(part.Position - part.Size / 2), hi:Max(part.Position + part.Size / 2)
		end
	end
	if lo.X == math.huge then
		return nil
	end
	return (lo.X + hi.X) / 2, (lo.Z + hi.Z) / 2, hi.X - lo.X, hi.Z - lo.Z, 0
end

local function round(n: number): number
	return math.round(n * 10) / 10
end

local function shapeFrom(spec: ShapeSpec): Shape?
	if spec.rect then
		local r = spec.rect
		return { k = spec.kind, x = (r[1] + r[3]) / 2, z = (r[2] + r[4]) / 2, w = r[3] - r[1], h = r[4] - r[2], r = 0 }
	elseif spec.circle then
		local c = spec.circle
		return { k = spec.kind, x = c[1], z = c[2], w = c[3] * 2, h = c[3] * 2, r = 0, round = true }
	elseif spec.line then
		local l = spec.line
		local dx, dz = l[3] - l[1], l[4] - l[2]
		return {
			k = spec.kind,
			x = (l[1] + l[3]) / 2,
			z = (l[2] + l[4]) / 2,
			w = math.sqrt(dx * dx + dz * dz),
			h = l[5],
			r = math.deg(math.atan2(dz, dx)),
		}
	elseif spec.from then
		local instance = find(spec.from)
		if not instance then
			warn("[MapSystem] can't find " .. spec.from .. " to draw on the map")
			return nil
		end
		local x, z, w, h, r = footprint(instance)
		if not x then
			return nil
		end
		return { k = spec.kind, x = round(x), z = round(z :: number), w = round(w :: number), h = round(h :: number), r = round(r :: number) }
	end
	return nil
end

local function addPiece(kind: string, x: number, z: number, length: number, width: number, angle: number)
	local id = string.format("%s%d,%d", kind:sub(1, 1), math.round(x), math.round(z))
	local base, n = id, 1
	while piecesById[id] do
		n += 1
		id = base .. "_" .. n
	end
	local piece: Piece = {
		id = id,
		k = kind,
		x = round(x),
		z = round(z),
		w = round(length),
		h = round(width),
		r = round(angle),
		reach = SEE_DISTANCE + math.max(length, width) / 2,
	}
	table.insert(pieces, piece)
	piecesById[id] = piece
	local cx1, cx2 = math.floor((x - piece.reach) / CELL), math.floor((x + piece.reach) / CELL)
	local cz1, cz2 = math.floor((z - piece.reach) / CELL), math.floor((z + piece.reach) / CELL)
	for cx = cx1, cx2 do
		for cz = cz1, cz2 do
			local key = cx .. "," .. cz
			grid[key] = grid[key] or {}
			table.insert(grid[key], piece)
		end
	end
end

-- a straight strip from (x1, z1) to (x2, z2), split into pieces
local function addStrip(kind: string, x1: number, z1: number, x2: number, z2: number, width: number)
	local dx, dz = x2 - x1, z2 - z1
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 0.5 then
		return
	end
	local count = math.max(1, math.ceil(length / PIECE_LENGTH))
	local angle = math.deg(math.atan2(dz, dx))
	for i = 1, count do
		local t = (i - 0.5) / count
		-- a little overlap so the pieces join up without gaps
		addPiece(kind, x1 + dx * t, z1 + dz * t, length / count + 1, width, angle)
	end
end

local function buildMap()
	for _, spec in PLACES do
		local place: Place = {
			id = spec.id,
			name = spec.name,
			region = spec.region,
			maxY = spec.maxY,
			lx = if spec.label then spec.label[1] else (spec.region[1] + spec.region[3]) / 2,
			lz = if spec.label then spec.label[2] else (spec.region[2] + spec.region[4]) / 2,
			minor = spec.minor,
			shapes = {},
		}
		for _, shapeSpec in spec.shapes do
			local shape = shapeFrom(shapeSpec)
			if shape then
				table.insert(place.shapes, shape)
			end
		end
		table.insert(places, place)
	end

	for _, source in PIECE_SOURCES do
		local folder = find(source[1])
		if not folder then
			warn("[MapSystem] can't find " .. source[1] .. " to draw on the map")
			continue
		end
		local wanted = {}
		for _, name in source[2] do
			wanted[name] = true
		end
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") and wanted[part.Name] then
				local x, z, w, h, r = flatten(part.CFrame, part.Size)
				-- run the strip along the part's longer side
				local along = if w >= h then r else r + 90
				local length, width = math.max(w, h), math.min(w, h)
				local ax, az = math.cos(math.rad(along)) * length / 2, math.sin(math.rad(along)) * length / 2
				addStrip(source[3], x - ax, z - az, x + ax, z + az, width)
			end
		end
	end

	for _, trail in SnowmobileTrails.trails do
		local points = trail.points
		local i = 1
		while i < #points do
			local j = math.min(i + TRAIL_STEP, #points)
			local a, b = points[i], points[j]
			addStrip("trail", a[1], a[3], b[1], b[3], TRAIL_WIDTH)
			i = j
		end
		if trail.closed then
			local a, b = points[#points], points[1]
			addStrip("trail", a[1], a[3], b[1], b[3], TRAIL_WIDTH)
		end
	end

	for name, line in CreekLines.lines do
		local gorge = not CreekLines.AT_WATER_Y[name]
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			addStrip(if gorge then "gorge" else "creek", a[1], a[2], b[1], b[2], if gorge then GORGE_WIDTH else CREEK_WIDTH)
		end
	end
end

local function mapPayload()
	local placeData = {}
	for _, place in places do
		table.insert(placeData, {
			id = place.id,
			name = place.name,
			region = place.region,
			maxY = place.maxY,
			lx = place.lx,
			lz = place.lz,
			minor = place.minor,
			shapes = place.shapes,
		})
	end
	local pieceData = {}
	for _, piece in pieces do
		table.insert(pieceData, { id = piece.id, k = piece.k, x = piece.x, z = piece.z, w = piece.w, h = piece.h, r = piece.r })
	end
	return { world = WORLD, places = placeData, pieces = pieceData }
end

local function listOf(set: { [string]: boolean }): { string }
	local list = {}
	for id in set do
		table.insert(list, id)
	end
	return list
end

local function sendEverything(player: Player, state: State)
	state.sent = true
	remote:FireClient(player, "Map", mapPayload())
	remote:FireClient(player, "Found", { places = listOf(state.places), pieces = listOf(state.pieces) }, true)
end

local function key(player: Player): string
	return "User_" .. player.UserId
end

local function load(player: Player, state: State)
	if store then
		for attempt = 1, 3 do
			local ok, saved = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				if type(saved) == "table" then
					for _, id in saved.places or {} do
						state.places[id] = true
					end
					for _, id in saved.pieces or {} do
						if piecesById[id] then
							state.pieces[id] = true
						end
					end
				end
				break
			end
			if tostring(saved):find("Studio access") then
				-- playing in Studio with API access off: no saving this session
				warn("[MapSystem] maps aren't saved in Studio unless Studio access to API services is on")
				store = nil
				break
			elseif attempt == 3 then
				warn("[MapSystem] couldn't load " .. player.Name .. "'s map: " .. tostring(saved))
			else
				task.wait(attempt * 2)
			end
		end
	end
	state.loaded = true
	if state.ready and states[player] == state then
		sendEverything(player, state)
	end
end

local function save(player: Player, state: State)
	if not store or not state.dirty or not state.loaded then
		return
	end
	state.dirty = false
	local userId = player.UserId
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(player), function(old)
			-- keep anything found in another server too
			local placeSet, pieceSet = table.clone(state.places), table.clone(state.pieces)
			if type(old) == "table" then
				for _, id in old.places or {} do
					placeSet[id] = true
				end
				for _, id in old.pieces or {} do
					pieceSet[id] = true
				end
			end
			return { places = listOf(placeSet), pieces = listOf(pieceSet) }, { userId }
		end)
	end)
	if not ok then
		state.dirty = true
		if not warnedSave then
			warnedSave = true
			warn("[MapSystem] couldn't save map discoveries (in Studio, turn on Studio access to API services): " .. tostring(err))
		end
	end
end

local function inside(place: Place, position: Vector3): boolean
	local r = place.region
	return position.X >= r[1] and position.X <= r[3] and position.Z >= r[2] and position.Z <= r[4] and (place.maxY == nil or position.Y < place.maxY)
end

local function check(player: Player, state: State)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local position = root.Position
	local newPlaces, newPieces = {}, {}
	for _, place in places do
		if not state.places[place.id] and inside(place, position) then
			state.places[place.id] = true
			table.insert(newPlaces, place.id)
		end
	end
	local nearby = grid[math.floor(position.X / CELL) .. "," .. math.floor(position.Z / CELL)]
	if nearby then
		for _, piece in nearby do
			if not state.pieces[piece.id] then
				local dx, dz = position.X - piece.x, position.Z - piece.z
				if dx * dx + dz * dz <= piece.reach * piece.reach then
					state.pieces[piece.id] = true
					table.insert(newPieces, piece.id)
				end
			end
		end
	end
	if #newPlaces > 0 or #newPieces > 0 then
		state.dirty = true
		if state.sent then
			remote:FireClient(player, "Found", { places = newPlaces, pieces = newPieces }, false)
		end
	end
end

local function onPlayerAdded(player: Player)
	local state: State = { places = {}, pieces = {}, ready = false, loaded = false, sent = false, dirty = false }
	states[player] = state
	task.spawn(load, player, state)
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	states[player] = nil
	if state then
		save(player, state)
	end
end

function MapSystem.Init()
	remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Map") :: RemoteEvent
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[MapSystem] no data store, maps won't be saved: " .. tostring(result))
	end

	buildMap()

	remote.OnServerEvent:Connect(function(player, message)
		local state = states[player]
		if message == "Ready" and state then
			state.ready = true
			if state.loaded then
				sendEverything(player, state)
			end
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		local sinceSave = 0
		while true do
			task.wait(CHECK_EVERY)
			sinceSave += CHECK_EVERY
			for player, state in states do
				check(player, state)
			end
			if sinceSave >= SAVE_EVERY then
				sinceSave = 0
				for player, state in states do
					task.spawn(save, player, state)
				end
			end
		end
	end)

	game:BindToClose(function()
		local waiting = 0
		for player, state in states do
			waiting += 1
			task.spawn(function()
				save(player, state)
				waiting -= 1
			end)
		end
		local started = os.clock()
		while waiting > 0 and os.clock() - started < 20 do
			task.wait(0.1)
		end
	end)
end

return MapSystem
