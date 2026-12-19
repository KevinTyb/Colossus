# M3 playtest: the valley, exploration and combat

What to check as M3 lands. Each section matches a PR; tick it after that PR is merged and played. Brief: `11-M3-Brief.md` in the project docs.

## PR 1: health, strike and the Scavenger (with the first feedback round)

Sync with Rojo and press Play, then walk east from the Camp into the Ironwood Quarry. Six Scavengers live in the pit (greybox models: a stone bowl shell with brass ridges and moss, six legs, a teal core eye and an antenna). Each spawn rolls a size: Young (small and quick), normal, or Hulking (big, slow, hits hard).

- [ ] Idle Scavengers stroll around their spot, pause, and look around. Their legs scuttle as they walk.
- [ ] Walking within about 30 studs of one makes it come for you.
- [ ] Before each attack it rears up and its core flares white. Stepping away during that wind-up dodges the hit. It lunges forward when it strikes.
- [ ] A normal Scavenger hit takes 12 health (about 7 for Young, 18 for Hulking). The health bar appears above the notices while you're hurt.
- [ ] Health starts coming back about 8 seconds after the last hit, slowly (4 a second), and the bar hides when it's full.
- [ ] Click, F, R2 or the Strike button throws a punch: the right arm winds back, snaps forward with a twist and a burst at the fist, also while running. You can punch about three times a second. (If it doesn't show, the Output window has a `[PunchAnimation]` warning naming what's missing.)
- [ ] A hit shows a white flash, a damage number, and the Scavenger flinches. Its health bar appears once it's hurt.
- [ ] Defeating one makes it fall apart into scattered pieces. A notice shows the scrap (and sometimes copper) it dropped.
- [ ] Gold XP orbs burst out and settle on the ground. Walking within about 16 studs makes them fly to you, with a "+XP" pop each, and the level bar fills.
- [ ] Orbs wait for you if you walk off, and fade after about 5 minutes.
- [ ] It respawns at the same spot about 30 seconds later, maybe in another size.
- [ ] Leading it about 70 studs from its spot makes it give up, walk home and heal.
- [ ] A rock or cliff between you and it blocks your punch.
- [ ] Getting knocked out shows a notice, respawns you at the Camp after about 3 seconds, and your storage is unchanged.
- [ ] On the phone, the Strike button sits above Jump and is easy to reach with Scan and Sprint.
- [ ] Two players: both see each other's punches, both can hit the same Scavenger, and both get their own orbs and drops.

### Second feedback round

- [ ] Every enemy shows "Lv N  Name" above its head within about 70 studs. Green means two or more levels below you, white is about even, red is two or more above. Levelling up recolours them.
- [ ] Young Scavengers are level 2, normal ones level 3, Hulking ones level 5.
- [ ] Reaching level 5 shows "New ability: Dash".
- [ ] Before level 5, double-tapping Shift does nothing extra.
- [ ] From level 5, double-tap Left Shift (double-click the left stick, or double-tap Sprint on the phone) to dash about 12 studs where you're steering, with a dust puff and a short camera kick. Once every 2 seconds.
- [ ] On the phone, double-tapping Sprint dashes without switching sprint off.
- [ ] Dashing away just as a Scavenger's core flares dodges the hit.

### Third round: double jump and the guide book

- [ ] Reaching level 10 shows "New ability: Double jump". From then on, pressing jump again in mid-air jumps a second time with a ring under your feet, once per time in the air.
- [ ] The notice board opens the Restorer's Guide as a book: Controls, How restoring works, Good to know. Back and Next (or the arrow keys, or L1 and R1) turn the page with a fold. Nothing is cut off, and it always opens on page 1.

### Enemy art

Import `Scavenger.fbx` into `ServerStorage.Art.Scavenger` and `Sentinel.fbx` into `ServerStorage.Art.Sentinel` (Scale Unit: Stud, Anchored off).

- [ ] Scavengers in the Quarry use the Blender model in all three sizes, still scuttle, rear up and lunge, and their core, cracks, eyes and horn glow.
- [ ] Three Sentinels guard the inside of the Sentinel Ruins. They stride, raise both arms for the slam, and their core, visor and cracks glow.
- [ ] Without the art in ServerStorage, both fall back to the greybox models.

