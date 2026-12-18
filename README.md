# 🎄 Nightmare in Cassmoor

> *It was supposed to be a quiet Christmas. Then Logan opened the book.*

![Platform](https://img.shields.io/badge/platform-Roblox-000000?style=flat-square)
![Engine](https://img.shields.io/badge/engine-Roblox%20Studio-00A2FF?style=flat-square)
![Language](https://img.shields.io/badge/language-Luau-2C2D72?style=flat-square)
![Genre](https://img.shields.io/badge/genre-Holiday%20Horror%20%2F%20Adventure-8B0000?style=flat-square)
![Status](https://img.shields.io/badge/status-In%20Development%20(Greybox)-orange?style=flat-square)

---

Currently WIP: the whole story can be played from start to finish in the greybox town, ending included; some polish and the final art aren't done yet (see [To Do](#to-do)).

## Table of Contents

1. [Overview](#overview)
2. [Current Build](#current-build)
3. [Story Premise](#story-premise)
4. [Team](#team)
5. [Core Gameplay Loop](#core-gameplay-loop)
6. [Requirements](#requirements)
7. [Characters](#characters)
8. [Key Items](#key-items)
9. [Locations](#locations)
10. [Open Questions](#open-questions)
11. [Project Structure](#project-structure)
12. [Technical Notes](#technical-notes)
13. [Getting Started](#getting-started)
14. [How to Use Rojo](#how-to-use-rojo)
15. [Development Workflow](#development-workflow)
16. [Testing](#testing)
17. [Team Access](#team-access)
18. [Icon and Thumbnails](#icon-and-thumbnails)
19. [Publishing](#publishing)
20. [Roadmap](#roadmap)
21. [To Do](#to-do)
22. [License](#license)

---

## Overview

**Nightmare in Cassmoor** is a Christmas-themed horror adventure game built on Roblox. Players take on the roles of **Logan** and **Declan**, two kids whose holiday turns sinister after the discovery of a mysterious black book. To save Cassmoor, they must search the town for ritual components, survive encounters with evil spirits and the ghosts of Santa's elves, and confront a corrupted Santa and Rudolph, ultimately descending into the underworld to end the nightmare.

| Attribute       | Detail                                      |
| --------------- | ------------------------------------------- |
| Platform        | Roblox (PC, Mobile, Console)                |
| Genre           | Holiday Horror / Puzzle Adventure           |
| Perspective     | Third-person (default Roblox camera)        |
| Player Count    | 1–2 players (alone as Logan or Declan, or co-op as both) |
| Setting         | The town of Cassmoor, Christmas Eve        |
| Target Audience | All ages; spooky, not gory                  |


## Current Build

What you can play right now (December 2026):

- **Play as Logan or Declan**, alone or with a friend. Play asks how many players: alone you pick either boy; with two, you invite your friend and choose between you who is who (a boy that's taken greys out with the other player's name). Logan wears a red adidas hoodie, black jeans and green Crocs; Declan, the shorter one, wears blue glasses, a blue and yellow adidas hoodie, grey sweat pants and sneakers. Your boy's name shows over your head, and you stay him when you respawn. A server holds at most 2 players.
- **The opening scene.** Finding the strange black book in the Main House starts the nightmare for everyone: the screen flickers dark, sleigh bells ring far away, thunder cracks, Evil Santa laughs "Christmas is MINE!" with a red flash, and night falls over Cassmoor. Then the book opens. It's the quest log (the **Book** button or **B**), with its warning on one page and what must be done on the other, ticked off as you go. Until the book is found the candles and the lighter are "just ordinary" and Santa and Rudolph sleep through anything.
- **The whole story, start to finish.** Collect the black book, 5 candles and the lighter around town, perform the ritual at the stone circle (throwing the lighter to light its candles) to make the Magic Key, paddle the canoe up the creek to the Gate of the Underworld and unlock it, go down the River Acheron into the underworld and take the pillow from the Elysian Fields, then carry it to Santa's Lair and lead Santa and Rudolph back to the ritual site, where they turn good and jolly and Christmas is saved.
- **The ending.** Twenty seconds after Christmas is saved, Santa and Rudolph rise into the sky in a cloud of sparkles and fly home. Over the North Pole Santa's sleigh swoops in out of the sky with sleigh bells ringing and a trail of gold sparkles, Rudolph in front with his nose glowing, and lands in its place by the runway. Good Santa climbs out, Mrs. Claus comes out onto the porch to welcome him, Rudolph trots off in a puff of sparkles and appears in his stall ("Welcome home, Rudolph! ♥") and Santa settles into his armchair. Go and see him: talking to him starts Christmas morning for everyone. The screen fades to white, you wake by the tree in the Main House on a bright sunny morning, presents are heaped under it and under a great tree in Town Square, captions and Christmas music play, the credits roll, and then you can explore Cassmoor as long as you like.
- **Throwing the lighter.** Picking up the lighter puts it in your hand. At the ritual the candles appear on their stands and wait: hold to aim (the left mouse button, RT on a gamepad, or the THROW button on a touch screen), and a glowing arc shows where it will land; the longer you hold, the further it goes. Let go to throw it. Hit a candle and the flame leaps round all five and the ritual carries on. Miss, and you pick it up where it landed; lose it in water or off the edge of the world and it finds its way back to the altar.
- **Evil Santa and Rudolph** sleep in their lair in Frostbite Hollow. Get too close and they wake up and chase you; on foot they always catch you, so you need a snowmobile to escape. Carry the pillow and they follow you instead. At night (once the book is found) they also come out of the lair every few minutes and prowl the streets of Cassmoor ("The ground shakes..."): they chase anyone they can see within 90 studs, give up when they lose you, go home once they've caught someone or the prowl is over, and can't follow you into houses.
- **The elves' ghosts**: the black book turned Santa's three elves, Jingle, Twinkle and Pip, into evil ghosts: each looks like a very faint, see-through copy of the elf it was, with glowing red eyes and a trail of mist, floating just above the ground. They drift along loops of the town's roads at night. You hear them coming: a high, giggling whisper. One that sees you stops, giggles, its eyes flare and it taunts you ("No presents for you! Hee hee!"), then it swoops at you in a straight line; dodge aside or get behind a wall, because if it reaches you it catches you. When the ritual is done they're good again: each ghost bursts into gold sparkles, turns solid again and drops to the ground, says they're free, and pops home to the North Pole.
- **Evil spirits**: five ghosts haunt Town Square, the school, Cassmoor Woods, the Log Cabin and Holly Berry Lane at night. They're only visible up close, whisper, and float straight through walls towards you. A touch doesn't catch you, but chills you: the screen frosts over and you're slowed for 3 seconds.
- **Being caught** (by Santa, Rudolph or an elf's ghost) brings you back at your last checkpoint with your items, and nothing can catch you again for a few seconds after. Nobody can catch you while you ride a snowmobile or carry the pillow, the elves' ghosts turn good again once the ritual is done, and the spirits vanish once Christmas is saved.
- **A big snowy town to explore**, all decorated for Christmas: the Main House (your home, with a dog and a cat), the pizzeria, the school, the police station, five Town Square shops you can walk into and take things from, three side streets of houses, a farm with cows, a bull and chickens, an old farmhouse, the Log Cabin, the Modern House, a pine forest with animals, a campsite and a tree house, the Town Park with a playground and crayfish, and the Public Works garage with snow plows and snowmobiles.
- **A Christmas lights sleigh ride.** At the west end of the Market Crossroad, by the Town Square shops, a red sleigh with garland, bells and lanterns waits at its SLEIGH RIDES stand, hitched to two horses (a bay and a grey) in red winter blankets with white fur trim, bell collars, plumes and striped leg warmers. Press **E** to climb in the back (playing alone, the other boy climbs in beside you) and Mr. Pemberton, the driver in his tailcoat, top hat, red scarf and moustache, sets off slowly on his own round every street with Christmas lights: the Town Square, up Main Street, round Holly Berry Lane, Cedar Bend Road and Juniper Court, past the police station, out Hemlock Road to the country homes on Fox Hollow Road and its courts, back past the Modern House and the shops to the stand (about 11 minutes). Night falls as you climb in. The sleigh bells jingle, the hooves clop and the horses whinny and snort, and Mr. Pemberton says something about each place as you pass it. Santa, Rudolph, the elves' ghosts and the spirits all keep away while the sleigh is out, and the snow plows wait behind it. Get off whenever you like with the **Get off** button, **X**, **B** on a gamepad or by jumping: you're set down beside the sleigh, and once nobody is left on it the sleigh goes back to its stand.
- **The DOOOM house.** Off Frostbite Pass Road, a THE DOOOM HOUSE sign and a mailbox mark a short rutted dirt lane that climbs to a turnaround in a snowy clearing on the west side of the pass, hidden among very tall, dense spruces. The cabin is built of logs with a dark metal roof, a stone chimney, a log porch, stacked woodpiles along the side and a stepping-stone path from the turnaround to the steps. A red NO SOLICITING sign hangs on the front door. Two dogs sit on the porch: a brown standard poodle with a white bib, which trots up to greet you with a happy yip and a wag, follows you about and lets you pet it (**F**, Y on gamepad), and a grey-and-white Old English Sheepdog, who stands up and barks at anyone who comes near the house. Visit three times and she gets used to you: the next time you come she stops barking, noses the front door open, goes in to her bed by the fireplace and lets you pet her (**G**, B on gamepad). She also farts now and then. Inside, the great room has a crackling stone fireplace, a long plank dining table with ten chairs and no couches at all; the big kitchen has a sage-green island with napa cabbage and gochugaru, a range with a hood, onggi crocks and two fridges, one of them a flowery kimchi fridge with a KIMCHI ONLY! / 김치 전용 sign taped on it. Down the hall are an art studio (easels with a dog portrait and a mountain landscape in progress, a paint-spattered drop cloth, a work table, a supply shelf and canvases leaning on the wall), a server room (four racks of servers with twinkling status lights, a desk with five monitors full of code and graphs, a gaming chair and a portable air conditioner), a large bathroom with a double vanity crowded with Korean skincare (toners, essences, serums, ampoules, sunscreens, sheet masks, cushion compacts and a little pink skincare fridge) and shelves of more over the toilet, and a bedroom with just two queen mattresses on the floor with duvets and pillows. There are rugs everywhere and dog beds in every room. It's the one place in Cassmoor with no Christmas decorations at all.
- **Creepy places**: Castle Dreadmoor on its hill at the end of Wraithwood Road, hiding the ritual site behind tall stone walls, a moat and a drawbridge, with boulders, swinging spiked logs and fire-breathing gargoyles on the way in (or find the magic wand in the gazebo at Creek Spring and they all fall still); Frostbite Pass and the dark, foggy Frostbite Hollow with ghost deer, owls and swaying trees, and Santa's Lair with dolls that watch you when you look away.
- **The underworld**: the River Styx with Charon's ferry, Cerberus, the Asphodel Meadows and Lethe, the fire river, Tartarus, the Palace of Hades and the Elysian Fields.
- **The North Pole**, Good Santa's secret village, hidden at the end of a hedge-lined lane and a candy-cane path through the forest, where Mrs. Claus waits for Santa, the three elves come home once the ritual is done, and Santa and Rudolph come home once Christmas is saved.
- **Things to ride**: a bicycle, snowmobiles, a canoe that goes almost everywhere the creek goes, and Charon's ferry.
- **A live map** (minimap and full map on **M**) that only shows the places, roads, snowmobile trails and creek you've found, with a "Discovered" pop-up for each new place and a compass (N, E, S and W round the minimap and a compass rose on the full map).
- **Upstate New York countryside**: gentle rolling snowy hills rise everywhere between the houses, roads and fields (the town itself stays flat), with woodlots of pines and bare trees on them and taller wooded ridges all round the edge of the map. **Hemlock Road** runs parallel to Main Street on the west side of town, and **Fox Hollow Road** loops off it up into the western hills, winding past farms, a frozen pond and a dozen country homes, with three dead-end courts (Sugarbush Lane, Birch Court and Tamarack Court) that end in turnarounds. Snowy cornfields fill some of the open land, one with a corn maze and a pumpkin patch beside it.
- **Snowmobile trails**: the groomed **Cassmoor Loop** (C1) runs right round the outside of town through the hills, crossing the creek and the gorge on wooden trail bridges, with four numbered side trails: the **Trailhead Spur** (11) from the Public Works lot, the **East Hills Trail** (12), the **Summit Spur** (13) up to the Summit Overlook with its bench, and the **West Ridge Trail** (14) across the western hills. Orange diamond markers on stakes line every trail (some with the trail number), junction signs show which trail goes where, STOP signs stand where a trail meets a road and yellow SNOWMOBILE CROSSING signs warn drivers, and a roofed kiosk at the trailhead lists the trails.
- **Checkpoints** along the way (Town Square, the Main House's front yard, the Police Station, the School, the Log Cabin, the Modern House, Maple Hollow Farm, the Town Park, the ritual approach, Frostbite Pass, the Frostbite Hollow archway, the lair path, North Pole Lane, Creek Spring and the Elysian Fields): each is a round stone pad with a snowy rim and an ice snowflake. The snowflakes glow a faint cold blue until you reach one; yours glows warm gold with a burst of sparkles. Once you reach one you come back there when Santa and Rudolph catch you, and you keep your items.
- **A main menu** over a slowly drifting view of Castle Dreadmoor, with Play, Settings (master, music, sound effects and ambience volume), Credits and Quit.

Still to do: polish, the final art and some open story decisions. See [To Do](#to-do).


## Story Premise

On Christmas Eve in the quiet town of Cassmoor, Logan stumbles across a **strange black book**. Opening it awakens something that should have stayed buried: **Evil Santa** and his **Evil Reindeer** rise, and **evil spirits** begin to haunt the town.

The book holds the only way to stop them: a **ritual**. Logan and Declan must gather **candles**, track down a **lighter**, and use a **pillow** as a lure to draw the enemy into the ritual circle. In the final confrontation, they must **throw the lighter** to seal the darkness back into the **underworld** before Christmas morning.

In the game as it is now, the ritual makes a **Magic Key** that opens the **Gate of the Underworld**; deep in the underworld lies the **pillow**, and carrying it leads Santa and Rudolph back to the ritual circle, where they turn good again. Freed by the ritual, Santa's three elves, who had been turned into evil ghosts haunting the town's roads, take solid form again and find their way home to the North Pole. The lighter is thrown at the ritual's candles to light them. Once Christmas is saved, Santa and Rudolph fly home to the North Pole, and talking to Santa there brings Christmas morning.

> ⚠️ *Narrative is in draft. Story beats are subject to change following Product Owner review.*


## Team

| Name   | Role(s)                   | Responsibilities                                                       |
| ------ | ------------------------- | ---------------------------------------------------------------------- |
| Logan  | Product Owner & Tester    | Defines features and story, prioritises backlog, playtests builds      |
| Declan | Product Owner & Tester    | Defines features and story, prioritises backlog, playtests builds      |
| Sarah  | Software Developer        | Implementation, scripting (Luau), world building, technical direction  |


## Core Gameplay Loop

```
 ┌──────────────┐    ┌──────────────┐    ┌──────────────┐    ┌──────────────┐
 │ Find the     │──▶ │ Collect the  │──▶ │ Get into     │──▶ │ The ritual:  │
 │ black book   │    │ 5 candles    │    │ Castle       │    │ throw the    │
 │ (night falls)│    │ & the lighter│    │ Dreadmoor    │    │ lighter      │
 └──────────────┘    └──────────────┘    └──────────────┘    └──────┬───────┘
                                                                     │ Magic Key
 ┌──────────────┐    ┌──────────────┐    ┌──────────────┐    ┌──────▼───────┐
 │  Christmas   │◀── │ Santa comes  │◀── │ Lure Santa & │◀── │ Underworld:  │
 │  morning     │    │ home to the  │    │ Rudolph into │    │ fetch the    │
 │  (credits)   │    │ North Pole   │    │ the circle   │    │ pillow       │
 └──────────────┘    └──────────────┘    └──────────────┘    └──────────────┘

   All the way through: avoid Santa and Rudolph, the elves' ghosts and the spirits.
   If one catches you, you're back at your last checkpoint with your items.
```

1. **Start.** Press **Play**, choose 1 or 2 players and pick Logan or Declan. Playing alone, the boy you didn't pick follows you around. You start on the Main House porch on a quiet afternoon, and nothing hunts you yet.
2. **Find the black book** on the old writing desk in the Main House. The opening scene plays for everyone, night falls and the book opens as the quest log (**Book** button or **B**), which ticks off each step. From now on the candles and the lighter can be taken, and the enemies come out: Santa and Rudolph prowl the streets, the ghosts of Santa's three elves float along the roads and five spirits haunt the town.
3. **Collect** the 5 candles and the lighter around town. Items are shared by both players. Walk over checkpoints on the way so that being caught brings you back nearby.
4. **Get into Castle Dreadmoor** at the end of Wraithwood Road: dodge the boulders and swinging logs on Boulder Run, crank the drawbridge down at the winch and cross between the gargoyles' fire. If you pick up the magic wand from the Creek Spring gazebo first, the boulders, logs and gargoyles stop and the moat's alligators fall asleep.
5. **Perform the ritual** at the altar in the courtyard (hold **E** with the book, the candles and the lighter). The candles appear on their stands and wait: **throw the lighter** at them to light them. The runes blaze and a giant **Magic Key** forms. The ritual also sets Santa's three elves free: their ghosts turn back into solid elves, who go home to the North Pole.
6. **Open the Gate of the Underworld** in the cliff over the creek's last pool, beside Santa's Lair: paddle the canoe up the creek from the Cassmoor Woods pond (or walk up and swim the last bit) and use the key on the lock.
7. **Fetch the pillow.** Go down the River Acheron, cross the Styx, get past Cerberus, the Asphodel Meadows and the fire river to the Elysian Fields, and take the pillow from its shrine. A portal there takes you back to the gate pool.
8. **Lure Santa and Rudolph.** Carry the pillow into their lair, or near them while they prowl. They follow you instead of chasing, and nobody can catch whoever carries it. Lead them back to the stone circle in the castle courtyard, where they turn good and jolly. **Christmas is saved**, and the spirits vanish.
9. **See them home.** Santa and Rudolph rise into the sky and fly home. At the North Pole (at the end of North Pole Lane and the candy-cane path) Good Santa arrives, Mrs. Claus welcomes him on the porch, Rudolph is back in his stall and Santa sits in his armchair.
10. **Christmas morning.** Talk to Santa. Everyone wakes by the Main House tree on a sunny morning with presents at home and in Town Square, the credits roll, and you can keep exploring Cassmoor as long as you like.

## Requirements

Requirements are prioritised using the **MoSCoW** method: **M**ust have, **S**hould have, **C**ould have, **W**on't have (this release).

### Functional Requirements

| ID    | Requirement                                                                 | Priority | Status      |
| ----- | --------------------------------------------------------------------------- | -------- | ----------- |
| FR-01 | Main menu (Play, Settings, Credits, Quit)                                   | Must     | 🟡 In Progress |
| FR-02 | Logan and Declan as playable main characters                                | Must     | ✅ Done     |
| FR-03 | Opening event: Logan discovers the strange black book, which starts the nightmare (opening scene, night, quest log) | Must     | ✅ Done     |
| FR-04 | Collectible candles placed throughout the map                               | Must     | 🧪 In Testing |
| FR-05 | Findable lighter (small but clearly visible; must not be frustrating to locate) | Must | 🧪 In Testing |
| FR-06 | Pillow item used to lure the enemy                                          | Must     | ✅ Done |
| FR-07 | Ritual scene requiring all collected items to complete                      | Must     | ✅ Done |
| FR-08 | Throwable lighter mechanic used during the ritual (thrown at the candles to light them) | Must     | ✅ Done     |
| FR-09 | Evil Santa enemy with AI behaviour (wakes and chases from the lair, prowls the town at night, follows the pillow) | Must     | ✅ Done |
| FR-10 | Evil Reindeer enemies with AI behaviour (Rudolph, with Santa) | Must     | ✅ Done |
| FR-11 | Evil spirit enemies roaming the world (five spirits, and the ghosts of Santa's three elves on the roads) | Should   | ✅ Done |
| FR-12 | Underworld level / zone                                                     | Should   | ✅ Done |
| FR-13 | Live map (minimap and full map on **M**) showing where you are, which only shows the places you have visited | Should | 🧪 In Testing |
| FR-14 | Canoe, snowmobiles and bicycle to get around                               | Could    | 🧪 In Testing |
| FR-15 | The North Pole: Good Santa's village, with Mrs. Claus, the elves coming home after the ritual, and Santa and Rudolph coming home at the end | Could    | 🧪 In Testing |

### Non-Functional Requirements

| ID     | Requirement                                                             | Priority | Status     |
| ------ | ----------------------------------------------------------------------- | -------- | ---------- |
| NFR-01 | Christmas theme across environment, lighting, and UI                    | Must     | 🟡 In Progress |
| NFR-02 | Sound effects for items, enemies, ambience, and ritual                  | Must     | 🟡 In Progress |
| NFR-03 | Spooky but age-appropriate tone (no gore)                               | Must     | 🟡 In Progress |
| NFR-04 | Stable performance on mobile devices (target 30+ FPS)                   | Should   | 🔲 Backlog |
| NFR-05 | Compliance with Roblox Community Standards and experience guidelines    | Must     | 🔲 Backlog |

**Status Legend:** 🔲 Backlog · 🟡 In Progress · 🧪 In Testing · ✅ Done

## Characters

### Playable

| Character  | Description                                                                 |
| ---------- | --------------------------------------------------------------------------- |
| **Logan**  | Main character. Finds the strange black book that sets the story in motion. Red adidas hoodie over a blue plaid shirt, black jeans and green Crocs, swept brown hair. |
| **Declan** | Main character. Logan's partner in stopping the nightmare. Shorter than Logan; blue glasses, blue and yellow adidas hoodie, grey sweat pants and sneakers, short curly brown hair. |

Both have a player-avatar body (the ROBLOX Boy body with the classic round head) instead of Roblox's blocky default, with their own classic face: Good Intentioned for Logan, Silly Fun for Declan. Their bodies, faces and outfits are catalog items listed in `CharacterLooks.luau`; swap an item's id there to change how they look.

### Antagonists

| Character          | Description                                                       |
| ------------------ | ----------------------------------------------------------------- |
| **Evil Santa**     | A corrupted version of Santa Claus and the primary antagonist. In the game now: a giant Santa asleep on his throne in the lair who wakes in red smoke when you get close, shrinks to fit the tunnel and chases you out, faster than you can run. At night he also prowls the town's streets with Rudolph. The pillow lures him, and leading him into the ritual circle turns him good and jolly. |
| **Evil Reindeer**  | Santa's twisted herd; hunts the players around Cassmoor. In the game now: Rudolph, who wakes, chases, prowls and is lured and turned good with Santa. |
| **Evil Spirits**   | Spectral entities released by the book; five of them haunt the town at night, wailing ghosts that only show up close and chill whoever they touch. Santa's three elves were turned into evil ghosts too: faint, see-through copies of themselves with glowing red eyes, they float along the town's roads, giggle and taunt you, and swoop to catch you, until the ritual turns them back into solid elves. |

### Friendly & Ambient

| Character                | Where             | Behaviour                                                                 |
| ------------------------ | ----------------- | ------------------------------------------------------------------------- |
| **German Shepherd**      | Main House porch  | Walks up to players near the house and follows them inside; press **G** (B on gamepad) to pet it. |
| **Orange & white cat**   | Main House porch  | Walks up to players near the house and follows them inside; press **F** (Y on gamepad) to pet it. |
| **Tabby cat**            | Log Cabin porch   | Walks up to players in the cabin's front yard and follows them inside; press **F** (Y on gamepad) to pet it. |
| **Fluffy white cat**     | Modern House front step | Walks up to players in the front yard and follows them inside; press **F** (Y on gamepad) to pet it. |
| **Standard Poodle**      | DOOOM house porch | Brown with a little white. Sits on the porch; trots up to greet players near the house with a yip and a wag, follows them inside, and sits back down when they leave; press **F** (Y on gamepad) to pet it. |
| **Old English Sheepdog** | DOOOM house porch | Grey and white. Stands up, turns to face anyone near the house and barks at them, then sits back down once they've gone. After your first three visits she's your friend: when you come back she stops barking, opens the front door, goes in to her bed by the fireplace and lets you pet her (**G**, B on gamepad); she goes back out to the porch when you leave. Anyone she isn't friends with yet just gets a woof. She farts every so often when someone's near. |
| **Cows**                 | Cow pasture       | Moo when a player comes near; can be tipped over and get back up. They walk about, graze, eat hay at the round-bale feeders, walk down the muddy banks to drink from the creek, and cows on the barn side of the creek wander up the fenced lane into the barn to stand in a stall and eat from the trough. |
| **Chickens**             | Barn chicken coop | Seven hens and a rooster peck, eat, drink, cluck, roost and hop into the nest boxes to lay eggs (with a cackle); the rooster crows. Press **E** at a nest box to collect its eggs, which go in the basket on the bench, and a sign counts them. |
| **Bull**                 | Cow pasture       | Too heavy to tip. Trying makes it chase you for a few seconds inside the pasture and throw you if it catches you (no damage). |
| **Crayfish**             | Town Park creek   | Crawl along the creek bed and dart backwards to hide when you move close. Stand still and the curious ones creep up to you: press **E** to catch one and hold it. Click to make it snap its claws, click by the creek to let it go, or drop it with **Backspace**, **B** on a controller or the round **Drop** button on a phone or tablet (a hint at the bottom of the screen shows which). A dropped crayfish sits on the ground until someone picks it up (**E**) or it scurries off. |
| **Mrs. Claus**           | Santa's House, North Pole | Always kind. She waits at home for Santa to come back: she keeps going back to the front window to look out for his sleigh, and in between warms her hands at the fire, checks the Nice List, knits in the rocking chair by the tree, stirs the cocoa on the stove and rolls out gingerbread, saying something to herself in a speech bubble now and then. Press **E** (Talk) and she stops, turns to you and talks; what she says changes once the elves are home, once Christmas is saved, once Santa is home and on Christmas morning. When Santa comes home she goes out onto the porch to welcome him. |
| **The elves: Jingle, Twinkle and Pip** | Elves' bedroom, Santa's House | Not there at first: Santa's three elves were turned into evil ghosts that haunt the town's roads. Once the ritual is done they turn back into solid elves where they are, pop home, appear in a burst of sparkles just inside the village gate, walk up to Santa's House, let themselves in and go to their bedroom. From then on they play checkers together at the little table, rummage in the toy chest, straighten their hats on the hooks and sleep in their own beds (Zzz). Press **E** (Talk) and each one says something of its own. |
| **Santa's reindeer**     | Reindeer barn, North Pole | Dasher, Dancer, Prancer, Vixen, Comet, Cupid, Donner and Blitzen stand in their named stalls. Rudolph's stall is empty, waiting for him to come home; once Christmas is saved he's back in it, his red nose glowing, under a "Welcome home, Rudolph! ♥" sign. |
| **Good Santa**           | Santa's House, North Pole | Only there at the end: once Christmas is saved he flies home in his sleigh with Rudolph pulling it, lands by the runway, greets Mrs. Claus on the porch and sits down in his armchair. Press **E** (Talk): the first time anyone talks to him, he thanks you by name and sends you home to bed, and Christmas morning begins. |
| **Charon, Cerberus and the shades** | The underworld | Charon rows his ferry across the Styx and you can ride it; Cerberus's three heads watch you and growl, and you can pet him; shades of the dead queue on the shore and drift through the Asphodel Meadows. |


## Key Items

| Item                   | Purpose                                     | Design Notes                                               |
| ---------------------- | ------------------------------------------- | ---------------------------------------------------------- |
| 📕 **Black Book**      | Story trigger; contains ritual instructions | All black, cover, pages and all, with faint violet symbols glowing on it: a ring of runes round an eye on the cover, and runes down the spine. On the old writing desk in the Main House. Picking it up starts the nightmare and opens it as the quest log |
| 🕯️ **Candles**         | Required ritual component                   | 5 for now (placeholder): in the pizza oven, on the Modern House workbench, on a hay bale inside the farm barn by the cattle door, on the Log Cabin bookshelf, and on the dock by the canoe on the woods pond |
| 🔥 **Lighter**         | Thrown at the ritual's candles to light them | Small, with a flame and glow; on the bench in the Police Station's holding cell. Picking it up puts it in your hand (`Lighter_Tool`) |
| 🛏️ **Pillow**          | Lure for Santa and Rudolph                  | Plump rose-pink velvet with gold piping, gold buttons and a gold tassel on each corner; on a pedestal in a marble shrine in the Elysian Fields, deep in the underworld. Whoever picks it up carries it in their hands; Santa and Rudolph follow it and can't catch whoever holds it |
| 🗝️ **Magic Key**       | Opens the Gate of the Underworld            | A giant golden key with a glowing gem, made by the ritual   |

## Locations

| Location         | Description                                                       |
| ---------------- | ----------------------------------------------------------------- |
| **Cassmoor**    | Fictional snow-covered Christmas town; primary exploration area. Not based on any real location. |
| **Main House**   | The characters' home, where the book is found. Players start on its porch, where the family dog and cat live. A red bicycle leans against the porch beside the steps: hold **E** to ride it, a little faster than running. The backyard has a stone well with a little shingled roof: press **E** to wind the bucket down and draw it up full of water. It also has a crackling fire pit with five colourful Adirondack chairs you can sit in (**E**) and a water bucket you can fill and use to put the fire out (hold **E** to light it again), an above-ground pool closed up for winter under a snowy cover, and a red pole barn with sliding doors at the end of a gravel driveway from Main Street; inside are a workbench, shelves, hay bales, a ride-on mower and the pool's beach ball and noodle, put away for winter. You can walk inside the ground floor: a living room with a fireplace and eight red and green stockings, a Christmas tree with presents, a dining room with a chandelier, a bookshelf, a grandfather clock, and the old writing desk where the book was found. On the south side a covered patio with a table and four chairs sits under the parents' wing. Stairs lead up to the upstairs: a hallway, Mom and Dad's main bedroom (a king bed with a headboard, nightstands with lamps, a dresser with a mirror, a wardrobe, a bench, an armchair by the window and a plant), Logan's room (a blue gamer room, roomy enough to walk past the bean bag, with a bed, a black gaming desk with glowing blue edges, three monitors backlit in neon blue, a black keyboard with glowing keys, a gaming mouse, headphones on a stand, a game console and controller, a stack of video games with *Nightmare in Cassmoor* on top, a gaming PC under the desk, a gamer chair you can sit in, a neon blue "Logan" sign over the desk, a blue LED strip round the ceiling, a landline phone, a bookshelf, a toy chest, a space poster, a giant blue bean bag chair you can sit in, a closet full of sneakers and his pet corn snake, which sways and flicks its tongue in a glass tank), a sage-green bathroom (a tub, a vanity and mirror, and a toilet you can sit on with **E** that farts, and flushes when you get up) and Declan's room (green, with a bed, a dresser, a desk with a lamp, books and a toy dinosaur, a bean bag, a Big City Greens poster, a mounted deer head and a singing bass on the wall: press **E** on its red button and it turns its head out, flaps its tail and sings a happy whistling tune that everyone nearby hears). Decorated for Christmas with electric candles and wreaths in the windows, a garland on the porch and lanterns along the front walkway. |
| **Cow Pasture**  | A big fenced winter field set well back from the road, with cows and a bull. Cassmoor Creek runs through the middle, with muddy ramps down the banks where the animals drink. Round bales sit in ring feeders around the field, and a gate on the south fence opens from the road. For Christmas, warm gold lights run along the top of the whole fence and chase each other round the field, red bows hang on the gate and corner posts, and a lit MERRY CHRISTMAS arch stands over the gate. |
| **Maple Hollow Farm** | At the east end of the pasture, up a gravel lane over a little bridge. A fenced cattle lane runs from the pasture gate into a big red barn with a gambrel roof, and a tall silo stands right beside it. Inside are five cow stalls with hay troughs, a water trough, lamps, a hayloft full of bales (climb the ladder) where an icy stone portal hums and swirls beside the hay: walk through it and you come out at the gravel clearing in front of Frostbite Hollow (and the portal there brings you back up to the loft), big sliding doors that start open, and a chicken coop with a hen house where the chickens lay eggs you can collect. Outside are a hay wagon and stacks of bales. |
| **Farmhouse** | A big old-style white clapboard farmhouse with a red tin roof, stone foundation and brick chimney, on a hill east of the farm. Rocking chairs sit on the front porch and on the back porch by the back door (with a washtub, firewood and a milk can), and a stone well stands in the back yard (press **E** to draw water). You can walk inside: a roomy parlor with a crackling fireplace, a rocking chair, a settee, a bookshelf and a pump organ (press **E** to play it: it plays Jingle Bells for everyone nearby while its keys and pedals move); a bedroom with an iron bed, patchwork quilt, two nightstands, a washstand, dresser and wardrobe; a kitchen with a wood cookstove, pump sink, icebox, flour barrel and butter churn; a dining room with a table set with a pie and a sideboard; a long hall with a grandfather clock and a crank telephone; and, through a door in the bedroom, a bathroom in a tin-roofed wing on the west side with a clawfoot tub full of bubbles (press **E** to sit in it), a pull-chain toilet (press **E** to sit on it: it farts, and when you get up the chain gets a tug and it flushes), a pedestal sink with a mirror and wall lamps, a towel rack and a linen cupboard. Press **E** to sit in the chairs, the settee and the bed. Sit in a rocking chair and it rocks you back and forth, creaking as it goes. Decorated for Christmas in an old-fashioned farm style: big coloured vintage bulbs along the eaves and porch roofs, pine garland with burlap bows on both porches, a grapevine wreath on the front door, tin barn stars ringed with lights on both gables, a hay-bale reindeer in a red scarf and an old sled loaded with presents in the front yard, and inside a candle-lit tree with popcorn and cranberry strings, a tin star and brown-paper presents tied with twine, and a cedar garland with pine cones, orange slices and two knit stockings on the mantel. |
| **Modern House** | White two-storey house decorated for Christmas, with a walk-in, glass-fronted living room (and a Christmas tree) (Metallica posters, black leather couch, guitar and amp, plus a welding workbench with a welding helmet, welding torch, welder, gas cylinder, blowtorch and a pegboard of tools), a charcoal garage and a black sports car in the driveway. A fluffy white cat lives by the front door. |
| **CassMoor School** | Two-storey red-brick school with a bell tower, white columns, a flagpole and a sign by the road. Decorated for Christmas with paper snowflakes in every window, candy-cane-striped columns, a paper chain on the porch, a wreath on the bell tower and a big outdoor tree with oversized ornaments. You can walk inside: a hallway with lockers and a trophy case, a classroom with rows of desks and a chalkboard, and an art room with group tables. |
| **Log Cabin**    | Cabin with a green roof, stone chimney and front porch, decorated for Christmas inside and out. Its fenced front yard is full of flowers, with a stone walkway to the door; a tabby cat lives on the porch. You can walk inside: a software developer's desk with four monitors showing code, a bookshelf, a sneaker wall of Nike shoes, and Pearl Jam and Beyoncé posters. |
| **NY Pizzeria**  | Pizza place across Main Street from the Main House, with an outdoor patio. You can walk inside: checkered floor, tables, a counter with a pizza display, a menu board and a brick pizza oven. Decorated for Christmas with a Santa hat on the sign, red and green tinsel swags on the patio railing, striped light poles and small lit potted trees. |
| **Cassmoor Police Station** | Two-storey blue and grey station on Main Street with a glass entrance, canopy and blue lamps, a flagpole and a parking lot with a police car. You can walk inside the ground floor: a lobby with waiting benches, a front desk, officer desks, a WANTED board and a holding cell. Decorated for Christmas with blue and white lights, a light tree around the flagpole, wreaths, a snowman in a police hat and a toy drive box full of presents. |
| **Cassmoor Woods** | Snowy pine forest just west of the Town Square, reached by a trail from Main Street. In the middle is a pond with a dock and a red canoe: hold **E** to get in and paddle it (W/S to paddle, A/D to steer) anywhere the creek goes, up both branches to the moat, over the waterfall and through the tunnel, down the gorge, under the brick wall, up the little steps of the creek through Frostbite Pass and under the iron fence to Santa's Lair, and back up the waterfalls. Jump to get out and you step onto the nearest bank. |
| **Pine forest** | A dense pine forest across the creek behind the Main House backyard, with tall bare trunks under the canopy. The forest floor is bare earth, moss and patches of snow, covered with sticks, pine cones, mossy fallen logs with bracket fungus and mossy boulders. White-tailed deer (a buck and two does), a red fox, a raccoon, wild turkeys, cottontail rabbits and gray squirrels wander about, graze, peck and sniff, and run off if you get close (a running deer flags its white tail). Beetles and ladybugs crawl over the ground, ants march along the logs, gnats hover in clouds and mourning cloak butterflies flutter about, and birds chirp in the trees. You can sit on the fallen logs (**E**). A footbridge crosses the creek behind the pole barn to a clearing with a campsite: an orange tent with two sleeping bags you can sleep in (**E**, jump to wake up), a crackling campfire ringed by two logs you can sit on, a firewood pile, a cooler and a backpack. You can pick up the lantern, flashlight (it lights up in your hand), marshmallow stick, canteen and water bucket (**E**). Click with the bucket by the creek to fill it, then click near a lit fire (here or in the Main House backyard) to put it out with a hiss of steam; hold **E** on the fire to light it again. Gear you drop goes back to camp after two minutes. A dirt trail leads from the bridge past the campsite to the north end of the forest, where a tree house sits on a giant trunk high above the pines: climb the ladder up to the edge of the deck and step off onto it (to come down, walk off the deck toward the ladder and keep walking) to a lookout cabin and press **E** on the telescope to look at Frostbite Hollow (look around with the mouse, a drag or the right stick, zoom with the scroll wheel, the +/- buttons or the bumpers, and press Space, B or X to stop). |
| **Countryside hills** | Snow-covered hills dotted with pine trees at the edges of town: two ridges past the south end of Main Street, two past the north end of Main Street, one on the east side and one at the west end of the Market Crossroad. All round them the land rolls in gentle snowy hills like upstate New York, flat only where something's built, with woodlots of pines and bare trees on the hills and taller wooded ridges beyond the edge of the map. |
| **Fox Hollow Road** | A country road that loops west off Hemlock Road into the hills and back, winding up and down with the land. It passes a roadside farm stand (maple syrup, eggs and firewood, with an honour box), a single-wide trailer, a log home with a stone chimney, **Fox Hollow Farm** (a white farmhouse with a porch, a red gambrel barn with a silo, wrapped hay bales and a split-rail fence), a red colonial and **Miller's Pond**, frozen over with cattails, rocks, a bench and a THIN ICE sign. Three dead-end courts branch off it, each with a DEAD END sign, a STOP sign and a snowy island with a spruce in its turnaround: **Sugarbush Lane** climbs to a sugar shack steaming in a grove of tapped maples with sap buckets, a Cape Cod and a ranch house; **Birch Court** has a navy colonial, a yellow Cape Cod and a sage ranch; **Tamarack Court** has a ranch with a garage, a double-wide with a deck and an old farmhouse. The homes sit well back from the road on level yards, each with its own colours, lit windows, a gravel driveway up to a parking apron, a numbered mailbox and a woodpile, and some have smoking chimneys (there's a snowman and a swing set too). Every home has its own Christmas display outside, spread across its front lawn, with its own roof lights and its own path lights along a paved front walk from the steps to the drive: the hunter's single-wide has a crooked string of old multicoloured bulbs (a few burnt out), a wire deer family, ground lanterns down the walk, a lit bare tree, a light-up Santa by the firewood and a SANTA STOP HERE! sign; the rustic log home has warm white bulbs, greenery and lit stars hanging along the porch, shepherd's-hook lanterns down the walk, log reindeer pulling an old sleigh full of presents and warm-lit spruces; Fox Hollow Farm has red and green bulbs, plaid-bowed garland along the porch, a lit nativity stable, a wire reindeer and sleigh, red mesh-lit shrubs, a decorated tree and paper-bag luminarias down the walk and drive; the red colonial is all white, with white bulbs along the eaves and gables, a candle in every window, a lit garland round the door, frosted glowing orbs down the walk and drive, wire angels, a white wire deer herd, white-lit trees and white mesh-lit shrubs, washed in white floodlight; the Sugarbush Lane Cape Cod has little multicoloured lights round the roof, lit cone trees down the walk, carollers round an old lamp post and snowmen; the Sugarbush Lane ranch is retro, with blinking bulbs, every window outlined, a row of glowing plastic figures, candy canes down the walk, a toy train and Santa's sleigh on the roof; the Birch Court colonial is a blue-and-white winter wonderland, with blue icicle lights, snowflake stakes down the walk and drive, wire polar bears, a giant inflatable polar bear, blue mesh-lit shrubs and cold blue floodlight; the Birch Court Cape Cod is a sweet shop, with red-and-white bulbs, a candy-striped arch, giant lollipops and gumdrops down the walk, peppermints, an inflatable gingerbread man, pastel spiral trees and a CANDY CANE LANE sign; the Birch Court ranch has white icicle lights, glowing star stakes down the walk, a snowman family with a snow dog, a snow fort, lit wire snowmen, green mesh-lit shrubs and a SNOWMAN CROSSING sign; the Tamarack Court ranch is Santa's workshop, with chasing lights, the garage door outlined and bowed, mini lamp posts down the walk, elves at work round Santa, a NORTH POLE signpost, a mailbox for letters to Santa, presents and a toy train; the double-wide is an inflatable party, with big multicoloured bulbs, giant bulb stakes down the walk, an inflatable Santa, snowman, penguin, reindeer, polar bear, gingerbread man and snow globe, and a laser projector; and the Tamarack Court farmhouse is lit up so you could see it from space, with lights on every roof line, wrapped porch posts, lit garland and hanging stars, a light tunnel over the walk, Santa on the roof and in the chimney, a twinkling tree, inflatables, glowing ornaments, a HO HO HO sign and red and green floodlights. The lights glow at night. Each home has its own vehicle in the drive: a rusty pickup and an ATV, an old pickup and a snowmobile, a farm flatbed hauling a Christmas tree, a big black SUV, a maroon sedan, a turquoise 1950s car, a minivan with a tree on the roof, a yellow hatchback, a red 4×4 with a snowmobile on a trailer, a wood-sided station wagon with a boat under a tarp, a crew-cab pickup with a tree in the bed and a red pickup with a snow plow, all dusted with snow. The homes are full-size, so Logan and Declan can walk into every room: press **E** to open the wide front door, then go through the doorways and halls into each room. The two-storey homes (the colonials, the Cape Cods and both farmhouses) have a living or family room, a front room (a dining room, library, office, music room or a downstairs bedroom), a kitchen, a half bath, a laundry or pantry, and a stair hall with a handrailed staircase up to a landing, three or four bedrooms and other rooms (a sewing room, music room, playroom, studio, library or hobby room) and a full bathroom; the Cape Cods' upstairs rooms sit under the sloping roof. The log home has a great room with a vaulted ceiling and pendant lamps, a dining room, a mud room and two bedrooms. The ranches have living, dining or family rooms, three or more bedrooms and rooms such as a den, a home gym, a sewing room or a hobby room; the single-wide has a living room, kitchen, laundry, a den and a bedroom, and the double-wide has a nursery, a playroom, a bunk room, a teenager's room and two bathrooms. The Tamarack Court ranch has an attached garage with a roll-up door and steps up into the house. Every room has ceiling lights, and the bathrooms have a tub with a shower curtain, a vanity with a mirror and a toilet you can flush. Every home is furnished in its own style and decorated for Christmas inside, with sofas, armchairs and recliners, coffee tables, TVs, rugs, lamps, bookcases, paintings and photos, kitchens with fridges, stoves, tables and calendars, dining tables with hutches, beds made up with quilts, nightstands, dressers and wardrobes, washers and dryers, and a Christmas tree with presents (some homes have several). Fireplaces and wood stoves get garland and stockings with a wreath above, and some homes have nutcrackers, poinsettias, gingerbread houses, Christmas villages and candles in the windows. The single-wide is a hunter's place with a leather recliner, a wood stove, antlers and a mounted bass, and a den full of fishing trophies; the log home is a lodge with an antler chandelier, plaid sofas, a bearskin rug and a rustic fireplace; Fox Hollow Farm is a cosy farmhouse with a quilt rack, a pie safe and a farmhouse table for eight; the red colonial is formal, with a library, a grandfather clock and a music room with a grand piano; the Sugarbush Lane Cape Cod belongs to a grandma with a sewing room and a rocking chair by the wood stove, and the ranch next door is all mid-century modern with a sunburst clock and a silver tree; the Birch Court colonial is a modern family home with a sectional and a playroom (7 DAYS 'TIL CHRISTMAS!), the yellow Cape Cod belongs to artists with an attic studio of easels and a drafting table, and the sage ranch is a sporty home with a gym (treadmill, weight bench, exercise bike) and trophies; on Tamarack Court the ranch's retirees have a model train table running round a little village, the double-wide's young family has a nursery, bunk beds and toys everywhere, and the old farmhouse belongs to Christmas collectors with four trees, a village on every shelf and a Christmas quilt. Off the east side of Fox Hollow Road, **Fox Hollow Pumpkin Patch** has a self-serve stand (PUMPKINS, $5 EACH, HONOR BOX), a hay wagon, a scarecrow and rows of old rotten pumpkins dusted with snow, and behind it the **Corn Maze**: a big maze of dead, snow-capped corn under a CORN MAZE arch, with a scarecrow and pumpkins waiting in the middle (YOU FOUND THE MIDDLE!) and an exit at the far side. More cornfields stand on the hill above Birch Court and along Hemlock Road, and rows of corn shocks fill the north fields. Along the road are power lines, reflector posts, stone walls, snowbanks and STOP, street-name, speed limit, curve, deer crossing and farm vehicle signs. |
| **Hemlock Road** | A winding country road on the west side of town, parallel to Main Street. It turns west off Main Street opposite the Maple Hollow Farm sign, crosses Cassmoor Creek on a concrete bridge, swings south through the hills behind the Main House, the school and the police station, and comes back east to Main Street just north of the police station. A STOP sign and green street signs stand at each end, and along the way are speed limit, winding road and deer crossing signs, a power line on wooden poles with sagging wires, reflector posts, plowed snowbanks, worn lines, patches and cracks in the asphalt, and old fieldstone walls along the fields. The land along it is open for more to be built. |
| **Frostbite Hollow and Santa's Lair** | Past the police station, Main Street curves right through the gate of a tall brick wall onto Frostbite Pass, a long mountain road that winds slowly uphill through snowy, rocky peaks, with guardrails where the ground drops away. At the top a large gravel clearing leads under a massive wrought-iron archway onto a very long, winding dirt path that keeps climbing all the way to Santa's Lair. The archway has carved stone pillars topped with glowing lanterns, scrolled iron panels, ravens perched on top and flying iron raven silhouettes, and big iron letters spelling FROSTBITE HOLLOW. A very tall wrought-iron fence with spear-topped bars, scroll medallions and ball-topped posts runs out from both sides of the archway (sweeping up from the height of its pillars) and all the way round the Hollow, so the archway is the only way in on foot. The tall, fancy red-brick wall runs right across town behind the houses, with stone-capped pilasters topped by stone balls, framed panels with round medallions, a stone coping and two big gate pillars with lanterns and Christmas wreaths where the road goes through, so from town you can't see the pass or the Hollow. The creek runs under the brick wall through a stone-lintelled arch and under the iron fence, and you can canoe through both. The whole forest is dark, twisted, half-rotten Burmis trees leaning hard to one side, with mossy, fungus-covered patches and a few dying leaves still clinging to their twigs, and clumps of tangled trunks twisted round each other. Icicles drip from their branches. The trees sway in the wind and their branches creak and groan. Rotting logs, broken stumps and fallen branches lie scattered through the snow, dead leaves crunch underfoot on the path, and rickety wooden signs with white painted letters warn you to turn back. A low, heavy storm cloud hangs over the whole hollow, so from far away the forest looks dark, shadowed and misty, and thick fog clings round the middle of the mountain. As soon as you pass under the archway it gets darker and foggier the deeper you go: fog rolls along the ground, the damp, cold air is full of drifting droplets and you can see your breath. The path ends at a tall snowy mountain, where a tall wooden door covered in warnings opens (hold **E**) into a torch-lit tunnel and the giant evil lair of Santa and Rudolph, where creepy Christmas dolls with glowing red eyes sit on the thrones, benches, cages and toy sack and turn their heads to watch you whenever you look away, while a slow music box plays and something giggles. In Frostbite Hollow, wind-blown snow drifts bank up between the trees and along the path, owls with glowing eyes watch you from the branches (some fly away if you get too close, the rest just keep staring), six glowing ghost deer with red eyes roam the trees and cross the path (only one comes near you at a time, and they scream when they fade away), and you hear wind, hooting, snapping branches, wolves and growls. The door creaks open, the lair rumbles with evil sounds, Rudolph growls, and Santa asks, "Who goes there?" Get too close and Santa and Rudolph wake up in red smoke, the lair door bursts open and stays locked open, and they shrink to fit through the tunnel and chase you. They are faster than you can run, so on foot they always catch you; the only way to escape is on a snowmobile from the Public Works garage, and they can never catch a player riding one. The bicycle isn't fast enough to get away from them. They give up about a third of the way back along the path. If they catch you, the screen fades to black and you respawn. |
| **The DOOOM House** | Partway up Frostbite Pass, on the left as you climb, a dirt lane with a mailbox and a THE DOOOM HOUSE sign turns off into a hidden snowy clearing ringed by very tall, dense spruces. In it stands a log cabin with a metal roof, a stone chimney, a log porch and woodpiles, with a NO SOLICITING sign on the front door and two dogs on the porch: a brown poodle who comes to greet you and can be petted, and an Old English Sheepdog, who barks at you until you've visited three times, then goes inside to her bed and lets you pet her (and farts now and then). You can walk through it: a great room with a fireplace and a long dining table (no couches), a big kitchen with a kimchi-only fridge, an art studio, a server room, a large bathroom with a vanity full of Korean skincare and a bedroom with two mattresses on the floor, with rugs and dog beds all through it. No Christmas decorations here. |
| **East Roads** | At the east end of the Market Crossroad the road splits in two: the left road goes to the Public Works facility and the right road goes to the Town Park. Snow plows come out every so often and plow every paved road in town and out in the hills (not the dirt roads), so watch out for them. |
| **Cassmoor Public Works Facility** | A huge snowy parking lot in front of a brick-and-metal building. Inside are offices (a lobby with a reception counter, the director's office, dispatch with a radio console and a snow route map, a break room and a records room) and a big garage with 2 snow plows, 3 snowmobiles, salt spreaders, snow blowers, shovels, a tool bench, spare plow blades, tire chains, pallets of salt bags and a salt pile. The plows drive out with flashing beacons and between them clear both lanes of every paved road (Main Street, the Market Crossroad, the park road, the side streets, Frostbite Pass, North Pole Lane, Hemlock Road, Fox Hollow Road and its courts), circling round each turnaround and following the roads up and down the hills; they leave the dirt roads alone. They honk at players in the road, knock over anyone they hit and leave a plowed lane behind them (the snow grows back slowly). Hold **E** on a snowmobile to ride it at three times running speed; the snowmobile trails start beside the lot, at a kiosk that lists them. Decorated for Christmas the Public Works way: orange and white lights along the roof edge that flash like a work truck's hazards, wreaths with hazard-orange bows around the bay numbers, a HAPPY HOLIDAYS banner with a hazard-stripe border above the big bay, a Christmas tree made of traffic cones with a flashing amber beacon on top (with presents wrapped in caution tape and road-salt sacks), and garland with little white lights on the entrance canopy. |
| **Cassmoor Town Park** | A snowy park with its own parking lot, footpaths, benches and lamps, a picnic shelter, a creek with a footbridge and crayfish you can catch (stand still, then press **E**), a playground, and a snow-covered baseball field with bases, a pitcher's mound, a backstop, dugouts, bleachers, a scoreboard, light towers and a snowman. The playground, on a path from the footbridge, has a play tower with a ladder and a slide, three swings, a seesaw, a merry-go-round, a rocking reindeer and duck on springs and a sandbox. Press **E** to sit on the swings, seesaw or rockers, press **E** by the merry-go-round to spin it (stand on it to ride), and walk onto the top of the slide to slide down. Every so often an empty swing starts swinging by itself. For Christmas, a tunnel of icy blue, purple and teal light arches over the first footpath with waves of light running through it, a family of glowing white wire reindeer stands on the lawn, giant ornaments rest in the snow, the lamp posts are wrapped in garland and red ribbon with blue snowflake banners, and the picnic shelter has twinkling warm lights along its eaves and big ornaments hanging from the ridge. |
| **Town Square crossroad** | Where Main Street meets the Market Crossroad: an all-way (4-way) stop with STOP signs topped by green MAIN ST and MARKET CROSSROAD street signs, stop lines and STOP painted on each approach. It feels like downtown: black cast-iron street lamps with glowing globes stand on the corners and along the shop sidewalk, each wrapped in garland with twinkling white lights and a red bow. The corner lamps have two lanterns and a lit white wreath, the others hang red and green Christmas banners, and strings of white bulbs swing between the corners across the intersection. |
| **Town Square shops** | Five shops on the two corners of the Town Square without creek tunnel entrances, each with a sidewalk out front (only in front of the shops), a parking lot behind, doors that open and close with **E**, and Christmas decorations that are all different. On the north-west corner: the **Cassmoor Public Library**, a brick building with a marble-columned portico (bookshelves with section signs, a circulation desk with a bell, reading tables with lamps, a globe you can spin, staff-pick books you can read, a reading nook with a fireplace and armchairs, a kids' story corner with bean bags, a card catalogue and a notice board; decorated with a tree made of stacked books, gold ribbon and red bows on the columns, garland swags with ornaments, twinkling lights on the cornice, paper-bag luminarias and star lanterns in the windows); **Cassmoor Hardware** (aisles of paint, tools, plumbing and garden and snow supplies, a key machine that cuts you a key, a paint shaker, a pegboard, a lumber rack, a winter corner with snow shovels, salt and a snowblower, and a hammer, wrench and shovel you can take; decorated with a stepladder Christmas tree with chasing lights and tool ornaments, blinking lights on the striped awning, a wrench wreath and a snowman in a hard hat); and the **Cassmoor Martial Arts Dojo** (a sliding shoji door, training mats, punching bags and a training dummy you can hit, a gong, a board you can break, a belt rack, shoe cubbies, a bench, a mirror wall, floor cushions and a water cooler; decorated with red and white paper lanterns that glow in turn, bamboo-and-pine arrangements by the door, a wreath of coloured belts, a snowman in a white uniform with a black belt and headband, a Santa hat on the training dummy and a little potted pine with tiny lights). On the south-east corner: the **Gas & Go** gas station (a canopy over four pumps that count up as you fill up, a price sign, an air pump and an ice chest, and a store with drink coolers whose doors open, snack aisles, hot cocoa, coffee and slushie machines, donuts and a register; decorated with red and green chasing lights round the canopy, an inflatable Santa and snowman on the canopy roof, blinking wire trees on the pump islands, wreaths on the price sign and HOT COCOA and MERRY CHRISTMAS banners) and **Cassmoor Fresh Market**, a grocery store full of healthy food (crates of fresh fruit and vegetables, a misted greens wall you can mist, aisles of grains, beans, nuts, tea and honey, bulk bins, a bakery with a bell, a dairy cooler, two checkout lanes and carts; decorated with a Christmas tree lot outside with a sales booth and string lights, green tree-outline lights in the windows, a tree made of stacked fruit, a gingerbread house, a dried-orange and pine cone garland along the awning and a cart corral with candy-cane poles). Inside the shops you can take food and drinks (press **E**) and eat or drink them (click), and press **E** on registers, bells, pumps and machines to use them. |
| **Sleigh ride stand** | At the west end of the Market Crossroad, past the shops, where the road ends at the snowfield: a SLEIGH RIDES / Christmas Lights Tour sign on candy-striped posts with garland, a wreath and two lanterns, hay bales and an oat bucket, and the red sleigh and its two horses waiting in the road beside it. Press **E** at the sleigh for the Christmas lights tour. |
| **Side streets** | Three named streets off Main Street, each with a STOP sign and a green street-name sign where it meets Main Street, and a cul-de-sac at the end. Their small houses are only outsides (no doors that open and no rooms), each one different, with a driveway, a mailbox with its house number, a stepping-stone path, a wreath on the door and its own kind of Christmas lights (or none). **Holly Berry Lane** (west, between the Town Square and the school) winds in an S past holly bushes with red berries and old lantern lamp posts: a white clapboard cottage with red shutters and a porch, a yellow gambrel-roofed house with flower boxes, a stone cottage and a brick house with a garage. **Cedar Bend Road** (west, across Main Street from the Log Cabin) makes a big sweeping bend past a split-rail fence and a stand of cedars: a log cabin with a long porch and a green tin roof, a red-roofed A-frame, a blue-grey two-storey saltbox and a dark modern cabin with a garage. Each Cedar Bend house has its own outdoor Christmas display: a nutcracker log cabin (gold lights, giant nutcracker soldiers by the steps and a row of them beside the house, a NUTCRACKER SUITE sign, gold orbs along the street and drive, gold-lit spruces and a garland lamp post), a woodland A-frame (twinkling green and white lights up both roof edges to a white star, a lit wire deer family among white-lit birches, lanterns along the street and a woodpile), a penguin-party saltbox (big blue bulbs, icy window outlines, Santa stuck in the chimney, an inflatable penguin and polar bear, a waddle of light-up penguins, a snow fort and a SNOW PLACE LIKE HOME sign) and a modern cabin (chasing rainbow bulbs on the roof and round the garage door, little spruces lit in every colour, glowing giant ornaments, rainbow star stakes along the street and a light projector). **Juniper Court** (east, a little past the police station) is short and curvy, with a decorated, lit tree, presents and a star on an island in the middle of its cul-de-sac: a flat-roofed white house, a sage-green two-storey house with a garage and a peach cottage with a clay-red roof. Each Juniper Court house has its own outdoor Christmas display too: reindeer games at the flat-roofed house (twinkling lights, a red and green porch, an inflatable Rudolph, a gold wire reindeer and sleigh, wire and log reindeer, giant bulb stakes and a REINDEER GAMES sign), a classic red Christmas at the sage-green house (its front gable outlined in big red bulbs, a candle and a wreath in every window, a lit garland round the door and over the garage, potted red-lit trees by the door, a garland lamp post, giant ornaments, presents, a sled and red and green orbs along the street) and a snow-globe cottage (warm icicle lights, garland on the porch posts, triple candles, an inflatable snow globe, wire snowmen, a snowman and twinkling ice-blue trees). |
| **Cassmoor Creek** | A snowy creek with rocky banks that runs out of Creek Spring, a round pond east of the north end of Main Street, in two branches. The west branch passes under the north end of Main Street on a stone bridge and runs along the far side of the Main House backyard, past the pole barn. The east branch runs through the middle of the cow pasture (with muddy ramps where the cows drink and a little bridge on the farm lane), behind the Modern House (with a footbridge) and under Main Street on another stone bridge. They join and flow into the woods pond. From the pond the creek spills over a waterfall into a deep stone ravine and runs through a giant walkable tunnel under the 4-way stop: lamp-lit walkways on both sides of the water, an arched footbridge across the middle and stairs down from the ground at both ends. The water flows out of the far end of the tunnel into a deep rocky gorge that runs behind the Log Cabin (with a footbridge), where the Town Park creek pours into it over a waterfall. The gorge carries on under an arch in the brick wall, climbs in little steps up through the mountains of Frostbite Pass, passes under the iron fence and through Frostbite Hollow (past a rickety footbridge) and ends in a dark pool at the foot of the mountains beside Santa's Lair, under the Gate of the Underworld. Once the gate is open the creek carries on through it as the River Acheron, down three waterfalls into the underworld's River Styx. A third branch runs east out of Creek Spring through the forest into the moat round the North Pole's island. You can swim in it or paddle the canoe from the woods pond along all of it, and you hear it babbling as you walk along it and the waterfalls roaring by the tunnel and the park. |
| **Main Street** | The main road through town, north to south. A power line on wooden poles runs along its east side outside the Town Square. |
| **Wraithwood Road** | A long, rutted dirt road that turns west off the north end of Main Street, the opposite way from North Pole Lane, under a crooked signpost (WRAITHWOOD ROAD, TURN BACK) with a red-eyed raven on top. It winds north-west past dead trees and broken fence posts to the foot of Boulder Run. |
| **Castle Dreadmoor** | A giant, ominous stone castle on a cliff-sided hill far west of town, hiding the ritual site. **Boulder Run**, a long, steep dirt ramp between rocky banks, climbs the hill under a stone arch with skulls: boulders roll out of the arch every few seconds, and two spiked logs swing across the ramp from timber gantries. A boulder or a log knocks you back to the bottom. At the top, past skulls on spikes, a square moat surrounds the castle, and six alligators lurk in it with just their eyes, snouts and backs above the water, their eyes glinting orange at night. Stand at the edge of the bank and one swims over under you, hisses and snaps its jaws at you; they can't reach you up there, but fall in and the nearest one races over and lunges, and you scramble back out onto the bank by the drawbridge (unless you climb out before it gets to you). The drawbridge is always raised when you first get there: hold **E** at the winch on the bank to crank it down (there's a lever inside the gate too), and it rises again on its own a while after everyone has left. Two gargoyles over the gate take turns breathing fire onto the drawbridge, their eyes flaring just before, so cross between their breaths or be driven back to the bank. The castle has 56-stud stone walls with battlements, four round corner towers, three square towers, a gatehouse with drum towers and a pointed arch with green-fire torches, torn red banners and ravens on the battlements. Inside, the cobbled courtyard holds the **ritual site** (the stone circle with its purple glowing runes, altar, dead trees, gravestones, mist and wisps) between green-fire braziers, in front of a tall keep with red-lit windows, a green rose window and spired turrets. Steps lead up to the keep's studded double door (press **E**), which opens onto the hall where the book's secrets are kept: a dark, candle-lit hall with a rune circle glowing in the floor, a red carpet up to a dais where a giant black book lies open on a stone lectern, its pages covered in glowing violet runes and loose pages floating round it, a tapestry with the book's eye on the wall behind, tall bookcases full of black books (some with runes glowing faintly on their spines), candle stands, an iron chandelier and four glass display cases (an old scroll, a carved tablet, a velvet pillow and three little bells). Press **E** (Read) at the great book, the tapestry or a display case to read one of the book's secrets. Five wraiths, hooded and ragged with glowing green eyes and a trail of mist, fly round the castle, weaving in over the courtyard and out past the walls and towers; get close to one and it turns to stare at you and wails, but they can't hurt you. Creepy music plays once you're inside the walls. Round the castle and up the ramp the sky turns a stormy grey with wind, cawing ravens, lightning and thunder; while the ritual is being performed the courtyard goes dark and purple. Once someone picks up the magic wand at Creek Spring, the spell is broken: no more boulders roll (any rolling crumble away), the logs swing down and hang still, the gargoyles' eyes go grey and they stop breathing fire, and the alligators fall asleep, so the moat lets you swim. The drawbridge isn't magic, so it still has to be cranked down. |
| **Creek Spring** | The round pond the creek runs out of, east of the north end of Main Street, where the ritual site's island used to be. A flagstone path and an arched wooden footbridge, its rails hung with garland and coloured lights and lanterns at each end, cross to the snowy island, where a white octagonal **gazebo** with a green roof and a glowing gold star stands. It's decorated for Christmas, every piece different: garland swags with multicoloured, warm white, red and white, and blue and silver lights, a different wreath on every post (red berries, pinecones, silver baubles, gold bells, snow, red baubles, gold stars, candy cane), red and green ribbon wound round the posts, candy canes on the entrance posts, mistletoe over the entrance, balls, drops, stars, bells and snowflakes hanging from the eaves, red and white poinsettias by the step, a little lit tree with a silver star and a pile of presents. Five benches with red and green cushions line the inside (sit on them), and in the middle the **magic wand** floats over a marble pedestal wreathed in holly, sparkling purple: hold **E** to pick it up and Castle Dreadmoor's spell is broken for everyone in the server (see Castle Dreadmoor). |
| **North Pole (Santa's Village)** | Good Santa's secret home, at the end of North Pole Lane. Nothing tells you where the road goes: there are no signs, and North Pole Lane carries on from the north end of Main Street between tall, snow-capped hedges that hide what's ahead, sweeping right past candy-cane lamp posts to a turnaround. A winding candy-cane-striped path leads from there through the forest, under a string of tall decorations you have to walk through one after another: a giant candy-cane arch, a giant wreath, a nutcracker gate, a gingerbread arch, a tunnel of stacked presents, a tunnel of chasing lights, a giant ornament arch, a lollipop gate (NICE LIST ONLY) and a snowflake arch, with giant candy canes, present towers, baubles, lit trees, toy soldiers and lollipops along the sides. A dense ring of tall pines (with invisible walls) hides everything inside, so from outside you can't see in. A branch of the creek runs from Creek Spring to a wide moat right round the island; an arched candy-cane bridge with garland and lights crosses it to the village gate. On the island: a striped North Pole with a glowing golden globe in a peppermint plaza ringed by giant 30-stud candy canes; **Santa's House**, a big red house with a snowy roof, icicles and lights, a candy-cane porch and a chimney with smoke, where Mrs. Claus waits (a great room with a crackling fireplace and five stockings, a Christmas tree, a toy train going round, a sofa, Santa's armchair, a rocking chair, a grandfather clock, a bookshelf and the Nice List; a kitchen with a red-checked floor, a cookstove with cocoa, a baking island with gingerbread and a dining table; Santa and Mrs. Claus's bedroom with a four-poster bed, a vanity, a wardrobe and Santa's spare suit; and the elves' bedroom with three little beds with patchwork quilts, a toy chest, a checkers table with three little chairs and a WELCOME HOME, ELVES! banner, where the three elves live once the ritual has made them spirits no more); the **Elf Workshop**, a long Tudor-style workshop with a clock and two smoking chimneys (rows of shelves packed with toys, five workbenches for wooden toys, teddy bears, dolls, robots and painting, a conveyor belt carrying toys and presents round through the Toy-O-Matic and the Wrap-O-Matic with spinning gears, a toy train running round high overhead, a wrapping station, a mountain of presents and the Letters to Santa cubbies); the red **Reindeer Barn** with sliding doors (press **E**), a cupola with a flying-reindeer weathervane, nine named stalls with stockings, a tack wall of harnesses and sleigh bells, hay bales, carrots, a barrel of sparkling Magic Oats and the Christmas Eve flight plan; and a sleigh launch runway with chasing blue lights, where **Santa's sleigh** (red and gold with a velvet seat you can sit in, **E**, and his bulging sack of toys) stands once Santa has flown home in it; until then it's away with him. Around them stand a giant Christmas tree with chasing lights and a glowing star, a snowman family, a giant snow globe, gingerbread men in a gumdrop garden, lollipop trees and candy-cane lamp posts, and snow falls over the whole island. It feels like a cosy, rosy winter dusk there, so the lights glow. Christmas music plays once you're through the gate, and the trains clack and whistle, the conveyor belt hums, the toy machines clank and ding, the elves' benches ring with hammering, the reindeer snort and jingle and, once he's home, Santa's sleigh bells ring. The North Pole only shows on the map (and pops up its "Discovered" banner) once you're through the gate, and Santa's House, the Elf Workshop and the Reindeer Barn each have their own. |
| **Underworld**   | A huge cavern under the mountains past Frostbite Hollow, behind the Gate of the Underworld: two great iron-bound doors in the cliff over the creek's last pool, with ghost-fire braziers and a gold lock that only the Magic Key opens. Behind them the River Acheron runs down a sconce-lit tunnel and over three waterfalls (with a walkway beside it) into the cavern. **River Styx:** dark water and mist, with docks and Charon's ferry rowing back and forth (Ride), and shades of the dead queuing on the shore. **Cerberus:** the giant three-headed dog, chained by an arch reading "Abandon all hope, ye who enter here", whose heads watch you and growl (he can be petted, and his bowl says FLUFFY). **Asphodel Meadows:** a grey field of pale asphodel flowers, dead trees and drifting shades, with the pool of Lethe (drink from its font and you forget who you are for a moment). **River Phlegethon:** a river of fire crossed by an arched bronze bridge; falling in throws you back to the bank. **Tartarus:** a deep red-lit pit with hanging chains inside a bronze wall, with a balcony to look down from; falling in throws you back out. **Palace of Hades:** a hall of black columns and braziers, the three judges on their thrones (Minos, Rhadamanthus and Aeacus) and Hades' empty throne. **Elysian Fields:** bright golden daylight, golden trees, flowers, a clear stream with a footbridge, and the pillow's marble shrine, plus a portal back to the pool outside the gate (it lights up once the gate is open). |

## Open Questions

The following items need a decision from the Product Owners before implementation:

- [ ] **Pillow lure:** Whose pillow is it? *(Original note: "Pillow of (mommy?) to lure him.")* It now lures Santa and Rudolph to the ritual site, where they are turned good.
- [x] **Lighter throw target:** The lighter is thrown at the ritual's candles to light them.
- [ ] **Candle count:** How many candles are needed to complete the ritual? *(Set to 5 for now in `ItemConfig`.)*
- [x] **Underworld timing:** Players visit it after the ritual, to find the pillow.
- [x] **Multiplayer:** A 1- or 2-player game. Playing alone you pick Logan or Declan, and the other boy tags along with you; with two players, you choose between yourselves who is who.
- [x] **Fail state:** You respawn at the last checkpoint you reached and keep your items.

## Project Structure

All code lives in this repository under `src/`, and [Rojo](https://rojo.space/) syncs it into the Roblox place. The map, UI layouts and models are built in Studio and saved in the place file (see [How to Use Rojo](#how-to-use-rojo)).

### Repository

```
NightmareInCassmoor/
├── src/
│   ├── ReplicatedStorage/
│   │   ├── Modules/          # Shared modules
│   │   │   ├── AudioMix.luau         # The Music, Ambience and Effects volume faders every sound plays through, set from the menu
│   │   │   ├── CharacterLooks.luau   # What Logan and Declan wear and how tall they are (HumanoidDescription settings) and the words on their menu cards
│   │   │   ├── CrayfishModel.luau    # The shape of a crayfish, shared by the creek crayfish and the one you hold
│   │   │   ├── CreekLines.luau       # Where Cassmoor Creek runs (its centre lines, the tunnel and the waterfalls)
│   │   │   ├── ItemConfig.luau       # Every collectible item: name, icon, how many are needed
│   │   │   ├── ThrowConfig.luau      # How far and how high the lighter goes, shared by the aiming arc and the real throw
│   │   │   ├── PlaygroundMotion.luau # How the merry-go-round turns after a push, shared so everyone sees the same
│   │   │   └── SantaVoice.luau       # Giant Santa's spoken lines (text-to-speech that follows his head)
│   │   ├── Remotes/          # RemoteEvents, one .model.json file each
│   │   │   ├── Camp.model.json       # Campsite messages, waking up and the telescope
│   │   │   ├── ChooseCharacter.model.json # Choosing Logan or Declan in the menu, and who has taken whom
│   │   │   ├── Crayfish.model.json   # Catching and letting go of a crayfish
│   │   │   ├── Map.model.json        # What the map can draw and each new place, road and creek piece a player finds
│   │   │   ├── Shop.model.json       # Opens a library book on the reader's screen
│   │   │   ├── SleighRide.model.json # Getting off the Christmas lights sleigh ride
│   │   │   ├── InventoryChanged.model.json
│   │   │   ├── Story.model.json      # Story captions, flashes and camera shakes
│   │   │   └── ThrowLighter.model.json # Throwing the lighter (aim direction and strength)
│   │   └── Assets/           # Models, sounds, animations (built in Studio), e.g. the Ghost_Deer template and the Magic_Wand and Lighter_Tool tools
│   ├── ServerScriptService/
│   │   ├── GameManager.server.luau   # Server entry point; starts each system
│   │   ├── CowSystem.luau    # Pasture cows walk, graze, eat hay, drink at the creek, visit the barn stalls, moo and tip; the bull chases
│   │   ├── Farm.luau         # The barn chickens: pecking, roosting, clucking, crowing, laying eggs and collecting them
│   │   ├── Doors.luau        # Opens and closes every door tagged Door (press E), swinging or sliding, with a sound; Doors.SetOpen lets scripts open them and Doors.IsOpen says whether one is open
│   │   ├── Wells.luau        # Winds the well buckets down and up when someone presses Draw Water
│   │   ├── TownShops.luau    # The Town Square shops: food, drinks and tools you can take (tag ShopItem) and registers, bells, pumps, machines, the punching bags and books (tag ShopAction)
│   │   ├── Inventory.luau    # Team-shared item pickups and counts (candles and the lighter wait for the black book)
│   │   ├── OpeningScene.luau # When the black book is found: starts the nightmare (NightmareStarted), plays the opening scene for everyone and opens the book
│   │   ├── RitualSystem.luau # The ritual at the altar (it waits for the lighter to light the candles), and the Magic Key it makes
│   │   ├── ThrowSystem.luau  # Gives you the lighter, throws it when you let go, lights the candles if it hits one, and lets you pick it up again
│   │   ├── Toilets.luau      # Puts a Sit seat on every toilet tagged Toilet, makes it fart when you sit on it and flush when you get up
│   │   ├── LureSystem.luau   # The trail of whoever carries the pillow, for Santa and Rudolph to follow
│   │   ├── MoatGators.luau   # The six alligators in Castle Dreadmoor's moat: swim, stalk and snap at anyone on the bank, bite anyone who falls in, and sleep once the spell is broken
│   │   ├── CastleDreadmoor.luau # Castle Dreadmoor's drawbridge (winch and lever), and its hazards: rolling boulders and swinging logs on Boulder Run, the fire-breathing gargoyles and the moat; the magic wand at Creek Spring that stops them all; and the Read prompts on the book's secrets in the keep
│   │   ├── Underworld.luau   # The Gate of the Underworld and its key, Charon's ferry, the fire river and pit, Lethe, Cerberus and the pillow
│   │   ├── Story.luau        # Sends story captions, flashes, camera shakes and small notices to players' screens
│   │   ├── CharacterSelect.luau # Who plays Logan and who plays Declan: hands out the boys, dresses and names your character, and keeps the look when you respawn
│   │   ├── Buddy.luau        # Playing alone, the boy you didn't pick follows you around
│   │   ├── Checkpoints.luau  # Remembers the last checkpoint each player reached and puts them there when they respawn
│   │   ├── StoryTools.luau   # Gives, finds and takes the Magic Key, pillow, magic wand and lighter tools
│   │   ├── PetSystem.luau    # House pets (dogs and cats) greet players, follow them indoors (but not into the street) and can be petted; the DOOOM house sheepdog barks until you've visited three times, and farts
│   │   ├── LairDoor.luau     # Opens and closes the heavy double door into Santa and Rudolph's lair (hold E), and locks it open while they hunt
│   │   ├── LairGiants.luau   # Giant Santa and Rudolph wake, shrink, chase players out of the lair and catch anyone not on a snowmobile; follow the pillow and turn good at the ritual site
│   │   ├── OwlSystem.luau    # Scares the skittish creepy owls off their branches when someone gets close
│   │   ├── PlowSystem.luau   # Drives the two snow plows out on their routes, clears the road snow and knocks players aside
│   │   ├── PlowRoads.luau    # The traced centre lines (and turnarounds) of every paved road the plows clear
│   │   ├── SnowmobileTrails.luau # The traced centre lines of the snowmobile trails (the map draws them) and their junctions
│   │   ├── Vehicles.luau     # Lets players ride the snowmobiles, the bicycle and the canoe (hold E) and sends abandoned ones home
│   │   ├── Playground.luau   # Sits players on the playground seats, spins the merry-go-round and sets an empty swing swinging now and then
│   │   ├── CrayfishCatch.luau # Puts a caught crayfish in the player's hand; snapping, dropping, picking up and letting it go
│   │   ├── SingingFish.luau  # Starts the singing bass in Declan's room and the farmhouse pump organ when someone presses them
│   │   ├── SleighRide.luau   # The Christmas lights sleigh ride: boarding, driving the route, Mr. Pemberton and his lines, getting off, and keeping the enemies away while it's out
│   │   ├── SleighRoute.luau  # The sleigh ride's route, built from the road centre lines in PlowRoads, with its speeds and the places the driver talks about
│   │   ├── Campsite.luau     # Camp gear you can pick up, sit prompts (log seats and the farmhouse seats), sleeping bags, the fires, the water bucket and the telescope
│   │   ├── MapSystem.luau    # Works out what the map can draw, tracks where each player has been and saves their discoveries
│   │   ├── GhostDeerHerd.luau # Moves the six ghost deer shared by all players, one near each player at a time
│   │   ├── NorthPole.luau    # Mrs. Claus's day in Santa's House, the elves coming home after the ritual and living in their room, Good Santa and Rudolph flying home in the sleigh; their Talk prompts
│   │   ├── Homecoming.luau   # The ending: Santa and Rudolph leave the stone circle, come home to the North Pole, and Christmas morning (presents, sunny sky, credits)
│   │   └── EnemyAI/
│   │       ├── Catch.luau        # What happens when an enemy catches you (shared): the caught screen, respawning at your checkpoint, a few safe seconds
│   │       ├── Patrols.luau      # The town's street routes for Santa's and Rudolph's prowls and the elves' ghosts
│   │       ├── ElfGhosts.luau    # The ghosts of Santa's three elves: float the roads, giggle and taunt, swoop and catch; turn back into solid elves after the ritual
│   │       └── Spirits.luau      # The five evil spirits (drift through walls, chill on touch)
│   ├── StarterPlayer/
│   │   └── StarterPlayerScripts/
│   │       ├── Crayfish.client.luau              # Crayfish crawling in the park creek (and catching them), and the creek's babbling sound
│   │       ├── CreekSounds.client.luau           # The babbling of Cassmoor Creek through town and the roar of the pond and park waterfalls
│   │       ├── CreepyDolls.client.luau           # The lair's dolls watch you when you look away; giggles and a music box
│   │       ├── Campsite.client.luau              # Camp messages, the dark screen while you sleep, and the telescope view
│   │       ├── ForestLife.client.luau            # Animals, bugs and birdsong in the pine forest behind the Main House
│   │       ├── CreepyOwls.client.luau            # Owls watch you, hoot and (the skittish ones) fly away
│   │       ├── CreepySounds.client.luau          # Creepy forest sounds, lair sounds and Santa's "Who goes there?"
│   │       ├── GhostDeer.client.luau             # Draws the ghost deer and plays their screams, moans and snorts
│   │       ├── HollowAir.client.luau             # Ground fog, damp cold air and frosty breath in Frostbite Hollow
│   │       ├── HomeLife.client.luau              # The fire crackle (while the fire is lit), the singing bass, the pump organ's music and moving keys, Logan's pet snake and the farmhouse rocking chairs
│   │       ├── MoatGators.client.luau            # Swishes the moat alligators' tails, opens their jaws when they snap and makes their eyes shine at night
│   │       ├── CastleDreadmoor.client.luau       # Swings the spiked logs over Boulder Run (and lets them settle once the wand breaks the spell), flies the wraiths round the castle and makes them wail when you're near, bobs the floating magic wand, plays the creepy music inside the castle walls, and the wind, ravens, lightning and thunder round the castle
│   │       ├── Checkpoints.client.luau           # Lights your own checkpoint's snowflake warm gold with sparkles; the rest stay dim blue
│   │       ├── ChristmasLights.client.luau       # Chasing, blinking and twinkling Christmas lights (pasture fence, gate arch, Public Works, park, Town Square shops, side street houses, the North Pole)
│   │       ├── GiantChase.client.luau            # Roars, stomps, Rudolph's bell, Santa's taunts, his pillow and jolly lines, and the caught screen
│   │       ├── InventoryController.client.luau   # Draws the ritual item list on the HUD
│   │       ├── LeafCrunch.client.luau            # Dead leaves crunch underfoot on the Frostbite Hollow path
│   │       ├── Map.client.luau                   # The minimap, the full map (M), the compass and the "Discovered" pop-up
│   │       ├── NorthPole.client.luau             # The North Pole's toy trains, the workshop conveyor belt and its spinning gears, its Christmas music and its sound effects
│   │       ├── Playground.client.luau            # Moves the swings, seesaw, rockers and merry-go-round, and slides you down the slide
│   │       ├── PortalTravel.client.luau          # Walk through a portal to come out of the one it links to
│   │       ├── QuestLog.client.luau              # The black book on screen (Book button, B): its warning and what must be done, ticked off as you go
│   │       ├── RitualAtmosphere.client.luau      # Turns the town to night once the black book is found, darkens the sky and colours at the ritual site while the ritual is performed, gives Castle Dreadmoor a stormy gloom, deep in Frostbite Hollow, colours each part of the underworld, and gives the North Pole a rosy dusk
│   │       ├── SleighRide.client.luau            # The sleigh horses walking, the bells, hooves, whinnies and snorts, and the rider's panel with Get off
│   │       ├── Spirits.client.luau               # Fades the spirits in up close and out far away, and the frosty screen and ice crackle when one touches you
│   │       ├── Story.client.luau                 # The opening scene, Christmas morning and the credits, story captions, flashes, camera shakes, notices ("Checkpoint reached") and the Lethe forgetting effect
│   │       ├── Underworld.client.luau            # Cerberus's heads and growls, drifting shades, dark underground water and the cavern drone
│   │       ├── ThrowController.client.luau       # Aiming and throwing the lighter: hold to aim with an arc, let go to throw (mouse, RT or the THROW button)
│   │       ├── TownShops.client.luau             # The book reader for the library's staff picks
│   │       ├── TreeSway.client.luau              # Sways the Frostbite Hollow trees in the wind and makes their branches groan
│   │       └── VehicleDriver.client.luau         # Drives the snowmobile, bicycle or canoe you're riding (the canoe stays on the water)
│   ├── StarterGui/
│   │   ├── MainMenu/         # ScreenGui; layout built in Studio
│   │   │   ├── init.meta.json            # Makes the folder a ScreenGui and sets its properties
│   │   │   └── MenuController.client.luau # The title screen: pages, menu camera, volume, and choosing 1 or 2 players and Logan or Declan
│   │   └── HUD/              # ScreenGui; layout built in Studio
│   │       └── init.meta.json
│   └── Workspace/            # Map areas (built in Studio)
│       ├── Cassmoor/
│       ├── RitualSite/
│       └── Underworld/
├── aftman.toml               # Pins the Rojo version
├── default.project.json      # Rojo project file
├── LICENSE
└── README.md
```

To add a RemoteEvent, create a file in `src/ReplicatedStorage/Remotes/` named after it, e.g. `RitualPhaseChanged.model.json`, containing `{ "ClassName": "RemoteEvent" }`.

### Built in Studio (place file only)

```
Workspace.Cassmoor.Greybox
├── Roads, Houses           # Blockout town; Roads includes Wraithwood_Road (Dirt strips the map draws, ruts, the Signpost with its raven, Dead_Trees, Fence_Posts); Houses includes Main_House with its porch, the Bicycle (tag Bicycle), the Upstairs (hall, Logan's room with the Corn_Snake tagged PetSnake, bathroom with the Toilet tagged Toilet, Declan's room with the Singing_Fish tagged SingingFish, Main_Bedroom), the Patio and the Backyard (driveway, Fire_Pit tagged Campfire with Flames tagged FireCrackle, a Water_Bucket tagged CampItem, Adirondack chairs, pool, Pole_Barn, the Well tagged Well)
├── Markers/RitualSite       # Ritual circle, altar pillar and standing stones (in Castle Dreadmoor's courtyard)
├── Creek_Spring_Gazebo     # Gazebo (base, floor, step, Posts, Railings with invisible Rail_Walls, Frame, Roof), Benches (Seats), Wand_Pedestal, the floating Magic_Wand tagged FloatingWand with its Wand_Prompt, Christmas_Tree, Presents, Decorations (Garlands, Wreaths, Post_Ribbons, Hanging_Ornaments, Candy_Canes, Mistletoe, Poinsettias, Roof_Star), Footbridge and Path
├── Castle_Dreadmoor         # Curtain_Walls, Towers, Gatehouse (with its drum towers), Keep (Keep_Body above the hall, Keep_Shell with the hall's walls, doorway and steps, Keep_Door tagged Door, Keep_Interior with the lectern and Great_Book_Cover, Tapestry, Bookcases, Display_Cases, Candelabras and Chandelier; the readable parts are tagged KeepSecret with Label and Text attributes), Drawbridge (Deck with welded beams and RopeConstraint chains, turned round its hinge by CastleDreadmoor), Gate_Dressing (Drawbridge_Winch and Drawbridge_Lever prompts, gate doors, green-fire torches), Hazards (Boulder_Arch with Boulder_Spawn, two Gantries with Pendulum models tagged CastlePendulum, Gargoyle_1 and _2 tagged CastleGargoyle with Fire_Breath emitters) Decor (ravens tagged CastleRaven, banners, braziers, skull spikes) and Wraiths (five Wraith models tagged CastleWraith, each with its route in attributes; template in ServerStorage.Castle_Wraith_Template)
├── Boundaries               # Invisible walls around the play area (pushed out east for the Public Works facility and the park, west to x −1150 for Castle Dreadmoor and the Hemlock Road land, and north-east round the North Pole)
├── Spawns                   # Only Spawn_Main_House is enabled, so everyone starts on the porch
├── Checkpoints              # Checkpoint pads (Checkpoint_<Place>, invisible; the pad's front faces the way you face when you respawn), read by Checkpoints, each holding a Checkpoint_Pad model (stone pad, snowy rim, snowflake inlay, Snowflake_Glow with Snowflake_Light and Lit_Sparkles)
├── CowPasture               # Field, Pasture_Fence with its gates, Round_Bales, cows and the bull (driven by CowSystem)
├── Farm                     # Maple Hollow Farm: Farm_Lane (gravel), the Barn (Shell, Doors, Stalls with Cow_Spot parts, Loft, Hay, lights and the Chicken_Coop with Chickens tagged Chicken, Nests, Roost, Feeder, Waterer and the Egg_Bench), the Silo, the Hay_Wagon and the Farmhouse on its hill (Shell with the Wing_ bathroom wing, Interior.Bathroom with the Pull_Chain_Toilet tagged Toilet, Christmas_Decorations, Porch and Back_Porch with rockers tagged RockingChair, seats tagged LogSeat with a SeatLabel, the Well tagged Well)
├── Items                    # Collectible book, candles, lighter and pillow (tagged Pickup)
├── Cassmoor_Woods           # Pine forest, trail, sign, dock and the Canoe (tag Canoe) by the pond
├── Countryside_Hills        # Pine trees on the snowy terrain hills at the edges of the map (the south ridges inside Frostbite Hollow have Burmis trees instead)
├── Hill_Woods               # Woodlots of pines and bare trees on the rolling hills and the ridges past the map's edge (SLIM level of detail)
├── Roads.Fox_Hollow_Road    # The loop road off Hemlock Road, built the same way as Hemlock Road but following the hills; Sugarbush_Lane, Birch_Court and Tamarack_Court are its courts (each with a turnaround, an Island_Curb/Island_Snow and an Island_Spruce)
├── West_Hills               # Homes (the 12 country houses, each with an Xmas_Display folder (its outdoor Christmas lights and yard decorations; animated light strings are tagged ChaseLights; floodlights are SpotLights), Exterior (walls, roof, porch, the Front_Door tagged Door) and Interior (Partition walls with Door_Casing round the doorways, a Stair flight with an invisible Stair_Ramp and handrail, and Rooms: one folder per room with Kind and Level attributes holding its ceiling lights, its furniture and decorations (Models with a Furniture attribute) and, in bathrooms, a Toilet tagged Toilet, plus a Window_Candles folder in the homes with candles in the windows); Tamarack_Ranch has a Garage with a Garage_Door), Scenery (barn and silo, sugar shack, maples, pond, farm stand, fence, hay bales), Yards (a <House>_Yard folder each: Gravel driveway and apron, mailbox, woodpile, the paved Front_Walk and its parked vehicles, Models with a YardVehicle attribute) and Farmland (Hemlock_Cornfield, Birch_Hill_Cornfield, North_Cornfield shocks, the Corn_Maze and the Pumpkin_Farm with its Pumpkin_Stand)
├── Roads.Hemlock_Road       # The west road: Surface (Asphalt the map draws), Shoulders, Markings, Wear, Snowbanks, Stone_Walls, Roadside (poles, wires, reflector posts, signs) and the Creek_Bridge
├── Roads.Main_Street_Roadside # Utility poles and wires along Main Street
├── Hollow_Brick_Wall        # The brick wall across town in front of Frostbite Pass: West_Run and East_Run (bays, Pilasters, Gate_Pillars with lanterns and Wreaths) and the Creek_Arch (open for canoes, with an invisible Swimmer_Block)
├── Lair_Forest              # Frostbite Hollow: gravel clearing, the iron archway, the Iron_Wall round the Hollow (panels and invisible Collision sheets, with a gap under the bars at the creek), winding dirt path, dead leaves (tag LeafPatch), warning signs, Burmis trees and tangled trunks (tag SwayTree), rotting wood, the creepy owls (tag CreepyOwl, Skittish attribute) and Hollow_Gloom (the storm clouds, the dark mist and the mountain fog, always streamed in) south of town
├── Roads.East_Roads         # The road east from the Market Crossroad, the fork, and the roads to Public Works and the Town Park (asphalt marked PlowRoad)
├── Roads.Frostbite_Pass     # The mountain road from Main Street through the brick wall to the Frostbite Hollow clearing: Asphalt, Markings, Guardrails and the Pass_Sign
├── Roads.North_Pole_Lane    # The road on from the north end of Main Street to the turnaround at the start of the candy-cane path (asphalt Lane parts with gravel Lane_Edge, Lane_Joint and double-yellow Lane_Dash) and the Hedges along both sides
├── North_Pole               # Santa's Village: Road_Decorations (candy-cane lamps), Candy_Cane_Path (Path parts, curbs, Arches, Side_Decorations, invisible Path_Walls), Forest and Forest_Walls (the hiding pine ring and its invisible walls), Bridge, Entrance_Gate, Village_Grounds (plaza, North_Pole_Marker, walks), Santas_House (Shell, Roof, Doors tagged Door, Interior with Great_Room, Kitchen, Claus_Bedroom and Elves_Bedroom; the house Toy_Train_Set's Train is tagged ToyTrain), Mrs_Claus (R15, tagged MrsClaus, driven by NorthPole), Elf_Workshop (Workshop_Doors tagged Door, Interior with Toy_Shelves, Workbenches, the Conveyor_Belt tagged ConveyorBelt with Belt_Toys and gears tagged SpinningGear, the Toy_Train_Track's Train tagged ToyTrain), Reindeer_Barn (Shell, Doors tagged Door, Stalls, Reindeer, Interior), Santas_Sleigh (seats tagged LogSeat, Santas_Bag) and Island_Decorations (Giant_Christmas_Tree, Snowman_Family, Giant_Snow_Globe, Gumdrop_Garden, Lollipop_Trees, Boulevard_Lamps, Sleigh_Runway, Snowfall)
├── Roads.Side_Streets       # Holly_Berry_Lane, Cedar_Bend_Road and Juniper_Court: asphalt, cul-de-sac, centre dashes, stop line and the STOP sign with the street-name sign
├── Neighborhoods            # The houses on each side street (each a Model with its House, Yard and Christmas_Lights; the Cedar Bend Road and Juniper Court houses have an Xmas_Display instead of Christmas_Lights, its animated strings tagged ChaseLights) and the Street things: holly bushes and Lantern_Lamps, the Split_Rail_Fence and Cedar_Stand, and the Center_Island tree
├── Snowmobile_Trails        # A folder per trail (C1_Cassmoor_Loop, T1_Trailhead_Spur, T2_East_Hills, T3_Summit_Spur, T4_West_Ridge) with its Tread (the groomed snow you ride on), Tracks and, on C1, Bridges; Signs holds the markers, Junctions, Crossings, the Trailhead_Kiosk and the Summit_Overlook
├── Public_Works             # Parking lot, facility building with offices and garage, bay doors, snow plows (tag SnowPlow, Bay attribute) and snowmobiles (tag Snowmobile)
├── Town_Park                # Park lot, sign, footpaths, footbridge, picnic shelter, baseball field and the Creek_Path points the crayfish follow
├── Town_Park.Playground     # Play tower, slide, swings, seesaw, merry-go-round, rockers and sandbox (rides tagged PlaygroundRide, with a RideType attribute)
├── East_Trees               # Pines and bare trees around the park and the Public Works facility
├── Downtown_Lamp_Posts      # Cast-iron street lamps at the 4-way stop and along the shop sidewalk (Lamp_Post_* Models: PointLights in the globes, twinkling Pole_Lights tagged ChaseLights), the Festoon_Lights strung across the intersection and the Corner_Sidewalk by the library
├── Town_Square_Shops        # Grounds (sidewalks, parking lots, driveways, lot lights) and the Library, Hardware_Store, Dojo, Gas_Station and Grocery_Store, each with its Shell, Doors (tagged Door), Interior and Christmas_Decorations; things to take are Models tagged ShopItem (ItemName, Use, ActionText, a Handle part) and things to use are parts tagged ShopAction (Action, ActionText, ObjectText, Message and so on); the Farm's Pump_Organ is tagged PlayableMusic (Song, SongLength)
├── Sleigh_Ride              # The Sleigh (tag SleighRide: Root, Driver_Seat, Passenger_Seat_1 and _2, Horse_Left and Horse_Right with Motor6D legs, neck and tail), Sleigh_Park (where it waits) and Sleigh_Ride_Stand
├── DOOOM_House             # The DOOOM house, a log cabin off Frostbite Pass: Cabin (Exterior and Interior with its Rooms and Furnishings: Great_Room (Fireplace with Flames tagged FireCrackle), Kitchen (Kimchi_Fridge), Hall, Bedroom, Bathroom (Double_Vanity, Skincare_Shelves), Art_Studio, Server_Room (Server_Racks whose Status_Lights and the desk's PC_Lights are tagged ChaseLights)), Grounds (Dirt_Lane with its Ruts and Dirt_Turnaround, Path_Stones, Woodpiles, Mailbox, House_Sign) and Trees (Tall_Pine models)
├── Pine_Forest              # The forest behind the Main House: Trees, Floor (sticks, pine cones, moss, fallen logs with Log_Seats tagged LogSeat, rocks), Animals (tag ForestAnimal), the Campsite (Campfire tagged Campfire, Tent with Sleeping_Bags tagged SleepingBag, Sitting_Logs, gear tagged CampItem) the Tree_House_Trail (Path parts) and the Tree_House (Ladder, Ladder_Top_Zone tagged LadderTop with a HangAt attribute, Telescope tagged Telescope with ViewFrom and Target attributes); AreaMin, AreaMax and HouseSide attributes
├── Evil_Lair                # Door, torches, tunnel and the lair inside the mountain (Santa and Rudolph are tagged LairGiant and always streamed in, props, creepy dolls tagged CreepyDoll)
├── Portals                  # The farm portal (Portal_Farm, in the barn's hayloft) and the Frostbite Hollow clearing portal (tag Portal, PortalId and LinksTo attributes, Enabled = false switches one off, always streamed in)
├── Creek                    # Cassmoor Creek's structures: the tunnel under the 4-way stop (Creek_Tunnel: ravine walls, walkways, stairs, railings, ribs, lamps, footbridge and waterfalls), the two Main Street bridges, the footbridges and the Park_Waterfall
└── Pets                     # German Shepherd, orange cat, tabby cat, fluffy white cat, and the DOOOM house's Standard_Poodle and Old_English_Sheepdog (driven by PetSystem)
ServerStorage.North_Pole_Elves # Jingle, Twinkle and Pip (R15, tagged NorthPoleElf, Bed attribute 1-3), copied into the North Pole by NorthPole once the ritual is done
ServerStorage templates       # Spirit_Template, Moat_Alligator_Template, Good_Santa_Template, Castle_Raven_Template and Castle_Wraith_Template
Workspace.RitualSite         # Runes, dead trees, gravestones, mist, wisps, and the Ritual_Altar (altar, book, candle stands, Altar_Prompt), in the courtyard of Castle Dreadmoor
Workspace.Underworld         # Underworld_Gate (doors, lock, Prompt_Spot, Canoe_Barrier, Portal_UnderworldGate), Acheron_Tunnel, Styx (docks, Ferry, shades, mist), Cerberus_Gate, Asphodel_Meadows (Lethe), Phlegethon, Tartarus, Palace_of_Hades, Elysian_Fields (Pillow_Shrine with the Pillow, Portal_Elysium)
Workspace.Terrain            # The snow ground under the whole town (top at y 0), Cassmoor Creek, Creek Spring, the hill, moat, courtyard and Boulder Run of Castle Dreadmoor and the snow ground west of town round it, the woods pond, the pine forest floor, the snowy hills at the map edges, the lair mountain, the snow over the east side of town, the park creek, the salt pile, and the snow ground, creek branch, moat and island of the North Pole
Workspace.Cassmoor.MenuCamera # MenuCameraPoint, where the camera sits behind the menu (on Wraithwood Road, looking at Castle Dreadmoor; streamed Persistent)
SoundService                 # DefaultListenerLocation is None: AudioMix puts the listener on the camera so 3D sounds follow the Effects volume
StarterGui.MainMenu          # Menu layout: Card with Main, Settings, Credits and Quit pages
```

Doors: a door is a Model tagged `Door` with one child Model per leaf, each holding a part named `Leaf` (its width along the leaf's X). Give the leaf `OpenAngle` and `HingeSide` (1 or -1) to swing it, or `SlideOffset` (a Vector3 in the leaf's space) to slide it. On the door, `Sound` picks Wood, Glass, Metal, Barn, Gate or Garage, and `Label`, `StartOpen` and `PromptDistance` are optional. The Public Works bay doors (PlowSystem) and the lair door (LairDoor) work their own way.

## Technical Notes

How the game is built, system by system: the tags, attributes, numbers and gotchas the scripts rely on. What each place and character is like for the player is in [Current Build](#current-build), [Characters](#characters) and [Locations](#locations).

### Architecture

The game is **server-authoritative**: the server owns game state (inventory, ritual progress, enemies, the story), and clients only handle input, UI, sound and visual effects. Clients talk to the server through the `RemoteEvent`s in `ReplicatedStorage.Remotes`.

```
┌──────────────────────────────── CLIENT ────────────────────────────────┐
│  MainMenu · HUD · QuestLog · ThrowController · Map · Story (scenes)     │
│  RitualAtmosphere (lighting) · AudioMix (volume) · effects and sounds   │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │ RemoteEvents (checked on the server)
┌───────────────────────────────────▼──────────────── SERVER ────────────┐
│  GameManager ─ starts every module in order                             │
│  Story: OpeningScene · Inventory · RitualSystem · ThrowSystem ·         │
│         Underworld · LureSystem · LairGiants · NorthPole · Homecoming   │
│  Enemies: LairGiants · EnemyAI (Catch, Patrols, ElfGhosts, Spirits)     │
│  Players: CharacterSelect · Checkpoints · StoryTools                    │
│  World: CastleDreadmoor · Doors · Vehicles · PlowSystem · MapSystem ... │
└─────────────────────────────────────────────────────────────────────────┘
               ReplicatedStorage.Modules: ItemConfig, ThrowConfig,
               CharacterLooks, CreekLines ... (shared by both sides)
```

Each server system is a **ModuleScript**. The one `GameManager` Script requires them and starts them in order, so systems can call each other (for example `Inventory.Has(player, "Lighter")`).

**Golden rule:** never trust the client. Any request from a client ("I picked up the lighter", "I threw the lighter") is checked on the server before it changes game state.

**Story attributes on `workspace`**, in the order they're set:

| Attribute | Set by | When |
| --- | --- | --- |
| `NightmareStarted` | `OpeningScene` | The black book is found |
| `RitualPerforming` | `RitualSystem` | While the ritual runs (cleared 4 s after the key forms) |
| `AwaitingFlame` | `RitualSystem` | While the candles wait for the lighter |
| `RitualDone` | `RitualSystem` | The Magic Key has formed |
| `CastleSpellBroken` | `CastleDreadmoor` | The magic wand is picked up (any time) |
| `UnderworldOpen` | `Underworld` | The key opens the Gate of the Underworld |
| `ChristmasSaved` | `LairGiants` | Santa and Rudolph are turned good in the circle |
| `ElvesHome` | `NorthPole` | The elves reach their bedroom (after `RitualDone`) |
| `SantaHome` | `NorthPole` | Santa has met Mrs. Claus on the porch |
| `ChristmasMorning` | `Homecoming` | Someone has talked to Santa at home |

**Player attributes:** `Character` (Logan or Declan), `Checkpoint` (the last pad's name), `CaughtBy` (shows the caught screen), `ChilledUntil` (a spirit's touch), `Sleeping` (in a sleeping bag), and the volume settings `MasterVolume`, `MusicVolume`, `EffectsVolume` and `AmbienceVolume`.

### Building the map

**🔒 Privacy rule: Cassmoor is fictional.** Because the game will be public, the map must **not** be based on where anyone on the team actually lives:

- Don't recreate real homes, streets, schools, parks or neighbourhood layouts.
- Don't use real addresses, street names, house numbers or recognisable local landmarks or businesses.
- Don't model the inside of anyone's real house (room layout, belongings, family photos).
- Mix ideas from movies, books and imagination instead. A good test: *someone who knows the team shouldn't be able to recognise any place in the game.*

**General**

- The greybox lives in `Workspace.Cassmoor.Greybox` so it can be swapped for detailed models later. Aim for a town that takes about 2–3 minutes to cross on foot.
- North is −Z. The town's snow terrain has its top at y 0; creek water is at y −4 (`CreekLines.WATER_Y`) and −20 in the tunnel and gorge (`GORGE_WATER_Y`). Invisible walls in `Boundaries` close the map: north of z −1024 at x −1150 (the castle) and x 840; south of it, the countryside reaches x −1500 (west) and 1100 (east) down to z 1330, with short walls at x ±250 from there to the brick wall; z −1814 (north) and the far south past the underworld (z 5206). The map's `WORLD` (in `MapSystem` and the `Map` client) runs from x −1550 to 1150. Only `Spawn_Main_House` is enabled.
- **Streaming:** models that must be seen from far away or found by scripts at any distance are `ModelStreamingMode = Persistent` (`Hollow_Gloom`, the snow plows, the portals, `MenuCamera`, the lair giants); small animated models are `Atomic` so all their parts arrive together. Things the server builds at runtime (`Workspace.Enemies`, `Christmas_Morning`) follow the same rule.
- **Animals** are found by attribute, so new ones work without code changes: `AnimalInteractionReady = true` for cows and bulls (a name starting with "Bull" makes it a bull), `PetKind = "Dog"` or `"Cat"` for pets. They're anchored and moved by the server with `PivotTo`, with the pivot at their feet. When swapping in detailed models, keep the attributes, the part names (`Head`, `Tail`, `CowMoo`) and the pivot.
- **Seats** tagged `LogSeat` (with an optional `SeatLabel`) have `CanTouch` off so bumping into them doesn't sit you; `Campsite` gives each a **Sit** prompt.
- **Toilets**: Models tagged `Toilet` get an invisible `ToiletSeat` from `Toilets` at startup, on the first part whose name starts with `Seat` (or the `Bowl`) and facing away from the `Tank`, with a **Sit** prompt. Sitting plays a random fart from the seat's `FartEmitter` with a puff of green `Stink`, and another every 5 to 11 s while you stay sat. Getting up flushes it: the `Handle` lever turns on its end nearest the `Tank` so its free end dips, or the `Chain` links and `Pull_Handle` are tugged down 0.3 studs, then they spring back, and the flush plays. Tag any new toilet built in Studio and it works too.
- **Ladders:** walking off a deck doesn't grab a ladder in Roblox. An invisible part tagged `LadderTop` (facing out, with a `HangAt` attribute) at the top lets the `Campsite` client put you on the ladder when you walk over it.
- **Hills:** the rolling hills are terrain generated outside the town: from a grid of every part's footprint, water and any ground that isn't flat at y 0, the hills fade in from 16 to 136 studs away from anything built, so roads, houses, yards and the creek stay flat. Heights are layered `math.noise` (gentle, up to about 45 studs), rising to wooded ridges past the boundary walls. Trees on the hills are in `Hill_Woods` (copies of the `East_Trees` pine and bare tree, `LevelOfDetail = SLIM`; those past the boundary don't collide). Before building in hill land, flatten it first (keep 0.5 occupancy in the −4..0 voxel layer for flat ground at y 0).
- **Hill roads:** `Fox_Hollow_Road` and its courts follow the ground: each road's height profile was smoothed and kept under a 7.5% grade, then the terrain was cut and filled to it (flat under the road and yards, blending back into the hills over about 20 studs). Their slabs are 1.8 studs thick so no gap shows on slopes. The old ground under the south end of Hemlock Road was only a thin skin of terrain (you could see the sky through it); it's now solid snow down to y −32 like the rest of the town.
- **Roads:** `Hemlock_Road` was laid along a Catmull-Rom spline in 8-stud slabs (`Surface.Asphalt`, top at y 0.38 so Main Street wins where they overlap), with `Shoulders`, `Markings` (edge lines, double yellow, stop bars), `Wear` (patches and cracks), `Snowbanks`, `Stone_Walls`, `Roadside` (utility poles with `Beam` wires, reflector posts, signs) and the `Creek_Bridge`. `Main_Street_Roadside` holds Main Street's power line.
- **Terrain:** to move terrain use `Terrain:CopyRegion`/`PasteRegion` slice by slice; to raise ground, shift voxel columns with `ReadVoxels`/`WriteVoxels` (voxel surface = cell bottom + 2 + 4 × occupancy). Leave columns with water in them alone.
- **Gotchas:** text in a `RichText` label must write `<` as `&lt;`. The Glass material hides `SurfaceGui` text behind it, so see-through windows with signs behind them use transparent SmoothPlastic. Lights inside multi-storey buildings need `Shadows` on, or they shine through the floor above. Signs use `SurfaceGui`s with `SizingMode = PixelsPerStud`.

**Areas**

- **Frostbite Hollow and the lair.** The brick wall crosses town at z 1435 (an invisible `Swimmer_Block` under its creek arch). Frostbite Pass climbs from y 0 to y 40 at the clearing (never steeper than about 4%); the Hollow climbs from y 40 at the archway (z 2125) to y 96 at the lair (floor y 97). `RitualAtmosphere`, `HollowAir` and `CreepySounds` start at the archway and are full from z 2260 (darkest from z 2460). The iron fence has invisible `Collision` sheets, which the `Canoe` collision group passes through. Trees tagged `SwayTree` (`Base`, `Height`, `Kind` attributes) sway within 110 studs of the camera with `BulkMoveTo`, every other frame; `Perch_Branch` and `Perch_Snow` parts don't move, so the owls stay put. Owls tagged `CreepyOwl` watch within 70 studs; only `Skittish` ones fly, at 22 studs (`OwlSystem` decides, the client plays it), and come back a minute later. Leaf drifts are tagged `LeafPatch` with a `Radius`. `GhostDeerHerd` moves six ghost deer (template `ReplicatedStorage.Assets.Ghost_Deer`): at most one within 90 studs of a player, and one crosses the path every 16–32 s. The lair's dolls (`CreepyDoll`) turn only while off screen, within 50 studs.
- **Cassmoor Creek.** `CreekLines` holds the centre lines (`West`, `East`, `South`, `North`; points on `South` carry the water height as a third number, and `AT_WATER_Y` lists the lines at `WATER_Y`) and `waterfalls`. The map, the canoe, `CreekSounds` and the crayfish all read it.
- **Vehicles** (`Vehicles` + `VehicleDriver`, tags `Snowmobile`, `Bicycle`, `Canoe`). Speeds in studs/s: running 16, bicycle 21, Santa 22, Rudolph 24, snowmobile 48, canoe 14. The rider's client drives (network ownership); a vehicle left alone for 150 s goes home. The canoe raycasts the terrain ahead and stops if it isn't water; within 18 studs of a waterfall it looks from above the falls so it can drop down and climb back. It and its paddler are in the `Canoe` collision group (no collisions with `Default`), and getting out puts you on dry ground within 32 studs.
- **Snow plows** (`PlowSystem`, tag `SnowPlow`, `Bay` attribute): one leaves every 70–160 s at 24 studs/s. Their routes and the road snow (`Workspace.Road_Snow`, which they clear and which grows back) come from the centre lines in `PlowRoads`, traced from the asphalt parts with their heights; dirt and gravel roads aren't in it. Route A does Hemlock Road and Fox Hollow Road with its courts, the north end of Main Street and North Pole Lane; route B does the side streets, Hemlock and Fox Hollow the other way, Juniper Court, Frostbite Pass, the Market Crossroad and the park. If you move or add a paved road, trace it into `PlowRoads` and add it to a route (and to `SleighRoute` if it has Christmas lights). A plow knocks players aside (25 damage), but not sleigh riders, and when the sleigh is in its lane up to 45 studs ahead it drops to the sleigh's speed (and stops within 28 studs).
- **The sleigh ride** (`SleighRide` + `SleighRoute` + `SleighRide.client`, `Remotes.SleighRide`, `Greybox.Sleigh_Ride`). `SleighRoute.Build` strings together the `PlowRoads` centre lines (out and back along each side street and Fox Hollow court, once round each turnaround, keeping 2.6 to 3.8 studs right of the centre line), rounds the corners (Chaikin) and gives each stretch a speed: 11 studs/s past the lights, 15 on Main Street, 21 on the empty stretches of Hemlock Road. Its `marks` are where the driver speaks. The sleigh's `Root` is anchored and moved every Heartbeat (like the plows), facing a point 10 studs ahead and following the ground by raycast; the rest of the sleigh, the driver and the riders are welded to it. It slows for bends and pulls up gently at the end. Sleigh attributes: `State` (Parked, Boarding, Touring, Stopping), `Speed` and `Stop`. "Ride the sleigh" (a `ProximityPrompt`) seats you in a passenger seat; it leaves 8 s later, or 2.5 s after both seats are full. Riders have the player attribute `OnSleigh`, and while anyone rides `workspace.SleighTour` is set. Leaving (the `Leave` request, jumping, dying or leaving the game) sets you down on the sleigh's right; with nobody left it stops, Mr. Pemberton says goodbye and it sparkles back to `Sleigh_Park`. Mr. Pemberton is made at startup with `CreateHumanoidModelFromDescriptionAsync` (Black Vintage Tailcoat, suit trousers, a top hat, a moustache and a red scarf) and sits in `Driver_Seat`. The client animates the horses' `Motor6D`s (a four-beat walk timed to the sleigh's speed, head bob, tail swish, head tosses while waiting) and plays the sounds from `AudioEmitter`s on the sleigh. The rider's panel uses an `InputContext` with a Get off `InputAction` (X, ButtonB and the button). In Studio, setting the sleigh's `DebugDistance` attribute during a tour jumps it along the route.
- **Portals** (`PortalTravel`, tag `Portal`, `PortalId`/`LinksTo`, `Enabled = false` switches one off; streamed `Persistent`). Not usable while riding a vehicle.
- **Crayfish** (`Crayfish` client, `CrayfishCatch`, `Remotes.Crayfish`): they follow the `Creek_Path` points, flee anyone moving faster than 3 studs/s within 9 studs, and slip away 30% of the time when caught. Gamepad and touch dropping is a `DropCrayfish` InputAction in a `CrayfishContext`, enabled only while one is held. A caught one is replaced after 45 s; a dropped one leaves after 90 s.
- **Playground** (`Playground` + client, rides tagged `PlaygroundRide` with `RideType` and `Pivot`): each client moves the rides itself. The merry-go-round's push is stored in `Angle0`/`Omega0`/`T0` and worked out by `PlaygroundMotion`, so everyone sees the same angle. `GhostUntil` sets an empty swing swinging.
- **Campsite** (`Campsite` + client, `Remotes.Camp`): `SleepingBag`, `CampItem` (with `ItemName` and a `Handle`; the original waits in `ServerStorage.CampItemsInUse` and comes back after 120 s on the ground), `Campfire` (`Lit` attribute), the bucket (`Full`; fills where `ReadVoxels` finds water within 7 studs, or at a well) and the `Telescope` (`ViewFrom`, `Target`; the server streams in the area round `ViewFrom`).
- **Home life** (`HomeLife` client): `FireCrackle` (only while `Lit`), `PetSnake`, `SingingFish` and `PlayableMusic` (the server writes `SongStart`; `Song` and `SongLength` attributes), `RockingChair` (rocks in time with `GetServerTimeNow`). `Wells` handles models tagged `Well`.
- **Pets** (`PetSystem`) path with `PathfindingService`: they notice players within 40 studs of home, follow within 75, never step onto road parts (except the Town Square paving), and cats use a 0.6 agent radius to fit through doors. Their sounds are AudioPlayers wired to an AudioEmitter on the head. Pets whose parts have `Stand` and `Sit` CFrame attributes (relative to the pivot; the poodle and the sheepdog) sit while idle at home and stand to walk, greet or bark; parts named `Tail_*` move with the `Tail` when it wags. The poodle (`PetKind` "Poodle") yips and wags the first time it reaches each player. The poodle's prompt uses F (Y on gamepad) because the sheepdog lives with it and uses G, and Roblox shows only one prompt per key. The sheepdog (`PetKind` "Sheepdog", a guard) barks in bursts (the "Dog bark" sound played at 0.78 speed, twice) at the nearest player within her `GuardRadius` (46) of her `GuardCenter` (the middle of the house) that she isn't friends with. She counts each player's visits for the server session (a visit starts on coming within the radius and ends past radius + 10); after `FRIEND_AFTER_VISITS` (3) visits she's that player's friend. While a friend is near she walks in to her `InsideSpot` (her bed by the fireplace), opening her `HouseDoor` (an ObjectValue) with `Doors.SetOpen` and waiting for it to swing before pathing, and her prompt is enabled; players who aren't friends yet get a bark if they press it. Her kind `farts`: every 30–80 s with someone within 45 studs, one of the toilets' fart sounds (lower) and a green `Stink` cloud from her `Rear`.
- **Farm** (`CowSystem`, `Farm`): cows walk only while a player is near the pasture, drink at `DRINK_SPOTS` and walk `BARN_ROUTE` to a free `Cow_Spot`. Hens (`Chicken`) lay up to 3 eggs per nest (`BrownEggs`).
- **Town Square shops** (`TownShops` + client, `Remotes.Shop`): Models tagged `ShopItem` (`ItemName`, `Use` = Eat, Drink, Hammer or Swing, `ActionText`, a `Handle`) give a Tool copy (one of each, up to 8; food lasts three clicks). Parts tagged `ShopAction` run their `Action` (Register, Bell, Gong, PunchBag, BoardBreak, PaintShaker, KeyCutter, FuelPump, Mister, Globe, Read or Message).
- **Christmas lights** (`ChristmasLights` client): a Folder or Model tagged `ChaseLights` with `Mode` (`Chase`, `Blink` or `Twinkle`), `Steps` and `Interval`; its `Bulb` parts have `LitColor` and `Step`. Only within 260 studs.
- **Snowmobile trails** (`SnowmobileTrails`, `Greybox.Snowmobile_Trails`). Each trail's centre line is a point every 8 studs (x, top of the tread, z); C1 is a closed loop and the others join it at the `junctions`. The tread is 13.5-stud-wide snow parts sitting 0.3 above the terrain, which was graded under them (no slope steeper than about 18%). If a trail is moved in Studio, trace its points again so the map matches.
- **Live map** (`MapSystem`, `Map` client, `Remotes.Map`). The server builds everything the map can draw at startup (with streaming the client only has nearby parts): places from `MapSystem.PLACES` (a region, a label spot and shapes, taken from models with `from` paths or given as rectangles and circles), and roads, paths, snowmobile trails (from `SnowmobileTrails`) and creek lines cut into pieces of up to 60 studs. It checks each player every 0.4 s on a 100-stud grid; a piece is found within 80 studs. Discoveries are saved in the `MapDiscoveries` data store under `User_<UserId>` with `UpdateAsync` (every 2 minutes, on leaving and on shutdown). In Studio this needs **Studio access to API services**; without it the map starts empty each time.
- **Castle Dreadmoor** (`CastleDreadmoor` + client). The stone circle's centre is (−700, 50, −1560) (`RitualSystem.CENTER`, `RitualAtmosphere`, the giants' `siteSpot`s). The drawbridge turns round its hinge over 6 s (winch: hold E 1.5 s) and rises again once it's been down 90 s with nobody within 80 studs, but never during the ritual. Boulders roll every 3.2–5.2 s while someone is within 320 studs (top speed 42). The logs swing with periods of 3.6 and 3.0 s through 58°; the client swings them from `GetServerTimeNow()` and the server works out where they are from the same formula. Gargoyles (`CastleGargoyle`) take turns on a 7 s cycle with their eyes flaring 0.8 s before. Wraiths (`CastleWraith`, template in `ServerStorage`) fly on routes from their `Radius`, `RadiusSwing`, `Height`, `HeightSwing`, `Speed`, `Weave` and `Phase` attributes, within 700 studs of you. The wand (`FloatingWand` tag) sets `CastleSpellBroken`.
- **The moat's alligators** (`MoatGators` + client, started by `CastleDreadmoor`). Six copies of `ServerStorage.Moat_Alligator_Template` (a free skinned alligator from the Creator Store, scaled to about 18.6 studs, with an invisible `Root` facing its snout and two `Eyeshine` BillboardGuis on attachments under its `Bip01-Head` bone) in `Workspace.MoatGators`, tagged `MoatGator`. The open water runs 109–132 studs (square distance) from the centre with its surface at y 44; they swim a rounded-square ring 120.5 out, up to 7 either side, with the `Root` 1.3 below the surface, and only move while someone is within 450 studs. **Swim** at 2.5–5 studs/s with a new whim every 6–16 s; **Stalk** someone outside the walls (or on the drawbridge) within 42 studs: swim under them at 8, lie 3 studs toward their bank, body along the moat and head turned up to 40° their way, hiss every 6–11 s and snap within 20 studs (every 3.5 s); harmless. **Attack**: `CastleDreadmoor`'s moat check calls `MoatGators.Attack` for anyone in the water, and the nearest one races there at 30 studs/s and bites within 7 studs (or after 3 s), which throws them back to the bank; climbing out first calls it off. **Doze** once `CastleSpellBroken` is set. The server sets the `Mood` and `SnapAt` attributes; the client swishes the tail bones, lifts the neck and head 12° each and drops the jaw 38° over a 0.9 s snap, and turns the eyeshine on at night (or once `NightmareStarted` is set) unless they're dozing. Sounds: "Hissing Alligator 1" (9114808824) and a water slosh (9114081313).
- **The North Pole** (`NorthPole` + client). Island centre (570, −1420), moat radius 150–190. The candy-cane path follows `x = 245 + 135t, z = −1420 + 40 sin(2πt) sin(πt)`. The client turns `ToyTrain`s (`Centre`, `Speed`), carries `ConveyorBelt` toys (`Centre`, `HalfLength`, `Radius`, `Speed`, each toy's `Offset`) and spins `SpinningGear`s within 220 studs, and plays the Christmas playlist inside the gate (x > 436 and within 150 of the centre). The map's North Pole region starts at the gate (x 432), so the path doesn't give it away. Mrs. Claus (`MrsClaus`, R15, network owner the server) is walked with `PathfindingService` between her spots. The elves (`NorthPoleElf`, `Bed` 1–3) wait in `ServerStorage.North_Pole_Elves` and open doors with `Doors.SetOpen(door, open)`; if the server starts with `RitualDone` set, they're simply at home.
- **The underworld** (`Underworld` + client) is in the same place as the town (the cavern is terrain at x −232..232, z 3880..5156); players move with `PivotTo` or the portals. If it ever gets too big, `TeleportService:TeleportAsync()` to a separate place is the fallback. Parts tagged `UnderworldHazard` (the fire river, Tartarus) throw you back to safety.

### Menu, players and checkpoints

- **Main menu.** `StarterGui.MainMenu` (`IgnoreGuiInset`, `ResetOnSpawn = false`, set in `init.meta.json`). The layout is built in Studio: `Card` holds `MainPage` (title, tagline and the `ButtonStack`) plus `SettingsPage`, `CreditsPage` and `QuitPage`, each with a `BackButton`. `MenuController` shows one page at a time; if you rename buttons or pages in Studio, update it to match. The player-count, waiting and character pages are built in code from the Studio ones (`QuitPage` as the page template, the Play button as the button template).
- **Settings.** Four volume rows (Master, Music, Sound Effects, Ambience): `MenuController` clones the Studio-built Master row for the other three. Each moves in steps of 10% and sets its player attribute, which `AudioMix` applies.
- **Behind the menu.** `MenuCameraPoint` sits inside a Model streamed `Persistent`, and the controller calls `RequestStreamAroundAsync` so the castle is there to look at; the backdrop is 0.45 transparent. Your character's root is anchored on the client and the touch controls are hidden until **Play**. Roblox doesn't let a game close itself, so **Quit** explains how to leave through the Roblox menu.
- **Characters** (`CharacterSelect`, `CharacterLooks`, `Remotes.ChooseCharacter`). The menu sends `("Hello")` and `("Pick", name)`; the server answers `("Picks", picks)`, `("Taken", name, byName)` or `("Chosen", name)`. Picks are handled one at a time, so two clicks on the same boy give him to the first. The pick is stored in the `Character` attribute and freed when the player leaves. Choosing reloads the character with `Player:LoadCharacterWithHumanoidDescriptionAsync`; `CharacterSelect.Respawn(player)` does the same after a catch, and any other respawn is dressed on `CharacterAdded` with `Humanoid:ApplyDescriptionResetAsync` (checked with `CharacterLooks.IsWearing`). `StarterPlayer.LoadCharacterAppearance` is off. `CharacterSelect.NameOf(player)` gives the boy's name for captions. The name over the head is `Humanoid.DisplayName`. Declan is `HeightScale` 0.88 with width and depth 0.92.
- **The buddy** (`Buddy`). When exactly one player has picked a boy and nobody has the other, the other boy is made with `Players:CreateHumanoidModelFromDescriptionAsync` (its `Animate` LocalScript removed; the default R15 idle, walk, run, jump, fall, climb, sit and swim animations are played from the server) and put in `Workspace.Buddy`, owned by the server, unable to die. Every 0.15 s he walks to 4 studs behind you once you're 9 away (or moving), stops at 5, matches your `WalkSpeed` and hurries at 1.3× when 18 behind, steps aside if you walk into him, and takes a `PathfindingService` path when he can't see you. More than 70 studs away (or 22 above or below), or no progress for 2.5 s, and he pops up just behind you on your floor. While you sit in a `VehicleSeat` he's taken out of the world and comes back beside you when you get off. On the sleigh ride he sits in the other passenger seat, and gets off when you do. He goes when a second player picks his boy (or you leave) and comes back if they leave. Systems that skip player characters in their ground checks (pets, spirits, elves' ghosts, the giants in town, crayfish) skip `Workspace.Buddy` too. Nothing hunts him.
- **Menu portraits** are built on the client with `Players:CreateHumanoidModelFromDescriptionAsync` in a `WorldModel` inside a `ViewportFrame`; a model built on the server and copied over doesn't show its layered clothing. Both use the same camera, so Declan looks shorter.
- **Outfits** are catalog items, which any game can put on a character. Items by other creators can be taken off sale or moderated; if a piece goes missing, swap its id in `CharacterLooks`.
- **2 players.** The place's server size is 2 (Open Cloud `serverSize`, also under Game Settings → Places). 2 Players calls `SocialService:CanSendGameInviteAsync` / `PromptGameInvite`.
- **Checkpoints** (`Checkpoints`): every 0.5 s, a player within 14 studs of a pad in `Greybox.Checkpoints` gets its name in `Checkpoint` and a "Checkpoint reached" notice (quiet for the first one). On `CharacterAdded` the new character is moved onto that pad, facing the pad's front. `Checkpoints.client` tweens the snowflake of your own checkpoint from dim blue to warm gold (and back when you move on), emits its `Lit_Sparkles`, and lights it again if it streams back in.

### Items, the black book and the quest log

- **Items.** `ReplicatedStorage.Modules.ItemConfig` defines every item (name, HUD label, icon, how many are needed, list order, `NeedsBook`); adding one there puts it on the HUD. Pickups are anything tagged `Pickup` with an `ItemId` attribute; `Inventory` adds a **Pick up** prompt (E) if the model has none. Counts are shared by the team. A `collected` guard stops two players taking the same item, and only living players can pick up.
- **Inventory API** (server): `Inventory.Count(itemId)`, `Inventory.Has(player, itemId, amount?)`, `Inventory.Remove(player, itemId, amount?)`, `Inventory.HasEverything()`, `Inventory.OnCollected(callback)`. The `player` argument is kept so the API won't change if inventories become per-player.
- **Networking and HUD.** The server sends the whole count table with `InventoryChanged:FireAllClients(counts)`; a client that joins late calls `InventoryChanged:FireServer()` for a snapshot. The HUD (`StarterGui.HUD.ItemList`, built in Studio) clones its hidden `RowTemplate` for each item and stays hidden until **Play**.
- **Prompt keys:** items use **E**; the dog and cats use **G** and **F**, because Roblox shows only one prompt per key and the pets' prompts were hiding items.
- **Story tools** (`StoryTools.Give/Take/Has/Holder`): the Magic Key, the pillow, the magic wand and the lighter are Tools in `ReplicatedStorage.Assets` with a `StoryItem` attribute. They're also put in StarterGear so they survive a respawn. If the holder leaves, each goes back where it belongs: the key over the altar, the pillow to its shrine, the lighter to the other player.
- **The opening scene** (`OpeningScene`): the first time the `BlackBook` is collected it sets `NightmareStarted`, sends `Story.Nightmare(nil, finderName)` to everyone and, 13 s later, `Story.OpenBook(finder)`; the other player gets a notice. The scene (`Story.client`, kind `Nightmare`) never moves the camera, so it can't break anything: a `ColorCorrectionEffect` flicker for 3 s, the APM "Midnight Horror - Sting", sleigh bells, thunder, Evil Santa's laugh (an `AudioTextToSpeech` in his lair voice, VoiceId 1, pitch −9, speed 0.8, with an echo, generated when the game starts), a red flash, camera shakes and four captions.
- **Locked items:** `Inventory` refuses items marked `NeedsBook` (the candles and the lighter) until `NightmareStarted`, and `LairGiants.checkForIntruders` does nothing until then.
- **Quest log** (`QuestLog.client`): its own ScreenGui, shown once `NightmareStarted` is set and the HUD is on. The **Book** button sits under the item list; B, D-pad up or the button toggle it through the Input Action System, and while it's open a high-priority sinking context closes it with gamepad B or the X. The right page lists 8 steps: candles and lighter (inventory), reach the castle (noticed on the client within 230 studs of it), `RitualDone`, `UnderworldOpen`, the pillow (inventory), `ChristmasSaved`, `SantaHome` and `ChristmasMorning`. A step counts as done if any later step is, and a red dot marks a step reached since the book was last opened. The book's words are a first draft in this script.

### Enemies

- **Everything waits for `NightmareStarted`.** The elves' ghosts and the spirits live in `Workspace.Enemies` (created at runtime, each model `Atomic`). The ghosts turn back into elves once `RitualDone` is set; the spirits vanish in gold sparkles once `ChristmasSaved` is set.
- **The shared catch** (`EnemyAI/Catch`): `Catch.Player(player, byName)` sets `CaughtBy` (`GiantChase.client` shows "<byName> caught you!"), stops the player and after 1.6 s respawns them with `CharacterSelect.Respawn`; the checkpoint does the rest. `Catch.CanCatch` is false while riding a snowmobile or the sleigh (`OnSleigh`), carrying the pillow, already caught, or for 6 s after respawning (`Catch.JustRespawned`).
- **The sleigh ride keeps them away.** While `workspace.SleighTour` is set, Santa and Rudolph go home in a puff of smoke if they're out and don't wake or go prowling, and the elves' ghosts and the spirits vanish in a burst (their models are unparented, so their whispers stop) and come back where they were when the tour ends. The ghost deer aren't affected.
- **Street routes** (`EnemyAI/Patrols`): closed loops of points along the road centrelines: `Patrols.Santa`, `Patrols.Rudolph` and the three `Patrols.Elves` (Jingle, Twinkle and Pip), plus `Patrols.Nearest(route, position)`. Change the points there to change where they go.
- **Santa and Rudolph** (`LairGiants`, models tagged `LairGiant`, `GiantState` attribute: Home, Waking, Chasing, Returning, Lured, Patrolling, Saving, Saved, Leaving, Gone).
  - *In the lair:* walking halfway into the cavern wakes them; they shrink to about 23 studs tall to fit the 26-stud door and chase the nearest player. The lair door (`LairDoor.SetLocked`) stays open while they hunt. They give up at z 2610, a third of the way back along the path, and walk home.
  - *In town:* at night, with both at home, nobody near the lair and no pillow out, they come out together 75 s after the book (a prowl lasts 150 s, then they rest at home for 90 s before the next), appearing in red smoke on their routes ("The ground shakes..." within 300 studs) and walking at 12 studs/s. They spot catchable players within 90 studs with a clear line of sight, path to the last place they saw you every 0.7 s (`PathfindingService`, agent radius 4, height 12, no jumping) and give up after 6 s without seeing you or getting closer. When the prowl ends, or once one catches someone, it vanishes home.
- **The elves' ghosts** (`EnemyAI/ElfGhosts`, copies of the real elves from `ServerStorage.North_Pole_Elves` with their tags removed, tagged `ElfSpirit`, `Elf` and `State` attributes): every part is anchored, can't collide (collision group `ElfGhosts`) and is shown at 22% of its normal opacity, with a red `EyeGlow` light on the head and mist from the root. The whole elf is moved each frame with `workspace:BulkMoveTo`, its feet floating 1.6 studs above a ground raycast (which ignores `Workspace.Enemies`) with a bob and sway, and it leans into a swoop. **Drift** at 12 studs/s, looking every 0.25 s for a catchable player within 55 studs it can see; **Warn** for 0.9 s (a giggle, eyes flare, and a taunt caption, at most every 20 s per player); **Swoop** at 32 studs/s for up to 2.4 s, turning at most 55°/s, stopping at anything solid ahead and catching anyone within 5 studs ("Jingle's ghost caught you!"); **Rest** 2.5 s; **Return** straight to the nearest route point, through walls. A looping whisper (louder and quicker with speed) is heard up to 110 studs; `Spirits.client` fades them in from 110 studs, fully seen within 50. When `RitualDone` is set each ghost gets `Freed`: it loses the `ElfSpirit` tag, glow and mist, bursts into gold sparkles, its parts fade back to their normal look over 1.5 s while it sinks to stand on the ground, and it stays 6 s with a speech bubble, then vanishes in sparkles. `NorthPole` brings the real elves in at the gate 9 s after the ritual.
- **Spirits** (`EnemyAI/Spirits` + `Spirits.client`, template `Spirit_Template`). Five spirits (`EvilSpirit`) drift within 65 studs of their haunts at 4.5 studs/s and go straight for the nearest player within 60 studs at 9 studs/s, through walls, never more than 110 studs from home. A touch (3.5 studs) sets `ChilledUntil` (server time + 3 s) and `WalkSpeed` 7; the spirit then sets `Faded` for 8 s and drifts off. The client fades them with `LocalTransparencyModifier` (seen within 22 studs, gone by 60) and plays the frost screen and ice crackle. Whispers are a looping `AudioEmitter`, heard within 45 studs.

### The ritual, the lighter and the lure

- **The ritual** (`RitualSystem.perform`): hold E at the altar with the book, 5 candles and the lighter (missing items are listed). The book opens, the candles appear and are tagged `RitualTarget`, `AwaitingFlame` is set and the caption "Throw the lighter at them to light them!" repeats every 45 s. `RitualSystem.LightCandles(candle)` lights all five starting from the one hit; then the runes blaze, the ground shakes and the **Magic Key** forms in a vortex in front of whoever started it. "Take" gives the `Magic_Key` tool; if its carrier leaves before the gate is open, it floats back over the altar.
- **The lighter tool.** `ReplicatedStorage.Assets.Lighter_Tool` (`StoryItem` "Lighter", can't be dropped). `ThrowSystem` gives it when the lighter is collected; if whoever has it leaves, it goes to the other player or the next to arrive.
- **Aiming** (`ThrowController.client`): an `InputContext` (enabled only while the lighter is in your hand) with one Bool `InputAction`, bound to `MouseLeftButton`, `ButtonR2` and a THROW `TextButton` (shown when `UserInputService.PreferredInput` is Touch, just left of the jump button). Holding charges a strength from 0.15 to 1 over 1.1 s. A `Beam` between two attachments on `Terrain` draws the arc as a Bézier curve, with a ring where it lands (found by stepping the path with raycasts). Letting go fires `Remotes.ThrowLighter(direction, strength)`. A click that starts on a button or panel doesn't aim.
- **Throwing** (`ThrowSystem`): checks the arguments (types, NaN, size), a 0.8 s cooldown and that the lighter is in the thrower's hand, then launches a server-owned copy at `ThrowConfig.Speed(strength)` (40 to 105 studs/s). It's grippy and doesn't bounce. `ThrowConfig` is shared by the arc and the throw, so they match (tested to within 0.2 studs). Each frame the path is checked against `RitualTarget` candles (within 3 studs counts). A miss settles (or after 8 s) with a **Pick up** prompt; a lighter that falls below `FallenPartsDestroyHeight + 40` or into water comes back to the altar after 10 s.
- **The gate** (`Underworld`): hold E at the lock (from the canoe, or swimming) with the key. The doors open, `CanoeBarrier` goes, `UnderworldOpen` is set and `Portal_UnderworldGate` is enabled.
- **The pillow** (`Pillow_Tool`, `StoryItem` "Pillow") waits in the Elysian Fields shrine and goes back there if its carrier leaves.
- **The lure** (`LureSystem`, `LairGiants`): `LureSystem` records the carrier's trail (a point every 4 studs; a gap over 60 studs is a jump, such as a portal). When the carrier comes into the lair or within 100 studs of the giants, they go **Lured** and walk the trail (Santa 18 and Rudolph 32 studs behind, speeding up to 75 when they fall behind and puffing across jumps). Once a lured giant stands in the circle (and the other arrives, or after 25 s), both are **Saved** and `ChristmasSaved` is set.

### The ending

- **`Homecoming`** waits for `ChristmasSaved`. After 20 s it calls `LairGiants.Depart()`: the giants go `Leaving`, rise 120 studs while spinning over 6.5 s in a burst of sparkles, then go `Gone` (moved to `ServerStorage`). 7 s later it calls `NorthPole.SantaComesHome(Homecoming.ChristmasMorning)` and tells everyone to visit Santa.
- **`NorthPole.SantaComesHome`:** Good Santa (`ServerStorage.Good_Santa_Template`, built from Mrs. Claus's R15 rig with a Santa outfit made of parts) flies home in `Santas_Sleigh`, which `NorthPole.Init` moves to `ServerStorage` until then. For the flight every part of the sleigh is welded to an invisible `Sleigh_Root` and unanchored (with collisions, touches and its prompts off), a harnessed Rudolph (a clone of Blitzen with a glowing red nose, turned to face down the runway) is welded in front, Santa is sat in a seat, and the server moves only the root each Heartbeat along a Catmull-Rom path through `SLEIGH_PATH` (offsets from where the sleigh rests: in from the east, a banking turn north of the house clear of the barn, and down onto its spot) over 16 s, slowing as it lands, with looping sleigh bells and gold sparkles. Then Santa climbs out, every part is put back exactly as it was built and the prompts come back. If the sleigh is missing he appears at the gate instead. Halfway through the flight Mrs. Claus's routine is cancelled and she goes out through the front door (`Doors.SetOpen`, so it works even if the elves shut it) to meet him on the porch. While they talk, the harnessed Rudolph vanishes in sparkles and Rudolph appears in his stall (another clone at x 540, and the sign changes to "Welcome home, Rudolph! ♥") and `SantaHome` is set. She goes back to her routine; he goes in, the front door shuts, he sits in `Santas_Armchair` and his **Talk** prompt turns on.
- **Christmas morning:** the first time anyone talks to Santa, 8 s later `Homecoming.ChristmasMorning()` runs (once). It sends `Story.Morning(nil)` to everyone and, after the 2.6 s white fade-in, sets `ChristmasMorning`, builds `workspace.Christmas_Morning` (10 presents under the Main House tree, and a 2.4× copy of that tree with 16 presents on the Town Square paving), sets everyone's checkpoint to the Main House and moves them beside the tree. `Story.client` plays the captions, the Christmas music (through `AudioMix` Music) and the credits (taken from the menu's credits page), then a "Merry Christmas!" notice. `RitualAtmosphere` switches to a sunny morning at once (ClockTime 9).

### Sound and lighting

- **Volume** (`AudioMix`, client): builds `SoundService.AudioMix`, an `AudioFader` each for Music, Ambience and Effects into a Master fader and the `AudioDeviceOutput`. Client scripts play through `AudioMix.Output(category)` or `AudioMix.Connect(source, category)` instead of making their own output. `SoundService.DefaultListenerLocation` is `None` and AudioMix puts an `AudioListener` on the camera, wired into Effects, so every 3D `AudioEmitter` follows the Effects volume. Old `Sound` objects are put in the `LegacySounds` SoundGroup (Master × Effects). New sounds should use the Audio API (`AudioPlayer`, `AudioEmitter`).
- **Lighting** (`RitualAtmosphere.client`) is the only script that sets `Lighting`. It keeps a base look (afternoon, then night from `NightmareStarted`, ClockTime 21.6 with blue ambient and thicker haze, then morning from `ChristmasMorning`) and blends towards each zone's look by distance: the castle's stormy gloom, Frostbite Hollow, each underworld zone, the North Pole's rosy dusk (clock 17.8, full within 230 studs of the centre, gone by 330) and the ritual's purple dark while `RitualPerforming` (full within 75 studs, gone by 190). While you ride the sleigh (`OnSleigh`) it fades over 4 s to a clear, dark night (ClockTime 22) on top of the base look, whatever the time of day, and back when you get off.
- **Audio rules:** only use audio you own, that is free to use in the Creator Store, or that is in the public domain; don't upload copyrighted songs. Keep it **spooky, not gory** (NFR-03): scares come from sound, darkness and surprise.

## Getting Started

### Prerequisites

- [Roblox Studio](https://create.roblox.com/) (latest version)
- A Roblox account with access to the place (it is on the developer's account; a Group comes later, see [Team Access](#team-access))
- [Rojo](https://rojo.space/) and [VS Code](https://code.visualstudio.com/) to edit scripts (see [How to Use Rojo](#how-to-use-rojo))

### Running the Game Locally

1. Open **Roblox Studio** and sign in.
2. Open the **Nightmare in Cassmoor** place.
3. If you changed any scripts, run `rojo serve` and connect the Rojo plugin first.
4. Press **Play** (`F5`) to test as a single player, or use **Test → Start** with 2 players for co-op testing. You start on the Main House porch behind the main menu; press **Play** in the menu to begin.

## How to Use Rojo

[Rojo](https://rojo.space/) syncs the scripts in `src/` into Roblox Studio, so code can live in Git and be edited in VS Code. The layout is defined in `default.project.json`.

### One-time setup

1. Install [Aftman](https://github.com/LPGhatguy/aftman), then from the repo folder run:

   ```bash
   aftman install        # installs the Rojo version pinned in aftman.toml (7.7.1)
   ```

2. Install the **Rojo** plugin in Roblox Studio (Toolbox → Plugins, or run `rojo plugin install`). Use the same version as the CLI.

### Live sync with Studio

```bash
rojo serve            # starts the sync server on localhost:34872; keep it running
```

1. Open the **Nightmare in Cassmoor** place in Studio.
2. Go to **Plugins → Rojo**, leave the address as `localhost` / `34872`, and click **Connect**.
3. Review the changes Rojo shows and accept them.
4. Edit files in `src/`. Changes appear in Studio as soon as you save.
5. Save or publish the place in Studio when you're done.

### Other useful commands

| Command | What it does |
| --- | --- |
| `rojo --version` | Shows the installed Rojo version |
| `rojo serve --port 34873` | Serves on a different port if 34872 is in use |
| `rojo build -o Cassmoor.rbxlx` | Builds a place file from the repo (ignored by Git) |
| `rojo sourcemap -o sourcemap.json` | Writes a sourcemap so the Luau language server in VS Code can resolve `require` paths |
| `rojo plugin install` | Installs the Studio plugin that matches the CLI |

### File naming

| File | Becomes in Studio |
| --- | --- |
| `Name.server.luau` | `Script` |
| `Name.client.luau` | `LocalScript` |
| `Name.luau` | `ModuleScript` |
| a folder | `Folder` |

### Things to know

- **Sync goes one way: files → Studio.** Script edits made in Studio are not written back to `src/`, and they get overwritten on the next sync. Edit code in VS Code.
- **`ServerScriptService`, `StarterPlayerScripts`, `ReplicatedStorage.Modules` and `ReplicatedStorage.Remotes` are fully controlled by the repo.** Anything added there in Studio is removed when Rojo syncs.
- **Map and UI work stays in Studio.** Parts, models and GUIs built in Studio inside `Workspace.Cassmoor`, `RitualSite`, `Underworld`, `StarterGui.MainMenu`, `HUD` and `ReplicatedStorage.Assets` are kept during sync. They are saved in the place file, not in Git.
- **MainMenu and HUD are ScreenGuis defined in the repo.** Their settings (such as `ResetOnSpawn`) are in each folder's `init.meta.json`, and their scripts live next to it. Only the buttons, frames and labels are built in Studio. Change ScreenGui settings in `init.meta.json`, not in Studio, or the next sync will undo them.
- **Check removals before accepting a sync.** If the Rojo connect screen lists scripts to remove, they exist only in Studio and will be deleted. Copy them into `src/` first. (The original cow script was lost this way.)
- **Duplicate scripts after quick edits.** Creating a file and editing it again within a few seconds can leave two copies in Studio. To clean up, click **Disconnect** then **Connect** in the Rojo plugin, accept removing the extra copy, and save the place.

---

## Development Workflow

| Branch          | Purpose                                      |
| --------------- | -------------------------------------------- |
| `main`          | Stable, playable builds only                 |
| `develop`       | Integration branch for completed features    |
| `feature/<name>`| Individual features (e.g. `feature/ritual-system`) |
| `fix/<name>`    | Bug fixes                                    |

**Process**

1. Product Owners add or update items in the backlog.
2. Developer picks up an item and works on a `feature/` branch.
3. Feature is merged to `develop` and handed to testers.
4. Once accepted by the Product Owners, `develop` is merged to `main`.

**Commit Message Convention**

A short summary line, then past-tense bullet points for each change:

```
Added porch pets that can be petted

- Added a PetSystem module for the German Shepherd and orange cat
- Made the pets walk up to players near the house
- Fixed the lighter falling through the floor
```

## Testing

Playtesting is led by the Product Owners, **Logan** and **Declan**.

- **Two players:** in Studio use **Test → Clients and Servers** with 2 players.
- **Phones and tablets:** use the Device Simulator, and test on real devices before release.
- **Frame rate:** use the **MicroProfiler** (`Ctrl+F6`) to find drops; the target is 30+ FPS on phones (NFR-04).
- **Skipping to the ending:** during a Studio playtest, run `workspace:SetAttribute("DebugSaveChristmas", true)` in the command bar. It turns Santa and Rudolph good as if they'd been led into the circle, so the homecoming and Christmas morning can be tested without playing the whole story. It only works in Studio.
- **Tracking bugs:** keep a simple list or use GitHub Issues with the labels `bug`, `polish` and `blocker`.

### Bug Reports

When reporting a bug, include:

- **What happened**
- **What you expected to happen**
- **Steps to make it happen again**
- **Device used** (PC, tablet, phone, console)

## Team Access

The place is on the developer's own account and stays **Private** while it's being built. Logan and Declan play on the developer's device, or in person, until there's a build worth sharing; then they get real access. Code always stays with the developer: all scripts live in Git and sync through Rojo.

**Age rules to know (as of December 2026).** Roblox changes these often, so check [Team Create & collaboration](https://create.roblox.com/docs/projects/collaboration) and [age check info](https://about.roblox.com/age-estimation) before inviting anyone.

| Situation | What Roblox currently requires |
| --------- | ------------------------------ |
| Group / Community membership | No separate age minimum was found for joining or creating a group. Features differ by age: for example, the group **Wall** is limited to users **13+**. |
| Adding collaborators in Team Create | The Group or game **owner must complete an age check** before collaborators can join. |
| Collaborating across age groups | By default, collaborators must be in compatible age groups. An under-9 account can collaborate with users under 13; 9–12 with users under 16; 13–15 with users 9–17; 18+ with users 16 and older. |
| Collaborating outside your age group | Each person must be a **trusted friend** of the collaborators, or have **permission from a linked parent account**. Trusted-friend requests from users under 13 need parental approval. |
| Working alone in Team Create | No age check needed. The requirement applies only when adding collaborators. |

> ⚠️ **Parents:** because the developer is an adult and Logan and Declan are children, Roblox's rules likely require the trusted-friend or parent-permission route (or both). Link a parent account and review the collaboration settings.

If collaboration is blocked, skip Team Create: the developer builds everything, and Logan and Declan playtest builds and give feedback in person or over screen share. Collaborators, if any, build map and UI only: they must not edit scripts, `ReplicatedStorage.Modules` or `Remotes`, because Rojo overwrites those on the next sync.

## Icon and Thumbnails

The **icon** is the first thing players see in search results and on the home page.

| Asset       | Size                      | Format     | Notes                                             |
| ----------- | ------------------------- | ---------- | ------------------------------------------------- |
| Icon        | **512 × 512 px** (square) | PNG or JPG | Shown small with rounded corners; keep the subject centred |
| Thumbnails  | **1920 × 1080 px** (16:9) | PNG or JPG | Up to 10; shown on the experience page            |

Check the [Roblox Creator Documentation](https://create.roblox.com/docs) for the latest sizes and rules before uploading.

**Making them**

1. **Concepts (Logan and Declan):** each sketches 2–3 icon ideas on paper, and the team votes. Some directions: Evil Santa's silhouette with glowing red eyes against a snowy night; the black book lit by a single candle; an elf's ghost with glowing red eyes peering through a frosted window.
2. **Stage the shot in Studio:** a small "photo set" with the characters or enemies posed, one strong light source and a dark background; hide the UI and capture a high-resolution screenshot.
3. **Edit** (Photopea, GIMP, Krita or Canva): crop to 512 × 512 with the subject in the centre ~80%, boost contrast and colour (red, white and dark blue work well), avoid small text, and check it still reads at ~100 px.
4. **Thumbnails:** 3–5 gameplay shots at 1920 × 1080: the town, the ritual, a chase, the underworld, Christmas morning.
5. **Upload** in Studio under **Home → Game Settings → Basic Info**, save, and wait for moderation.

**Content rules:** no Roblox logo or other games' characters or logos; no copyrighted art or images from the internet (only your own screenshots and drawings); no real photos of the team, their homes or their town; spooky but within the Community Standards (no blood or gore); and the icon must honestly show the game.

## Publishing

1. Fill in the experience **description** (use the repository's About text), and set the genre and supported devices.
2. Complete the **Maturity & Compliance questionnaire** on the Creator Dashboard (needed for horror themes).
3. Final playthrough sign-off from Logan and Declan.
4. **File → Publish to Roblox**, then set the experience to **Public**.
5. Tag the release in Git as `v1.0.0`.
6. 🎉 Celebrate with a team launch-night playthrough.

## Roadmap

| Milestone | Goal                                                      | Status     |
| --------- | --------------------------------------------------------- | ---------- |
| **M0**    | Pre-production: story, requirements, open questions       | 🟡 Active  |
| **M1**    | Greybox Cassmoor map + main menu                         | 🟡 Active  |
| **M2**    | Item system: book, candles, lighter, pillow               | 🧪 In Testing |
| **M3**    | Enemy AI: Evil Santa, Rudolph, the elves' ghosts, spirits | ✅ Done    |
| **M4**    | Ritual scene + lighter throw mechanic                     | ✅ Done    |
| **M5**    | Underworld level and the ending                           | ✅ Done    |
| **M6**    | Sound design, lighting, Christmas polish                  | 🟡 Active  |
| **M7**    | Playtest, bug fixing, and public release                  | 🔲 Planned |

## To Do

Features and jobs still to do, roughly in order of importance.

### Decisions needed from Logan and Declan

- [ ] Whose pillow is it?
- [ ] How many candles should the ritual need? (5 for now)
- [ ] Final hiding spots for the items: Logan and Declan draw a paper map of a **made-up** Cassmoor (see the [privacy rule](#building-the-map)) with the houses, streets and where items might hide, and the items move there.
- [ ] What Logan wears. His look is a placeholder; swap the item ids in `CharacterLooks.luau` once he says.
- [ ] The words inside the black book (the ritual instructions and the warning). A first draft is in `QuestLog.client.luau` for Logan and Declan to rewrite.

### Testing still to do

- [ ] Two players together (Test → Clients and Servers, 2 players): both picking at once, the taken card greying out, a leaver's boy being freed, the buddy going away when the second player picks his boy (and coming back if they leave), and the ending playing for both.
- [ ] Throwing the lighter with a gamepad (RT). It's only been tried with the mouse and a simulated phone.
- [ ] Play the whole story through to Christmas morning without the `DebugSaveChristmas` switch.
- [ ] The `rbxassetid://203785492 ... Asset type does not match` error that shows on every playtest. That id is an audio clip ("Pop Close Sound"), and a scan of the whole place (in Edit and during play) and the repo found nothing using it, so it most likely comes from a Studio plugin or the tester's avatar. Check that it doesn't show in the published game.

### Story and gameplay

- [ ] **Lighter tuning**: small, but with a faint glow or flicker so it can be spotted ("tiny but not that tiny"). Testers should find it in under about 5 minutes.

### Sound, look and menu

- [ ] Menu music (for example a creepy music-box version of a public-domain carol), footsteps on snow, and wind and distant bells around town.
- [ ] Snowfall around the camera in town (only the North Pole has it now).
- [ ] Swap the greybox buildings, fences, lamp posts and trees for detailed models.
- [ ] A proper model for Good Santa (he's built from Mrs. Claus's body with a Santa outfit made of parts).

### Before release

- [ ] Test on PC, phone, tablet and console, and keep 30+ FPS on phones (NFR-04).
- [ ] Check everything against the Roblox Community Standards and fill in the Maturity & Compliance questionnaire (NFR-05).
- [ ] [Game icon and thumbnails](#icon-and-thumbnails).
- [ ] [Team access](#team-access) for Logan and Declan: check the age rules first; parents review and approve each account's settings (link a parent account); the developer completes Roblox's age check; create a Group if wanted (a one-time Robux cost) and move the experience to it, with Logan and Declan as testers rather than editors; set up trusted friends if Roblox asks.
- [ ] A friends and family playtest, with no open `blocker` bugs, then [publish](#publishing).

## License

© 2026 SarahUniverse All rights reserved.
Built with [Roblox Studio](https://create.roblox.com/). Roblox is a trademark of Roblox Corporation.


<p align="center"><i>Made with ❤️ (and a little fear) by Logan, Declan & Sarah</i></p>
