# 🛠️ Nightmare in Cassmoor — Implementation Plan

> Step-by-step technical plan for building **Nightmare in Cassmoor** from an empty Roblox place to a published experience.

![Phase](https://img.shields.io/badge/phase-Greybox%20%26%20Menu-orange?style=flat-square)
![Engine](https://img.shields.io/badge/engine-Roblox%20Studio-00A2FF?style=flat-square)
![Language](https://img.shields.io/badge/language-Luau-2C2D72?style=flat-square)

---

## Table of Contents

- [How to Use This Plan](#how-to-use-this-plan)
- [Architecture Overview](#architecture-overview)
- [Step 0 — Project Setup](#step-0--project-setup)
- [Step 1 — Greybox Cassmoor](#step-1--greybox-cassmoor)
- [Step 2 — Main Menu](#step-2--main-menu)
- [Step 3 — Characters (Logan & Declan)](#step-3--characters-logan--declan)
- [Step 4 — Item & Inventory System](#step-4--item--inventory-system)
- [Step 4b — Invite the Team (When There's Something to Play)](#step-4b--invite-the-team-when-theres-something-to-play)
- [Step 5 — The Black Book (Story Trigger)](#step-5--the-black-book-story-trigger)
- [Step 6 — Enemy AI](#step-6--enemy-ai)
- [Step 7 — Pillow Lure Mechanic](#step-7--pillow-lure-mechanic)
- [Step 8 — Lighter Throw Mechanic](#step-8--lighter-throw-mechanic)
- [Step 9 — Ritual Scene](#step-9--ritual-scene)
- [Step 10 — The Underworld](#step-10--the-underworld)
- [Step 11 — Christmas Atmosphere & Sound](#step-11--christmas-atmosphere--sound)
- [Step 12 — Game Icon & Thumbnails](#step-12--game-icon--thumbnails)
- [Step 13 — Testing & Polish](#step-13--testing--polish)
- [Step 14 — Publishing](#step-14--publishing)
- [Dependency Map](#dependency-map)

---

## How to Use This Plan

Each step contains:

| Section               | Meaning                                                       |
| --------------------- | ------------------------------------------------------------- |
| **Goal**              | What the step delivers                                        |
| **Owner**             | Who leads it (PO = Product Owners Logan & Declan, Dev = Sarah) |
| **Requirements**      | Linked IDs from the main [README](README.md#requirements)     |
| **Tasks**             | Checklist of work to complete                                 |
| **Technical Notes**   | Services, patterns and sample code                            |
| **Definition of Done**| Conditions that must be true before the step is closed        |

Steps should be completed roughly in order; see the [Dependency Map](#dependency-map) for what can run in parallel.

---

## Architecture Overview

The game follows a **server-authoritative** model: the server owns game state (inventory, ritual progress, enemies), and clients only handle input, UI and visual effects. Clients talk to the server through `RemoteEvent`s stored in `ReplicatedStorage.Remotes`.

```
┌─────────────────────────── CLIENT ───────────────────────────┐
│  MainMenu UI · HUD / Inventory UI · ThrowController · Camera │
└───────────────────────────┬──────────────────────────────────┘
                            │ RemoteEvents (validated on server)
┌───────────────────────────▼────── SERVER ────────────────────┐
│  GameManager ── Inventory ── RitualSystem ── EnemyAI         │
│        │                                         │           │
│   StoryEvents (book, cutscenes)          LureSystem (pillow) │
│                                                              │
│   Ambient life: CowSystem (cows, bull) · Farm (chickens) · PetSystem (dog, cat)│
│   World: LairDoor · LairGiants (Santa, Rudolph) · OwlSystem  │
└──────────────────────────────────────────────────────────────┘
                            │
              ReplicatedStorage.Modules.ItemConfig (shared)
```

Each server system (Inventory, RitualSystem, LureSystem, EnemyAI, plus the ambient CowSystem and PetSystem) is a **ModuleScript**. A single `GameManager` Script requires them and starts them in order, so systems can call each other (e.g. `Inventory.Has(player, "Lighter")`).

All code lives in Git under `src/` and is synced into Studio with **Rojo** (see the README's *How to Use Rojo*). The map, UI layouts and models are built in Studio and saved in the place file.

**Golden rule:** never trust the client. Any request from a client ("I picked up the lighter", "I threw the lighter") is checked on the server before it changes game state.

---

## Step 0 — Project Setup

**Goal:** An organised Roblox place that the developer can build in solo. No one else is invited until there is a playable build to share (see Step 4b).
**Owner:** Dev · **Requirements:** —

### Tasks

- [x] Create a new place in Roblox Studio (**Baseplate** template) and save/publish it to the **developer's own account** (no Group yet).
- [ ] Keep the experience **Private** while it is being built.
- [x] Set up Git + Rojo for script version control (`default.project.json`, `src/`, Rojo 7.7.1 pinned in `aftman.toml`).
- [x] Sync the folder structure below into the place: run `rojo serve`, connect from the Rojo plugin, then save/publish the place.
- [ ] Logan and Declan stay involved through the paper activities in later steps (map, outfits, book text, icon sketches) and by watching or playing on the developer's device, with no Roblox collaborator access needed yet.

> 🔒 **Deliberately not done yet:** creating a Group, adding members, or turning on Team Create collaborators. These are postponed to [Step 4b](#step-4b--invite-the-team-when-theres-something-to-play).

```
ReplicatedStorage
├── Modules/        ItemConfig, SantaVoice, CrayfishModel, PlaygroundMotion, Constants [repo]
├── Remotes/        InventoryChanged, ThrowLighter, Crayfish, Camp, Map, Shop [repo]
└── Assets/         Models (Ghost_Deer), Tools (Magic_Key, Pillow_Tool, Magic_Wand, Lighter_Tool), Sounds, Animations [Studio]
ServerScriptService                                       [repo]
├── GameManager     (Script: starts every system)
├── Inventory       (ModuleScript)
├── RitualSystem    (ModuleScript)
├── LureSystem      (ModuleScript)
├── CowSystem       (ModuleScript: pasture cows and bull: walking, grazing, hay, drinking, barn stalls, tipping, chasing)
├── Farm            (ModuleScript: barn chickens, egg laying and collecting)
├── Doors           (ModuleScript: every door tagged Door opens and closes with E)
├── Wells           (ModuleScript: drawing water from the wells)
├── TownShops       (ModuleScript: the Town Square shops' things to take and things to use)
├── PetSystem       (ModuleScript: porch dog and cat)
├── LairDoor        (ModuleScript: the lair's double door, locked open during a hunt)
├── LairGiants      (ModuleScript: Santa and Rudolph hunt players on foot)
├── OwlSystem       (ModuleScript: skittish owls fly away)
├── GhostDeerHerd   (ModuleScript: the six ghost deer)
├── PlowSystem      (ModuleScript: snow plows drive their routes and clear the roads)
├── Vehicles        (ModuleScript: riding the snowmobiles, the bicycle and the canoe)
├── Playground      (ModuleScript: playground seats, merry-go-round pushes, ghost swing)
├── CrayfishCatch   (ModuleScript: holding a caught crayfish, snapping, dropping, letting it go)
├── SingingFish     (ModuleScript: starts the singing bass and the farmhouse pump organ when pressed)
├── Campsite        (ModuleScript: camp gear, log seats, sleeping bags, fires, water bucket, telescope)
├── MapSystem       (ModuleScript: what the map can draw, where each player has been, saved discoveries)
├── CastleDreadmoor (ModuleScript: the drawbridge, rolling boulders, swinging logs, fire-breathing gargoyles and the moat)
├── NorthPole       (ModuleScript: Mrs. Claus, the elves, and Good Santa and Rudolph coming home)
├── Homecoming      (ModuleScript: the ending: the giants leave, Santa comes home, Christmas morning)
└── EnemyAI/
    ├── Catch        (ModuleScript: the shared catch and respawn)
    ├── Patrols      (ModuleScript: street routes for the giants' prowls and the shadow reindeer)
    ├── EvilReindeer (ModuleScript: the three shadow reindeer)
    └── Spirits      (ModuleScript: the evil spirits and the elf spirits)
StarterGui
├── MainMenu        (ScreenGui, with MenuController)      [repo + Studio]
└── HUD             (ScreenGui)                           [repo + Studio]
StarterPlayer/StarterPlayerScripts                        [repo]
├── InventoryController (LocalScript)
├── RitualAtmosphere    (LocalScript: dark sky at the ritual site during the ritual, Castle Dreadmoor's stormy gloom, Frostbite Hollow)
├── CastleDreadmoor     (LocalScript: swinging logs, castle music, wind, ravens, lightning and thunder)
├── CreepySounds        (LocalScript: forest and lair sounds, Santa's greeting)
├── CreepyOwls          (LocalScript: owls watch, hoot and fly away)
├── CreepyDolls         (LocalScript: the lair's dolls watch you, giggles, music box)
├── Crayfish            (LocalScript: crayfish in the park creek, catching them, creek sound)
├── CreekSounds         (LocalScript: Cassmoor Creek's babbling and the pond and park waterfalls)
├── HomeLife            (LocalScript: fire crackle while lit, singing bass, pump organ music and keys, Logan's snake, rocking chairs)
├── ChristmasLights     (LocalScript: chasing, blinking and twinkling lights tagged ChaseLights)
├── Campsite            (LocalScript: camp messages, sleeping screen, telescope view)
├── TownShops           (LocalScript: the library book reader)
├── Map                 (LocalScript: minimap, full map, "Discovered" pop-up and sting)
├── ForestLife          (LocalScript: pine forest animals, bugs and birds)
├── Playground          (LocalScript: moves the playground rides, the slide)
├── VehicleDriver       (LocalScript: drives the snowmobile, bicycle or canoe you're riding)
├── TreeSway            (LocalScript: Frostbite Hollow trees sway and groan)
├── HollowAir           (LocalScript: ground fog, damp cold air, frosty breath)
├── LeafCrunch          (LocalScript: dead leaves crunch on the path)
├── PortalTravel        (LocalScript: walk through a portal to the linked one)
├── GhostDeer           (LocalScript: draws the ghost deer, their sounds)
├── GiantChase          (LocalScript: chase sounds, taunts, caught screen)
├── Spirits             (LocalScript: fades the spirits in and out, the frosty chill screen)
└── ThrowController     (LocalScript)
Workspace
├── Cassmoor/                                             [Studio]
├── RitualSite/                                           [Studio]
└── Underworld/                                           [Studio]
```

**[repo]** = defined by files in `src/`; Rojo replaces anything added there in Studio. **[Studio]** = the folder comes from the repo, but its contents are built in Studio and kept when Rojo syncs. **[repo + Studio]** = the ScreenGui, its settings (`init.meta.json`) and its scripts are in the repo; the layout (buttons, frames, labels) is built in Studio.

### Definition of Done

- The place opens in Studio under the developer's account and is set to Private.
- The structure above exists in the place, with placeholder scripts in the right spots.
- No Group exists and no one else has been added as a collaborator.

---

## Step 1 — Greybox Cassmoor

**Goal:** A rough, untextured version of the town so gameplay can be tested early.
**Owner:** Dev (layout) · PO (design input) · **Requirements:** NFR-01

### Tasks

- [ ] **PO activity:** Logan and Declan invent and draw a paper map of a **made-up** Cassmoor showing houses, streets, the ritual site and where items might hide.
- [x] Block out the terrain and roads using simple Parts (grey, no detail).
- [x] Place blocky houses, including **the Main House** (the characters' home in the game) where the book is found.

### 🔒 Privacy Rule: Cassmoor Is Fictional

Because the game will be public, the map must **not** be based on where anyone on the team actually lives. When designing Cassmoor:

- Don't recreate real homes, streets, schools, parks or neighbourhood layouts.
- Don't use real addresses, street names, house numbers or recognisable local landmarks or businesses.
- Don't model the inside of anyone's real house (room layout, belongings, family photos).
- Mix ideas from movies, books and imagination instead. A good test: *someone who knows the team shouldn't be able to recognise any place in the game.*
- [x] Mark the **Ritual Site** location (e.g. town square, frozen lake, or forest clearing).
- [x] Add map boundaries (invisible walls) so players can't leave the play area.
- [x] Place `SpawnLocation`s and **checkpoints**. Only `Spawn_Main_House` (on the porch) is enabled, so every player starts at the Main House. The other spawns are kept but disabled; respawning at the checkpoints was added in Step 6.

### Extras Added During the Greybox

- [x] **Cow pasture** (`Greybox.CowPasture`): fenced field with five cows and a bull. `CowSystem` makes cows moo when a player comes near and lets players tip them over; the bull has its own sound, can't be tipped, and instead chases the player for up to 5 seconds inside the pasture, throwing them if it catches them (no damage).
- [x] **Porch pets** (`Greybox.Pets`): a German Shepherd and an orange and white cat on the Main House porch. `PetSystem` makes them walk up to players near the house and return when players leave. Players pet them with **G** / gamepad B (dog) and **F** / gamepad Y (cat). Pets don't use **E**, because Roblox shows only one prompt per key and the dog's prompt was hiding nearby item pickups; each pet has a sound, tail wag, sparkles and a hop.
- [x] **Pets follow players inside:** `PetSystem` now uses `PathfindingService`, so pets walk round walls, through doorways and past furniture instead of only walking straight. A pet notices players within 40 studs of its spot and keeps following them anywhere within 75 studs (far enough to cover the house interiors), then walks home through the door when they leave. Pets walk straight when nothing is in the way and wait rather than walk through a wall. Pets never step into the street (any road part in `Greybox.Roads` except the Town Square paving and the Ritual Site dirt lane): they wait at the edge watching you, and they won't start following a player who is already standing in the road. Cats use a smaller pathfinding size (radius 0.6) so they fit through the Modern House doorway, which is narrower because the open door stands in it.
- [x] **Tabby cat** on the Log Cabin porch: a recoloured copy of the orange cat (`PetKind = Cat`), so `PetSystem` picks it up with no code changes. Its tail rings are unanchored and welded to the tail so they follow the wag.
- [x] **New buildings:** West House became **CassMoor School** (brick, bell tower, portico, flagpole, road sign) and East Cottage became a **Log Cabin** (log walls, porch, chimney, a fenced front yard full of flowers and a stone walkway). Both now have their doors on the wall facing Main Street and proper roofs.
- [x] **Log Cabin interior:** the cabin is now hollow with an open door, see-through front windows, a plank floor, beamed ceiling and pendant lights. Inside: a software developer's desk with four monitors showing code (Luau, TypeScript, a terminal and a file explorer), a gaming PC, a desk chair and a rubber duck; a bookshelf with about 100 books and an armchair; a lit sneaker wall with 16 pairs of sneakers and Nike shoe boxes; and Pearl Jam and Beyoncé posters. Monitor text uses RichText, so any `<` in the code must be written as `&lt;`.
- [x] East House became a **Modern House**: white cantilevered upper floor, flat roofs, wood slats, charcoal garage, and a glass-fronted living room with three Metallica posters, a black leather couch, an electric guitar and an amp. A workbench along the north wall holds a welding helmet, a MIG welding torch cabled to a welder, a gas cylinder, a propane blowtorch, an angle grinder and a pegboard of hand tools, next to a red tool chest. A black sports car is parked in the driveway. The front glass uses transparent SmoothPlastic, not the Glass material, because Glass hides SurfaceGui text behind it.
- [x] **Modern House is walk-in:** the front door now stands open (swung inward against the south wall), so players can walk into the living room and around the couch, posters and workbench. The upper floor and garage are still solid.
- [x] South West House became the **Cassmoor Police Station**: a two-storey blue and grey station facing Main Street with a lit glass entrance, a canopy, blue lamps, a CASSMOOR POLICE STATION sign, a rooftop antenna, a flagpole, and a parking lot with a black-and-white police car.
- [x] **Police Station is walk-in:** the ground floor is hollow, with an open doorway (the sliding doors are pushed aside) and see-through windows. Inside: waiting benches, a front desk with dispatch monitors, two officer desks (one with a box of donuts), filing cabinets, a water cooler, a WANTED board (Evil Santa, a red-eyed reindeer and a missing cat), a holding cell with an open door, and a small blue-and-white Christmas tree. The upper floor is still solid.
- [x] **Main House is walk-in:** the front door swings open into the ground floor (the back of the house next to the tower and west wing stays solid). Inside: a fireplace with a fire and stockings for Logan, Declan, Mom and EJ, a sofa, armchair and coffee table, a decorated Christmas tree with presents, a dining table with six chairs and a candelabra, a bookshelf, a grandfather clock, and the old writing desk with a dusty outline where the black book used to lie. The front windows and two new side windows are see-through.
- [x] **NY Pizzeria is walk-in:** steps up from the patio and an open front door lead into a dining room with a red-and-white checkered floor, brick lower walls, four tables with checked tablecloths and stools, a counter with a register and a pizza display, a menu board, pendant lights and a brick pizza oven with glowing embers (a candle sits inside the oven).
- [x] **CassMoor School is walk-in:** the double front doors stand open into an entrance vestibule and a hallway with blue lockers, a trophy case, a bulletin board, a small Christmas tree and a "Welcome, Cassmoor Cougars!" banner. To the south is a classroom with nine student desks facing a chalkboard ("Merry Christmas! Winter break starts Friday"), a teacher's desk with an apple, alphabet strips, cubbies and a paper chain (the pillow sits on one of the desks). To the north is an art room with four group tables, paint pots, an easel and holiday cards on a string. The ground-floor front windows and four new side windows are see-through. The upper floor is still solid.
- [x] **Cassmoor Woods and pond** just west of the Town Square: about 130 snowy pine trees, a snowy trail from Main Street with a sign, and a terrain pond with a dock, a lantern and a red canoe tied to the dock (a candle sits in the canoe). The ground part and the Baseplate were split around the pond so the water shows (`Cassmoor_Ground_West`/`_East`/`_Pond_North`/`_Pond_South`, `Baseplate_*`).
- [x] **Snowy countryside hills:** replaced the six grey placeholder boxes at the map edges (`South_Ridge_West`/`_East`, `North_Ridge_West`/`_East`, `East_Hill`, `West_Hill`) with smooth snow terrain hills and about 140 pine trees (`Greybox.Countryside_Hills`). The hills stay inside the invisible boundary walls, and the west hill starts just past the end of the Market Crossroad so the road isn't covered.
- [x] **Frostbite Hollow** (`Greybox.Lair_Forest`, the folder keeps its old name because scripts look it up), south of town past the end of Main Street:
  - The map first reached z 3300: new ground (`Cassmoor_Ground_Far_South`), the south boundary moved to the end and made 400 tall, and side walls added for z 1024–3300 (`Boundary_West_South`/`_East_South`). The old side walls stopped at z 1024, so that strip had open edges.
  - **Frostbite Pass and the move south** (this round): the whole Hollow (terrain copied slice by slice with `Terrain:CopyRegion`/`PasteRegion`, `Lair_Forest`, the Frostbite Hollow footbridge and portal) moved 560 studs south, and the lair and its mountain (`Evil_Lair`) 560 south and 96 up. The Hollow's ground now climbs from y 40 just inside the archway to y 96 at the lair (smoothly, by shifting each terrain column up with `ReadVoxels`/`WriteVoxels`; the creek water climbs in 4-stud steps), and everything in it was lifted with the ground. The map reaches z 3870: the south boundary is at z 3860 and the side walls run to z 3866. Main Street now ends at z 1352 and the town spawn pad is at z 1320.
  - **Frostbite Pass road** (`Roads.Frostbite_Pass`: `Asphalt` slabs with round `Asphalt_Joint`s, `Markings` with edge lines and centre dashes, `Guardrails`, `Pass_Sign`): from the end of Main Street the road curves right through the brick wall's gate, then winds about 1,360 studs through snowy mountains (generated terrain between z 1440 and the iron fence, snow with rock on the steep faces) to the gravel clearing in front of the archway, climbing slowly from y 0 just past the wall to y 40 at the clearing (never steeper than about 4%). The mountains are cut and filled so the road has a flat bed, and wooden guardrails with steel rails line the few places where the ground drops away beside it. A FROSTBITE PASS sign stands just past the gate.
  - A large round gravel clearing at the top of Frostbite Pass with boulders and a rusty gate swung open at the trailhead. A massive wrought-iron archway stands over the start of the dirt path (`Lair_Forest.Frostbite_Hollow_Archway`): two carved stone pillars (plinths, sunken carved panels with diamonds, bands and capitals) topped with iron lanterns that glow amber, a double iron arch with rings and spear-tipped pickets, scrolled iron panels and corner brackets, a fringe of iron pickets, big iron letters spelling FROSTBITE HOLLOW between the rails, four perched ravens with red eyes (on the crown, the arch and both pillars) and flat iron silhouettes of flying ravens in and above the arch. It replaced the earlier wooden sign.
  - A very long, winding dirt path (about 1,800 studs, roughly two minutes of walking) from the clearing, between the two south snowy hills, to the mountain.
  - A thick forest of about 2,000 trees around the path, the same kind of tree all the way through: 1,978 Burmis trees (the pines that used to stand near the entrance were replaced too) plus 46 tangled trunks, and 51 more Burmis trees on the south ridges at the forest's edge (`Trees.Ridge_Trees`, they replaced the ridge pines). Burmis trees are old, dead limber pines that twist and lean hard to one side, with gnarled limbs and broken stubs. They are dark (near-black bark), partly rotting (rot-brown sections with moss and bracket fungus) and have a few brown, almost-dead leaves clinging to their twig ends, with snow along their limbs and fringes of icicles dripping from their branches (about 18,000 `Icicle` parts, longest in the middle of each fringe). They were generated from the old trees' positions with a seed per tree. The trees the owls sit on stand up straighter and are tall enough to reach their perches.
  - 46 clumps of **tangled trunks** (`Trees.Tangled`): three or four twisted trunks spiralling round each other out of one root, with roots spreading into the snow and gnarled limbs at the top.
  - **Rotting wood** (`Lair_Forest.Rotting_Wood`): 150 fallen, half-sunk rotting logs (some snapped in two, with hollow ends, splinters, moss, peeling rot and bracket fungus), 80 rotting stumps with jagged broken tops and 100 scatters of broken branches, all kept off the path.
  - **Iron fence** (`Lair_Forest.Iron_Wall`): a 28-stud wrought-iron fence round the whole Hollow, starting at both archway pillars and running along the archway's line, then up both sides at x ±246 and across the back at z 3856, following the ground as it climbs. Spear-tipped bars every 2 studs, double rails top and bottom, round scroll medallions between the top rails and posts with collars, ball finials and spikes every ~16 studs; next to the archway the bar tops sweep up from the pillar height. Where the creek passes under, the bars stop 10 studs above the water so a canoe can paddle through. Invisible `Collision` sheets run along it (across the creek too), since a character can squeeze between the bars; the canoe's collision group passes through them, swimmers don't.
  - **Brick wall** (`Greybox.Hollow_Brick_Wall`): a 32-stud red-brick wall right across town at z 1435, so the pass and the Hollow can't be seen from the houses. Cobblestone plinth, stone string course, a dark soldier band, dentils and a stone coping with snow; framed dark-brick panels with round stone medallions on both faces; brick pilasters with stone caps and ball finials; and two big gate pillars with carved panels, lit lanterns and a Christmas wreath on each face (green leaves, red berries, gold baubles and a red bow) on either side of the Frostbite Pass road at x -47.7. Over the creek gorge it stands on a stone lintel (`Creek_Arch`) with open water under it for canoes and an invisible `Swimmer_Block` sheet that stops swimmers.
  - On the map the fence is drawn as a dark line (new `fence` shape kind) once Frostbite Hollow is discovered; Frostbite Pass is a new place (snowy `mountains` shape kind, the brick wall as a building line, and the pass road filling in as you drive it).
  - **Dead leaves** on the path (`Lair_Forest.Path_Leaves`): about 490 drifts of brown, orange and red leaves (tagged `LeafPatch`, with a `Radius` attribute) all along the path through the hollow. They crunch under every footstep (`LeafCrunch` LocalScript, for you and anyone near you). Trees are thickest near the path; far trees (`_Far`) use a simpler model to save parts. Only the trunk base collides.
  - **Trees sway in the wind** (`TreeSway` LocalScript, trees tagged `SwayTree` and streamed `Atomic`, with `Base`, `Height` and `Kind` attributes): each part leans more the higher up it is and the wind gusts slowly. Tangled trunks are stiffer. Every 6–14 seconds (more often in gusts) a tree near you creaks and groans: slowed-down wood strain and creak sounds with an echo. Only trees within 110 studs of the camera move, each updated every other frame with `BulkMoveTo`. `Perch_Branch` and `Perch_Snow` parts don't move, so the owls stay on them.
  - Eleven rickety wooden warning signs along the path, from "TRAIL CLOSED" to "TOO LATE": crooked posts, uneven weathered planks with gaps, rusty nails, a broken corner, a brace and white hand-painted letters, each leaning a little.
  - `RitualAtmosphere` now also darkens the forest: the sky fades to a cold, foggy dusk from the archway (z 2125), fully dark from z 2460 to the lair.
  - **Fog and damp, cold air** (`HollowAir` LocalScript): from the archway (z 2125, full from z 2260) to the lair door, pale banks of fog roll low along the ground, fine damp droplets drift down through the air, and every player in the hollow breathes out puffs of frosty breath.
  - Fourteen creepy owls with glowing yellow eyes (`Lair_Forest.Owls`, tag `CreepyOwl`) sit on branches beside the path in the creepy part of the forest. Each owl's tree has a `Perch_Branch` under its feet. They turn their heads to watch players who come within 70 studs. Only the six owls with the `Skittish` attribute fly away, when a player (or a hunting giant) comes within 22 studs (`OwlSystem` decides, `CreepyOwls` LocalScript plays the flight with wing flaps); the other eight stay and keep staring. Flown owls come back to their branch a minute later, once nobody is near.
  - **Seen from far away** (`Lair_Forest.Hollow_Gloom`, streamed `Persistent` so it shows from anywhere on the map): a low, heavy deck of about 150 dark storm clouds hangs over the whole hollow, set a little south-west of the trees so their shadow falls on the forest in the afternoon sun; dark misty haze (`Gloom_Mist` particle volumes) drifts behind the first trees, along both sides and through the middle; and thick, pale fog banks cling round the middle of the mountain (y 100–195, `Mountain_Fog`).
  - About 700 wind-blown snow drifts (terrain) between the trees in Frostbite Hollow. They taper off before the dirt path, so they bank up along its edges without covering it, and stay clear of the warning signs and the door.
  - Six evil ghost deer in the whole forest, shared by all players (`GhostDeerHerd` module decides where they go; `GhostDeer` LocalScript draws them from the template `ReplicatedStorage.Assets.Ghost_Deer`): see-through, glowing deer with red eyes and long jagged antlers that wander through the creepy forest from just inside the archway (z 2160) to the mountain, walking straight through tree trunks. Only one deer can be near (90 studs) a player at a time: deer won't wander towards a player who already has one close, and any extra one screams and fades away. Every 16–32 seconds, if no deer is near you, one fades in beside the path ahead of you and crosses it with a ghostly moan. Get close and a deer stops and stares; get too close and it screams and fades away, then reappears far from everyone. Deer always scream when they fade away.
  - Creepy forest sounds (`CreepySounds` LocalScript): as soon as you pass under the archway (full from z 2260), cold wind and a ghostly whine fade in. Every so often a branch snaps close by, or wolves howl, a coyote calls or something growls out in the trees.
- [x] **Santa and Rudolph's lair** (`Greybox.Evil_Lair`): a tall snowy terrain mountain (its peak about 380 studs up, with the lair floor at y 97) with a slate cliff face. In the cliff is a tall wooden double door between stone pillars and torches, covered in warnings (KEEP OUT, TURN BACK, DANGER, NO ENTRY, WARNING: DO NOT OPEN, BEWARE OF THE REINDEER, NO ONE RETURNS). Hold **E** to swing it open (`LairDoor` module, tag `LairDoor`); the door creaks as it swings and bangs shut when closed. While Santa and Rudolph are hunting, the door bursts open and stays locked open (`LairDoor.SetLocked`), so nobody can shut them in; it unlocks once they're both home. Inside, a torch-lit tunnel leads to a cavern carved out of the mountain: giant evil Santa on a spiked throne with glowing red eyes and a sharpened candy cane, giant evil Rudolph with a glowing red nose, antlers and a spiked collar, a red carpet between braziers, fire pits, a cage of stolen presents, a sack of toys, the Naughty List (Logan and Declan are on it), a bench of broken toys, a bubbling green cauldron, coal heaps, NAUGHTY banners, hanging chains and icicles. Inside the lair an evil drone and threatening pulses play, and Rudolph growls now and then. At the end of the tunnel Santa booms "Who goes there?" (text-to-speech, pitched down with a cave echo, with a speech bubble), then laughs and says "You should not have come here." He speaks again if you leave and come back after 30 seconds.
  - **Santa and Rudolph hunt you** (`LairGiants` module, models tagged `LairGiant`): walk halfway into the cavern and they wake with a roar in a burst of red smoke, shrink to about 23 studs tall so they fit through the 26-stud door, and chase the nearest player (Santa 22 studs/s, Rudolph 24; players run at 16, snowmobiles go 48). They follow you through the tunnel and along the winding path, and cut straight at you when you're close. **On foot they always catch you; the only escape is a snowmobile.** They can never catch a player sitting on a snowmobile (a seat inside a model tagged `Snowmobile`), but they catch you as soon as you get off. They chase you through the creepy forest but stop about a third of the way back along the path (z 2610). If they catch you, the screen fades to black ("Santa caught you!") and you respawn. When they lose you they walk home and grow back onto their spots. `GiantChase` plays their roars, ground-shaking stomps, Rudolph's slow jingling collar bell, and Santa's lines ("Get them, Rudolph!", "Come back here!", "You cannot hide from me!", "I see you...", "Naughty!"). Santa's throne was moved out of his model (`Lair_Interior.Santa_Throne`) so it stays behind.
- [x] **4-way stop** where Main Street meets the Market Crossroad (Town Square): four STOP signs with ALL WAY plaques and green street-name signs on top (MAIN ST and MARKET CROSSROAD), stop lines and STOP painted on each approach. Edge lines and centre dashes no longer run through the intersection, and the disabled Town Square spawn pad was moved off the road onto the square.
- [x] **Creepy Christmas dolls** in the lair (`Evil_Lair.Lair_Interior.Creepy_Dolls`, 12 models tagged `CreepyDoll`, streamed `Atomic`): cracked porcelain dolls with stitched mouths, hats and glowing red eyes sit on the two thrones, the benches, the walls, in the cages, on the toy sack, by the cauldron, by the Naughty List and in the tunnel. The `CreepyDolls` LocalScript turns their heads to watch you, but only while they're off screen (within 50 studs), so they're looking at you when you turn back; their eyes glow brighter when you're close. Inside the lair a slow, warped music box plays and every 16–34 seconds a doll you can't see giggles (both with a cave echo).
- [x] **East side of town and a bigger map:** the east boundary moved out to x 840 (with caps at z ±1024) and the ground there is snow terrain. At the east end of the Market Crossroad the road splits at a fork (`Greybox.Roads.East_Roads`): the left road goes to the Public Works facility and the right road to the Town Park. The roads have gravel shoulders, faded edges, centre dashes and snowbanks along both sides.
- [x] **Cassmoor Public Works Facility** (`Greybox.Public_Works`): a large snowy parking lot with stalls and a brick-and-metal building (220 × 90 studs, 28 tall) with a CASSMOOR PUBLIC WORKS sign, three roll-up bay doors, a canopy, roof snow and icicles. Offices: a lobby with a reception counter, waiting chairs, a notice board, a clock and a plant; the director's office; dispatch with a radio console and a snow route map; a break room; and a records room. Garage: two snow plows, three snowmobiles, a workbench and pegboard, a tool chest, tires, a spare blade, tire chains, barrels, snow blowers, a shovel rack, salt spreaders, pallets of salt bags and a terrain salt pile in a salt bay. Trees (`Greybox.East_Trees`) surround the facility and the park.
- [x] **Snow plows** (`PlowSystem` module, models tagged `SnowPlow` with a `Bay` attribute): every 70–160 seconds a plow's bay door rolls up and it drives out with flashing amber beacons, a diesel engine and snow spraying off its blade. Plow 1 plows Main Street north and back; plow 2 plows Main Street south, the Market Crossroad west and the park road. They keep to the right lane, do three-point turns at the ends, drive at 22 studs/s on the road (slower in the yard and lot), honk at players ahead of them and knock anyone they hit aside (25 damage). Asphalt marked `PlowRoad` gets a layer of road snow (`Workspace.Road_Snow`) that the plows clear and that slowly grows back. The plows are streamed `Persistent`.
- [x] **Snowmobiles** (`Vehicles` module and `VehicleDriver` LocalScript, models tagged `Snowmobile`): hold **E** to ride one of the three snowmobiles in the garage. They go 48 studs/s (three times running speed), hover over the snow, lean with the ground, spray snow and have a headlight and engine sound. The rider's client drives it (network ownership). Snowmobiles left alone for 150 seconds, or that fall off the map, go back to their spots.
- [x] **Bicycle** at the Main House (`Houses.Main_House.Bicycle`, tagged `Bicycle`, ridden through the same `Vehicles` module and `VehicleDriver` script): a red bicycle with spoked wheels, a bell and a red bow leans against the porch beside the steps. Hold **E** to ride it at 21 studs/s, a little faster than running (16) but slower than Santa (22) and Rudolph (24), so it's no escape from them. It leans into turns, rings its bell when you get on and you hear the pedals while it's moving. A parked bicycle is held still: where you got off, standing upright, or leaning on the porch again when it's back home (after 150 seconds alone).
- [x] **Canoe** on the woods pond (`Cassmoor_Woods.Canoe`, tagged `Canoe`, through the same `Vehicles` module and `VehicleDriver` script; its mooring rope was removed and its benches renamed `Bench` so the VehicleSeat is the only `Seat`): hold **E** to get in and paddle at 14 studs/s anywhere the creek goes. It floats on the terrain water and rocks gently. Every frame the driver looks down at the terrain ahead of the bow (or the stern when backing up) and stops if it isn't water, so it can't paddle onto land. It goes under the brick wall's creek arch and the iron fence, and up the creek's little 4-stud steps through Frostbite Pass and Frostbite Hollow. Within 18 studs of a waterfall in `CreekLines.waterfalls` it looks for water from above the top of the falls, so it drops down the pond and park waterfalls (landing softly on the water) and climbs back up them. The canoe and its paddler are in the `Canoe` collision group, which doesn't collide with `Default` or itself, so it slides under the bridges and past rocks. When you jump out you're put on the nearest dry ground within 32 studs (up out of the gorge) and your collisions go back to `Default`. A parked canoe is anchored where you left it and goes back to the dock after 150 seconds alone. The paddling sound is "Water Wading Walking Through Shallow Pool 2 (SFX)" (Pro Sound Effects). The two Main Street bridge decks were thinned so their undersides are at y -0.6, leaving room to paddle under them, and the tunnel footbridge was rebuilt as an arch (8 steps up each side to a grate at y -15) so the canoe fits underneath.
- [x] **Portal** (`Greybox.Portals`, models tagged `Portal` with `PortalId`/`LinksTo` attributes, streamed `Persistent`; `PortalTravel` LocalScript): an icy stone ring with glowing runes, icicles, a shimmering surface, sparkles and cold mist on a round stone dais, with a sign. One (`Portal_Farm`, `PortalId` "Farm") stands in the farm barn's hayloft beside the stacked hay ("To Frostbite Hollow"; it was first in the Main House backyard, then the pole barn, and was scaled to 0.65 to fit under the loft roof at (690, 11.6, -775), facing along the loft), the other in the gravel clearing in front of Frostbite Hollow ("To Maple Hollow Farm"). Walk through one and the screen flashes icy white with a whoosh, and you come out in front of the other (facing back along the loft, or facing the archway). Each portal hums when you're near. You can't go through while riding a vehicle.
- [x] **Cassmoor Town Park** (`Greybox.Town_Park`): a park lot with a CASSMOOR TOWN PARK sign, footpaths, benches and lamps, a picnic shelter, and a terrain creek running through the park under an arched footbridge, with rocks and a plaque about the crayfish. Sixteen crayfish (`Crayfish` LocalScript, following the `Creek_Path` points) crawl along the creek bed and dart backwards to hide when a player moving faster than 3 studs/s comes within 9 studs; the creek babbles as you walk along it. Players standing still don't scare them, and the curious ones creep up to within a few studs. Press **E** on one (within 8 studs) to catch it: moving makes it get away and even standing still it slips away 30% of the time. The server (`CrayfishCatch`, `Remotes.Crayfish`) checks you're at the creek and gives you a `Crayfish` Tool, held up in your hand (one at a time). Click to make it snap its claws, or click within 12 studs of the creek to let it go: it splashes back in and swims off. Press **Backspace** to drop it (Roblox's own tool drop), **B** on a controller, or the round **Drop** button that appears above the jump button on a phone or tablet. The controller and touch buttons are a `DropCrayfish` InputAction (Input Action System) in a `CrayfishContext` that is only enabled while the crayfish is in your hand, and they ask the server to drop it (`Remotes.Crayfish`, "Drop"). A hint at the bottom of the screen shows the button for the player's `PreferredInput`. Dropped by the creek it goes back in the water the same way; anywhere else it sits on the ground with a **Pick up** prompt (E) that anyone can use, and scurries off and disappears after 90 seconds. A new crayfish takes a caught one's place after 45 seconds. A snow-covered baseball field has bases, a mound, home plate, a backstop, an outfield fence with foul poles, dugouts, bleachers, a scoreboard, four light towers and a snowman.
- [x] **Cassmoor Creek** (terrain plus `Greybox.Creek`; `CreekLines` module, `CreekSounds` LocalScript). The grey ground slabs (`Cassmoor_Ground_*`) and the `Baseplate_*` parts were replaced with snow terrain with its top at y 0. Columns with water in them were left alone, so the pond and the moat kept their shape. The creek is carved into that snow: a 16-stud mud bed with water up to y -4 (the same level as the pond and the moat), smooth snow banks out to 16 studs from the centre and rocks along the banks. Its centre lines are kept in `CreekLines`.
  - **West branch:** from the moat, under the north end of Main Street (stone bridge `Bridge_North_Main_Street`), along the west side of the Main House backyard and into the woods pond. It was moved west to make room for the backyard, and the west boundary moved out to x -320 with two caps closing the gaps (and then out to x -492 round the pine forest).
  - **East branch:** from the moat through the middle of the cow pasture (with five muddy drinking ramps down its banks and the `Farm_Bridge` on the farm lane), behind the Modern House (footbridge) and under Main Street (`Bridge_Main_Street`). It joins the west branch just before the pond.
  - **Tunnel:** from the pond, a stone weir and waterfall drop into a 24-stud-deep ravine. A 108-stud tunnel (`Creek_Tunnel`) runs diagonally under the 4-way stop, with water at y -20, walkways on both sides, concrete ribs, caged lamps and an arched footbridge across the middle. Stone stairs lead down from landings at ground level at both ends, and railings run along the ravine edges. The road parts sit on the tunnel roof unchanged. The water flows one way: moat, pond, waterfall, tunnel, and out of the south end (the old south weir and waterfall were removed) into the gorge. The pond's inflow and outlet were extended so the creek meets the pond with no gaps.
  - **South gorge:** the water stays at y -20 in a deep rocky gorge behind the Log Cabin (footbridge) to the brick wall, then climbs in steps of up to 4 studs through Frostbite Pass (y 20 at the iron fence) and Frostbite Hollow (rickety footbridge), ending in a dark pool in front of the lair at y 72. Points on that part of `CreekLines.South` carry the water's height as a third number. 87 more trees and logs were removed from its path. `CreekLines.GORGE_WATER_Y` replaces `TUNNEL_WATER_Y`.
  - **Park branch:** the Town Park creek runs west and pours into the gorge over a waterfall (`Park_Waterfall`).
  - About 75 Burmis trees, 28 pines, 25 rotting logs, stumps and branches, two dead trees by the moat, a tangled trunk and a shore rock were removed from the creek's path.
  - `CreekSounds` plays the creek's babbling from the closest point on the creek, and a waterfall loop at the pond waterfall and the park waterfall.
- [x] **Main House upstairs** (`Houses.Main_House.Upstairs`): a second storey with slate walls, windows and a roof. Twelve stairs with a handrail run up the south wall of the ground floor to a stairwell with a railing (the ground-floor ceiling and crown moulding were split around it, and `Upper_Floor_Blockout` was removed). Off the hallway (runner, lights, table, LOGAN and DECLAN door signs): Logan's room (blue: bed, name plaque, nightstand and lamp, desk with laptop, a corded landline phone and chair, bookshelf, rug, toy chest, a TO THE STARS poster, a giant blue bean bag with a Seat, a closet with bifold doors, hanging shirts, shoe boxes and four pairs of sneakers, and a glass terrarium on a stand with a heat lamp, water dish, hide rock and branch for his corn snake), a bathroom (sage-green plaster walls, brown tile floor, off-white tub with water and curtain, toilet, a wood vanity with a granite top, mirror, towels) and Declan's room (green: bed, name plaque, nightstand, dresser, a desk with drawers, a lamp, books, a notebook, a pencil cup and a toy dinosaur, a desk chair, beanbag, rug, a BIG CITY GREENS poster with a city skyline and a farm field, a mounted white-tailed deer head and a singing bass, and a basketball). The brick chimney was shortened so it no longer pokes into Declan's room.
  - The main gable roof (`Roof_Left`, `Roof_Right`, the snow eaves) was raised 9 studs so it sits on top of the upstairs instead of cutting through Declan's room and the hallway; the chimney was raised with it, and slate `Gable_End` wedges and a `Front_Fascia` close the space under the roof.
  - The upstairs was too bright: the ground floor's chandelier and ceiling globes had shadows off, so their light came straight up through the floor. Every light in `Interior` and `Upstairs` now casts shadows, and the upstairs ceiling lights and lamps are dimmer and no longer neon.
  - **Pet snake** (`Logans_Room.Snake_Terrarium.Corn_Snake`, tagged `PetSnake`, streamed `Atomic`): an orange and red corn snake built from `Seg_N` cylinders and `Joint_N` balls. `HomeLife` sways the front of its body gently and flicks its forked tongue every 2 to 5 seconds.
  - **Singing bass** (`Declans_Room.Singing_Fish`, tagged `SingingFish`, streamed `Atomic`): a fish on a wooden plaque with a SINGING BASS plate and a red button with a `SingPrompt` (E). The server (`SingingFish`) writes `SongStart` when it's pressed (not while it's already singing); `HomeLife` plays a happy whistling song (`SongLength` 12.3 s) from the fish for everyone nearby, from the right point if you arrive mid-song, flaps the `Tail`, turns the `Fish_*` parts out from the plaque and opens and shuts the `Jaw`, around the `HeadHinge`, `JawHinge` and `TailHinge` attachments in the plaque.
- [x] **Main House backyard** (`Houses.Main_House.Backyard`): the lawn was extended west. A gravel driveway with a mailbox runs from Main Street to a pole barn (`Pole_Barn`: red metal siding, a snowy roof, a cupola with a weathervane, white sliding doors with X braces slid open, a side door and windows, shop lights, a workbench and pegboard, shelves, hay bales and a ride-on mower). A stone fire pit with a fire, sparks and a firewood stack (its `Flames` are tagged `FireCrackle`, so `HomeLife` plays a crackling fire within 45 studs) has five Adirondack chairs around it (red, blue, green, yellow and white, each with a Seat). The above-ground pool has blue walls, a white top rail and an A-frame ladder; its water is terrain water with a round surface sheet on top. It's closed for winter under a navy `Pool_Cover` with tie-downs, a layer of snow and snow drifts, and its beach ball and pool noodle are put away in the pole barn. The sticks that had spilled onto the lawn from the forest were removed (only sticks in the forest or near the creek are left). The footbridge behind the Main House was removed, since the creek now runs beyond the backyard.
- [x] **Pine forest** (`Greybox.Pine_Forest`; `ForestLife` LocalScript): a dense forest of 558 pines on the far side of the creek behind the Main House backyard (x -488 to -150, z -1014 to -594), with three small clearings. The pines are copies of the `East_Trees` pine at 1.1 to 2.4 times the size, with their lowest tier of branches removed so the trunks stand bare under the canopy; only the trunks are solid. The forest floor terrain was painted with bare ground, mud and leafy-grass moss, leaving snow near the edges, and covered with about 650 sticks (some forked), 220 pine cones, about 1,800 moss clumps (also round the bases of some trees), 28 mossy fallen logs with bracket fungus and 34 mossy boulders. The west boundary was moved out to x -492 round the forest (`Boundary_Forest_West`, `Boundary_Forest_South`, a wider north cap).
  - **Animals** (`Pine_Forest.Animals`, Models tagged `ForestAnimal`, streamed `Atomic`): a white-tailed buck and two does, a red fox, a raccoon, three wild turkeys, two cottontail rabbits and three gray squirrels. Each has `Kind`, `Home`, `Roam`, `Gait`, `Speed`, `FleeSpeed`, `FleeRadius`, `Idle`, `NeckHinge` and `TailHinge` attributes. On each client they walk or hop to random spots near home (going round trunks, logs and rocks, never across the creek), graze, peck, sniff, nibble or sit up, and run from any player inside their `FleeRadius`; a running deer raises its white tail.
  - **Bugs**, made by `ForestLife` only while the camera is in the forest: beetles and ladybugs crawling around you, ants marching along nearby fallen logs, seven clouds of gnats and five mourning cloak butterflies. Birds chirp while you're in the forest.
- [x] **Main House main bedroom, patio and a bigger Logan's room** (`Upstairs.Main_Bedroom`, `Upstairs.Shell.Main_Bedroom_Shell`, `Main_House.Patio`): a 2-storey wing was added on the south side. Upstairs is Mom and Dad's room, through a new doorway where the hallway's south window was (the other south window was filled in): a king bed with a headboard, nightstands with lamps, a bench, a dresser with a mirror, a wardrobe, an armchair, side table and plant by the east window, a picture over the bed and two ceiling lights (all with shadows on). Below it is a covered patio with columns, pavers, a table with four chairs (Seats) and a porch light. The roofs and snow eaves were lengthened and the south `Gable_End` wedges moved out over the wing. Logan's room was pushed 4 studs west into `Rear_Blockout` (split around it; `Wall_Back` and the lining split), with a new floor, ceiling and blue linings, so there's room to walk past the bean bag; the bean bag, bookshelf and ceiling light moved with it.
- [x] **Logan's gamer room** (`Logans_Room.Gaming_Setup`, `Logans_Room.LED_Strip`): the old desk, laptop, desk lamp and chair were replaced with a black gaming desk with neon blue edges along the east wall; three monitors (the middle one showing a NIGHTMARE IN CASSMOOR title screen with PRESS START, the side ones a chat window and a stats screen) with neon blue backlight panels, SurfaceLights and a point light washing the wall; a black keyboard with neon keys shading cyan to blue to purple; a gaming mouse and an LED desk mat; headphones on a stand with glowing ear cup rings and a mic; a white and black game console with a blue light strip and a controller; a stack of six games (made-up titles) with *Nightmare in Cassmoor* on top (cover with a moon, glowing red eyes and "Christmas will never be the same."); a gaming PC under the desk with glowing fans; a black and blue gamer chair with a Seat; a neon blue "Logan" sign in a neon tube frame over the monitors; and a blue LED strip round the ceiling. The landline phone moved 0.55 studs south to the end of the desk. The closet doors still swing open flat against the wall past the desk.
- [x] **Campsite** (`Pine_Forest.Campsite`; `Campsite` ModuleScript, `Campsite` LocalScript, `Remotes.Camp`): `Footbridge_Pine_Forest` (a copy of the Log Cabin footbridge) crosses the creek behind the pole barn at z -800 to a clearing at (-340, -800) (trees, sticks and moss cleared; the raccoon's home moved). It has an orange A-frame `Tent` with two `Sleeping_Bag`s (tag `SleepingBag`, `SleepPrompt`), a `Campfire` (a copy of the backyard fire pit's ring, logs and flames), two `Sitting_Log`s, a firewood pile, a cooler and a backpack.
  - **Sitting:** Seats tagged `LogSeat` (two on each camp log and one or two on each of the forest's fallen logs) have `CanTouch` off, so bumping into them doesn't sit you; the server gives each a **Sit** prompt.
  - **Sleeping:** the server lays you face up on the bag (root anchored, `PlatformStand`), puts Zzz over your head and sets your `Sleeping` attribute; the client darkens the screen and shows "press Space / A / the jump button to wake up", and `JumpRequest` sends "Wake". Leaving or respawning wakes you too.
  - **Camp gear** (Models tagged `CampItem` with an `ItemName`): a lantern (on the cooler), a flashlight (its SpotLight turns on in your hand), a marshmallow stick, a canteen and two water buckets (one at the campfire, one at the backyard fire pit). **Pick up** gives you a Tool made from the model (its `Handle` is where you hold it; the model is built upright facing -Z, so `Grip` is the identity) and hides the original in `ServerStorage.CampItemsInUse`. It comes back when the tool is destroyed (its owner leaves) or has lain dropped on the ground for 120 seconds.
  - **Fires** (Models tagged `Campfire`: the backyard `Fire_Pit` and the `Campfire`): the `Lit` attribute turns the `Flames` fire, light and sparks on and off, and `HomeLife` only plays the crackle while it's lit. Clicking with a full bucket within 12 studs of a lit fire (or the **Put out** prompt while holding one) puts it out with steam and a hiss; **Light fire** (hold E) lights it again.
  - **Water bucket:** clicking with an empty bucket fills it if `Terrain:ReadVoxels` finds water within 7 studs of your feet (the creek, the pond, the pool); its `Full` attribute shows the `Water` inside. A full bucket clicked away from a fire is poured out.
- [x] **Tree house** (`Pine_Forest.Tree_House`): at (-410, -660) near the north end of the forest, a giant trunk with roots and braces holds a railed deck at y 47.5, above the tallest pines (35). Two climbable `Ladder` TrussParts, braced back to the trunk, run up to the deck's north edge in a gap in the railing, so you climb straight up and step onto the deck (it first went up through a hole in the deck, where you hit your head on the boards). Walking off the edge of a deck doesn't grab a ladder in Roblox, so `Ladder_Top_Zone` (an invisible part tagged `LadderTop` at the top, facing out, with a `HangAt` attribute) marks it: when you walk out over it toward the ladder, the `Campsite` LocalScript puts you on the far side of the ladder facing it, and walking on the same way climbs you down. A dirt trail (`Pine_Forest.Tree_House_Trail`: Ground-coloured `Path` parts on a smoothed curve, with edging stones) runs from the west end of the footbridge past the campsite to the foot of the ladder; the trees and floor clutter on it were cleared. A lookout cabin with windows, a green roof, a bench, a rug, a hanging lantern and a LOOKOUT sign sits on the south half. The `Telescope` (tag `Telescope`) on the deck has a **Look** prompt: the server streams in the area round its `ViewFrom` attribute (and keeps it streamed while you look), and the client takes the camera there, looking at `Target`, inside a round eyepiece with zoom buttons and an InputContext (`TelescopeContext`) for stopping, zooming and looking around. Frostbite Hollow is about 2,800 studs away, too far for Roblox to draw from the tree house, so the view is taken from a spot inside the hollow under the gloom clouds (`ViewFrom` (-20, 24, 1850)).
- [x] **Park playground** (`Greybox.Town_Park.Playground`; `Playground` module and `Playground` LocalScript; rides are Models tagged `PlaygroundRide` with a `RideType` attribute, streamed `Atomic`): a wood-chip playground with snow patches and a log edging, between the creek and the pines, reached by a new footpath from the footbridge path, with a PLAYGROUND sign, two benches and a lamp at the entrance. It has a play tower (ladder, steering wheel, gable roof) with a yellow slide, a swing set with three swings, a seesaw, a merry-go-round, a rocking reindeer (with a glowing red nose) and a rocking duck on springs, and a sandbox with a sand castle, bucket and spade. Press **E** to sit on a swing, a seesaw seat or a rocker (the server sits you down; jump to get off). Each client moves the rides itself around their `Pivot` attribute, and riders are welded to the seat so they move with it: swings build up to about 45° and squeak at each end, the seesaw tips toward whoever is on it and bobs with someone on each end, and the rockers rock with a boing when you get on. Press **E** near the merry-go-round to push it (each push adds speed up to a limit, and it slows down by itself); the push is stored in its `Angle0`/`Omega0`/`T0` attributes so every player sees it at the same angle (`PlaygroundMotion`), and standing on it carries you round. Walking onto the top of the slide sits you down and slides you along its `Slide_Path` points to the bottom with a whoosh. Every 2½ to 5½ minutes one empty swing starts swinging by itself for 14 seconds (`GhostUntil` attribute). Three trees were removed to make room for the playground and the new path.
- [x] **Live map** (`MapSystem` ModuleScript, `Map` LocalScript, `Remotes.Map`): a minimap in the top-right corner (north up, 0.45 pixels per stud) with you as a red arrow that turns with you, the name of the place you're in underneath, and a key hint. **M**, the View button on a gamepad, or tapping the minimap opens the full map: drag to move it, scroll or **+**/**-** to zoom (RB/LB and the left stick on a gamepad, in an `OpenMapContext` that sinks them while the map is open), **◎** (Y) to follow yourself again, **X** (B) or **M** to close. It shows "Places discovered: n of 42". The map only shows what you've found:
  - **Places** (20, listed in `MapSystem.PLACES` with a region, a label spot and shapes): Main House, NY Pizzeria, Cow Pasture, Maple Hollow Farm, the Farmhouse, Modern House, Cassmoor Woods, Town Square, Creek Tunnel (only counts when you're down in it, below y -6), CassMoor School, Log Cabin, Police Station, Frostbite Hollow, Santa's Lair, Public Works, Town Park, Pine Forest, Campsite, Tree House and the Ritual Site. Walk into a place's region and it's drawn (lots, fields, forest, water and building footprints, taken from the models with `from` paths or given as rectangles and circles) with its name, and "Discovered: ..." pops up with a short musical sting (APM "Wander Waltz (sting)", played through an `AudioDeviceOutput`; not for places already found when you join). Smaller places' names are hidden when the full map is zoomed far out.
  - **Roads, paths and the creek** (the road parts in `Roads`, the driveway gravel, the `Path` parts of the woods trail, tree house trail, park footpaths and Frostbite Hollow path, and the `CreekLines` lines) are split into pieces of up to 60 studs, each drawn once you've been within 80 studs of it.
  - The server builds all of this from the map at startup (the client can't, because with streaming it only has the parts near the player), sends it to each client once, checks every player's position every 0.4 s (using a 100-stud grid to find nearby pieces) and sends each new discovery. Discoveries are saved in the `MapDiscoveries` data store under `User_<UserId>` (merged with `UpdateAsync`, every 2 minutes, when you leave and when the server shuts down), so your map is still there next time. In Studio this needs **Studio access to API services**; without it the map still works but starts empty each time.
- [x] **Fluffy white cat** by the Modern House front door: a white, slightly larger copy of the orange cat with blue eyes, a chest ruff and a bushy tail (fluff welded to the tail so it follows the wag).
- Animals are found by attribute, so more can be added in Studio without code changes: `AnimalInteractionReady = true` for cows and bulls (a name starting with "Bull" makes it a bull), `PetKind = "Dog"` or `"Cat"` for pets. Pet models need their pivot at their feet.

- [x] **Bigger cow pasture and Maple Hollow Farm** (`Greybox.CowPasture`, `Greybox.Farm`): the pasture (`Winter_Pasture_Field`, 320 × 350 at (440, -815)) was moved well back from the road and made much bigger, with a new `Pasture_Fence`, a double `Pasture_Gate` on the south side by the road and a cattle gate on the east side. The east branch of the creek was rerouted through the middle of it (the old channel was filled in) with five Mud terrain ramps down the banks. `Round_Bales` sit in three ring feeders and around the field. A gravel `Farm_Lane` crosses the creek on `Farm_Bridge` to the farm, with a "MAPLE HOLLOW FARM" sign, and a fenced cattle lane runs from the east gate into the barn.
  - **Barn** (`Farm.Barn`, x 640–700, z -786 to -742): red plank walls, a gambrel tin roof with snow, white trim and windows; a cattle doorway on the west, a people door on the east, big sliding doors on the south (start open) and loft doors. Inside: five stalls with hay troughs, straw and a `Cow_Spot` each, a water trough, hanging lamps, a hayloft with a railing and a ladder (`Ladder_Top_Zone` tagged `LadderTop`), and about 100 hay bales plus loose hay. Outside: the `Silo` (60 tall, beside the barn, with hoops, a dome, a caged ladder and a feed chute), a `Hay_Wagon` full of bales and bale stacks.
  - **Cows** (`CowSystem`, rewritten): each cow's legs, head and tail are posed with `BulkMoveTo` (legs step in diagonal pairs, the head dips to graze), following the ground and slopes. They wander, graze, eat at the ring feeders, walk down a ramp to drink at the creek (`DRINK_SPOTS`), and cows on the barn side of the creek walk the lane (`BARN_ROUTE`) into a free stall to eat, then back out. They keep to their own side of the creek and out of its channel except at the ramps. Mooing, tipping and the bull chase work as before. They only move while a player is near the pasture.
  - **Chicken coop** (`Barn.Chicken_Coop`): a wire pen with a door, a hen house with four nest boxes, a roost, a feeder, a waterer and an egg bench with a basket and a tally sign. Seven hens and a rooster (`Chickens`, tag `Chicken`, built from ellipsoid parts) are driven by the `Farm` module: they peck, walk, eat, drink, roost, cluck, and hens hop into a nest box, sit, cackle and lay an egg (brown or white, `BrownEggs` attribute, up to 3 per nest); the rooster crows. **Collect Eggs** (E) at a nest moves its eggs to the basket and counts them on the sign. Sounds use the Audio API.
  - **Farmhouse** (`Farm.Farmhouse`): an old-style white clapboard farmhouse with a red tin gable roof, stone foundation and brick chimney, on a terrain hill east of the farm (floor at y 24). It was first 36 × 28 and was rebuilt at 56 × 44 (x 737–793, z -692 to -648, ridge at y 51) so the rooms are bigger; the hilltop was widened to a flat 22 across x 725–805, z -712 to -638 (voxel surface = cell bottom + 2 + 4 × occupancy) and the pine on its east edge was lifted onto the new ground. A centre hall runs front to back between the parlor (front) and bedroom (back) on the west and the dining room (front) and kitchen (back) on the east, with wide openings from the hall and between dining and kitchen. Front porch with steps, two rockers and a path down; a back porch (`Back_Porch`) at the back door with a rocker, side table and coffee mug, a wash bench with a washtub and washboard, a firewood stack and a milk can. Inside: parlor (fireplace with fire, rocking chair, settee facing the fire, bookshelf, pump organ with stool), bedroom (iron bed, quilt, two nightstands with lamps, hope chest, washstand with bowl and pitcher, dresser, wardrobe), kitchen (cookstove, pump sink, jar shelf, icebox, hutch, work table with eggs, flour barrel, butter churn, wood box) dining room (table, six chairs, pie, china cabinet, sideboard with candlesticks) and hall (grandfather clock, coat rack, crank telephone, sconce, three portraits). Seats are `SitSeat`s tagged `LogSeat` with a `SeatLabel` attribute, so `Campsite` gives them a Sit prompt.
  - **Farmhouse bathroom:** the house was made bigger with a one-storey wing on the west gable (x 721–736.6, z -690 to -672, `Shell.Wing_*` and `Roof.Wing_*`) on a cobblestone foundation, under a red tin lean-to roof (6°) with snow. The bedroom's west window at z -681 became a doorway (`Doors.Bathroom_Door`, a copy of the bedroom door) and the window moved to the wing's west wall. `Interior.Bathroom`: a clawfoot tub with brass feet, water and bubbles (a `Tub_Seat` tagged `LogSeat`, SeatLabel "Bathtub"), a bath mat and stool, a pull-chain toilet with a high wooden tank, a pedestal sink with a mirror, shelf and two lit wall lamps, a towel rack, a linen cupboard and a braided rug. The farmhouse map region now starts at x 718.
  - **Rocking chairs** (the two front porch rockers, the back porch rocker and the parlor rocker, Models tagged `RockingChair`, streamed `Atomic`): while someone sits in one, `HomeLife` rolls it on its `Rocker` runners (7°, a 1.9-second swing, as if the runners curve with a 2.5-stud radius) using `BulkMoveTo`, and the sitter rocks with it. The swing follows `GetServerTimeNow`, so every client shows it in step, and it eases in and out over 1.2 seconds. Each end of the swing plays one of eight short "Rocking Chair, Squeaky Creaks" sounds.
  - **Wells** (`Wells` module; Models tagged `Well` in `Main_House.Backyard` at (-145, -840) and `Farmhouse` at (787, -705)): a cobblestone ring with a slate rim, a dark shaft with water, two posts, a shingled roof with snow, a crank with a rope drum, a rope and a wooden bucket. **Draw Water** (E) winds the bucket down into the well (the crank turns, the rope lengthens, a wood creak plays), it splashes in, then winds back up full (`Bucket_Water` shows) and empties after six seconds. The camp water bucket also fills beside a well.
  - Map places "Maple Hollow Farm" and "Farmhouse" were added, and the farm lane is drawn as gravel.
- [x] **Doors that open and close** (`Doors` module): a door is a Model tagged `Door`; each leaf is a child Model with a part named `Leaf` (width along its X) and either `OpenAngle` + `HingeSide` (swings round its edge) or `SlideOffset` (slides by a Vector3 in leaf space). Other parts in the leaf are welded to it. The door gets an invisible `Door_Prompt` part with an **Open/Close** prompt (E) and a sound (`Sound` attribute: Wood, Glass, Metal, Barn, Gate or Garage); `Label`, `StartOpen` and `PromptDistance` are optional. Doors: the Main House front door, the three upstairs hall doors, the main bedroom door and Logan's closet, the pizzeria, Log Cabin and its front gate, the Modern House front door and garage (lifts up, with the wreath on it), the school's front doors and two classroom doors, the police station's glass sliders and the holding cell, the Public Works office doors, the pole barn's sliding doors (start open) and side door, the tree house cabin door, the pasture gate, the farmhouse's front, back, parlor, bedroom and bathroom doors, and the barn's side door, loft doors, big sliding doors and the coop door. The Public Works bay doors (`PlowSystem`) and the lair door (`LairDoor`) keep their own scripts.
- [x] **Farmhouse pump organ plays Jingle Bells:** the parlor's `Pump_Organ` is tagged `PlayableMusic` with `Song` ("Jingle Bells Piano", rbxassetid://1839287761) and `SongLength` (28.1). `SingingFish` now handles both its `SingingFish` and `PlayableMusic` tags: pressing **Play** (E) on the `Keys` sets `SongStart`, and `HomeLife` plays the song from the keys for everyone within 50 studs, in time with `SongStart`. While it plays, the 14 `White_Key` parts and the `Black_Key`s dip in a made-up rhythm (noise per eighth note) and the `Pedal`s pump, then everything goes back to rest. The music rack has a JINGLE BELLS sheet.
- [x] **Town Square shops** (`Greybox.Town_Square_Shops`; `TownShops` ModuleScript, `TownShops` LocalScript, `Remotes.Shop`): five shops on the two corners of the 4-way stop without creek tunnel entrances (north-west: x < -42, z > 260; south-east: x > -4, z < 234). Each has a Shell, Doors (tagged `Door`, front and back), an Interior and Christmas_Decorations; signs use `SurfaceGui`s with `SizingMode = PixelsPerStud` and a fitted `TextSize`.
- [x] **Side streets** (`Greybox.Roads.Side_Streets`, `Greybox.Neighborhoods`): three named streets off Main Street, each with a STOP sign and street-name sign at Main Street, a stop line, centre dashes and a cul-de-sac. **Holly Berry Lane** (west, at z 470) is an S-curve lined with holly bushes and lantern lamp posts; **Cedar Bend Road** (west, at z 860) is a long sweeping bend with a split-rail fence and a stand of cedars inside the bend; **Juniper Court** (east, at z 1300) is short and winding with a lit tree, presents and a star on a centre island. Eleven small houses, outsides only (no opening doors or rooms), each different in shape, roof, material and colour (clapboard, brick, stone, log, plaster; gable, gambrel, saltbox, A-frame, shed and flat roofs), with driveways, mailboxes with house numbers, stepping-stone paths, wreaths, trees and their own Christmas lights (twinkling, chasing, blinking, icicle, or none). On the map as three places with their houses and cul-de-sacs, and the asphalt fills in as you pass.
  - **Grounds:** sidewalks only in front of the shops (x -192 to -46 along z 260–268; x 106–178 along z 226–234; a strip in front of the gas station store), a gas-station forecourt and side drive, and parking lots behind both rows (x -192 to -46, z 314–366, entered from Main Street at z 340; x 38–178, z 106–166, entered from Main Street by a driveway at z 128–146) with stall lines, wheel stops, lot lights and snow piles, and back walks to the back doors.
  - **Library** (centre x -70): brick with a marble-columned portico and pediment, double front doors; bookshelves with hanging section signs, a circulation desk (Bell), reading tables with banker's lamps and chairs, a globe (Globe: spins), four staff picks you can read (Read: Cassmoor history, winter birds, hot cocoa, and "Legends of Cassmoor", which hints at the candles, the lighter and the lure), a reading nook with a fireplace and armchairs, a kids' story corner with bean bags, a card catalogue and a notice board.
  - **Hardware store** (centre x -121): green metal with a striped awning and glass sliding doors; gondolas (paint, tools, plumbing, garden & snow), a register (Register), a key machine (KeyCutter: gives a House Key), a paint shaker (PaintShaker), a pegboard, a lumber rack, a winter corner with a snowblower and salt, and a Hammer, Wrench and Snow Shovel to take.
  - **Martial arts dojo** (centre x -170): plaster and timber with a tiled gable roof and shoji sliding doors; training mats, two punching bags and a training dummy (PunchBag: swings about `SwingFrom`), a gong (Gong), a board on cinder blocks (BoardBreak), a belt rack, shoe cubbies, a bench, a mirror wall, floor cushions and a water cooler (a cup of water to take).
  - **Gas & Go** (store x 52–92, z 170–196, facing the Market Crossroad): a canopy over two islands with four pumps (FuelPump: the `Readout` labels count up), a price sign, an air pump and an ice chest; inside, drink coolers with glass doors that open (tagged `Door`), snack aisles, slushie, cocoa and coffee machines, a donut case, candy canes and a register.
  - **Fresh Market** grocery (x 106–178, z 180–226): wood false front with a green-and-cream awning and glass sliding doors; crates of apples, green apples, oranges, lemons, bananas, pears, grapes, tomatoes, peppers, eggplants, carrots, broccoli, melons and lettuce on produce tables, a stepped misted greens wall (Mister: `Mist` particle emitters), three aisles of healthy food (whole grains, oats, beans and lentils, nuts and seeds, tea and spices, honey), bulk bins, a bakery (Bell, bread and muffins), a dairy cooler (milk and yogurt), two checkout lanes (Register), carts and baskets.
  - **`TownShops` module:** a Model tagged `ShopItem` (`ItemName`, `Use` = Eat, Drink, Hammer or Swing, `ActionText`, a `Handle` part) gets a take prompt that gives you a copy as a Tool (one of each, up to 8); food and drinks are used up after three clicks. A part tagged `ShopAction` gets a prompt that runs its `Action` (Register, Bell, Gong, PunchBag, BoardBreak, PaintShaker, KeyCutter, FuelPump, Mister, Globe, Read or Message), one at a time, with Audio API sounds and a message through `Remotes.Camp` ("Say"). Read sends the book's `Title` and `Text` through `Remotes.Shop` to the `TownShops` LocalScript, which shows it on a page (Close, Escape or B, or walk away). Campsite's message line now wraps long messages.
  - **Map:** places Library, Hardware Store, Martial Arts Dojo, Gas & Go and Fresh Market (minor), with their buildings, sidewalks, forecourt, tree lot and parking lots.
- [x] **North Pole (Santa's Village)** (`Greybox.North_Pole`, `Greybox.Roads.North_Pole_Lane`; `NorthPole` module and `NorthPole` LocalScript): Good Santa's home on an island at the end of the road past the ritual site, to the right.
  - **Ground and water:** the terrain was filled with snow ground (top y 0) over x 196–848, z -1824 to -1020, keeping the ritual site. A new creek branch (`CreekLines.lines.North`, water at y -4, half-width 7) runs east from the ritual moat to a moat (radius 150–190) round the island, centred at x 570, z -1420. `CreekLines.AT_WATER_Y` lists the lines whose points sit at `WATER_Y` (West, East, North), for `CreekLines.closest` and the map. New invisible walls `Boundary_North_East` (z -1814) and `Boundary_East_North` (x 840) close off the area.
  - **Road and path:** North Pole Lane (asphalt `Lane` parts like Main Street, 16 wide, with a gravel `Lane_Edge`, round `Lane_Joint`s and double-yellow `Lane_Dash`es) carries straight on from the north end of Main Street (z -1278) for 40 studs, sweeps right (radius 95) and runs east to a turnaround at x 236, with candy-cane lamps. Tall snow-capped hedges (`North_Pole_Lane.Hedges`: Grass-material `Hedge` blocks 14 tall and 5 thick, 14 studs either side of the centre line, with round `Hedge_Joint`s, `Hedge_Snow` caps and leafy `Hedge_Leaves` balls) run from 12 studs past Main Street (clear of the ritual road spur) round the bend and along the straight, then wrap the turnaround to the forest, so from the lane you can't see where it leads. There are no signs saying where it goes: the NORTH POLE signpost, the NORTH POLE / MERRY CHRISTMAS sign on the first arch, the SANTA'S VILLAGE gate sign, the NORTH POLE signs on the plaza's pole and the snow globe's NORTH POLE plaque were taken out. The `Candy_Cane_Path` winds east from x 245 to the bridge at x 376 (`x = 245 + 135t, z = -1420 + 40 sin(2πt) sin(πt)`) between invisible `Path_Walls`, under nine arches (candy cane, giant wreath, nutcracker gate, gingerbread, present tunnel, light tunnel, ornament, lollipop gate, snowflake) with side decorations.
  - **Forest:** 552 big pines and 600 small ones (clones of the `East_Trees` pine) in a ring 197–262 from the centre and in the wedge the path crosses, kept off the path and the water, with invisible `Forest_Walls` round it (open only where the path goes through), so the village can't be seen or reached except along the path.
  - **Village:** the `Bridge` and `Entrance_Gate` (x 376–434), a boulevard to the plaza at x 520 with the `North_Pole_Marker` and eight giant candy canes, and walks to the workshop and barn. `Santas_House` (x 605–685, z -1475 to -1365, floor y 1.7): great room, kitchen, Santa and Mrs. Claus's bedroom and the elves' bedroom (three beds, seats labelled Elf Bed), doors tagged `Door`, seats tagged `LogSeat`, a fire tagged `FireCrackle`. `Elf_Workshop` (x 490–600, z -1540 to -1480): toy shelves, workbenches, the conveyor belt, the overhead train and the wrapping station. `Reindeer_Barn` (x 490–590, z -1360 to -1305, gambrel roof, ridge y 40): sliding `Main_Doors` (north) and `Sleigh_Doors` (east) with `SlideOffset`, nine stalls (Rudolph's in the middle, empty, with a red lantern and a "come home soon" sign), eight part-built reindeer, lanterns, a tack wall, hay bales and feed barrels. `Santas_Sleigh` east of the barn (two `LogSeat` seats labelled "Santa's Sleigh") with `Santas_Bag`. `Island_Decorations`: a 48-stud Christmas tree, snowmen, a snow globe with snow inside, gingerbread men, gumdrops, lollipop trees, candy-cane lamp posts, the sleigh runway lights and a `Snowfall` emitter over the island.
  - **Mrs. Claus** (`Mrs_Claus`, R15 from a HumanoidDescription, tagged `MrsClaus`, clothing parts welded on, a smiling dynamic face set with FaceControls): `NorthPole` walks her with PathfindingService round seven spots in the great room and kitchen (the front window twice, as she is waiting for Santa), sits her in the rocking chair, plays the default R15 idle, walk and sit animations from the server, shows a speech bubble (BillboardGui) with lines for each spot and gives her a Talk prompt (E) that stops her, turns her to you and cycles through lines; the lines change when `ChristmasSaved` is set. Her network owner is the server.
  - **`NorthPole` LocalScript:** turns Models tagged `ToyTrain` round their `Centre` at `Speed` rad/s (engine first), carries the `Belt_Toys` of Models tagged `ConveyorBelt` round a stadium loop (`Centre`, `HalfLength`, `Radius`, `Speed`; each toy's `Offset` 0–1), and spins parts tagged `SpinningGear` about their X axis at `Spin` rad/s, only within 220 studs of the camera.
  - **Sound:** the `NorthPole` LocalScript fades in a Christmas playlist (eight APM tracks, starting at a random one) once the character is inside the gate (x > 436 and within 150 of the island centre) and fades it out on leaving, pausing it so it carries on where it was. Positional sounds (Audio API, played only while the camera is within 140 studs): a clacking loop and a random whistle every 10–20 s on each train's `Engine`, a conveyor hum, clanks and dings at the Toy-O-Matic and Wrap-O-Matic, hammering at the five workbenches, reindeer snorts and harness bells in the barn and sleigh bells at the sleigh. The fireplace crackles through its `FireCrackle` tag.
  - **Atmosphere:** a `NorthPole` zone in `RitualAtmosphere` gives a rosy winter dusk (clock 17.8) within 230 studs of the centre, fading out by 330.
  - **The elves** (Jingle, Twinkle and Pip: R15 from HumanoidDescriptions, scaled to 0.65, in elf tunics with zig-zag hems, belts, collars with bells, striped stockings, curly shoes, pointed ears and floppy hats with bells, tagged `NorthPoleElf` with a `Bed` attribute 1–3, kept in `ServerStorage.North_Pole_Elves`): when `RitualDone` is set, `NorthPole` waits 6 s, then they appear one by one in a burst of sparkles and a chime just inside the gate, say how glad they are to be home, walk up the boulevard, open the front door and their bedroom door with the new `Doors.SetOpen(door, open)`, go into their room and shut the doors behind them, and set `ElvesHome` on workspace. From then on each one loops: checkers at the little table (sitting in its own little chair), the toy chest or the hat hooks, then sleep in its own bed (lying on it with its root anchored, with Zzz bubbles). Walking past a little chair doesn't sit them down. Talk (E) gives each elf's own lines (sleepy mumbling while asleep). If the server starts with `RitualDone` already set, they are simply at home. Mrs. Claus gets new lines once `ElvesHome` is set.
  - **Map:** place North Pole (forest ring, moat, a new `snow` kind for the island, plaza, bridge and turnaround), minor places Santa's House, Elf Workshop and Reindeer Barn (each drawn from its `Shell`, with its own "Discovered" banner), and North Pole Lane, the candy-cane path and the village walks as pieces. The North Pole's region only starts at the village gate (x 432), so the path through the forest doesn't say North Pole on the minimap or pop up its banner.
  - Not done yet: the elves aren't evil spirits anywhere before the ritual (they just come home after it); Santa and Rudolph don't come home after Christmas is saved (Mrs. Claus only says they will).

### Technical Notes

- Keep the greybox in `Workspace.Cassmoor.Greybox` so it can be swapped for detailed models later.
- Aim for a map that takes about **2–3 minutes** to cross on foot; bigger maps make item-hunting tiresome.
- The cow and pet models are anchored and moved by the server with `PivotTo`. When they are swapped for detailed models (Step 11), keep the same attributes, part names (`Head`, `Tail`, `CowMoo`) and pivot-at-feet setup so the scripts keep working.

### Definition of Done

- Players can walk from spawn to every key location without getting stuck.
- POs have walked the map and approved the layout.

---

## Step 2 — Main Menu

**Goal:** A title screen shown before gameplay starts.
**Owner:** Dev · **Requirements:** FR-01

### Tasks

- [x] Create `StarterGui.MainMenu` (`ScreenGui`, `IgnoreGuiInset = true`, `ResetOnSpawn = false`). Defined in `src/StarterGui/MainMenu/init.meta.json`, so the menu doesn't reappear when a caught player respawns.
- [x] Build the menu layout in Studio inside the `MainMenu` ScreenGui.
- [x] Add title text/logo **"Nightmare in Cassmoor"**.
- [x] Add buttons: **Play**, **Settings** (volume), **Credits**, **Quit**.
- [x] Point the camera at a spooky scene behind the menu: `Workspace.Cassmoor.MenuCamera.MenuCameraPoint` sits on Wraithwood Road looking at Castle Dreadmoor, and the camera drifts slowly round it. The backdrop is made see-through (0.45) so the scene shows.
- [x] Hide the menu and return camera control when **Play** is pressed.
- [x] Credits screen lists Logan, Declan & Sarah with their roles.
- [x] Stop the character walking around behind the menu while it is open: its root is anchored on the client until **Play**, and the touch thumbstick and jump button are hidden until then.
- [x] Test the menu on phone and tablet screen sizes (checked on an iPhone 17 Pro in the device simulator; the card's gold line now shows on the main page only, so it no longer cuts through the settings).

### Technical Notes

- The layout is built in Studio: `MainMenu.Card` holds `MainPage` (title, tagline and `ButtonStack` with Play, Settings, Credits and Quit) plus `SettingsPage`, `CreditsPage` and `QuitPage`, each with a `BackButton`.
- `src/StarterGui/MainMenu/MenuController.client.luau` shows one page at a time, hides the menu and restores the camera on **Play**, and uses `MenuCameraPoint` if it exists.
- The Settings page has four volume rows, Master, Music, Sound Effects and Ambience. `MenuController` clones the Studio-built Master row for the other three and lays all four out. Each changes in steps of 10% and saves the player attribute `MasterVolume`, `MusicVolume`, `EffectsVolume` or `AmbienceVolume` (0 to 1), which `AudioMix` applies (Step 11).
- `MenuCameraPoint` is inside a Model streamed `Persistent` (with streaming on, a far-off part wouldn't reach the client), and the controller calls `RequestStreamAroundAsync` so the castle is there to look at.
- Roblox doesn't let a game close itself, so **Quit** opens a page explaining how to leave through the Roblox menu.
- If you rename buttons or pages in Studio, update `MenuController` to match.

### Definition of Done

- Menu appears on join, all buttons work, and works on PC and mobile screen sizes.

---

## Step 3 — Characters (Logan & Declan)

**Goal:** Players can play as Logan or Declan.
**Owner:** Dev · PO (look and feel) · **Requirements:** FR-02

### Tasks

- [x] **PO decision:** a 1- or 2-player game. Playing alone you pick Logan or Declan; with two players, you choose between yourselves who is who. The place's server size is set to 2 (Open Cloud `serverSize`, also under Game Settings → Places).
- [x] **PO activity:** describe each character's outfit. Declan: blue glasses, a hoodie, sweat pants and sneakers, and shorter than Logan. Logan's look is a placeholder until he says what he wears.
- [x] Apply outfits with `HumanoidDescription` (`CharacterLooks.luau`): Logan in Hooded Jacket - Gray (layered), Blue Plaid Shirt and Black Jeans with Sneakers (classic), Brown Charmer Hair; Declan in Zip Hoodie - Teal and Gray Sweatpants with Sneakers (layered), Light Blue Glasses, Pal Hair and a navy torso for a tee, at `HeightScale` 0.88 and width/depth 0.92.
- [x] Add a character select screen after **Play**: How Many Players? (1 / 2), a waiting page with the friend invite for 2 players, and Choose Your Character with a card for each boy.
- [x] Show the character's name above their head (`Humanoid.DisplayName`).
- [ ] Test two players picking at once with Studio's Test → Clients and Servers (2 players).
- [ ] Swap Logan's placeholder look for his real one when he describes it.

### Technical Notes

```lua
-- Server: apply an outfit when the character spawns
local function applyOutfit(player, characterName)
	local description = Instance.new("HumanoidDescription")
	-- Set Shirt, Pants, HatAccessory, etc. from a config table
	player:LoadCharacterWithHumanoidDescription(description)
end
```

- **`CharacterSelect.luau`** (server) keeps who has which boy. The menu talks to it through `Remotes.ChooseCharacter`: `("Hello")` asks for the picks, `("Pick", name)` asks for a boy, and the server answers `("Picks", picks)`, `("Taken", name, byName)` or `("Chosen", name)`. Picks are handled one at a time, so two clicks on the same boy give him to the first. The pick is stored in the player attribute `Character`; it's freed when the player leaves.
- Choosing reloads the character with `Player:LoadCharacterWithHumanoidDescriptionAsync`. `CharacterSelect.Respawn(player)` does the same and is what `LairGiants` calls after a catch; any other respawn is dressed on `CharacterAdded` with `Humanoid:ApplyDescriptionResetAsync` (checked with `CharacterLooks.IsWearing`). `StarterPlayer.LoadCharacterAppearance` is off, so nobody spawns in their own avatar. `CharacterSelect.NameOf(player)` gives the boy's name for captions (the magic wand caption uses it, and Lethe's "you remember now" line uses the `Character` attribute).
- **The menu pages** (`MenuController`) are built in code from the Studio ones: `QuitPage` is the page template and the Play button the button template. 2 Players calls `SocialService:CanSendGameInviteAsync` / `PromptGameInvite`; when the friend joins, the waiting page moves on to choosing. A taken card greys out with "Taken by" and the other player's name.
- Each card's portrait is built on the client with `Players:CreateHumanoidModelFromDescriptionAsync` and shown in a `WorldModel` inside a `ViewportFrame`. A model built on the server and copied over doesn't show its layered clothing. Both portraits use the same camera, so Declan looks shorter.
- Outfits use catalog items, which any game can put on a character. Items by other creators can be taken off sale or moderated; if a piece goes missing, swap its id in `CharacterLooks`.

### Definition of Done

- Both characters are selectable/playable and visually distinct.

---

## Step 4 — Item & Inventory System

**Goal:** Players can find and collect the black book, candles, lighter and pillow.
**Owner:** Dev · **Requirements:** FR-04, FR-05, FR-06

### Tasks

- [x] Create `ReplicatedStorage.Modules.ItemConfig` defining every item (name, HUD label, icon, how many are needed, list order).
- [x] Build greybox item models in `Workspace.Cassmoor.Greybox.Items`: five candles, a lighter, a pillow and a black book.
- [x] Tag every collectible with **CollectionService** tag `Pickup` and set attribute `ItemId`.
- [x] Add a `ProximityPrompt` to each item ("Pick up", key **E**, short hold). `Inventory` adds one automatically if the model doesn't have one.
- [x] Server-side inventory that tracks what the **team** has collected (one shared count, since Logan and Declan gather items together).
- [x] HUD showing collected items, e.g. **🕯️ Candles 3/5**, **🔥 Lighter ✓**; rows turn gold when complete.
- [x] Play a pickup sound and small sparkle effect.
- [x] Extend the ground so the whole map is walkable (`Cassmoor_Ground_North` / `_South`). The old ground stopped at Z ±1024, so players fell to their death near South West House and the Ritual Site.
- [ ] **Lighter tuning:** small, but with a faint glow or flicker so it can be spotted. Playtest until it is *"tiny but not that tiny."* (It currently has a small flame, a point light and a glint.)
- [ ] Move items to their final spots once Logan and Declan's paper map is ready (current spots are placeholders).

### Current Item Spots (placeholders)

| Item        | Where                                                                 |
| ----------- | --------------------------------------------------------------------- |
| Black Book  | Main House, on the old writing desk by the back wall                  |
| Pillow      | CassMoor School, on a student desk in the middle of the south classroom |
| Candles × 5 | Inside the NY Pizzeria brick oven (`Candle_1`), on the Modern House workbench (`Candle_2`), on a hay bale inside the farm barn by the cattle door (`Candle_3`), on top of the Log Cabin bookshelf (`Candle_4`), and on the dock beside the canoe on the Cassmoor Woods pond (`Candle_5`, moved out of the canoe when the canoe became rideable) |
| Lighter     | Police Station, on the bench inside the holding cell                  |

### Technical Notes

- **Shared data:** `ItemConfig` lives in `ReplicatedStorage.Modules` so the server (counts) and the client (HUD) read the same list. Adding an item there makes it appear on the HUD automatically.
- **Inventory API** (server): `Inventory.Count(itemId)`, `Inventory.Has(player, itemId, amount?)`, `Inventory.Remove(player, itemId, amount?)`, `Inventory.HasEverything()`. The `player` argument is kept so the API won't change if inventories become per-player later.
- **Pickups:** anything tagged `Pickup` with an `ItemId` attribute. A `collected` guard stops two players picking up the same item, and only living players can pick up.
- **Networking:** the server sends the whole count table with `InventoryChanged:FireAllClients(counts)`. A client that joins late calls `InventoryChanged:FireServer()` to ask for a snapshot.
- **HUD layout** (`StarterGui.HUD.ItemList`) is built in Studio; the script clones its hidden `RowTemplate` for each item. The HUD stays hidden until **Play** is pressed on the main menu.
- **Prompt keys:** items use **E**; the dog and cat use **G** and **F** so their prompts never hide an item.

### Definition of Done

- Every item can be collected exactly once, the HUD updates correctly, and testers can find the lighter in under ~5 minutes on average.

---

## Step 4b — Invite the Team (When There's Something to Play)

**Goal:** Give Logan and Declan real access once there is a build worth testing: the map, the menu, and collectible items work.
**Owner:** Dev (setup) · PO (parents' approval, where needed)

### Why wait

Early builds are mostly grey boxes and broken scripts. Waiting means the first thing the Product Owners see is something fun, and no accounts, permissions or safety settings need managing until they matter.

### Tasks

- [ ] Confirm the build has at least: walkable map, main menu, and the items from Step 4 collectable.
- [ ] **Check age rules first** (see the table below). Do this *before* sending any invitations.
- [ ] **Parents/guardians:** review and approve each child's Roblox account settings. Linking a parent account gives access to parental controls, including who a child may collaborate with.
- [ ] **Developer completes Roblox's age check** (needed to enable collaborators in Team Create).
- [ ] Create the **Group (Community)** if you want a shared home for the experience. Creating one has a one-time Robux cost, so check the current price.
- [ ] Transfer or publish the experience to the Group from the Creator Hub, and set permissions so Logan and Declan are **testers/viewers** rather than editors, unless they need to edit.
- [ ] *(Optional)* Enable **Team Create** (*View → Collaborate*) and invite them, if live co-building is wanted. Collaborators build the map and UI only. They must not edit scripts, `ReplicatedStorage.Modules` or `Remotes`, because Rojo overwrites those on the next sync.
- [ ] Set up **trusted friends** between the developer's account and each child's account if Roblox asks for it (see table).

### Age Rules to Know (as of Dec 2026)

Roblox changes these rules often, so check the current pages before inviting anyone:
[Team Create & collaboration](https://create.roblox.com/docs/projects/collaboration) · [Age check info](https://about.roblox.com/age-estimation)

| Situation | What Roblox currently requires |
| --------- | ------------------------------ |
| Group / Community membership | No separate age minimum was found for joining or creating a group. Features differ by age: for example, the group **Wall** is limited to users **13+**. |
| Adding collaborators in Team Create | The Group or game **owner must complete an age check** before collaborators can join. |
| Collaborating across age groups | By default, collaborators must be in compatible age groups. An under-9 account can collaborate with users under 13; 9–12 with users under 16; 13–15 with users 9–17; 18+ with users 16 and older. |
| Collaborating outside your age group | Each person must be a **trusted friend** of the collaborators, or have **permission from a linked parent account**. Trusted-friend requests from users under 13 need parental approval. |
| Working alone in Team Create | No age check needed. The requirement applies only when adding collaborators. |

> ⚠️ **Parents:** because the developer is an adult and Logan and Declan are children, Roblox's rules likely require the trusted-friend or parent-permission route (or both). Link a parent account and review the collaboration settings.

### Alternatives if collaboration is blocked

- Skip Team Create. The developer builds everything solo; Logan and Declan **playtest builds** and give feedback in person or on screen share.
- Playtest on the developer's device or account while the experience is Private.
- Code stays with the developer either way: all scripts live in Git and sync through Rojo.

### Definition of Done

- Each invited person has the access they need and no more.
- Parents have reviewed settings and approved the account connections.
- Logan and Declan can open and play the build.

---

## Step 5 — The Black Book (Story Trigger)

**Goal:** Logan finds the strange black book, which starts the nightmare.
**Owner:** Dev · PO (story) · **Requirements:** FR-03

### Tasks

- [ ] **PO activity:** write the words inside the book (ritual instructions, warning message). A first draft is in `QuestLog.client.luau` for Logan and Declan to rewrite.
- [ ] Model the book: **all black**, with subtle glowing symbols.
- [x] Place it in the Main House.
- [x] On pickup, play a short **opening scene**: lights flicker, a distant sleigh bell rings, thunder and Evil Santa's laugh with a red flash, then night falls.
- [x] Show the book's pages as a UI panel the player can reopen (acts as the **quest log**).
- [x] Unlock the rest of the game: candles and the lighter can only be collected after the book, and Santa and Rudolph only wake after it (the roaming enemies in Step 6 wait for it too).

### Technical Notes

- **`OpeningScene.luau`** listens to `Inventory.OnCollected`. The first time the `BlackBook` is collected it sets `workspace:SetAttribute("NightmareStarted", true)`, sends `Story.Nightmare(nil, finderName)` to everyone and, 13 seconds later, `Story.OpenBook(finder)`. The other player gets a notice instead.
- **The scene** (`Story.client`, kind `Nightmare`) runs about 13 seconds without moving the camera, so it can't break anything:
  - a `ColorCorrectionEffect` flickers darker for 3 s, then fades back;
  - the APM "Midnight Horror - Sting" plays;
  - sleigh bells, then thunder;
  - Evil Santa's laugh (an `AudioTextToSpeech` in his lair voice: VoiceId 1, pitch -9, speed 0.8, with an echo), generated in the background when the game starts;
  - a red flash, camera shakes and four captions.
- **Locked items:** `ItemConfig` marks the Candle and Lighter `NeedsBook`, and `Inventory` refuses them with a notice until `NightmareStarted`. `LairGiants.checkForIntruders` does nothing until then.
- **Night:** `RitualAtmosphere` fades its base look from the place's afternoon to a night palette over 10 s once `NightmareStarted` is set. Night means ClockTime 21.6, blue ambient, thicker blue atmosphere and slightly desaturated colours. Every zone (castle, Hollow, underworld, North Pole, ritual) blends from that night instead of the day.
- **Quest log** (`QuestLog.client.luau`): its own ScreenGui, shown once `NightmareStarted` is set and the HUD is on.
  - The **Book** button sits under the HUD's item list. B, D-pad up or the button toggle the book through the Input Action System; while it's open, a high-priority sinking context closes it with gamepad B or the X.
  - The right page lists 8 steps: candles and lighter (inventory), reach the castle (noticed on the client within 230 studs of it), `RitualDone`, `UnderworldOpen`, the pillow (inventory), `ChristmasSaved`, `SantaHome` (set by the homecoming) and `ChristmasMorning` (visit Santa at home).
  - A step counts as done if any later step is. A red dot on the button marks a step reached since the book was last opened.

### Definition of Done

- Cutscene plays once, can't be skipped into a broken state, and the book UI shows current objectives.

---

## Step 6 — Enemy AI

**Goal:** Evil Santa, Evil Reindeer and evil spirits hunt the players.
**Owner:** Dev · **Requirements:** FR-09, FR-10, FR-11

### Tasks

- [x] Build enemy models. Santa and Rudolph are the lair giants. The shadow reindeer (`ServerStorage.Shadow_Reindeer_Template`) are a black, red-eyed copy of a barn reindeer. The spirits (`Spirit_Template`, `Elf_Spirit_Template`) are built from sphere-meshed parts: a tall translucent body, a tail trailing behind, reaching arms, and long hollow eyes and an open mouth (the elves have a pointy hat and ears).
- [x] Create the AI states. Santa and Rudolph: **Patrolling → Chasing → (Lured) → home**. Shadow reindeer: **Trot → Warn → Dash → Rest → Return**.
- [x] Use `PathfindingService` to get round buildings (Santa and Rudolph in town).
- [x] **Evil Reindeer:** fast, patrol streets, warn, then charge in a straight line that walls stop.
- [x] **Evil Santa:** slower, smarter: paths round buildings after the last place he saw you, and gives up after 6 s without seeing you.
- [x] **Evil spirits:** float through walls, appear and fade near the player, and chill instead of catching.
- [x] Catch behaviour: screen fades to black, player respawns at last checkpoint (no gore). **PO decision:** caught players respawn at the last checkpoint and keep their items. `Checkpoints.luau` checks every 0.5 s whether a player is within 14 studs of a `Greybox.Checkpoints` pad, stores its name in the player attribute `Checkpoint` and shows a "Checkpoint reached" notice (`Story.Notice`, quiet for your first one). On `CharacterAdded` it moves the new character onto that pad, facing the pad's front, so caught players land there. There are nine pads: Town Square, Main House, Ritual Approach, Frostbite Pass, Frostbite Hollow (archway), Lair Path (outside the giants' hunting area), North Pole Lane, Creek Spring and Elysian Fields.
- [x] Add warning cues: stomps and Rudolph's bell for the giants (`GiantChase.client`), galloping hooves and a snort for the reindeer, a whisper for the spirits.

### Technical Notes

- **Everything waits for `NightmareStarted`** (the black book). The shadow reindeer and spirits live in `Workspace.Enemies` (created at runtime, each model `ModelStreamingMode = Atomic`) and vanish in gold sparkles once `ChristmasSaved` is set.
- **`EnemyAI/Catch.luau`** is the shared catch:
  - `Catch.Player(player, byName)` sets the `CaughtBy` attribute (`GiantChase.client` shows "<byName> caught you!"), stops the player and after 1.6 s respawns them as their boy with `CharacterSelect.Respawn` (the checkpoint does the rest).
  - `Catch.CanCatch` is false while riding a snowmobile, carrying the Pillow, already caught, or for 6 s after respawning (`Catch.JustRespawned`), so an enemy by your checkpoint can't catch you again straight away.
- **`EnemyAI/Patrols.luau`** holds the street routes as closed loops of points along the road centrelines (Main Street, the Market crossroad, Holly Berry Lane, Cedar Bend Road, Juniper Court, the Park and Public Works roads): `Patrols.Santa`, `Patrols.Rudolph` and the three `Patrols.Reindeer`, plus `Patrols.Nearest(route, position)`. Change the points there to change where they go.
- **Santa and Rudolph in town** (`LairGiants`):
  - At night, with both at home, nobody near the lair and no Pillow out, they come out together 75 s after the book and then every 150 s + 90 s. They appear in red smoke at hunting size on their routes, with a "The ground shakes..." caption for players within 300 studs, and walk the route at 12 studs/s.
  - `spot` looks for catchable players within 90 studs with a clear line of sight from eye height. Chasing paths (`PathfindingService`, agent radius 4, height 12, no jumping) to the last place they saw you every 0.7 s. They give up after 6 s without seeing you or getting closer, and go back to the route.
  - After 150 s, or once a giant catches someone, it vanishes home. The Pillow lures them from the streets as from the lair.
- **Shadow reindeer** (`EnemyAI/EvilReindeer.luau`):
  - Movement: the anchored `Body` is moved each Heartbeat (the pivot is at the feet), with a ground raycast and a gallop bob.
  - **Trot** at 13 studs/s. Every 0.25 s each reindeer looks for a catchable player within 55 studs it can see. **Warn**: 0.9 s, turning to face you, with a snort and eyes flared.
  - **Dash**: 34 studs/s for up to 2.4 s, turning at most 55°/s so you can sidestep. It stops if anything solid is just ahead, and catches anyone within 5 studs.
  - **Rest**: 2.5 s. **Return**: walks back to the nearest route point, or puffs back there in smoke if stuck for 0.8 s or after 12 s.
  - Hooves: a looping `AudioPlayer` whose volume and speed follow its speed, heard up to 110 studs.
- **Spirits** (`EnemyAI/Spirits.luau` + `Spirits.client.luau`):
  - Five evil spirits (tag `EvilSpirit`) drift within 65 studs of their haunts at 4.5 studs/s. They go straight for the nearest player within 60 studs at 9 studs/s (through walls), never following beyond 110 studs from home.
  - A touch (3.5 studs) sets the player attribute `ChilledUntil` (server time + 3 s) and `WalkSpeed` 7, then restores the old speed. The spirit sets `Faded` for 8 s and drifts away.
  - The client fades each spirit with `LocalTransparencyModifier` (seen within 22 studs, gone by 60), dims its glow, and plays the frost screen (edge gradients plus a blue `ColorCorrectionEffect` on the camera) and the ice crackle through `AudioMix` Effects.
  - The three elf spirits (tag `ElfSpirit`) float outside the North Pole gate, turn to watch the nearest player, and caption "Help us... we can't get home..." within 22 studs (every 25 s per player). When `RitualDone` is set they get `Freed` and fade out in sparkles. They don't appear at all if the ritual is already done.
  - Whispers are a looping `AudioEmitter` per spirit, heard within 45 studs.

### Definition of Done

- Enemies navigate the whole map without getting stuck, chases feel scary but escapable, and POs agree the difficulty is fair.

---

## Step 7 — Pillow Lure Mechanic

**Goal:** The pillow draws Santa and Rudolph to the ritual site.
**Owner:** Dev · PO (story) · **Requirements:** FR-06

### Tasks

- [ ] **PO decision:** whose pillow is it? *(README Open Question.)*
- [x] The pillow (plump rose-pink velvet with gold piping, buttons and four gold tassels) rests in a marble shrine in the Elysian Fields, deep in the underworld. Picking it up adds it to the inventory and puts the `Pillow_Tool` (ReplicatedStorage.Assets, `StoryItem = "Pillow"`) in your hands; it stays in StarterGear, and if its carrier leaves the game it goes back to the shrine.
- [x] `LureSystem` records the carrier's trail (a point every 4 studs; a gap over 60 studs is a jump, such as a portal).
- [x] `LairGiants`: when the carrier comes into the lair, or within 100 studs of the hunting giants, they switch to the **Lured** state and walk along the trail, Santa 18 and Rudolph 32 studs behind, speeding up (to 75) when they fall behind and puffing across jumps. Once the carrier steps into the stone circle they follow them in. Nobody can be caught while carrying the pillow, and the giants don't chase its carrier.
- [x] When a lured giant stands in the circle (and the other arrives, or after 25 seconds by magic), they are **Saved**: golden light, a flash, their red eyes, fangs and spikes go, gold sparkles fall, and they bounce happily at the site for good. The workspace attribute `ChristmasSaved` is set, the ritual site is no longer dark, and Santa thanks everyone and wishes them a merry Christmas.

### Definition of Done

- Carrying the pillow reliably leads Santa and Rudolph into the ritual circle.

---

## Step 8 — Lighter Throw Mechanic

**Goal:** Players throw the lighter at the target to complete the ritual.
**Owner:** Dev · **Requirements:** FR-08

### Tasks

- [x] **PO decision:** what is the lighter thrown at? **At the ritual's candles, to light them.**
- [x] Add a throw input: mouse click (PC), on-screen button (mobile), trigger (console), with the Input Action System (`ContextActionService` is being retired).
- [x] Show an aiming arc.
- [x] Server spawns the thrown lighter and launches it with physics.
- [x] Detect a hit on the target (tagged `RitualTarget`) and carry on with the ritual.
- [x] On a miss, the lighter lands and can be picked up again (no soft-lock).

### How it works

- **The tool.** `ReplicatedStorage.Assets.Lighter_Tool` (built in Studio from the lighter pickup: red body, metal top, flame and light; `StoryItem` "Lighter", can't be dropped). `ThrowSystem` gives it through `StoryTools.Give` when the lighter is collected (`Inventory.OnCollected`), so it's in your hand and in StarterGear. If whoever has it leaves, it goes to the other player, or to the next one to arrive.
- **Aiming (`ThrowController.client.luau`).** An `InputContext` (made in code, enabled only while the lighter is in your hand) with one Bool `InputAction`, Throw, bound to `MouseLeftButton`, `ButtonR2` and a THROW `TextButton` (the touch binding, shown only when `UserInputService.PreferredInput` is Touch, just left of Roblox's jump button). Holding it charges a strength from 0.15 to 1 over 1.1 seconds; the aim is the mouse ray on a computer, or the camera's look direction, tipped upwards. A `Beam` between two attachments on `Terrain` draws the arc as a Bézier curve (control points a third of the flight time along the start and end velocities), with a neon ring where it lands, found by stepping the path with raycasts (`RespectCanCollide`). Letting go fires `Remotes.ThrowLighter(direction, strength)`. A click that starts on a button or panel doesn't aim. A hint at the bottom says how, and tells you to take the lighter out when the candles are waiting.
- **Throwing (`ThrowSystem.luau`).** Checks the arguments (types, NaN, size), a 0.8-second cooldown and that the lighter is in the thrower's hand, takes the tool, and launches a copy of its parts from in front of the head at `ThrowConfig.Speed(strength)` (40 to 105 studs a second), server-owned so it flies the same arc for everyone. It's grippy and dead (no bounce), so it stops close to where the arc lands. `ThrowConfig.luau` (shared) holds the speeds, charge time, lift and the start point, so the arc and the real throw match (tested: it landed within 0.2 studs of the arc's end).
- **Hits.** Each frame, the path since the last frame is checked against the candles tagged `RitualTarget`; within 3 studs counts. `RitualSystem.LightCandles(candle)` returns true while the candles are waiting.
- **Misses.** When it settles (or after 8 seconds), it's anchored with a "Pick up" prompt that gives the tool back. If it falls below `FallenPartsDestroyHeight + 40` or into terrain water, it's destroyed and comes back to the top of the altar after 10 seconds, with a caption.
- **The ritual (`RitualSystem.perform`).** After the candles appear it tags them `RitualTarget`, sets the workspace attribute `AwaitingFlame`, captions "Throw the lighter at them to light them!" (again every 45 seconds) and waits. When one is hit, the flame runs round all five starting from that candle, and the ritual carries on from the runes.

### Definition of Done

- Throwing works on PC, mobile and console; hits register reliably; misses can be retried. *(Tested with the mouse and on a simulated iPhone 17 Pro; the gamepad trigger is bound but hasn't been tried with a controller.)*

---

## Step 9 — Ritual Scene

**Goal:** The climactic ritual that ties every mechanic together.
**Owner:** Dev · PO (story & staging) · **Requirements:** FR-07

### Tasks

- [x] Make the ritual site spooky (Studio, `Workspace.RitualSite`): a terrain moat of dark water around an island, an old rope bridge from the ritual road, gate pillars with purple flames, a glowing rune rim on the stone circle, dead trees, gravestones, mist over the water and floating wisps. The standing stones now form a proper ring around the circle.
- [x] `RitualAtmosphere.client.luau`: while the ritual is being performed (workspace attribute `RitualPerforming`, set by `RitualSystem` when it starts and cleared 4 seconds after the key forms), a player near the site sees the sky fade to midnight with dim purple light, thicker haze and washed-out colour. Fully dark within 75 studs of the centre; fades out by 190 studs. Each player sees it only when they are near the site. The same script also handles the Frostbite Hollow zone (cold blue-grey mist) and the underworld zones, blending smoothly from one look to the next.
- [x] Build the rest of the ritual site (`Workspace.RitualSite.Ritual_Altar`): a black stone altar with a bronze book stand west of the centre stone, and five bronze candle stands in a star round the circle.
- [x] **Castle Dreadmoor: the ritual site moved west into a castle on a hill.** Everything in `Workspace.RitualSite` and `Markers.RitualSite` moved by (-857, +48, -282.84), so the circle's centre is now (-700, 50, -1560) (`RitualSystem.CENTER`, `RitualAtmosphere`'s `RITUAL_CENTER`, and Santa's and Rudolph's `siteSpot`s in `LairGiants` updated). The old rope bridge and gate were deleted, one dead tree moved off the gate path, and the mist lifted onto the courtyard. The old island was turned into open water, **Creek Spring**, which the creek still runs out of. `Ritual_Road_Spur` and its gravel edges were removed.
  - **Terrain:** snow ground (top y 0) filled over x -1040 to -250, z -1814 to -1024. A mesa centred on (-700, -1560) with a flat top at y 48 (a rounded square about 190 studs out, then a steep slate and basalt cliff), a square moat between 105 and 135 studs out (floor y 28, water to y 44, slate sides), a cobblestone courtyard and ground ledge inside it, and **Boulder Run**: a 24-wide dirt ramp from the hilltop at x -510 down to x -260 at z -1560, between rocky banks 7 studs high.
  - **Castle** (`Greybox.Castle_Dreadmoor`): 10-thick, 56-tall curtain walls (y 48 to 104) round a 150-stud courtyard, with plinths, string courses, walkways, merlons and inner rails; four round corner towers (radius 15, to y 128) and three square mid-wall towers (to y 118), all with arrow slits; a gatehouse on the east side (to y 112) with a 20-wide, 30-tall pointed-arch passage (tall enough for the giants), two drum towers, open iron-strapped gate doors and green-fire torches (Fire objects); and a keep against the west wall with red-lit barred windows, a green rose window (with a light), a great door and two spired turrets.
  - **Drawbridge:** a 34-long, 18-wide deck hinged at the moat's inner edge (x -595), with beams and iron bands welded to it and two `RopeConstraint` chains up to the gatehouse. It starts raised. `CastleDreadmoor` turns it round its hinge over 6 seconds when the winch on the bank (hold E, 1.5 s) or the lever inside the gate (hold E) is used, with rattling chains, a rumble, the winch crank turning and a slam at the end. It rises on its own once it's been down 90 seconds and nobody is within 80 studs (not while the ritual is being performed).
  - **Hazards** (`CastleDreadmoor`): boulders (8-stud slate balls, server-owned physics, top speed 42) roll out of a stone arch with skulls at the top of Boulder Run every 3.2 to 5.2 seconds while someone is within 320 studs. Two spiked logs on chains swing across the ramp from timber gantries (periods 3.6 and 3.0 seconds, 58°); the client swings them from `workspace:GetServerTimeNow()` and the server works out where they are from the same formula. A boulder or a log sends you to the foot of the ramp. Two gargoyles on the gatehouse take turns breathing fire (`ParticleEmitter`, light and a fire-burst sound) onto the near and far halves of the drawbridge on a 7-second cycle, with their eyes flaring 0.8 seconds before; caught in it, you're sent back to the bank. Falling into the moat sends you back to the bank too. Each comes with a red, orange or green flash, a small shake and a caption.
  - **Look and sound:** torn red banners, green-fire braziers in the courtyard, skulls on spikes at the top of the ramp and ravens (tagged `CastleRaven`, template in `ServerStorage.Castle_Raven_Template`) on the battlements. `RitualAtmosphere` has a new Castle zone, a stormy late-afternoon gloom that's full within 200 studs of the castle and fades out by the foot of Boulder Run (the ritual's purple dark still wins while it's performed). `CastleDreadmoor.client.luau` fades in creepy music inside the walls and gate passage (APM "Worlds Of Darkness", "Deep Mystery" and "Dark Secret"), plays a howling wind, raven caws from the nearest ravens, lightning flashes (a `ColorCorrectionEffect`) and thunder every 18 to 40 seconds round the castle, and a whoosh on each swing of the logs.
  - **Wraithwood Road** (`Roads.Wraithwood_Road`): a 12-wide rutted dirt road from the north end of Main Street heading west (the opposite way from North Pole Lane), winding north-west to the foot of Boulder Run, with a leaning signpost (WRAITHWOOD ROAD, TURN BACK, in Creepster) with a red-eyed raven, 16 dead trees and broken fence posts. `Spawn_Ritual_Approach` and `Checkpoint_Ritual_Approach` moved to the foot of the ramp.
  - **Wraiths:** five wraiths (`Castle_Dreadmoor.Wraiths`, tagged `CastleWraith`; template `ServerStorage.Castle_Wraith_Template`): a generated hooded, ragged-cloak mesh about 18 studs tall with glowing green eyes, a green `PointLight`, a mist `ParticleEmitter` and a faint `Highlight` aura (Occluded), nothing collidable or touchable. `CastleDreadmoor.client.luau` flies each one from the server's clock on its own route (attributes `Radius`, `RadiusSwing`, `Height`, `HeightSwing`, `Speed`, `Weave`, `Phase`): round the castle centre, swinging in over the courtyard and out past the walls and rising and falling, leaning into the turns; only while you're within 700 studs. Within 28 studs one turns to stare at you, and within 40 it wails (Daily Sounds "Ghost Wail", "Ghastly Screams 20", "Dream Weirdness Constant 6") from an `AudioEmitter` on its Body, at most every 7 to 12 seconds per wraith and 2.5 seconds between any two. They can't harm anyone.
  - **The magic wand:** in the Creek Spring gazebo (below), `Magic_Wand` floating over the `Wand_Pedestal` at (157, 4.6, -1273) (an anchored copy of the tool, tip-up with sparkles, a purple light and a faint glow column; tagged `FloatingWand`, which the client bobs and turns; `Wand_Prompt` on its Handle). Picking it up gives the player `ReplicatedStorage.Assets.Magic_Wand` (a Tool, `StoryItem` "MagicWand") through `StoryTools.Give` and breaks the castle's spell for the whole server: `CastleDreadmoor` sets the workspace attribute `CastleSpellBroken`, crumbles any rolling boulders and stops rolling more, turns the gargoyles off with grey eyes, and stops checking the logs and the moat. The drawbridge is left alone: it's always up when you arrive and has to be cranked down at the winch, and it still rises on its own once everyone's gone. The server finds the wand by its `FloatingWand` tag. The client eases the logs down to hanging still.
  - **Creek Spring gazebo** (`Greybox.Creek_Spring_Gazebo`): the island in the middle of Creek Spring was flattened to snow at y 0, and a white octagonal gazebo (centre (157, 1, -1273), posts at radius 10.5, entrance and a step on the west) built on a cobblestone base, with railings (and invisible `Rail_Wall`s) on seven sides, scalloped fretwork, a green slate roof made of triangle panels with snow on top, a cupola and a gold neon star with a light. Five benches with `Seat`s, a marble `Wand_Pedestal` with gold trim and holly, a slim lit `Christmas_Tree` with a silver star, a pile of `Presents`, and `Decorations`, each kind varied: garland swags with four light schemes, eight different wreaths, red and green post ribbons, five shapes of hanging ornaments, candy canes, mistletoe, red and white poinsettias and warm lights. An arched wooden `Footbridge` (15 planks, piers, rails with garland and lights, four lanterns) crosses the creek on the west, with a flagstone `Path` on each side. The map draws the island, the path and the gazebo.
  - **Map:** `WORLD.x1` (and the client's `world.x1`) went from -500 to -1050. New places Castle Dreadmoor (hill, Boulder Run, moat, courtyard, drawbridge, walls, towers, keep) and Creek Spring; Ritual Site is now a minor place inside the courtyard. `Wraithwood_Road`'s `Dirt` parts are drawn as path pieces. New invisible walls: `Boundary_Castle_West` (x -1040), `Boundary_Castle_North` (z -1814) and `Boundary_Castle_South` (z -1024, west of the pine forest).
- [x] **The ritual (`RitualSystem`):** hold E at the altar with the black book, 5 candles and the lighter (not the pillow). The book lays itself open, the candles appear and wait for someone to throw the lighter at them (Step 8), the runes blaze and the ground shakes, a vortex opens in front of whoever started it and a giant golden **Magic Key** forms and floats there. "Take" puts it in your hands (`Magic_Key` tool). If its carrier leaves before the gate is open, it floats back over the altar.
- [x] Missing items are listed on screen when you try the altar.
- [x] **The lure finale:** see Step 7; Santa and Rudolph are turned good in the circle.
- [x] **Lighter throw:** thrown at the candles to light them (Step 8).

### Technical Notes

- Implement the ritual as a server-side state machine in `RitualSystem`:

```
Locked → Preparing → Lit → Luring → Complete
```

- Each phase change fires the `RitualPhaseChanged` RemoteEvent so clients can play effects and update the book UI. Add it as `src/ReplicatedStorage/Remotes/RitualPhaseChanged.model.json` containing `{ "ClassName": "RemoteEvent" }`.

### Definition of Done

- The ritual can be completed start-to-finish in every playtest, and cannot break if players do steps in the wrong order.

---

## Step 10 — The Underworld

**Goal:** A dark final area beneath Cassmoor.
**Owner:** Dev · PO (design) · **Requirements:** FR-12

### Tasks

- [x] **PO decision:** players go there after the ritual, to find the pillow.
- [x] **The Gate of the Underworld** (`Workspace.Underworld.Underworld_Gate`): two great doors in the cliff over the creek's last pool past Frostbite Hollow. Hold E at the lock (from the canoe, or swimming) with the Magic Key: the key flies into the lock and turns, the doors swing open, the invisible `CanoeBarrier` wall goes, the workspace attribute `UnderworldOpen` is set and the portal beside the pool (`Portal_UnderworldGate`, `Enabled = false` until then) lights up. Without the key you're told what to do.
- [x] **River Acheron:** a sconce-lit tunnel with three 16-stud waterfalls (in `CreekLines.waterfalls`) and a walkway, into the great cavern (terrain, x −232..232, z 3880..5156). The map now reaches z 5206.
- [x] **The cavern, zone by zone:** the River Styx with docks, Charon's ferry rowing across (Ride) and waiting shades; Cerberus at the gate arch (heads track you, growls, can be petted); the Asphodel Meadows with asphodels, dead trees, drifting shades and the Lethe font (Drink: the screen blurs, goes grey and swims, and you forget your name for a moment); the fire river Phlegethon with a bronze bridge; Tartarus, a red-lit pit with chains inside a bronze wall, with a balcony; the Palace of Hades with the three judges and Hades' throne; and the bright Elysian Fields with golden trees, flowers, a stream, a glowing sun, the pillow's shrine and a portal back to the gate pool. Touching the fire or falling into the pit throws you back to safety (parts tagged `UnderworldHazard`).
- [x] Each zone has its own lighting (`RitualAtmosphere`), the water is dark underground and a drone hangs in the cavern (`Underworld.client`).
- [x] Story messages, flashes and camera shakes go through the `Story` remote (`Story.luau` / `Story.client.luau`).
- [x] **Test portals (temporary):** `Portal_Test_MainHouse` and `Portal_Test_Underworld` have been removed.
- [x] Add an **ending scene** (Christmas morning, everything back to normal). See *The ending* below.

### The ending

- **`Homecoming.luau`** waits for `ChristmasSaved`, then:
  - after 20 s calls `LairGiants.Depart()`: both giants go `Leaving`, their sparkles burst and they rise 120 studs while spinning over 6.5 s, then go `Gone` (moved to ServerStorage). `GiantChase.client` treats `Leaving` as merry.
  - 7 s later calls `NorthPole.SantaComesHome(Homecoming.ChristmasMorning)`, and tells everyone to visit Santa at home.
- **`NorthPole.SantaComesHome`:**
  - Good Santa (`ServerStorage.Good_Santa_Template`, built in Studio from Mrs. Claus's R15 rig with a red coat, fur trim, belt, boots, beard and hat) appears at the gate in sparkles with sleigh bells and walks to the porch.
  - Mrs. Claus's routine is cancelled; she goes out through the front door (`Doors.SetOpen`, so it works even if the elves shut it) to meet him. They talk, Rudolph appears in his stall (a clone of Blitzen at x 540 with a glowing red nose, and the stall sign changes to "Welcome home, Rudolph! ♥"), and `SantaHome` is set.
  - She goes back in and her routine restarts; Santa follows, the front door shuts, he sits in `Santas_Armchair` and his Talk prompt turns on.
  - Mrs. Claus has new lines for `SantaHome` and `ChristmasMorning`.
- **Talking to Santa** thanks the player by their boy's name. The first time anyone talks to him, 8 s later `Homecoming.ChristmasMorning()` runs (once):
  - `Story.Morning(nil)` for everyone; after the 2.6 s white fade-in it sets `ChristmasMorning`, builds `workspace.Christmas_Morning` (10 presents under the Main House tree, and a 2.4× copy of that tree on the Town Square paving with 16 presents), sets everyone's checkpoint to the Main House and moves them by the tree.
  - `Story.client` (kind `Morning`): white fade, three captions, Christmas music through `AudioMix` Music, credits rolling up the screen (from the menu's credits), then a "Merry Christmas!" notice. Free roam carries on.
  - `RitualAtmosphere.client` switches its base look to a sunny morning (ClockTime 9) at once, replacing the night.
  - The enemies are already gone: the shadow reindeer and spirits vanish on `ChristmasSaved`, and the giants have left.
- **Testing in Studio:** `workspace:SetAttribute("DebugSaveChristmas", true)` (from the command bar during play) runs the same redemption as leading the giants into the circle, so the ending can be tested without playing the whole story. It only works in Studio.

### Technical Notes

- **Same place (recommended to start):** move characters with `character:PivotTo(spawn.CFrame)`. Simpler and no loading screen.
- **Separate place:** use `TeleportService:TeleportAsync()` if the underworld becomes large.

### Definition of Done

- Players can enter, complete, and exit the underworld and see the ending.
- Playtested: the ritual makes the key, the key opens the gate, the pillow can be taken, the lure brings both giants to the circle and they're saved.

---

## Step 11 — Christmas Atmosphere & Sound

**Goal:** Replace the greybox with a cosy-but-creepy Christmas town and full audio.
**Owner:** Dev · PO (feedback) · **Requirements:** NFR-01, NFR-02, NFR-03

### Tasks

**Visuals**
- [ ] Swap greybox parts for detailed houses, fences, lamp posts, Christmas trees.
- [x] **Christmas decorations (first pass):** decorated trees with ornaments, spiral lights, gold garland, a star and presents inside the Log Cabin and the Modern House. Outside the cabin: coloured lights on the eaves, front gable and porch, a wreath over the door, porch garland, candy canes along the walkway and bows on the gate. Outside the Modern House: white icicle lights on the roof edge, warm lights on the corners and garage, a wreath on the garage door, lights in the yard trees and candy canes along the path.
- [x] **Christmas decorations (second pass), a different style for each building:** Police Station: blue and white roof and canopy lights, a blue-and-white light tree around the flagpole, wreaths with blue bows, a snowman in a police hat and a toy drive box. Main House: electric candles and wreaths in the windows, a porch garland with red bows and lanterns along the walkway. CassMoor School: paper snowflakes in every window, candy-cane-striped columns, a paper chain on the portico, a bell tower wreath and a big outdoor tree with oversized ornaments. NY Pizzeria: a Santa hat on the sign, red and green tinsel swags on the patio railing, striped light poles and lit potted trees.
- [x] **Christmas decorations (third pass), again in new styles:** Farmhouse (`Farm.Farmhouse.Christmas_Decorations`): big C9-style bulbs in red, green, blue, orange and yellow on the eaves and porch roof edges, pine garland with pine cones and burlap bows on both porch beams, a grapevine wreath with berries in the front door leaf (so it swings with the door), tin barn stars ringed with warm bulbs on both gables, a hay-bale reindeer with a red nose and scarf, a red wooden sled with presents, a candle-lit parlor tree with popcorn and cranberry strings, glass ornaments, a tin star and brown-paper presents, and a cedar mantel garland with pine cones, orange slices and two stockings. Cow pasture (`CowPasture.Christmas_Decorations`): gold and warm-white bulbs on every top rail, chasing; red bows on the gate, corner and road posts; a MERRY CHRISTMAS arch over the gate with chasing red and gold lights and a garland. Public Works (`Public_Works.Christmas_Decorations`): orange and white hazard lights on the roof edge blinking in turn, wreaths with hazard-orange bows and amber lights around the bay numbers, a HAPPY HOLIDAYS banner with a hazard-stripe border over bay 4, a traffic-cone tree with white reflective bands, mini lights and a flashing amber beacon, caution-tape presents and road-salt sacks by the office, and garland on the entrance canopy. Town Park (`Town_Park.Christmas_Decorations`): a light tunnel of 14 arches over the first footpath (icy blue, purple and teal, chasing along the path), a glowing wire reindeer family (buck, grazing doe and fawn), four giant ornaments in the snow, garland and red ribbon spirals with blue snowflake banners on the lamp posts, twinkling warm lights on the picnic shelter eaves and five ornaments hanging from its ridge.
- [x] **Christmas decorations (fourth pass), the Town Square shops, each in its own style:** Library: a Christmas tree of stacked books with twinkle lights, a star and presents, gold ribbon spirals and red velvet bows on the columns, garland swags with gold, silver and red ornaments, twinkling lights on the cornice and pediment, paper-bag luminarias on the sidewalk, star lanterns in the front windows and wreaths with gold bows on the doors. Hardware store: a stepladder tree with chasing lights and tool ornaments, green and gold lights blinking along the awning, a wreath of wrenches and a snowman in a hard hat. Dojo: red and white paper lanterns under the eave that glow in turn, bamboo-and-pine arrangements in pots by the door, a wreath of belts in every belt colour, a snowman in a white uniform with a black belt and a red headband, a Santa hat on the training dummy and a potted pine with tiny twinkling lights. Gas station: red and green lights chasing round the canopy, an inflatable Santa and snowman tied down on the canopy roof, blinking multicoloured wire trees on the pump islands, wreaths with MERRY XMAS! on the price sign, HOT COCOA and MERRY CHRISTMAS banners in the windows, tinsel on the counter and a tabletop tree. Grocery: a Christmas tree lot on the east side (split-rail fence, cut trees, netted trees, a sales booth with a bell and prices, and zig-zag strings of twinkling bulbs), green twinkling tree outlines in the front windows, a tree of stacked fruit with a pineapple top and red bows, a gingerbread house on a display table, a dried-orange, pine cone and burlap-bow garland along the awning, and a cart corral in the back lot with candy-cane poles and a wreath.
- [x] **Christmas decorations (fifth pass), the side street houses, kept small and different from house to house:** warm twinkling eave lights, multicoloured chasing lights, red-and-white chasing lights, purple-and-pink blinking lights, icicle lights with blue-white tips, or just a wreath; wreaths with red, gold or blue bows; lantern lamp posts with holly garland and red bows on Holly Berry Lane; and a lit tree with a spiral of coloured lights, a gold star and presents on the Juniper Court island (`ChaseLights` tag, driven by `ChristmasLights.client.luau`).
  - **`ChristmasLights` (LocalScript):** animates every Folder or Model tagged `ChaseLights` within 260 studs. Its parts named `Bulb` have `LitColor` and `Step` attributes; the folder's `Mode` is `Chase` (a run of lit steps moves along), `Blink` (one step at a time) or `Twinkle` (random), with `Steps` and `Interval`. Unlit bulbs turn SmoothPlastic and dim. It picks up bulbs that stream in later.
- [ ] Snowfall using `ParticleEmitter`s attached to the camera area.
- [ ] Night lighting: `Lighting.ClockTime ≈ 0`, `Atmosphere` with fog, coloured Christmas lights.
- [ ] After the book is found, shift lighting to colder, darker tones.

**Audio**
- [ ] Ambient wind and distant bells.
- [ ] Footsteps on snow.
- [ ] Item pickup sounds.
- [ ] Enemy sounds (sleigh bells, hooves, spirit whispers, Evil Santa laugh).
- [ ] Ritual sounds (candle ignite, rumble, portal).
- [ ] Menu music and a creepy music-box version of a public-domain carol.
- [x] Group sounds into Music, Effects and Ambience so the Settings menu can control volume. `AudioMix.luau` (ReplicatedStorage.Modules, client) builds `SoundService.AudioMix`: an `AudioFader` each for Music, Ambience and Effects into a Master fader and the `AudioDeviceOutput`. Client scripts play through `AudioMix.Output(category)` or `AudioMix.Connect(source, category)` instead of making their own output. `SoundService.DefaultListenerLocation` is `None` and AudioMix puts an `AudioListener` on the camera, wired into Effects, so every 3D `AudioEmitter` follows the Effects volume.
- [x] Apply the menu's `MasterVolume` player attribute to all audio, including the sounds that already exist: cow moos (`CowMoo`), the bull (`BullSound`), and the dog and cat (`PetSound`). Old `Sound` objects (anywhere in Workspace, SoundService, ReplicatedStorage or the PlayerGui) are put in the `LegacySounds` SoundGroup, whose volume is Master × Effects.

### Technical Notes

- Only use audio you own or that is free to use in the **Creator Store**, or that is in the public domain. Don't upload copyrighted songs.
- Keep it **spooky, not gory** (NFR-03): scares come from sound, darkness, and surprise.

### Definition of Done

- POs confirm the game "feels like Christmas but scary," and there are no missing or overly loud sounds.

---

## Step 12 — Game Icon & Thumbnails

**Goal:** Create the experience icon and thumbnails shown on the Roblox website and app.
**Owner:** PO (concepts) · Dev (final asset & upload) · **Requirements:** —

The **icon** is the first thing players see in search results and on the home page, so it has a big impact on whether people click.

### Specifications

| Asset       | Size                     | Format       | Notes                                             |
| ----------- | ------------------------ | ------------ | ------------------------------------------------- |
| Icon        | **512 × 512 px** (square) | PNG or JPG   | Shown small and with rounded corners; keep subject centred |
| Thumbnails  | **1920 × 1080 px** (16:9) | PNG or JPG   | Up to 10; shown on the experience page            |

> Check the current [Roblox Creator Documentation](https://create.roblox.com/docs) for the latest sizes and rules before uploading, as they can change.

### Tasks

**1. Concept (Logan & Declan)**
- [ ] Each PO sketches **2–3 icon ideas** on paper.
- [ ] Team votes on a favourite. Suggested directions:
  - Evil Santa silhouette with glowing red eyes against a snowy night
  - The black book lit by a single candle
  - An evil reindeer peering through a frosted window

**2. Stage the shot in Studio (Sarah)**
- [ ] Build a small "photo set" scene with the characters/enemies posed.
- [ ] Turn on dramatic lighting (one strong light source, dark background).
- [ ] Hide the UI and capture a high-resolution screenshot.

**3. Edit the image**
- [ ] Open the screenshot in an image editor (free options: **Photopea**, **GIMP**, **Krita**, **Canva**).
- [ ] Crop to **512 × 512**, keep the main subject in the centre ~80%.
- [ ] Boost contrast and colour so it pops at small sizes (red, white and dark blue work well).
- [ ] Optional: add a short title. Avoid small text, since it becomes unreadable at icon size.
- [ ] Test by shrinking it to ~100 px. Can you still tell what it is?

**4. Thumbnails**
- [ ] Capture 3–5 gameplay shots at **1920 × 1080**: the town, the ritual, an enemy chase, the underworld.

**5. Upload**
- [ ] In Roblox Studio, open **Home → Game Settings → Basic Info**.
- [ ] Upload the icon and thumbnails, then **Save**.
- [ ] Wait for moderation approval (images show as pending until reviewed).

### Content Rules

- Don't use the Roblox logo or other games' characters/logos.
- Don't use copyrighted art or images from the internet. Use only your own screenshots and drawings.
- Don't use real photos of the team, their homes or their town; use in-game screenshots only.
- Keep it spooky but within Roblox Community Standards (no blood or gore).
- The icon must honestly represent the game.

### Definition of Done

- Icon and at least 3 thumbnails are approved by moderation and look clear on both phone and PC.

---

## Step 13 — Testing & Polish

**Goal:** A stable, fun, bug-free build.
**Owner:** PO (testing) · Dev (fixes) · **Requirements:** NFR-04, NFR-05

### Tasks

- [ ] Run the full test checklist from the [README](README.md#testing) on every build.
- [ ] Test on **PC, phone and tablet** (and console if available).
- [ ] Use Studio's **Test → Start (2 players)** for multiplayer bugs.
- [ ] Use the **MicroProfiler** (`Ctrl+F6`) to find frame-rate drops; target 30+ FPS on mobile.
- [ ] Track bugs in a simple list or GitHub Issues with labels: `bug`, `polish`, `blocker`.
- [ ] Known issue: the Output shows `rbxassetid://203785492 failed due to: Asset type does not match requested type` on every playtest. The ID is an audio clip ("Pop Close Sound"). A scan of every instance's asset properties, `Content` properties, values, attributes and script sources, in Edit and in a running playtest, found nothing using it, so it most likely comes from a Studio plugin or the tester's avatar. Check whether it still shows in the published game.
- [ ] Hold a **friends & family playtest** and collect feedback.

### Definition of Done

- No open `blocker` bugs, game completes start-to-finish on all target devices.

---

## Step 14 — Publishing

**Goal:** Release Nightmare in Cassmoor to the public.
**Owner:** Dev · PO (final sign-off)

### Tasks

- [ ] Fill in the experience **description** (use the repository About text).
- [ ] Complete the **Maturity & Compliance questionnaire** on the Creator Dashboard (required for horror themes).
- [ ] Set genre and supported devices.
- [ ] Final playthrough sign-off from Logan and Declan.
- [ ] **File → Publish to Roblox**, then set the experience to **Public**.
- [ ] Tag the release in Git as `v1.0.0`.
- [ ] 🎉 Celebrate with a team launch-night playthrough.

### Definition of Done

- The game is public, playable, and the team has played it together live.

---

## Dependency Map

```
Step 0 Setup
   └─▶ Step 1 Greybox ─┬─▶ Step 2 Menu
                       ├─▶ Step 3 Characters
                       └─▶ Step 4 Items ─┬─▶ Step 5 Black Book
                                         ├─▶ Step 6 Enemy AI ─▶ Step 7 Lure
                                         └─▶ Step 8 Throw
                         Steps 5 + 7 + 8 ─▶ Step 9 Ritual ─▶ Step 10 Underworld
                                                                  │
            Step 11 Atmosphere & Sound (can start after Step 1) ──┤
            Step 12 Icon (concepts any time; final after Step 11) ┤
                                                                  ▼
                                         Step 13 Testing ─▶ Step 14 Publishing
```

**Can run in parallel:** icon concept sketches (Step 12) and story writing for the book (Step 5) can start on day one. These are great early tasks for the Product Owners.

---

<p align="center"><i>Nightmare in Cassmoor · Implementation Plan · Maintained by the Nightmare in Cassmoor Team</i></p>