### Fourth round: facing, hits, levels and the HUD

- [ ] Scavengers and Sentinels walk and attack face first (the glowing core leads).
- [ ] Nameplates sit above even a Hulking Sentinel's head and are never hidden by its body.
- [ ] Every enemy's level is inside its area's band: Quarry Scavengers 2 to 4, Ruins Sentinels 4 to 6.
- [ ] Punching right next to a Scavenger, side-on or while running past, turns you to face it and lands. Fast punching no longer drops hits.
- [ ] On desktop the Level panel sits up in the row of Roblox's top buttons. It opens while you earn XP, folds to one line about 6 seconds later, and tapping it opens or folds it. Level, Storage and the phone Objective all show a round brass arrow badge that you can tap.

## PR 2: deposits, rich veins and the Ruins

- [ ] The Quarry floor has iron, copper and scrap deposits (5, 4 and 4) spread around the pit, near the Scavengers.
- [ ] Below level 4 there are no rich veins. At level 4, two Rich Iron Veins and two Rich Copper Veins (bigger rocks) appear without rejoining.
- [ ] A Basic Gauntlet can't mine a rich vein ("not strong enough"); the Reinforced Gauntlet gets 5 (8 with the Tier II bonus) per mine.
- [ ] The scanner describes rich veins and Sentinel wreckage like other deposits.
- [ ] Five Sentinel wrecks in the Ruins can be salvaged for 1 Circuit Fragment each, every 4 seconds.
- [ ] Levels 4, 5 and 6 now need 350, 700 and 1,100 XP. A new player reaches level 4 a few minutes into the Quarry and is around level 5 by the Ruins.

## Quarry art

Import `Documents/QuarryKit/QuarryKit.fbx` with the 3D Importer (Scale Unit: Stud) and put the result in `ServerStorage.Art`, named `QuarryKit`. If anything comes in grey, its textures are next to the FBX.

- [ ] Every terrace in the Quarry has rock faces in three tiers (8, 16 and 24 studs), fronts facing into the pit, with no gaps and no flat backs showing.
- [ ] Ironwood trees stand along the top of the north, east and south rims and by the road in from the Camp.
- [ ] The old mine: a rail line along the north cliff with a cart sitting on the rails and crates at its end, a scaffold and ladder on the north and east cliffs, a winch crane over an ore pile, and a tool shed with crates by the road in.
- [ ] Iron, copper and scrap deposits use the Quarry kit rocks. The rich veins are the bigger rocks. Mining, the scanner and the level 4 reveal still work.
- [ ] Pebbles and dry grass on the floor can be walked through and never block a strike or the camera. Rails can be walked over.
- [ ] Boulders and scatter keep clear of the deposits and the Caverns shaft, and no Scavenger spawns inside a rock.
- [ ] The Quarry still runs smoothly on a phone (in view, the cliffs are the heaviest part).
- [ ] Without `QuarryKit` in ServerStorage, the Quarry is the greybox, as before.

## PR 3, part 1: the Caverns

- [ ] A collapsed shaft sits in the Quarry floor, east of the centre: a stone frame with a teal band, low curbs, and a fallen slab, boulders and beams filling the hole, with teal light in the cracks.
- [ ] Scanning near it shows a "Collapsed Shaft" card.
- [ ] Punching the rubble with the Basic Gauntlet says it needs the Reinforced Gauntlet (at most every 3 seconds).
- [ ] With the Reinforced Gauntlet, one punch clears it: the rubble drops away, "The rubble gives way!" shows, and you get 25 XP. Another player who hasn't cleared it still sees the rubble and can't walk through it.
- [ ] After rejoining, the shaft stays clear for you (no animation).
- [ ] The ramp leads down past teal guide strips and lamps into a tunnel, then a big cave about 36 studs below the valley.
- [ ] Going down, the light dims, the haze turns deep teal and footsteps echo; walking back up brings the valley light back.
- [ ] Area banners show the name of each area as you enter it (the Camp, Grove, Quarry, Caverns, Basin, Ruins, Archive), and don't flash again for 30 seconds.
- [ ] The cave has rock pillars, glowing pools, crystal clumps, 5 Energy Crystal Deposits, 3 copper veins, and from level 4 two Luminous Crystal Seams and a Rich Copper Vein (Reinforced Gauntlet only). Four Scavengers roam it.
- [ ] Behind the pillar near the north wall, a narrow gap leads to a small, low side chamber with a lit stone plinth (its discovery comes in part 2).
- [ ] After the Groundskeeper's awakening, the objective goes: Explore the Ironwood Quarry, Find the way into the Caverns, Descend into the Luminous Caverns, Reach the Sentinel Ruins, then Start on the Guardian's repairs. Each step ticks over as you get there.
- [ ] There's nowhere to fall out of the world in the shaft, tunnel or cave.

## PR 3, part 2: discoveries and the Journal

- [ ] J (keyboard), D-pad up (gamepad) or the Journal button (touch) opens the Restorer's Journal: ten entries, "Discoveries 0 / 10" at the top, missing ones as "???" with where to look and a hint. Esc, B or the X closes it.
- [ ] The scanner marks discoveries in gold: "Unknown relic" until found, then the discovery's name and "In your Journal".
- [ ] Each of the eight placed discoveries has an Examine prompt (hold briefly). The first examine shows a gold DISCOVERY card with its XP and Journal count, and the Journal entry fills in. The prompt then disappears for you, but not for other players.
- [ ] Where they are:
  - Restorer's Journal: a book on a stone among the Grove's west trees.
  - Ancient Mining Insignia: a brass badge on a stone by the Quarry tool shed.
  - Fossilised Machine Fragment: a stone gear set into the foot of the Quarry's east cliff.
  - The Luminous Heart: a big crystal on the plinth in the Caverns' hidden chamber.
  - Guardian's Original Directive: a tilted tablet with teal lines in the middle of the Sentinel Ruins.
  - Abandoned Restorer Camp: a torn tent, cold fire and a gauntlet on a crate in a small wood between the Grove and the Basin.
  - The Broken Observatory: climb the rock steps to a ledge under the northern ridge; a toppled telescope among broken pillars.
  - The First Restorer's Emblem: on a plinth in the Basin water, at the Guardian's feet.
- [ ] Discoveries and the shaft stay found after rejoining. An M2 save loads fine, with nothing discovered yet.
- [ ] The Guide has a Journal control and an "Exploring" page.

## Fifth round: Caverns polish and music

- [ ] No green flicker at the shaft entrance from any camera angle; the shaft walls meet the Quarry floor cleanly.
- [ ] The orange block is gone. A lantern hangs from a wooden post by the tunnel mouth.
- [ ] The three cave pools have a ring of rocks and rising sparkles. Standing in one heals you fast (15 per second), even while fighting. Scanning shows a "Luminous Pool" card.
- [ ] Underground, every crystal, pool and crystal deposit glows brighter and dimmer together in a slow double beat, in time with the Luminous Heart. Rich crystal seams stay dark and hidden below level 4.
- [ ] Music (once tracks are set in Config/Music): each area has its own; a track fades in, plays, fades out, then a quiet gap of 25 to 60 seconds before the next. Walking into another area fades the old music out and the new in after a moment. Going down the shaft switches to the Caverns music.

## Sixth round: second attacks and sounds

- [ ] After clearing the shaft rubble, no blue light floats in the air at the top of the ramp; the first tunnel lamp sits on the wall.
- [ ] Scavengers walk over the cleared shaft hole normally (no hovering) and never walk into it; they stop at its edge.
- [ ] Scavenger charge: from 9 to 24 studs away it crouches low, trembles and glows orange for under a second with a screech, then dashes in a straight line with a dust trail and a whoosh. Sidestepping dodges it; getting run over costs 16 health. At most once every 6 seconds.
- [ ] Sentinel slam: within 16 studs it crouches with its fists up and roars, then leaps. An orange circle on the ground shows where it lands, filling as it falls. It lands with a thud and a rumble, a ring of dust rolls out from its feet and the camera shakes if you're close. Up to 30 damage in the middle, less towards the edge, none outside the circle. At most once every 8 seconds.
- [ ] Hulking enemies hit harder with these, and a Hulking Sentinel's circle is bigger.
- [ ] Sounds: Scavengers skitter as they walk and screech when they spot you; Sentinels thud as they walk and roar when they spot you. Each has an attack sound, and makes a sound when it falls apart.
- [ ] Your punch whooshes, and makes a clang when it lands on an enemy. You hear other players' punches too.
- [ ] Sounds fade with distance, and far-away enemies are silent.

### Effects and cave art (after importing FXKit and CaveKit)

- [ ] With ReplicatedStorage.Art.FXKit imported: a Sentinel slam sends out a ring of stone shards to the edge of its circle and throws up a few rocks that fall back and fade. With the texture ids set in Config/EffectsArt, cracks show where it lands, and the dust puffs (slam and Scavenger dash) look painted.
- [ ] With ServerStorage.Art.CaveKit imported: the tunnel-mouth lantern hangs on an iron bracket on the cave's west wall, a few steps from the tunnel, with a warm light, and you can walk under it.
- [ ] The crystal clumps are the kit's teal clusters (big ones with a small one beside them) and still pulse with the Luminous Heart.
- [ ] The three pools have mossy rock rims and a teal water surface that pulses. You can walk straight in and still heal.
- [ ] Without the kits, everything still looks like the greybox version.

## Seventh round: Camp stream and Quarry walls

- [ ] The Camp stream is real water (waves, see-through) a little below the grass, with earth banks, running out of the north ridge and ending in a pool past the Camp.
- [ ] A timber footbridge carries the Quarry road over the stream; walking the road never drops you in the water.
- [ ] The waterwheel's paddles dip into the water with a little spray, and it turns freely. The fence runs along the bank beside it, clear of the road.
- [ ] No ironwood tree stands by the waterwheel; the nearest ones are at the Quarry mouth.
- [ ] The Quarry's terraces no longer flicker at their ends from any camera angle.
- [ ] From outside, the Quarry's north and south walls are grassy slopes up to the rim (you can walk up them), with rounded corners, instead of flat brown walls.
- [ ] From the Camp you see only the Ironwood Quarry label; the Luminous Caverns label shows once you're inside the Quarry.
- [ ] The trees on the Quarry rim and its outer slopes stand in loose clumps with gaps: mostly ironwoods of different sizes, mixed with pines, broadleaf trees and the odd dead tree, each leaning slightly, some with bushes at their feet. None float or sink on the slopes.

### Sentinel Ruins art (after importing RuinsKit)

- [ ] With ServerStorage.Art.RuinsKit imported, the Ruins are a broken ring of pale stone walls of different heights, with pillars, a corner fragment, an arch and gaps to walk through.
- [ ] Inside: standing and fallen columns, cracked floor slabs, loose tiles and rubble, none of it on top of a salvage node, a Sentinel spawn or the altar.
- [ ] Magenta corruption crystals and floor veins flicker unevenly, each on its own rhythm (unlike the Caverns' calm teal beat).
- [ ] The five salvage nodes are fallen Sentinel hulks and piles of machine parts, and still give Circuit Fragments.
- [ ] The Original Directive tablet stands on a stone altar, and its Examine prompt still works.
- [ ] Without the kit, the Ruins look as before.

### Discovery props art (after importing DiscoveryKit)

- [ ] With ServerStorage.Art.DiscoveryKit imported, all eight discoveries use their new props: the journal on its stone, the brass insignia, the stone gear in the Quarry cliff (facing the pit), the crystal Heart on its plinth (still pulsing), the Directive tablet on the Ruins altar with glowing script, the abandoned camp, the toppled telescope on the ridge, and the sun emblem in the Basin.
- [ ] Each still shows its Examine prompt and scanner mark; in the camp the prompt is on the crate with the gauntlet, at the observatory on the telescope.

## Eighth round: the end-of-M3 playtest fixes

- [ ] The Directive tablet and the Emblem no longer flicker; every crystal in the game (Caverns, Grove greybox, Ruins corruption) is solid to walk into.
- [ ] The Warden's Vault name floats over its hatch, clear of the Archive building, and only shows close up.
- [ ] The end of the Camp stream doesn't flicker; the stream is a clean channel with the grass as its banks.
- [ ] The black block east of the Quarry is gone: a grassy hill with rocky knolls sits over the Caverns, and the cave below is still clear (walk the tunnel and the hidden chamber).
- [ ] The valley edges are grassy Terrain hills rising to a rocky crest instead of flat walls; you can walk partway up but not out of the valley.
- [ ] The brown strips are gone. Grey flagstone trails curve between the places, with stones along their edges, and each one arrives somewhere: the Camp square, the Grove clearing, a timber gateway signed IRONWOOD QUARRY at the Quarry mouth, a paved landing on the Basin rim, the Ruins' gate, the Archive door, and the foot of the observatory climb.
- [ ] Signposts at the Basin landing and at the fork towards the Ruins point the right ways, and their text is readable from both sides.
- [ ] The footbridge sits square over the stream where the Quarry trail crosses, and doesn't clip into anything.
- [ ] The Sentinel Ruins are a rectangular temple on a low stepped platform: walls along four sides with gaps, an arched gate on the south side, a colonnade of columns (some toppled) leading up to it from the trail, and corruption creeping out along it. The Sentinels, salvage and altar still work.
- [ ] The Grove clearing is an uneven shape with trees following its edge and two or three small copses inside it, not a circle. Nodes, the workshop and the crystal nook stay clear of trees.
- [ ] The observatory climb: a boardwalk up the side of a rock bluff with a landing halfway, a rope ladder up the bluff's west face, then a rope bridge across a cleft to the observatory spire. Nothing on it floats or flickers, and the ladder climbs smoothly.
- [ ] The open meadows have things to find: a half-buried colossus hand (west and south), standing-stone ring (east), broken conduit pylons running off behind the Quarry and in the west, fallen columns, copses, and a few ore and scrap nodes beside them. Flowers and boulders stay off the trails.

### Valley art (after importing ValleyKit and ValleyKit2)

- [ ] Import `Documents/ValleyKit/ValleyKit.fbx` as ServerStorage.Art.ValleyKit and `Documents/ValleyKit2/ValleyKit2.fbx` as ServerStorage.Art.ValleyKit2 (Scale Unit: Stud).
- [ ] On VV_Valley_Archive_Hall, set CollisionFidelity to PreciseConvexDecomposition so you can walk into its broken corners (scripts can't set this).
- [ ] Trails use the textured flagstone pieces with no gaps on curves and no flicker where pieces overlap; ends fade out.
- [ ] Signposts, the stream bridge, the boardwalk, landings, rope ladder and rope bridge use the kit art and line up with where you walk.
- [ ] The Archive is a ruined library hall facing the Basin with its sealed teal door on the trail, and the Vault courtyard beside it with a flickering magenta hatch seal.
- [ ] The meadow finds use their textured meshes; the hand's seams and the pylons' cores glow a dim teal.

### XP sounds

- [ ] Each XP orb you pick up plays a soft bell; grabbing a burst of orbs plays them climbing in pitch, and after a short pause it starts low again.
- [ ] XP from mining, crafting or a discovery plays a quieter, higher bell, and picking up an orb never plays both.
- [ ] Levelling up plays a short magical fanfare (fades out after about 2.5 s) as the level title flashes.

## Ninth round: one valley floor

- [ ] The valley floor is Terrain grass everywhere (with grass blades), so the Camp, Grove, Quarry and meadows look like one landscape. Nothing flickers where places meet the grass, and the Caverns shaft is still open.
- [ ] The stream winds with soft round banks: it rises from a rocky spring in the south hill, passes the waterwheel (paddles still in the water), runs under the Quarry bridge, and ends in a stone arch where it drops underground. In the Basin, water pours from a spout in the rim into the Guardian's pool, on the side facing that arch.
- [ ] The Caverns ceiling and tunnel roof no longer flicker anywhere.
- [ ] The Grove clearing is soft moss with a little worn earth, no dirt ring; trees stand in a few clumps with wide gaps, open towards the Camp; fewer bushes and flowers.
- [ ] The Camp's white square is gone: warm cobbles with an uneven edge and patches of earth fade into the grass. The spawn pad sits on the ground. Trails start at the Camp's edge with a soft fade.
- [ ] One long timber bridge runs from the Camp's east edge over the stream straight to the IRONWOOD QUARRY gateway, with no stone path beside it.
- [ ] The Quarry's outer slopes have rocky ledges sticking out, a few studs above the grass, that you can climb onto.
- [ ] No circles at trail ends: the Basin trails just meet at the signpost, and the Archive trail ends at the stairs (with ArchiveKit) or fades out before the old door.
- [ ] Awakening the Groundskeeper no longer leaves coloured balls on the ground: its XP bursts out as orbs in front of you to collect (with the orb chimes).

### New art (after importing)

- [ ] `Documents/ArchiveKit/ArchiveKit.fbx` as ServerStorage.Art.ArchiveKit: the Archive stands on its stone terrace with grand stairs at the trail's end, a clear door, scholar statues, lecterns and tablets, teal script and a magenta-cracked corner; the Vault hatch glows magenta on the terrace. Set CollisionFidelity to PreciseConvexDecomposition on the four hall pieces.
- [ ] `Documents/Groundskeeper2/Groundskeeper2.fbx` replaces ServerStorage.Art.Groundskeeper: the old upright keeper with his staff and lantern; repairing and awakening still work, and asleep his arms hang down.

## Tenth round: grass only in places

- [ ] The ground sits level with everything on it: flagstone trails, the Ruins floor, the Quarry floor and the Guide board's legs all show (nothing buried)
- [ ] Tall grass grows only in drifts in the meadows, round the Grove's edge, along the hill feet and on the stream banks; never in buildings, on paths or over resources
- [ ] Camp: cobbles under every house, the Tinker's Shop and the World Gate, cobbled lanes out to the trail arches and the bridge, crates and woodpiles between houses
- [ ] Quarry floor is dry: sandstone, pale dust drifts by the cliffs, slanted strata bands, grey bedrock patches, an earth haul road from the gateway to the shaft (stone apron round the shaft)
- [ ] Ruins: slate under the temple, a cobbled way under the colonnade, broken paving round the walls
- [ ] Archive: slate and broken paving round the terrace
- [ ] Small built things by the trails: crate stashes, woodpiles, a mine cart, a lean-to, a tool shed, a fallen column
- [ ] The stream runs on into its stone arch and disappears into the dark tunnel
- [ ] The stream's water sits a little below its banks, not above them
- [ ] The Groundskeeper stands centred on his spot (feet, not his box, on the spot)
- [ ] The stream's mound stays off the stone trail (trail bends a little south of it)
- [ ] The Basin spout stands on the rim with no flicker under its mossy stones
- [ ] Camp to Grove is a cobbled lane that carries on from the Camp's cobbles and wears into earth at the Grove
- [ ] The abandoned camp and its little wood stand west of the Archive trail, further up from the Basin, off the stones
- [ ] Worn paving, cracked slabs and fallen column pieces round the Groundskeeper's feet

## Eleventh round: valley flow

- [ ] The Ruins trail now leaves the Archive trail at a signpost west of the Basin and runs round behind the Guardian to a fork (Ruins / Lookout); no trail runs into the Quarry's hill any more
- [ ] The stream is wider with no dirt showing between water and bank, and the waterwheel turns in a deeper pool
- [ ] A fence runs along the Camp's side of the stream the whole way between Camp and Quarry, with a gap at the bridge

## Twelfth round: phone playtest fixes

Import first: KeeperPlinth (`~/Documents/KeeperPlinth`) into ServerStorage > Art as **KeeperPlinth**.

- [ ] New player: the opening plays for about 45 seconds (valley, Ruins, Guardian, slow pan), place names are hidden while it plays, and only Skip ends it.
- [ ] Phone: Journal reads on one line; interaction buttons (Mine, Repair, Talk...) sit in a column on the right, not over the object.
- [ ] Phone: place names are smaller and shrink with distance.
- [ ] Groundskeeper: all repairs and Awaken happen at the plinth in front of him; each socket lights as its part is repaired; no climbing needed.
- [ ] Awakening: longer scene, XP orbs ring round him, then he speaks (three questions; asked ones grey; Farewell ends it).
- [ ] Talk to the Tinker (T on keyboard): camera turns onto him, three questions.

## Thirteenth round: sword feel

Set the Workspace attribute `WeaponStyle` = `Sword` first.

- [ ] The sword points forward from the fist and is carried low, tip toward the ground ahead.
- [ ] The aura is ember red, a faint haze plus a spiral that always turns round the blade (a bit faster and brighter at higher levels). Gems stay teal.
- [ ] One click: left swipe, then back to rest. Two quick clicks: left, right, rest. Keep clicking: left, right, overhead slash, and round again. A red trail follows the blade.
- [ ] Clicking during a swing still gets the next swing (it waits for the swing to finish).
- [ ] Hold the strike button: after the first swing you sink into the stance (head bowed, right foot back, low, blade trailing behind), walk slowly, a red ring grows under your feet, the spiral spins up, and a flash and low chime say it's full (about 1.3 s).
- [ ] Let go: a wide lunging sweep with a red shockwave that hits every enemy in front (up to 3x damage at full charge). Letting go too early just stands you back up.
- [ ] A cutscene, a conversation or getting knocked out cancels the charge.
- [ ] A second player sees your swings, stance and sweep.
- [ ] The gauntlet (WeaponStyle not Sword) still punches as before.
- [ ] Talking to the Groundskeeper: the camera sits lower and his face is above the panel, with less sky.

## Fourteenth round: the blade's journey, day and night

- [ ] A new player (or a fresh save) starts with bare hands: mining works as before, punches barely hurt enemies.
- [ ] Waking the Groundskeeper grants the Restorer's Blade ("Relic granted" card); his waking words end with him handing it over.
- [ ] Aura: at level 1 a faint spiral round the bottom of the blade only; every two levels it gets brighter and climbs further up; the haze shows only from level 6; the sword's design always shows through.
- [ ] At level 10, away from enemies: a cutscene, the blade raised, the camera closing in, the red aura surging, then a dark spiral fusing in, a flash, "The Restorer's Blade has awakened". Afterwards a dark spiral turns through the red one for good (also for other players).
- [ ] Tinker: new question about the blade once you carry it; after the awakening a new greeting and the chosen-one question. Groundskeeper: "Why give me this blade?" and, after the awakening, "My blade has turned dark."
- [ ] WeaponStyle = Gauntlet on Workspace brings back the old gauntlet for comparison.
- [ ] Day and night: a full day takes 24 minutes (about 17 of day, 7 of night), with a warm dusk and dawn. Everyone in the server sees the same time.
- [ ] Wind moves the grass and clouds; trees near you sway gently (more in the rain).
- [ ] Now and then (about one slot in five, 6 minutes each) rain builds up, the sky greys, and it clears again.
- [ ] Night: stars, an aurora shimmering teal to violet over the valley, and lanterns and lights on the ground much brighter.
- [ ] The Caverns still go dim and teal underground, with no rain or aurora, and the valley light comes back on the way out.
- [ ] Optional: upload `RainStreak.png` and put its id in `Config/EffectsArt.RainStreakTexture` for nicer rain streaks.

## Fifteenth round: sunsets, northern lights, the awakened blade

- [ ] From about 16:00 game time the light slowly fades; around 18:30 the sky glows orange, then pink and violet just after sunset, then night. Sunrise does the same in reverse. In rain, dusk and dawn turn a cold blue instead.
- [ ] Night: northern lights in three ribbons, drifting between green and blue, with waves of brightness flowing along them.
- [ ] Rain falls as upright streaks.
- [ ] Lantern posts along the trails, dark by day, lighting up through dusk.
- [ ] In the open valley at night the music changes to calmer night tracks (areas keep their own).
- [ ] Sword click: one swing on release. Hold: straight into the charging stance with no swing first.
- [ ] Awakened blade (after the level-10 cutscene): seams and gems burn red, a red glow hugs the blade, it lights the ground and sheds dark embers; the swing trail burns red into black.
- [ ] Awakened blade, hold and release: a leap up with the blade swung back, then an angled spear-like plunge onto the enemy ahead (or up to 24 studs forward), a ring and a heavy thud on landing, hitting everything round it (2x to 4x damage).
- [ ] After the awakening, the Tinker and the Groundskeeper first offer only their new question; once asked, their usual questions come back.

## Sixteenth round: lock-on and saved dialogue

- [ ] Middle click, Z, R3 or the Lock button locks onto the enemy nearest the middle of the view: a red diamond marks it, the camera and character turn to it. Press again to let go.
- [ ] Defeating the locked enemy jumps the lock to another one close by, or lets go.
- [ ] While charging, the character keeps turning to the enemy, and the charged slash lands.
- [ ] The awakened dive hits enemies where you land (not where the server last saw you).
- [ ] Ask the Keeper's and Tinker's awakening questions, rejoin (with API access on): their full lists show straight away.
