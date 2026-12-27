# M4 Playtest

Checklists for each M4 step. Tick them in Studio; note anything that feels off.

## Step 1: the Restorer's Pick

- [ ] You spawn with the pick on your back (a brass placeholder until the art is imported as ServerStorage.Art.MiningPick). With the sword, it hangs across your back too, hilt over the right shoulder.
- [ ] Holding Mine on any node takes the pick out by itself and puts the sword on your back.
- [ ] The pick swings overhead and down onto the rock, again and again while you hold; each blow throws sparks and chips and clinks.
- [ ] Clicking (or F / R2 / Strike) with the pick out draws the sword and swings straight away; holding still charges.
- [ ] Keys 1 (weapon) and 2 (pick), D-pad right, and the Swap button on a phone switch between them.
- [ ] Another player sees your pick, your swing and which tool is on your back.
- [ ] The level-10 cutscene (ReplayBladeAwakening) draws the sword first if the pick was out.
- [ ] On the back, the pick's head lies flat across the left shoulder blade, its spike pointing out past the left shoulder.
- [ ] Every swap plays a reach behind the back: over the right shoulder for the sword, down to the right hip for the pick.

## Step 2: alloy, circuits and the Empowered Blade

- [ ] The workbench lists Ancient Alloy (level 5: 10 Iron, 5 Scrap, 2 Energy Crystals), Advanced Circuit (level 6: 3 Circuit Fragments, 5 Copper) and Empowered Blade (level 7: 4 Alloy, 2 Circuits, 20 Copper), each with a short note.
- [ ] Crafting the Empowered Blade reforges your sword at once (Sword_T2 look, 40 damage, 2x mining); the row then says Owned.
- [ ] Bare hands can't reforge (the bench says you need the Restorer's Blade first).
- [ ] Three hidden Ancient Alloy Seams (level 5+, the blade to mine): in the Caverns' hidden chamber beside the Luminous Heart, at the foot of the observatory bluff, and among the scaffold behind the Guardian. Each only appears after your scanner finds it, gives 1 alloy and refills after 90 s.
- [ ] The workbench has three tabs: Parts, Materials (Ancient Alloy, Advanced Circuit) and Forge (Empowered Blade). Locked recipes still show, greyed with their level. A dot on a tab means something there can be crafted now. Long lists scroll.
- [ ] Ancient Alloy Seams recharge in 20 s, and any deposit with a recharge of 3 s or more shows "Recharging Ns" on its prompt after you mine it.
- [ ] Trail lanterns light as the sun goes down at the end of the sunset (about 18:30 game time) and go out after sunrise.
- [ ] The Forge faces the square (re-import the turned ForgeKit.fbx).
- [ ] The Camp has three named houses (Expedition Hall, Storehouse, Restorer's Lodge, with labels); where the other four stood the square is open.

## Step 3: the Guardian's seven systems

Quick setup in Studio: give yourself materials with the command bar, or set the Guardian's systems in your saved data to test the late ones.

- [ ] A timber walkway runs from the trail's end at the Basin's south rim, over the water, to a deck in front of the Guardian's feet, with a side deck by each hand. You can walk all of it without swimming.
- [ ] Seven repair posts stand on it: Structural Frame and Leg Actuators by his feet, Optical System and Control System at the front corners, Central Power Core in the middle, Arm Assemblies and Energy Conduits on the side decks. Only the nearest post shows its prompt.
- [ ] Each part of his body has its own moss and hanging vines (pelvis and back, legs, arms and shoulders, face, chest, neck, core). Check none floats in the air or hides inside him.
- [ ] Repairing a system peels away only that system's moss for you, shows brass mends where it was, and lights its post teal. A second player still sees the moss.
- [ ] Optical System: his eyes turn a dim teal. Energy Conduits: the conduits turn dim teal. (The full glow waits for the awakening.)
- [ ] Costs: Frame 40 Iron + 20 Scrap; Leg Actuators 6 Alloy + 2 Mechanical Actuators; Arm Assemblies 4 Alloy + 2 Conductive Wiring; Optical System 2 Advanced Circuits; Energy Conduits 3 Energy Conduits; Control System the Control Blueprint; Central Power Core the Guardian Core.
- [ ] The first six repair in any order. The core says it goes in last until the other six are done.
- [ ] The Control Blueprint (Archive) and Guardian Core (Warden) can't be found yet; they come in steps 4 and 5.
- [ ] Once the Groundskeeper is awake and you've reached the Ruins, the objective panel lists the Guardian's seven systems with what each still needs, and the next-step line points to a repair you can make now, or to what to craft, gather or level up for.
- [ ] Each Guardian repair plays a short scene (about 5 s): the camera turns to that part of him, the moss and vines tear off and tumble into the Basin in a shower of leaves, the brass mends shine through and the post lights teal, with "<system> repaired (n/7)". Skip ends it at once. Rejoining doesn't replay it.

## Step 4: the Sealed Archive and the Vault seal

Needs the ArchiveKit in ServerStorage.Art (the interior is built inside it).

- [ ] The Archive's great door stands open and you can walk into the hall. Inside: tall bookshelves on both side walls, two teal consoles, three warm hanging lamps, and three dead power nodes (dark glass sockets on stone plinths): one by each side wall and one in the middle.
- [ ] Nothing sits inside a wall or floats: shelves against the side walls, the stone partition across the back meets both walls. Tell me if any of it is off and by roughly how much.
- [ ] Each node's prompt "Place Energy Conduit" takes one Energy Conduit and lights it teal ("The power node hums awake (n/3)"). With none it says to craft one at the Forge.
- [ ] With all three lit, the inner study's door (dark stone with teal script) sinks into the floor for you only. Another player still sees it shut and can't walk through.
- [ ] In the study: the Control Blueprint glowing on a lectern, the Ancient Access Key on a brass pedestal (both "Recover"), and the Archive Memory Crystal discovery on its cradle. The blueprint then repairs the Guardian's Control System.
- [ ] West of the hall on the terrace, the Vault hatch and a magenta barrier over a stair at the terrace's edge. Striking it without the Empowered Blade throws the blow back with a notice; with it (tier 3) the hatch and barrier vanish for you and the stair is open.
- [ ] The stair runs down under the valley floor (teal lamps turning magenta) to a landing: the Civilisation Mural discovery on the side wall, and the Vault's sealed gate ahead (the Warden comes in step 5). The banner says "The Warden's Vault" and the light dims like the Caverns.
- [ ] Objectives: once the Guardian's first systems are done, the Control System step reads "Wake the Sealed Archive" (nodes n/3 and how many conduits you carry), then "Take the Control Blueprint".
- [ ] The Journal now counts all ten discoveries as placed.

## Step 4b: the Temple of the Restorers (replaces the Archive)

Import `~/Documents/TempleKit/TempleKit.fbx` as ServerStorage.Art.TempleKit, then in Edit mode run this in the command bar once, so players can walk inside the hollow pieces:

```
local need={Stylobate=1,HallFloor=1,CellaWalls=1,WingWalls=1,StudyWalls=1,Statue=1,InnerColonnade=1,Pier=1,Column=1,ColumnMossy=1,ColumnBroken=1} for _,p in game.ServerStorage.Art.TempleKit:GetDescendants() do if p:IsA("MeshPart") then local n=p.Name:gsub("^VV_Temple_","") if need[n] then p.CollisionFidelity=Enum.CollisionFidelity.PreciseConvexDecomposition end end end
```

- [ ] The temple stands where the Archive was, facing the Basin, with the trail ending at its front stair. Nothing floats; nothing pokes into the hills behind it.
- [ ] Below level 7 the bronze doors stay shut. At level 7 a notice says they'll open, and they swing inwards for you (another player under 7 still finds them shut).
- [ ] Inside: the front hall with three power-node plinths (dark sockets that light teal with an Energy Conduit each) and the study, whose doorway is closed by dark stone with teal script until all three are lit.
- [ ] The study: Control Blueprint on a lectern, Ancient Access Key on a brass pedestal, the Memory Crystal. Check none of them sits inside the study's own desk or shelf.
- [ ] The great hall: mosaic floor, banners, piers, braziers lit orange, the seated giant with his lantern core glowing teal, and the chained Vault door between his legs pulsing magenta.
- [ ] At level 8: "Something ominous has been unlocked...". The chains fall and the Vault door sinks into the floor (for you only), showing the chamber with the Civilisation Mural on its back wall.
- [ ] Is it bright enough inside? Tell me if the hall is too dark or too flat.
- [ ] Mirror check: walking in through the bronze doors, the study should be on your RIGHT and the three node plinths on your LEFT, and the study's doorway should line up with the door slab. If it's the other way round, tell me and I'll flip the layout.

## Step 4c: the Undercroft (the Gate Lion's arena)

Import first:

1. Import `~/Documents/UndercroftKit/UndercroftKit.fbx` into ServerStorage > Art. Studio names the folder after the file, so it should already be `UndercroftKit`. The emissive-map warning on the `_Glow` pieces is harmless; click Import.
2. Paste this into the command bar and press Enter (it sets the collision on the pieces you walk on or inside):

```lua
local need={Stylobate=1,HallFloor=1,Room=1,Vault=1,Stair=1,StairHouse=1,Dais=1,Pier=1,PierBroken=1,PierFallen=1} for _,p in game.ServerStorage.Art.UndercroftKit:GetDescendants() do if p:IsA("MeshPart") then local n=p.Name:gsub("^VV_Undercroft_","") if need[n] then p.CollisionFidelity=Enum.CollisionFidelity.PreciseConvexDecomposition end end end
```

The temple keeps using TempleKit for everything else. With UndercroftKit in place it swaps in its own stylobate and hall floor (cut for the stair), drops the east pier nearest the stair house, and leaves out the three banners behind it.

- [ ] In the great hall's east aisle, between the middle and back braziers, a roofed stone stair house with a bronze door, its seams glowing magenta.
- [ ] Before you have the Control Blueprint the door stays shut. Take the blueprint from the study: a notice says the door has unsealed, and it sinks into the floor (for you only).
- [ ] The stair: down to a landing, then a second flight back the other way with teal rune bands on its walls. Nothing floating, no gaps to the outside, no grass poking through.
- [ ] At the foot, the portcullis is lifted (it only drops once the fight exists). The banner reads "The Undercroft", the lighting goes cave-dark, and the music changes.
- [ ] The room: piers (two broken, two fallen), braziers lit orange, reliefs, magenta cracks running to the kneeling spot, the stepped dais with its teal altar socket, and the great relief above it.
- [ ] Dash and double jump between the piers: is there enough room? Any spot you can get stuck?
- [ ] Is it too dark or too bright?

## Step 4d: the ruined temple remodel (replaces 4b and 4c)

Import first:

1. Import `~/Documents/TempleKit2/TempleKit2.fbx` and `~/Documents/UndercroftKit2/UndercroftKit2.fbx` into ServerStorage > Art (Scale Unit = Stud). The folders keep those names, so no renaming. The emissive-map warning on the `_Glow` pieces is harmless.
2. Delete the old `TempleKit` and `UndercroftKit` folders from Art (nothing uses them now).
3. Paste this into the command bar and press Enter (collision for the pieces you walk on or inside, and the invisible stair ramps):

```lua
local p2={Stylobate=1,CellaWalls=1,WingWall=1,HallBackWall=1,InnerWallE=1,InnerWallW=1,CorridorE=1,CorridorW=1,StudyWalls=1,NodeChamberWalls=1,HallFloor=1,Landings=1,DescentWalls=1,DescentKerb=1,SpiralShaft=1,ChamberFloor=1,ChamberWalls=1,Gateway=1,Floor=1,Walls=1,Roof=1,Dais=1} for _,k in {"TempleKit2","UndercroftKit2"} do for _,p in game.ServerStorage.Art[k]:GetDescendants() do if p:IsA("MeshPart") then local n=p.Name:gsub("^VV_%a+_","") if p2[n] then p.CollisionFidelity=Enum.CollisionFidelity.PreciseConvexDecomposition elseif n:find("Ramp") then p.CollisionFidelity=Enum.CollisionFidelity.Hull end end end end
```

Outside:
- [ ] The trail now leaves the Ruins trail at a signpost and runs straight to a broken gateway; past it, the ruined forecourt (broken paving, grass between, lion statues, fallen drums). No lamps.
- [ ] The temple looks ruined: broken columns and drums, a fallen pediment corner, roof holes with the blocks lying under them, moss and vines. No void round its base.
- [ ] The bronze doors open outwards at level 7, with no centre pillars in front of them.

Inside:
- [ ] Vestibule with a doorway on each side. Each leads down a torch-lit corridor (about 5 s at walking pace): the node chamber on the left, the study on the right. Nothing blocks either doorway, and nothing sits inside a door.
- [ ] Three node plinths in the node chamber; powering all three sinks the study's door. The Control Blueprint lies on the lectern's board, the Access Key stands on the pedestal, and the Memory Crystal is in the study.
- [ ] Great hall: chained lions, and the open descent in the floor with magenta glow, nothing in front of it.
- [ ] The descent: four flights with landings, barred arches looking into the arena, smooth to run and dash down (you walk on invisible ramps, not the steps). No ceiling clipping on the jump attack.
- [ ] The Undercroft: much bigger and taller, four piers, braziers, reliefs, the altar at the far end, the portcullis raised. Banner "The Undercroft", cave lighting.
- [ ] At the back of the hall, the spiral stair door is chained shut below level 8; at level 8 "Something ominous has been unlocked...", the chains fall and the door sinks.
- [ ] The spiral up to the Vault chamber: the huge chained Vault door. Press E: "The Vault will not yield..." until the Gate Lion is beaten (the fight is next).
- [ ] The Civilisation Mural on the chamber's left wall.
- [ ] Is it bright enough in the corridors, the study and the Undercroft?

## Step 5: the Gate Lion, part 1 (stand-in Lion, phase 1, boss bar)

Import first: open `~/Documents/GateLion/GateLion.fbx` in the 3D Importer (Scale Unit = Stud) and put it in ServerStorage > Art as `GateLion`. It has only 4 texture sets, but if Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. Without it the game uses a grey block stand-in. To fight him again after beating him, add a boolean attribute `ReplayGateLion` to Workspace and tick it (Studio only).

- [ ] The real Lion: starved and beastly, ribs showing, the bronze helm torn open on his left side. Eyes, veins and the chest crack glow magenta, the Core teal. No flail and no shield shards yet (they come in phase 2, part 2). His feet are on the floor, not floating or sunk.

Before the fight:
- [ ] In the Undercroft the Lion kneels in front of the altar like a knight, head bowed, the spear planted. Magenta eyes and veins, a magenta glow on his chest.
- [ ] Step past the portcullis into the room: it slams down behind you with a thud and dust, he roars, and he drops onto all fours.
- [ ] The boss bar fades in along the bottom of the screen: "The Gate Lion", "Bound to the Warden", with notches at half and a quarter. The area music stops (the fight's own music comes when you pick the tracks).

Phase 1, the beast:
- [ ] He prowls on all fours: rushes at you, circles you, holds and watches. The legs step in time with his speed, with heavy footfalls. His head snaps and twitches; he is never quite still.
- [ ] Spear combo up close: two quick jabs, then a slow coil with the spear point glowing magenta and a snarl, and a hard lunging jab. Can you read and dodge each one? The quick jabs 12 damage, the charged one 28.
- [ ] Shield charge from a distance: he paws the floor with a growl (claws on stone, dust), then charges; it knocks you flying (26 damage). He skids to a stop. He never runs through a pier or out of the room.
- [ ] Spear throw from far away: he rears up and throws, the spear flies at you, sticks where it lands and flies back to his hand.
- [ ] Shield bash when you stand right next to him: a quick shove that pushes you back.
- [ ] Your hits show damage numbers, and the bar drops with a pale trail behind it.
- [ ] Try to leave: you get "The gate is sealed. The only way out is through him." and you're put back inside.

At half health (for now phase 2 uses the same attacks; the flail, the plea scene and the music come in part 2):
- [ ] The Warden's voice in magenta: "Enough." He rises onto two legs, arms wide, head back, and heals a little.
- [ ] Phase 2: upright and hunched, trembling. Now and then he freezes and shakes, as if fighting it.
- [ ] At a quarter: he goes still, head bowed and turned away, and a faint pale-teal line types out slowly, doubled like a second voice: "Please... take me out of my misery..."

The end:
- [ ] He slumps on his knees and goes grey stone. "THE GATE LION IS AT REST" across the screen, your XP orbs, the Guardian Core notice, then the portcullis grinds back up.
- [ ] Leave and come back (or rejoin): he stays a grey kneeling statue for you, and you can walk in without a fight.
- [ ] Die in the fight: you wake at the Camp, the portcullis is up again for you, and when nobody is left in the room he kneels again, fully healed.
- [ ] With two players: the bar shows for each, the second one joining adds health, and both get the Core.
- [ ] Anything that looks broken: bent limbs, feet through the floor, the spear in a strange place? Screenshots help.

## Step 6: the Gate Lion, part 2 (cutscenes, mace, harder fight, the choice)

Import first: the Lion's art has changed (the flail is gone; a burning two-handed mace, frowning brows and the cut neck are new). In ServerStorage > Art, rename the old `GateLion` to `GateLion_Old`, open `~/Documents/GateLion/GateLion.fbx` in the 3D Importer (Scale Unit = Stud), put it in ServerStorage > Art and make sure it is named `GateLion`. Then delete `GateLion_Old`. If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. Tick the Workspace attribute `ReplayGateLion` to fight him again.

For quick test runs he has a tenth of his health in Studio (600). Add a boolean attribute `GateLionFullHealth` to Workspace and tick it for the real fight. The live game always uses the full 6,000.

The music is Roblox-licensed APMOfficial for now, picked from descriptions and not yet heard: phase 1 "Arch Enemies (A)", phase 2 "Darkness Incarnate", with "Heavenly Presence" (eerie choir) under the cutscenes. Send your own ids whenever you like (they go in `src/shared/Config/Music.luau`).

The intro:
- [ ] He kneels before the altar with his BACK to the gate. Walk in: the portcullis drops, the screen goes letterbox and the camera is close behind his shoulder. An eerie choir starts.
- [ ] He turns his head to look over his right shoulder: "Who... are you?" in bone-white letters.
- [ ] He rises and turns round to face you while the camera pulls out wide.
- [ ] Facing you, his mouth moving: "It does not matter anyways, those who tread the path of these ruins are destined to see their grave."
- [ ] He roars with arms flung wide as the camera rushes in, the fight music starts, and he drops onto all fours. You can move again. Skip works and gives you the camera back.

Phase 1 (harder now: 6,000 health with GateLionFullHealth ticked, so roughly 45 to 60 seconds of steady hits):
- [ ] He glides rather than jumps between spots: circling you, darting in and back out, weaving, changing pace. Turns are smooth, never snapped. Nothing laggy?
- [ ] Hit him from the front while he prowls: often a crack and dust from the shield, and much smaller damage numbers. Hits from the side or behind, or while he attacks, land in full.
- [ ] Hit him a few times: sometimes he leaps aside with a whoosh, then comes straight back at you.
- [ ] After an attack he sometimes hops back out of reach. The gaps between attacks are short.
- [ ] His hits hurt more: quick jabs 14, the charged jab 32, the charge 30, the throw 20.

The phase change (at half health):
- [ ] The camera takes over: he sinks to one knee from the side view, a fist on the floor, heaving.
- [ ] He rises slowly as flames climb over his body (orange and magenta), with a roar of fire.
- [ ] The camera is on his right hand: a flash of fire, and the spear is now a burning mace.
- [ ] The camera goes right in on his eyes: the brows come down and the eyes narrow. The Warden's magenta "Enough."
- [ ] He screams, arms wide, the camera pulls out fast, and the phase 2 music starts.

Phase 2, the mace (both hands on it, still smouldering):
- [ ] Sweep: wound back to his right, then a wide swing and a backhand. Sideways knockback.
- [ ] Smash: raised overhead, brought down in front: a heavy hit, a shockwave ring and a burst of fire.
- [ ] Whirlwind: he spins round and round, drifting after you, and every spin hurts if you stay close.
- [ ] Leap: an orange circle shows where he will land; he jumps high (over piers too) and slams down with a ring.
- [ ] Ember rain: he raises the mace and roars, orange circles glow round the room (one under you), and each bursts into flame.
- [ ] At a quarter he still stops for the plea ("Please... take me out of my misery...").

The end:
- [ ] At zero he kneels with his head bowed (not grey). The boss bar fades. The knight's pale voice: "Do it... please..."
- [ ] Walk up to him: two prompts, "Execute" (E, X on a pad) and "Spare" (G, Y on a pad), hold to choose. A friend who didn't fight him doesn't see them.
- [ ] Execute: you're placed at his side with your sword. "...thank you, Restorer..." The camera looks up at your blade raised high, you bring it down, and his stone head breaks off and falls (no blood). His body sags and turns grey. Then "THE GATE LION IS AT REST", and the portcullis lifts.
- [ ] Spare: the Warden's magenta "Mercy? He was mine to end." Chains of magenta light lash him from the floor, drag him down into it, and he burns away to nothing ("...free..."). Then the banner and the portcullis.
- [ ] Choose nothing for a minute: the banner shows, the portcullis lifts and he stays a grey kneeling statue for you.
- [ ] Leave and come back: if you executed him, a headless stone statue kneels there; if you spared him, nothing is there; either way no fight.
- [ ] With two players: both see the scene, either can choose, and both get the Core.
- [ ] Anything that looks broken: the mace in the wrong place or angle, the left hand off the shaft, the brows sticking out, the head flying somewhere odd? Screenshots help.

## Step 6b: the Gate Lion's own sounds and voices

His sounds are now his own (ProSoundEffects, picked from descriptions, not yet heard): lion roars and snarls, a deep guttural growl, his own jab and swing whooshes, a metal clang on the shield, deep booms with cracking stone for the mace, fire for the flames and embers, chains for the Warden, and stone cracking for the beheading. The ids are in `src/shared/Config/Sfx.luau` (Sfx.gateLion) if any should change.

His lines are spoken aloud by Roblox's built-in text-to-speech, twisted in code (`src/shared/Config/Voices.luau`): the Lion deep, doubled an octave down, rough and wavering; the knight he was in his own soft, faraway voice (the same base voice: they are the same man); the Warden cold and many-voiced. To try another base voice by ear in Studio, add a string attribute to Workspace named `VoiceLion`, `VoiceWarden` or `VoiceGatekeeper` set to a number: 1 British male, 2 British female, 3 US male, 4 US female, 5 US male 2, 6 US female 2, 7 Australian male, 8 Australian female, 9 and 10 retro, 11 host.

- [ ] The intro roar is a lion's roar (with a roll of thunder), not the Sentinel's. The phase change scream is bigger, with a thunder crack.
- [ ] Before the charge: a deep guttural growl. The leap and the charge: a short snarl.
- [ ] Spear jabs swish; the charged jab and the mace whoosh heavier and deeper. A blocked hit rings like metal.
- [ ] The mace smash and the leap's landing boom, with stone cracking. Embers burst with a whoosh of fire.
- [ ] The plea starts with a pained cry; felled, a tired roar.
- [ ] Execute: stone cracking as the head comes off. Spare: chains clanking, a winch as he's dragged down, rocks crumbling.
- [ ] You HEAR his lines: "Who... are you?" deep and twisted; the plea and "Do it... please..." soft and far away; the Warden's "Enough." cold and many-voiced. Do they line up with the subtitles? Is the Lion deep and twisted enough?
- [ ] Footsteps: deep thumps, not too loud or overlapping?

## Step 6c: the burned-open body for phase 2

Import first: open `~/Documents/GateLionBurned/GateLionBurned.fbx` in the 3D Importer (Scale Unit = Stud, the same settings as GateLion), put it in ServerStorage > Art and make sure it is named `GateLionBurned`. Keep `GateLion` as it is: the burned body is extra pieces that ride on the same skeleton. If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. Without this import phase 2 simply keeps the first body.

- [ ] Phase 1 looks exactly as before (no glowing cracks, no second body showing through anywhere).
- [ ] At the phase change, at the flash on his right hand (the same moment the spear becomes the mace), his whole body changes: the hide split open with orange ember light inside and magenta at the edges, a mane of flame shards, the helm melted into a more human, anguished face, and the shield burned away. The Core still glows in his chest.
- [ ] Then the close-up on his eyes: the new brows come down into a clear angry frown and the magenta eyes narrow.
- [ ] Every piece moves with him in phase 2 (arms, legs, jaw, tail, the mane with the head). Nothing left floating in the rest pose or stuck at the spot where he knelt.
- [ ] Die in phase 2, or let the room empty: when he kneels again for the next fight he has the first body back.
- [ ] Execute: his burned head comes off with its own cut face, and the headless statue that stays for you is the burned body. Leave and come back: still the burned headless statue.
- [ ] Choose nothing until the banner: the grey kneeling statue is the burned body.
- [ ] Anything that looks broken: holes in the hide, glowing pieces that look flat or too pale, pieces facing backwards or offset from the body? Screenshots help.

## Step 6d: slower cutscenes, a stepping turn, new voices, the Warden in the Spare ending

Nothing to import. Tick `ReplayGateLion` on Workspace to fight him again.

- [ ] Intro (about 23 s now): he looks over his shoulder, "Who... are you?", a pause, then he rises. He turns round on his feet: the head and chest lead, the hips follow, and the feet lift and step round one at a time (no spinning on the spot). He finishes the grave line before he roars and the fight starts.
- [ ] Phase change (about 14 s): time to see him heave on one knee, rise in flames, the mace and the new body. On the eyes the Warden whispers "Enough... Tear them apart." and he screams only once it is said.
- [ ] Every line is said in full, and the subtitles appear as the words are spoken (not all at once, and not long after).
- [ ] The Lion's voice: deep, slow and gravelly, every word clear (closer to Gurranq), no wobble or heavy distortion. Too clean, or not deep enough?
- [ ] The Warden's voice: a cold, rasping whisper, close, with a lower voice under it. Not the same man as the Lion.
- [ ] Beaten: "Execute" on the left and "Spare" on the right, both readable.
- [ ] Spare (about 22 s): the room dims, a rift of magenta light cracks open in the floor behind him with dark smoke pouring out, and two narrow magenta eyes and a glowing core open high in the smoke. The Warden whispers "Mercy?", "How touching. But he was never yours to spare." Chains lash out of the rift into him, "Come, my beast. Back into the dark with you.", he is dragged down and burns away ("...free..."), then "We will meet below, Restorer." and the eyes close before the banner.
- [ ] The rift and the eyes never end up inside a wall or the ceiling, wherever he was beaten.

To try other base voices by ear: the Workspace string attributes `VoiceLion`, `VoiceWarden` and `VoiceGatekeeper` still work (the Warden is now 3, US male; try 5 or 7 too).

## Step 6e: the Warden's hand in the Spare ending

Import first: open `~/Documents/WardenReach/WardenReach.fbx` in the 3D Importer (Scale Unit = Stud, the same settings as GateLion). This one goes in **ReplicatedStorage > Art** (not ServerStorage), because each screen draws it. Make sure it is named `WardenReach`. The hand, rift and chain overlap in the file; the game places them. If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. Without it, the rift is slivers of light and the chains are beams.

- [ ] Spare: the rift in the floor behind his right shoulder is a jagged crack with thin magenta light, not slivers.
- [ ] A moment before the chains, the Warden's hand breaks up through the rift with a crack of stone and dust: blackened, rotten stone and corroded metal, open, reaching.
- [ ] The chains are real iron links: two from the fist to his neck and sword arm, two out of the rift to his other wrist and his body. They lash out one after another.
- [ ] As he is dragged down, the fingers close into a fist one after another (little finger first, thumb last), and the fist pulls down with him.
- [ ] After he burns away the chains fade, the hand sinks back into the floor, and the rift seals as the eyes close.
- [ ] Anything that looks broken: fingers bending the wrong way or sideways, gaps at the knuckles, the hand facing away, chains too short or squashed? Screenshots help.

## Step 6f: pauses between words, the bellow, a quieter mix

Nothing to import. In Studio he now has 15% of his health (900); tick `GateLionFullHealth` for the real 6,000.

- [ ] Intro: "Hm...?", a second's silence, "What...", a beat, "are you?". Later: "Never the matter...", a pause, then the rest of the line, with a small beat before "are destined to see their grave."
- [ ] Phase change: about five seconds on one knee, gasping (his chest heaves and his mouth opens with each gasp). Then he throws his head back and BELLOWS "Enough!" (louder, rawer, with a roar under it and the room shaking), and the flames rise. On his eyes the Warden whispers "Now... tear them apart." before the scream.
- [ ] The Warden: his own, natural pitch (not deep like the Lion), slow and cold, with pauses: "Mercy...?", "How touching." ... "But he was never..." ... "yours to spare."
- [ ] The subtitles appear part by part as each part is said, and wait through the pauses.
- [ ] Whenever someone speaks, the music and other sounds dip under the voice, and they sit a little lower through every cutscene. Everything comes back after.
- [ ] The gasping is "Bull Breaths 6" with a quiet "Creature Growls Lion 10" groan under it, and the bellow under "Enough!" is "Lion Roar Cu 6" (ProSoundEffects, picked from descriptions, not yet heard). Do they fit? The ids are in `src/shared/Config/Sfx.luau`.

## Step 6h: fewer words

- [ ] Intro: "Hm...? What... are you?", then later only "Those who tread the path of these ruins... are destined to see their grave." (no "Never the matter").
- [ ] Phase change: no words at all. He gasps on his knee, bellows (a roar, no subtitle), the flames, the mace, his eyes, the scream. About 15 s.
- [ ] No plea at a quarter health: he fights to the end.
- [ ] Spare: every Warden line shows (they no longer vanish after "Mercy...?"), in pale pink with a dark edge that reads over the smoke. No "...free...". His last words: "You cannot defeat... what cannot exist."

## Step 6i: Skip means skip, and fewer words at the end

- [ ] Intro: press Skip and he is up and fighting straight away (roar, fight music, no lines still coming).
- [ ] Phase change: press Skip and he is in phase 2 at once, with the mace and the burned body.
- [ ] With two players, the scene ends early only once both have pressed Skip (the first to skip just gets the camera back).
- [ ] Beaten, the knight says only "Do it." Execute plays in silence. The Warden's last line reads "You cannot defeat what cannot exist."

## Step 7: the Guardian's awakening (moment 3)

Import first (each replaces nothing unless it says so):

- `~/Documents/Guardian/Guardian.fbx` **replaces** `ServerStorage.Art.Guardian`. Delete the old `Guardian` folder first, then import and keep the name `Guardian`. The new file has his right arm in pieces, a pointing fist (hidden until the scene) and the head moss as its own piece.
- `~/Documents/GuardianFall/GuardianFall.fbx` goes to **ReplicatedStorage**`.Art.GuardianFall` (the moss and stone that fall off him).
- `~/Documents/GatewayDiorama/GatewayDiorama.fbx` goes to **ReplicatedStorage**`.Art.GatewayDiorama` (the hologram of the Shattered Desert).

Without them the scene still plays, using plain stand-in pieces and no pointing.

To test without doing every repair: in Studio, tick the Workspace bool `TestGuardianAwakening`. You'll have the first six systems in and hold the Guardian Core. Set the Core at its post on the front of the walkway. Tick it again to watch it once more.

- [ ] Setting the Core starts the awakening at once, with no repair scene and no second prompt. The music changes to a slow orchestral rise.
- [ ] The Core sparks twice and dies, then catches with a deep boom, and teal light spreads over his chest.
- [ ] Beads of light run out from the Core along the conduits (up to the head, out to both arms, down both legs), and the conduits glow behind them.
- [ ] Wide shot: the ground shakes, his moss fades away and clumps of moss and stone tumble into the Basin with splashes.
- [ ] Low shot: his head lifts from the bow while his chest straightens and rises a little, as if taking a first breath, then settles. His eyes ignite.
- [ ] Over his shoulder: his right arm swings up through the waterfall (a big splash) and the open hand becomes a fist pointing one finger at the World Gate.
- [ ] High over the valley: the trail lanterns light in a wave rolling out from him.
- [ ] The World Gate: its ring turns teal, the sealed sheet brightens, and the hologram unfolds above it. "Guardian connection established", "Destination discovered: the Shattered Desert", "Not yet reachable" type onto the screen.
- [ ] Lore subtitles run through the scene (no voice). Do they read well, and is there enough time to read them?
- [ ] Back to you: a card with the rewards (300 XP, 5 Ancient Alloy, 2 Advanced Circuits, 30 Iron, 30 Copper), and the XP orbs come to you.
- [ ] Skip at any point ends it at once, with everything in its final state.
- [ ] Afterwards, only for you: his head is up, eyes, Core and conduits lit teal, no moss. The World Gate ring is teal with "Connected · not yet reachable" and a faint hologram hovering over it. The lanterns go back to their usual dusk timing.
- [ ] The journal says "Reach level 8" (below 8) or "Climb to the Warden's Vault".
- [ ] The Tinker and the Groundskeeper greet you differently and each have one new question about the Guardian.
- [ ] At the Restorer's Lodge in the Camp, "Remember" lists the moments you've lived (the Groundskeeper, the blade, the Guardian) and plays any of them again. Nothing is given twice.
- [ ] A second player in the server sees their own Guardian still asleep (if theirs is), and nobody falls through anything.

## Step 7b: slower lore, and a bridge out to him

- [ ] Every lore subtitle in the awakening stays up long enough to read at an easy pace (the scene is now about a minute).
- [ ] The flat pier that ran into the Basin's rim is gone. A timber footbridge with rails arches over the water and the stone rim, from the front deck to the trail. You can walk it both ways without catching on anything, and nothing cuts into the bank.

## Step 7c: no shoulder waterfall, no rim spout

- [ ] The waterfall off the Guardian's shoulder is gone, in the world and in the awakening. As his arm rises, stone dust shakes off it instead of a splash.
- [ ] The mossy stone spout with the brass pipe on the Basin's rim (on the Camp side) is gone. The stream still runs into its stone arch by the Camp and drops underground.

## Step 7d: the stone wall round the Guardian's pool

Import `~/Documents/BasinWall/BasinWall.fbx` to `ServerStorage.Art.BasinWall`. Without it the old dark slate rim stays. Then run this once in the command bar, so the landing's opening isn't closed by a rough collision shape:

```lua
for _, p in game.ServerStorage.Art.BasinWall:GetDescendants() do if p:IsA("MeshPart") then p.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end end
```

- [ ] The dark raised mound is gone. A low, broken, mossy stone wall of straight sections with corner piers holds the pool, and the grass runs right up to it.
- [ ] The footbridge passes through the wall's opening on the Camp side without touching it, and you can walk on and off it.
- [ ] Nothing floats, no water shows outside the wall, and the wall doesn't flicker where it meets the water.

## Step 7e: the walkway above the water

- [ ] The pool's water sits lower (about 2 studs up), and the whole walkway, decks and bridge, stands clear above it.
- [ ] The First Restorer's Emblem now sits on its stone plinth at the east end of the front walkway, not out in the water.

## Step 7f: valve repair posts

Import `~/Documents/RepairPost/RepairPost.fbx` to `ServerStorage.Art.RepairPost`. Without it the old posts with the glowing plates stay.

- [ ] Each of the Guardian's seven repair posts is a stone block with a brass hand wheel and a small diamond light, all facing the Camp. The light is dark until that system is repaired, then a small teal glow.
- [ ] When you repair a system, its post's wheel turns twice as the repair scene starts.
- [ ] The repair and awaken prompts still appear at the posts as before.

## Step 8: the Warden's arena and his entrance

**To import (the arena's art):**

1. Import `~/Documents/WardenArena/WardenArena.fbx` to ServerStorage.Art, and make sure the folder is called `WardenArena`. Without it, everything is stand-in blocks.
2. Run this once in the command bar, so the far fingers keep their shape and nothing has a costly collision:

```lua
for _, p in game.ServerStorage.Art.WardenArena:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

**To import (the Warden):**

3. Import `~/Documents/Warden/Warden.fbx` to **ReplicatedStorage**.Art (not ServerStorage), and make sure the folder is called `Warden`. Without it, he is a block stand-in.
4. Run this once in the command bar:

```lua
for _, p in game.ReplicatedStorage.Art.Warden:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

The scene below plays in full the first time you go in each time you play. Coming back after a fall, only its end does, before the fight (Step 9). To see it all again, tick `ReplayWardenIntro` on Workspace. It also lets you fight him again once you have beaten him.

The importer turns the whole arena half round. The game turns it back by itself, so there is nothing to do about that, whichever way it came in.

**Quick way in (Studio):** press Play, select Workspace in the Explorer, and tick `TestWardenArena` under Attributes. `TestWardenProgress` is how far the fight has gone, from 0 to 1: at 0 the sky is still, up to 0.5 is phase 1 with the clouds beginning to flash, 0.5 starts phase 2's storm, and 1 is its height. **The real way in:** beat the Gate Lion, reach level 8, climb the spiral stair and use "Enter the Vault" at the door.

- [ ] You stop at the door as the screen fades slowly to black. It stays black while the door booms shut, then the field comes up out of the dark and you're walking slowly onto it, looking left, up at the voice, then right. "Another light... come to be put out." appears and stays long enough to read.
- [ ] You stop. The camera goes past you to the empty field. The clouds light up from inside, and the Warden comes down through them like a falling star, white and magenta, with the field lit up as he comes. You can follow him all the way from the clouds to the ground. He slams down on one knee with his head bowed, and the dark closes in again. The ground cracks and glows.
- [ ] He lifts his head slowly ("I was the first. I begged, as you will."), the fingers over his face open one after another, his eyes light up behind them, and the camera is pulled in. He gets up, carrying the scythe across in front of him as the fingers close, says "Kneel.", and you can move again.
- [ ] Nothing on him comes apart, sticks out or turns the wrong way: kneeling, looking up, getting up and standing.
- [ ] Standing, he is never quite still: he breathes, his robe and chains move, and the fingers twitch.
- [ ] Skip works at any point: you can move at once, no subtitle is left behind, and he is standing there.
- [ ] Phase 1 dark (progress 0): you can see the ground around you and him, banks of fog at the field's edge with the wind circling behind them, a thin mist over the stone, and nothing past them. No stars, northern lights, sun or rain. Ash drifts upwards.
- [ ] The tornado: dark cloud, pale streaks of wind and broken stone all circle the field the same way, and the storm cloud overhead turns round an open eye. It's slow at progress 0, picks up towards 0.5, leaps up as phase 2 starts and is fastest at 1. Looking at it doesn't make you queasy.
- [ ] The sound of the field (all ProSoundEffects, picked from descriptions, volumes set from how loud each one was measured to be, not yet heard; `Sfx.wardenWind` and `Sfx.wardenField` in `src/shared/Config/Sfx.luau`): the wind never stops and never blows evenly. It swells and sinks, gusts go past you, and by phase 2 it roars. Now and then there is thunder far off, metal groaning from where the hand is, and in phase 1 something whispering close by. When you beat him it all dies away.
- [ ] Lightning: every strike you see has a loud crack and a long roll just after it, and you hear it just as well wherever you stand.
- [ ] The sky stirs (progress 0.1 to 0.49): faint light inside the clouds far overhead, rare at first, then brighter and closer together, with distant thunder. Nothing round the field is shown yet.
- [ ] The storm (progress 0.5 and up): the first four strikes show the kneeling giant, the columns, the statues behind the door, then four "towers". The fifth shows the whole hand over you, chained finger to finger. After that, strikes and flashes in the clouds take turns, faster towards 1.
- [ ] Each flash is one flash that fades, never a flicker, with thunder just after.
- [ ] The field feels vast, and the fingers don't look human.
- [ ] The Vault door stands behind you as you come in, shut, with a teal line of light down its middle. You can't walk through it, its posts or the stone over it, and "Leave the Vault" shows right at it.
- [ ] With the art in: the fingers are behind him and the columns to your right as you walk in, the dead giant to your left. Nothing floats, flickers or is missing (the Output window names any missing piece).
- [ ] You can't fall off or walk past the field's edge.
- [ ] "Leave the Vault" at the door puts you back at the top of the spiral stair, and the valley's own sky is back. Dying in there also brings the normal sky back at the Camp.
- [ ] On the phone: the dark isn't too dark to play in, and it runs smoothly.

## Step 9: the Warden's fight, phase 1

Nothing to import. Go in as in Step 8: the fight starts as soon as his scene ends, or you skip it.

**Studio aids (Workspace attributes):** tick `InfiniteHealth` to test the whole fight without falling: blows still hurt, but the one that would knock you out fills your health up again. Add it before you press Play (select Workspace, then Properties > Attributes > +, a boolean called `InfiniteHealth`, ticked), and it stays on. It works against every enemy and does nothing in the live game. He has 15% of his health in Studio; tick `WardenFullHealth` before going in for all of it (5,000). `TestWardenProgress` sets his health too: 0.13 opens the second finger (the chains start), 0.25 is half (the lights go out), 0.5 empties his bar. Past 0.5 it is his health in phase 2 (Step 11).

- [ ] After "Kneel." his bar appears ("The Warden, First of the Lost") with seven notches. The door out has no prompt while he fights.
- [ ] He goes from standing into a low stance with the scythe held across him, and then never takes a step: he drifts just over the stone, round you or towards you, with his robe trailing the way he came from. It looks smooth, not jerky, also when he rushes.
- [ ] Both hands stay on the scythe in every attack, and his elbows, knees and robe look right. Nothing goes through him or the floor.
- [ ] **Reaping cut:** he draws the scythe back low on his right and sweeps it all the way across, holds a breath, then sweeps back. It hits you as the blade reaches you, not before. Dashing through it works, and so does standing behind him.
- [ ] **Glide:** from further away he leans, crosses the stone in one rush and cuts upwards, throwing you into the air.
- [ ] **Hook:** the blade comes over your head and drags you to his feet, then the haft knocks you away. Standing close to him, the hook misses.
- [ ] **Chains** (after the second finger opens): he plants the scythe, lines run out along the floor and glow, and about a second later chains burst up along them. Standing between the lines, or jumping, is safe.
- [ ] **Lights out** (after the fourth finger opens): his own light dies, he is gone in black smoke, your lock-on lets go, and bones crack behind you as he comes back with the scythe raised. Dash aside, then you have a long opening while he settles onto the stone.
- [ ] After every attack he sinks to the ground for a moment: that is when to hit him. A hit flashes on him and shows its number.
- [ ] One of the fingers over his face opens for each eighth of his health, with a crack of bone, and the next one works itself loose before it goes. His eyes show more each time.
- [ ] The clouds flash more as he weakens (Step 8), and the wind picks up.
- [ ] His bar runs out: the scene of Step 10 plays, then phase 2 (Step 11).
- [ ] Falling in the fight wakes you at the Camp, and the next time you go in he has all his health again. That time (until you leave the game) only the end of his scene plays: on his knee, his head lifting, his eyes, "Kneel.".
- [ ] With a friend: he goes for whoever is nearest, his bar grows as they join, and one of you falling doesn't end it for the other.
- [ ] The sounds (ProSoundEffects, picked from descriptions, not heard yet; `Sfx.warden` in `src/shared/Config/Sfx.luau`): his blade scrapes as he draws back, and sometimes he breathes in. Each cut is a heavy swing with steel ringing after it, and no two in a row are the same recording. The chains groan before they burst up, the cleave crashes into the stone, and he whispers when he vanishes. Your own blade thuds when it lands on him.
- [ ] The music: "Angels" as you walk in and for his entrance, then "Cry" (your pick) from the moment the fight begins. It drops almost to silence for a few seconds about half a minute in, then builds again.
- [ ] How hard is it? Tell me what felt unfair, too slow or too easy. The numbers are all in `src/shared/Config/WardenFight.luau`.

## Step 10: the Warden's change (the scene between his two phases)

**To import (his second form; the scene also works without it):**

1. Import `~/Documents/WardenPhase2/WardenPhase2.fbx` to **ReplicatedStorage**.Art, next to `Warden`, and make sure the folder is called `WardenPhase2`. Without it he has no wings, his hood stays whole and his scythe doesn't break.
2. Run this once in the command bar:

```lua
for _, p in game.ReplicatedStorage.Art.WardenPhase2:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

**Quick way in (Studio):** start the fight, then set `TestWardenProgress` on Workspace to 0.5. It empties his bar.

About 64 seconds, twice as long as the first version, and slow on purpose until the very end.

- [ ] The screen blinks to black and opens on your blade, caught overhead between two of his fingers. You push and it doesn't move. "Is that all... a light can do?"
- [ ] He flicks you away, and you land on your feet. Then his weight comes down on you: you drop to one knee, try to get up, and are pushed down again. "I told you... to kneel." He never kneels himself.
- [ ] The wind has died. He turns his back on you and walks up into the air as if there were stairs, slowly. Behind your bowed head, you see him get smaller. Then he only hangs there, and nothing happens.
- [ ] Chains fly in out of the dark one after another, four of them. Each one jolts him as it takes hold, and they slowly pull tight. The chains hold him by his hood and his back, and none of them hang loose in the air.
- [ ] Close to his head: it is pulled back, he shakes, and the fingers over his face twitch.
- [ ] From behind: a wing tears out of his back, then another on the other side, then faster and faster until all six are out. Then they all open at once, and the chains break and fall.
- [ ] He turns round to you, slowly, with his head hanging, and lifts it.
- [ ] His own fingers dig into his hood, pull, pull again, and rip it open. There is nothing in there: only black, for two long seconds. Then lightning, and two burning eyes, with the first notes of "Mephisto".
- [ ] He holds the scythe level, strains, and breaks it. Black glass grows out of the halves in three surges, into two greatswords.
- [ ] "Behold! My nightmare!" He spreads his arms, and behind him the fingers of the hand show faintly, one after another, from one side to the other. Everything goes dark and silent for a breath.
- [ ] Then the storm strikes and the whole hand is there over both of you, while the camera is drawn all the way back to the door. It's one flash that fades, not a flicker. A moment later the fingers stir.
- [ ] The sound of it: the fight's music and the wind die as he stops your blade. Your heartbeat starts when you are pushed down, and gets faster. Under it a string orchestra slowly climbs, is loudest just as all six wings open, and stops there. Then it is quiet again and he laughs, very low. Your heart is slow in front of his face, and stops just before his eyes open.
- [ ] "Mephisto" can only just be heard as his eyes open, and climbs while the fingers wake. Then all of it, the thunder too, is cut off for a breath, and the song is there with the strike, louder than anywhere else, just as it rises by itself. It sinks back a little as he comes down to fight. (All of this is timed from measurements; tell me if any of it comes early or late.)
- [ ] His bar fills up again at that moment.
- [ ] The camera comes back behind you, you are standing with your sword ready, and you can move. The fight goes straight on from there: he is still up in the air, "Mephisto" keeps playing, and nothing blinks to black.
- [ ] Skip works at any point: no subtitle, chain or pose is left behind. With a friend, it goes on until you have both skipped.
- [ ] Nobody can be hurt during the scene. Dying or leaving just before it doesn't leave him stuck.
- [ ] With reduced motion on, the shakes and the flash are softer.

## Step 11: the Warden's fight, phase 2

His wings, torn hood and swords come with the import in Step 10. Without it he fights the same way, with the scythe in his right hand and nothing to see in his left.

**Studio aids (Workspace attributes):** `TestWardenProgress` from 0.5 to 1 is his health in phase 2: 0.63 starts the lightning and the judgement, 0.75 his free hands and his weight, 0.88 is where he hurries, and 1 beats him (Step 12). His full health is 7,500 (`WardenFullHealth`), and 15% of that in Studio.

- [ ] **He opens with the falling star.** He goes up into the clouds and is gone. Jagged cracks of light follow you over the floor, then stop and burn white: get out of them. He comes down on that spot head first, burning, with both swords down, and a wave of broken stone runs out from it. Jump over the wave. Then he is stuck for a moment: your best chance to hit him.
- [ ] Between attacks he hangs just over the stone with his swords trailing and his wings beating slowly. He turns with you, and never steps or jerks.
- [ ] **Twin reaping:** right sword, left sword, both at once, a held breath, then both straight down. Each blade burns hotter as he draws it back, and hits you as it reaches you.
- [ ] **Wing gale:** he lifts back off the floor with his wings high, and one beat of them throws you back. Five pale blades of wind fly out, with gaps between them you can stand in.
- [ ] **Lightning** (from 0.63): he is gone, leaving black smoke and scraps of cloth. A small crack of light glows beside you, a bolt strikes it, and he is there with a sword already coming. Three times.
- [ ] **Judgement** (from 0.63): he hangs high up with his arms spread, and twelve bolts come down one after another, each where somebody is standing. The floor glows for a second first. Keep moving and none of them hit you.
- [ ] **His free hands** (from 0.75): three times, a pair of the hands he doesn't fight with comes down on the stone, and each time a wave runs out. Jump each one.
- [ ] **Kneel** (from 0.75): "Kneel." His free hands press down and you are forced onto one knee: you can't move, jump, dash or attack for a second. Then he brings both swords down in front of him. A dash as his hands close slips it, and if you were caught there is just time to dash clear.
- [ ] The bolts light the stone round them, never the whole screen, and nothing flickers.
- [ ] From 0.88 he hardly rests between attacks.
- [ ] You can lock on to him in the air. The lock lets go while he is gone.
- [ ] "Mephisto" plays all the way through, and stops when he is beaten or you leave.
- [ ] Every sword cut, wave, bolt and gust has its own sound (`Sfx.warden`, not heard yet): booming swings with steel and sparks in them, wings you can hear beat, bolts that crack, a burning roar as he falls, and a laugh as he forces you down.
- [ ] His second bar runs out: the scene of Step 12 plays.
- [ ] Dying in phase 2 wakes you at the Camp, and next time he starts from phase 1 again.
- [ ] On the phone: the waves, the bolts and the wind run smoothly.
- [ ] How hard is it? Tell me what felt unfair, too slow or too easy. The numbers are all in `src/shared/Config/WardenStorm.luau`.

## Step 12: the Warden's end

About 54 seconds. He turns to stone and the chains pull him apart, all but his head. Then the stairs of light come up out of it (Step 13).

**To import (his stone head, and the stone he turns to; the scene also works without it):**

1. Import `~/Documents/WardenStone/WardenStone.fbx` to **ReplicatedStorage**.Art, next to `Warden`, and make sure the folder is called `WardenStone`. Without it he turns to plain slate, and the head is made of his own pieces, with no real face in it.
2. Run this once in the command bar:

```lua
for _, p in game.ReplicatedStorage.Art.WardenStone:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

**Quick way in (Studio):** tick `ReplayWardenIntro`, get to phase 2, then set `TestWardenProgress` on Workspace to 1. He stays down until you leave the field, so you can climb the stairs. To see it again, leave and go back in.

- [ ] "Mephisto" stops dead with your last blow. The screen blinks to black and opens on him in the air with his swords crossed. Light runs through them, and both burst into black glass.
- [ ] He drops onto the stone on his feet, bent over. He never kneels. He straightens up and looks down at you: "No. I do not end." That is the last thing he says.
- [ ] From behind him: his six wings fall off one after another, the lightning in each one going out for good. Each piece lands flat with a thud, lies there, then goes to dust.
- [ ] The two hands he held up beside his head sink down as the wings go.
- [ ] The wind drops until it is silent. One woman begins to sing, softly.
- [ ] Four great chains come out of the dark by themselves and take hold of him: by both arms, his waist and his back.
- [ ] The whole hand can be seen behind him, and its fingers begin to move. He looks over his shoulder at it, then turns back to you, fast, and holds out one of his free hands, open, palm up. He says nothing.
- [ ] Stone creeps up him from the hem of his robe, slowly (about seven and a half seconds). He looks down at it, then up again, only at you. It takes his legs, his chest, his arms down to the fingertips, and his hood last. He moves less and less, and nothing on him jumps.
- [ ] Close to his hood: the lightning in it wells up once more and goes out, and there is a man's face in there, in stone, with his eyes shut. His hood and the fingers on it don't jump as the face appears. Then nothing moves for a moment.
- [ ] The chains pull tight, and he cracks. They tear off his right arms, then his left, then his legs; he swings from the last chain, and it takes the rest of him. It all goes up into the dark. No blood, no dust that stays: it is stone.
- [ ] His head falls in its hood, bounces twice, rocks and lies still with the face towards you. The loose fingers break off it as it lands and go to dust; three stay, still holding his hood.
- [ ] The fingers of the hand shut over the sky. Black.
- [ ] Morning: the clouds are open and the light is low and warm. The hand is gone, only the ruins stand round the field, and his head lies on the stone. A small warm light rises out of it, comes to you, and goes back to where he stood. From there it leads the stairs up into the sky (Step 13). The camera comes back behind you and you can move.
- [ ] "THE WARDEN IS NO MORE" shows across the screen, 800 XP in orbs comes out, and the way out opens.
- [ ] Skip works at any point: no subtitle, chain, stone or black screen is left behind. If everybody skips, it goes straight to the morning, with his head on the stone.
- [ ] He stays beaten: leave and come back, and the field is quiet from the first moment, with the morning light, no scene and no storm. (With `ReplayWardenIntro` ticked he fights you again.)
- [ ] With a friend who hasn't beaten him: when they come in he is back, the storm gathers again, his head is gone from the stone, and you can fight him together.
- [ ] A friend who fell just before the end gets the 800 XP too, where they wake.
- [ ] With reduced motion on, the shakes and flashes are softer.
- [ ] The voice (`WardenGone`) and the sounds of the stone haven't been heard yet: tell me what doesn't fit.

**His head**

- [ ] If you had already beaten him before this update, go in without `ReplayWardenIntro`: his head is lying there for you.
- [ ] Walk up to it: "Take, The Warden's Head". Hold the button. You hold it up by its hood in your left hand for a few seconds, it is gone from the stone, and "The Warden's Head" is in your storage list with the other quest items. You can only take it once.
- [ ] The objective says to take it, then to show it to the Tinker and the Groundskeeper, then only to the one who hasn't seen it.
- [ ] The Tinker: a new greeting, and "This was the Warden." comes first. You hold the head up while they talk, and it turns slowly so you see the face too. It doesn't go through your body, and your arm comes down when they finish.
- [ ] The Groundskeeper: "Do you know this face?", the same way.
- [ ] After that you can ask both of them about it again whenever you like, and you keep the head.

## Step 13: the stairs of light, and the sanctuary

The way to Echo. Without the art of Step 15 everything here is made of plain blocks, and it all still works.

**Quick ways in (Studio, Workspace attributes):** press Play, select Workspace in the Explorer, and tick `TestSanctuary` under Attributes to go straight to the sanctuary. (To always start there, add it yourself before you press Play: Properties > Attributes > +, a boolean called `TestSanctuary`, ticked.) With `ReplaySanctuary` ticked every visit starts from nothing: no songs played, the wall closed.

**The stairs**

- [ ] At the end of the Warden's scene the light touches the stone where he stood, and steps with golden edges come out of it, one after another, up and round to the right until they reach the clouds. You hear a few soft bell notes as they come (they are the crystal's third song).
- [ ] Skip the scene: the stairs are simply there.
- [ ] If you beat him before this update, go through the Vault door (without `ReplayWardenIntro`): the stairs grow for you a moment after you arrive.
- [ ] Walk, sprint and jump up them. Your feet stay on the steps, you don't catch on anything, and you can't fall off the sides. The camera doesn't jump.
- [ ] Is the climb too long, too short, or right?
- [ ] At the top there is a gate of light and "Visit the sanctuary?". The screen fades to black.
- [ ] With a friend who hasn't beaten him: they don't see your stairs, and if they wake him while you are on the stairs, you can go on up.

**The sanctuary**

- [ ] The first time, the camera comes down over the whole place and ends behind you. Then "The Sanctuary" shows. It is a warm morning over a sea of clouds, with no wind and no rain, and nothing attacks you.
- [ ] Come near the crystal: it plays a short song by itself now and then.
- [ ] "Play the crystal": the camera goes in front of it. It plays four notes, and each blade lights up as it sounds.
- [ ] Play them back: click or tap the blades, or the five buttons, or press 1 to 5. Your sword and pick don't swap.
- [ ] A wrong note: a low, choked sound, the crystal goes dim, and it plays the song again. Nothing is lost.
- [ ] "Hear it again" plays it again. "Step away" lets you go at any point, and it remembers the songs you have already played.
- [ ] After the first song the camera turns to the wall: the round lock turns, the top row of stone feathers tips outwards, and their shafts light up. After the second song (five notes) the middle row parts, and its middle feather rises.
- [ ] The third song has seven notes: the first song and then the second, run together. The camera goes in front of the wall, the long feathers rise and draw apart to both sides, and there is the doorway with the owl behind it.
- [ ] The camera goes to the doorway: a small dusty room, and an owl asleep on a perch.
- [ ] Walk in and "Look closer": it tells you about the keyhole in its back. Waking the owl is Step 14.
- [ ] After that the crystal lets you play whatever you like.
- [ ] The gate of two feathers behind you takes you back to the temple. Going up again, the wall is still open.
- [ ] The objective follows: the stairs, the songs (0/3 to 3/3), then showing the Warden's head.
- [ ] Leave and rejoin: the songs you played are still played.
- [ ] On the phone: the five buttons are easy to hit, and the clouds run smoothly.
- [ ] The music is "Angels are Listening", your pick. Is it loud enough, and does it drop out of the way while you play the crystal?
- [ ] The crystal's voice is the chime you picked. The lowest blade is the note as you heard it, and each blade to the right is higher. Can you play the songs back by ear?
- [ ] The wall: stone grinds and the ground rumbles for as long as it moves, single stones crack loose and settle, and as the doorway opens there is one warm chord with a shimmer over it.
- [ ] You hear the water when you stand beside it, a soft stream along the walk and the falls at the edge, and it never drowns the music.
- [ ] How hard are the songs? The notes and speeds are in `src/shared/Config/SanctuarySongs.luau`.

## Step 14: Echo wakes, and comes with you

Moment 4: the broken owl you picked, with a cracked eye, mended feathers and an iron leg.

**To import (Echo itself; without it the owl is made of plain blocks, and the scene still works):**

1. Import `~/Documents/Echo/Echo.fbx` to **ReplicatedStorage**.Art, next to `Warden`, and make sure the folder is called `Echo`. It looks odd there, with its wings straight out and its eyes shut beside its perch. The game puts it together.
2. Run this once in the command bar:

```lua
for _, p in game.ReplicatedStorage.Art.Echo:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

**Quick way in (Studio, Workspace attribute):** tick `TestEcho` to go straight to the sleeping owl, with the wall open and the feather key in your bag. Tick it again whenever you want to see the scene again.

**The scene (about 69 seconds)**

- [ ] The owl is the painted one, not blocks. Its feet are on the perch, and nothing sticks out where it shouldn't, asleep, with its wings open, or in the air.
- [ ] Without the Ancient Access Key the owl only offers "Look closer". With it, "Wind it up".
- [ ] Your left hand puts the feather key in its back and turns it three times, with a click each time and a little dust.
- [ ] Nothing happens. Then it ticks, slowly and then faster, and the light in its chest comes on. One eye opens. Then the cracked one sticks halfway, and comes free.
- [ ] It tips its head at you one way, then the other, with a soft hoot.
- [ ] Its wings open a third at a time. The mended one sticks and it has to tug at it.
- [ ] It flies out over your head, round the court, and lands on the crystal. The camera keeps it in sight and never goes through a stone.
- [ ] It sings the crystal's old song. The morning goes back to before dawn, and the crystal draws "There were two hands" in light: one picture for each line, no voice.
- [ ] Can you tell what each picture is? Is there time to read each line?
- [ ] The morning comes back, it flies down to your left shoulder, looks at your face, and tips its head.
- [ ] Skip it at any point: it is on your shoulder and you can move.

**Echo with you**

- [ ] Walk, sprint and jump: it flies beside you and a little behind. Stand still for two seconds: it comes down on your left shoulder.
- [ ] Now and then it tips its head, looks round, or blinks. Is that often enough, or too often?
- [ ] "Talk to it" (H, D-pad down, or tap the owl on a phone) while it is on your shoulder: it answers with owl noises and a tilt of its head, and never with words.
- [ ] The "Talk to it" prompt shows for a few seconds the first times it lands, and then stays out of your way.
- [ ] It never gets in the way of the camera, your sword, or the pick.
- [ ] Take it to the Tinker and to the Groundskeeper: each has something new to say, "This is Echo."
- [ ] It is with you in the valley, the Quarry, the Undercroft and the temple, and it is still there after you leave and rejoin.
- [ ] A friend sees your Echo, and you see theirs.
- [ ] The objective follows: find a key like a feather, wind up the owl, then showing the Warden's head.
- [ ] The owl hoots twice as it tips its head, and once more when it is free. Talk to it a few times: hoots, a short koo, a chirp or a soft purr, never the same twice running. Is any of them wrong for it?
- [ ] The key clicks as it winds, the clockwork clatters as it starts, and each wing beat can be heard.

## Step 15: the real sanctuary

Your pick: the overgrown wings, with the garden above the clouds in one place. The wall is now 21 stone feathers and a lock that open in three stages, one for each song.

**To import (two files; without them everything is made of plain blocks in the same places):**

1. Import `~/Documents/Sanctuary/Sanctuary.fbx` to **ServerStorage**.Art, and make sure the folder is called `Sanctuary`. This is everything that stands still.
2. Import `~/Documents/Sanctuary/SanctuaryKit.fbx` to **ReplicatedStorage**.Art, next to `Echo`, and make sure the folder is called `SanctuaryKit`. This is what moves: the wall's feathers, the crystal, and the pieces of the stairs. It looks odd there, with single pieces lying side by side.
3. Run this once in the command bar:

```lua
for _, a in { game.ServerStorage.Art.Sanctuary, game.ReplicatedStorage.Art.SanctuaryKit } do for _, p in a:GetDescendants() do if p:IsA("MeshPart") then local n = p.Name p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = if n:find("Blade") or n:find("Wing_") then Enum.CollisionFidelity.Hull elseif n:find("WallFrame") or n:find("Room") then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box if n:find("Blossom") or n:find("Planting") or n:find("Lip") then p.DoubleSided = true local s = p:FindFirstChildOfClass("SurfaceAppearance") if not s and p.TextureID ~= "" then s = Instance.new("SurfaceAppearance") s.ColorMap = p.TextureID s.Parent = p end if s then s.AlphaMode = Enum.AlphaMode.Transparency end end end end end
```

**Quick ways in:** the same as in Step 13 and Step 14 (`TestSanctuary`, `ReplaySanctuary`, `TestEcho`).

**The place**

- [ ] You open your eyes in front of the gate of two feathers, on the paved way, with the crystal ahead and the wall behind it. The great wings stand round you, with blossom climbing up them.
- [ ] Nothing floats. Everything stands on something or grows out of it, and nothing flickers.
- [ ] The blossom is made of flowers with soft round edges. If you see flat white or dark cards with flowers on them, tell me: then the see-through part of their texture isn't switched on.
- [ ] What you bump into is what you see: the kerbs, the lamps, the trees, the feet of the wings, the wall.
- [ ] You can wade in the two pools, climb up onto the flower beds, which rise towards the wings, and walk between the trees. Your feet stay on the soil: they don't float over it or sink into it. You can't get off the edge, or round behind the wall.
- [ ] The pools run over the edge on both sides of the gate, through a notch in the floor, and fall into the clouds. Does the falling water look like water?
- [ ] The bright side isn't washed out: you can see the carving in the stone in the sun and in the shade.
- [ ] Stand with your back to a wing, to the wall, and to a side of Echo's room: the camera comes closer and never looks at you from behind the stone.
- [ ] On the phone it runs smoothly.

**The crystal and the wall**

- [ ] The five blades look like cut crystal, each in its own colour, with its sign on a dark stone in front of it. The buttons on the screen have the same signs: a sprout, the steps of the Quarry, a hanging stone, a door in the ruins, and water.
- [ ] A blade lights up from inside when it sounds, and you can click or tap each one.
- [ ] Shut, there is no gap between the feathers of the wall. As they move, none goes through another, and dust falls off them.
- [ ] After the third song you can see the owl through the doorway as it opens. Is the wall slow enough to be grand, or too slow?
- [ ] Echo's scene still works in the new room: the camera never goes through a wall, and it flies out through the doorway.

**The stairs**

- [ ] The carved steps join on to each other all the way up, the sides are one smooth curve, and your feet stay on them.

## Step 16: what Echo does for you

No art to import for this step.

**Quick way in:** press Play, select **Workspace**, and tick `TestEchoGifts` under Attributes. Echo is awake at once, wherever you stand, none of its writing is read, and the card with its gifts comes up. It unticks itself.

**The card and the title**

- [ ] A moment after Echo has woken and you can move again, a dark card says "Keeper of Lost Knowledge" and what Echo gives you, in four short pieces. "Go on" closes it, and it comes only once.
- [ ] The Journal (J) now has two pages, "Discoveries" and "Echo". On Echo's page you can choose the title you wear, or none.
- [ ] A friend sees your title in gold over your head, and it changes when you choose another one. You don't see your own.

**Ancient Resonance: it feels what is still hidden**

- [ ] Walk about in the valley. When something is near that you haven't found yet, Echo looks that way, its chest gets brighter, it hoots, and a splinter of light flies a little way there. This works for discoveries that aren't in your Journal, for hidden seams your scanner hasn't found, and for its own old writing.
- [ ] Follow the light. Does it take you there? The nearer you get, the more often it hoots.
- [ ] Take no notice of it. It leaves you alone for longer and longer. Is it ever a nuisance?

**Material Insight: one more for every ten**

- [ ] Gather iron, copper, scrap, crystal or circuit pieces. For every ten of the same kind you get one more, and a line says so: "Echo found 1 more Iron". Nothing extra from the alloy seams.

**Lost Knowledge: the old writing**

- [ ] The objective says "Follow Echo's light (0/8)". (On a save where the Warden is beaten and both people have seen his head.)
- [ ] Go to one of the places below. Golden letters write themselves on the ground as you come near, with a small owl drawn over them. They lie flat, nothing stands on them, and no stroke is under the ground or floating over it.
- [ ] "Read" shows the words on a card. They write themselves, and the card closes with its button, or when you walk away.
- [ ] Once read, the writing is pale instead of golden, and you can read it again. The Journal keeps the words on Echo's page. What you haven't read shows as "???" with a hint.
- [ ] Without Echo, nobody sees any of it.
- [ ] After the seventh, the card says that something new has shown itself where Echo slept. Go back up to the sanctuary: the letter is on the floor of the small room. It isn't there before.
- [ ] After the letter, the Tinker and the Groundskeeper each have something to say about it.
- [ ] Are the words right for the valley? Tell me which line you would change.

The seven places (skip this list if you want to find them yourself): in front of the Restorer's Lodge in the Camp, on the path to the Groundskeeper, by the old rails in the Quarry, beside the Luminous Heart in the hidden chamber of the Caverns, in front of the altar in the Sentinel Ruins, on the boards in front of the Guardian, and at the top of the temple's spiral stair.

## Step 17: the folded wings

Your pick for Echo's own sword: brass and mended crystal, with folded wings and the owl's face on the guard.

**To import:**

1. Import `~/Documents/Sword_Echo/Sword_Echo.fbx` to **ServerStorage**.Art, next to `Sword_T3`, and make sure it is called `Sword_Echo`. Without it, the choice is there but your own blade stays in your hand.

**Quick way in:** tick `TestEchoGifts`, as in Step 16. Then open the Journal (J), page "Echo", and choose "The folded wings" under "Your sword".

- [ ] The sword changes in your hand at once. The owl's good eye glows, and with the later swords the cracked one does too.
- [ ] Its aura is pale teal instead of red, and turns and grows with your level like the red one. Once your blade has awakened, a golden strand turns the other way through it.
- [ ] Every attack works as before, with trails in its own colour: the three swings, the charged one, and the dive.
- [ ] Take the pick out (2): the sword lies flat on your back. It doesn't cut into you, and it doesn't get in Echo's way.
- [ ] Choose your own blade again: it is as it was. Your choice is still there after you leave and rejoin.
- [ ] A friend sees the sword you chose.
- [ ] If you wear it when you reach level 10, your own blade comes back to your hand to awaken. After that you can choose again.

## Step 18: the new menus, part one

Your pick, "the mix, with more light": menus are dark smoke inside one glowing line, and only the things you press are stone. This part is the screen while you play, and the Journal. Step 19 has the rest.

**To import:** nothing more. The one picture with every frame, stone and icon, `UiSheet.png`, is uploaded, and its number is in `src/shared/Config/UiArt.luau`.

If you see plain dark boxes with no icons, the picture may still be waiting for Roblox's check, which can take a few minutes. Stop, wait a little, and press Play again.

**While you play**

- [ ] Top left: your level in a stone, your health in red and your XP in teal. After a hit, what you lost stays a moment longer in the bar.
- [ ] Top right: what comes next, on smoke. With the Guardian, his seven parts are listed under it, and the mended ones are lit.
- [ ] Bottom right: your blade, your pick, the scanner and the Journal, each with its key. The one in your hand is lit.
- [ ] The list of everything you own is gone from the screen. When you get something, a line shows what, how much, and how many you have now. The same thing twice in a row adds up in one line.
- [ ] Beside a vein, a machine or a person: the key on a small stone, and what it does. Hold the key and light rises in the stone.
- [ ] In a scene or a menu, all of it steps aside, and comes back afterwards.
- [ ] Roblox's own list of players no longer covers the top right corner. You still find it in the menu behind the Roblox button.

**The Guardian's repairs**

- [ ] His legs now need 2 Mechanical Actuators and his arms 2 Conductive Wiring, beside the Ancient Alloy, instead of plain iron and copper. Both are made at the Forge, and until now nothing needed them.

**The Journal (J)**

- [ ] Four pages: Satchel, Discoveries, Echo and Guide. Satchel has everything you own, what it is, and what it's good for.
- [ ] Discoveries: what you found, where, and how many are left. A new find shows on a card on smoke, not in a box.
- [ ] Echo: titles, swords, what Echo gives you, and the old writing. Everything from Steps 16 and 17 still works here.
- [ ] The notice board in the Camp opens the Guide page.
- [ ] It closes with the cross, with J, and with a click beside it.

**On a gamepad**

- [ ] The keys on the stones change to buttons as soon as you touch the gamepad, and back again.
- [ ] D-pad up opens the Journal. L1 and R1 change the page, the stick moves through the list, and B closes it.

**On a phone** (in Studio: **Test**, then **Device**, and choose a phone)

- [ ] Your five buttons sit round the jump button, and one thumb reaches them all. None lies over another.
- [ ] The button for the thing you stand by is low in the middle. Press and hold it to mine.
- [ ] The Journal fills the screen, the letters are easy to read, and the lists follow your finger.

## Step 19: the new menus, part two

Everything that was left: the Forge, talking, health bars, names, cards and scenes. There is nothing to import, because it all uses the picture from Step 18.

**The Forge**

- [ ] Walk up to the Restorer's Forge and open it. On the left is everything it makes, and beside each thing whether it is ready, or what is in the way.
- [ ] On the right is what it needs out of what you have, what it is, and what it's good for. Too little of something is red.
- [ ] "Make it" makes one and stays open, so you can make the next. Walk away and it closes.
- [ ] The blade is there too. Once it is reforged, the list says "Yours".

**Talking**

- [ ] Talk to the Tinker: the name is on a small stone, and the words lie on smoke that rises from the bottom. You can see both of you.
- [ ] Every question has a number. Press the number, or click it. Questions you have asked are greyed.
- [ ] A click shows the whole line at once. "Leave" at the top right ends the talk.
- [ ] With many questions they stand in two columns, and none is cut off.

**Names and health bars**

- [ ] Walk into another area: its name shows for a few seconds over a line of light, and fades.
- [ ] Machines carry their level on a small stone with their name beside it. The name is green when they are easy for you and red when they are hard. Once hurt, a thin health bar shows under it.
- [ ] The names of places in the valley, and the words on the signposts, have the new letters.
- [ ] Scan (Q): what you found shows on the left under your health, not in boxes at the bottom.
- [ ] The Lion and the Warden: the bar low on the screen lies on smoke, and doesn't touch the stones in the corner.

**Cards and scenes**

- [ ] Old writing with Echo beside you: the card is smoke inside a line of light, and "Go on" is on its last line.
- [ ] "Remember" at the Restorer's Lodge is a menu like the Forge. "Live it again" plays the scene.
- [ ] The crystal in the sanctuary: the five signs are on stones, and a stone lights up in its colour when it sounds. The notes you have right are small diamonds.
- [ ] When a machine wakes, what you were given is said in large letters instead of on a paper card.

**On a phone**

- [ ] A boss's bar is at the top, beside your own health, because your thumbs are at the bottom.
- [ ] Talk to the Tinker, open the Forge, and read a card: nothing is cut off, and it is easy to read.

## Step 20: the expedition board

Three new jobs every day, for as long as you play. They change at midnight UTC, and everybody has the same three. This raises the save to version 6; your own save is carried over.

**To import (the four lost pieces; without them they are plain blocks):**

1. Import `~/Documents/Expedition/Expedition.fbx` to **ReplicatedStorage**.Art, next to `Echo`, and make sure the folder is called `Expedition`. The pieces stand side by side there.
2. Run this once in the command bar:

```lua
for _, p in game.ReplicatedStorage.Art.Expedition:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

Two things under **Attributes** of the Workspace help while testing (only there in Studio, once the game runs):

- `TestExpeditionDay`: put in 1 for tomorrow's jobs, 2 for the day after, and so on.
- `TestExpeditionsDone`: tick it, and every job you took is done, so you can go and be paid.

**The board**

- [ ] (The board is gone: since Step 22 the Salvager hands out the jobs.) The board in the middle of the square is still the Guide.
- [ ] Read it: three jobs, each in another place, with what each asks and pays. Below them is how many tokens you have.
- [ ] Take a job. It shows in the top right corner, with how far you are and where to go.
- [ ] Finish it and go back: "Take your pay" gives tokens, materials and XP. The job then says "Paid" until tomorrow.

**Salvage Run**

- [ ] The lost pieces are the ones you approved: gear, lens, coil and tablet. They lie half in the ground and glint when you come near. Nobody else sees yours.
- [ ] Scan (Q): they are marked. With Echo beside you, it hoots when one is near.
- [ ] Pick one up: it comes out of the ground, turns once in the light, and counts.
- [ ] None of them lies inside a rock, a wall or a tree, or where you can't reach it.

**Purge the Corruption**

- [ ] Only the right machines in the right place count. Two players who fight the same one both get it.

**Restore the Network**

- [ ] Broken pylons stand in the Grove, the Quarry, by the Guardian's pool and outside the Ruins. Those of your job spark.
- [ ] Mending one takes the materials the job says. With too few it tells you what is missing.
- [ ] A mended pylon shines, and when the next one is mended too, the light runs across between them. It stays until there are other jobs.
- [ ] No pylon stands in a path, in the water, or inside something else.

**And after that**

- [ ] Leave and come back: your jobs, what you found, and your tokens are still there.
- [ ] Take a job, then set `TestExpeditionDay` one higher: you can still finish it. One more day, and it is gone.
- [ ] On a phone: the menu, its button and the lines in the corner are easy to read.

## Step 21: the Guardian's daily gift

You need a save in which the Guardian is awake. `TestExpeditionDay` (Workspace, under **Attributes**, once the game runs) turns the days here too: one higher, and the next gift waits.

**To import (the two hands; without them it is a plain stone bowl):**

1. Import `~/Documents/GuardianBowl/GuardianBowl.fbx` to **ServerStorage**.Art, next to `Guardian`, and make sure the folder is called `GuardianBowl`.
2. Run this once in the command bar:

```lua
for _, p in game.ServerStorage.Art.GuardianBowl:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Hull end end
```

**That one waits**

- [ ] A few seconds after you arrive, a line says that a light is falling from his Core.
- [ ] Grains of light fall from his Core into the two stone hands on the front deck, right below it. Can you see them from the bridge? And from the Camp?
- [ ] The hands shine, stand clear of his feet and the repair posts, and are open towards you, with the fingers on his side.

**Taking it**

- [ ] At the bowl, press "Accept". He bends his head to look at you, his Core brightens, and one drop of light falls all the way down into the bowl.
- [ ] What was in it rises out of the bowl with its number and comes to you. After the scene, the same shows low in the middle of the screen.
- [ ] His head goes back up slowly, and stands exactly as before.
- [ ] Skip works at any moment, and you still get the gift.
- [ ] Is it too long for something you do every day? It takes about seven seconds.

**The days**

- [ ] After it, the light stops falling, the bowl goes dark, and there is no second gift that day.
- [ ] Set `TestExpeditionDay` to 1, 2, 3 and so on: other things each time, and other words. Every seventh gift also holds an Ancient Alloy.
- [ ] Leave and come back: a gift you took stays taken.
- [ ] With an Iron storage that is full you still get the rest; only if nothing at all fits does the gift wait.

**And also**

- [ ] The sign over the Basin, and the words when you walk in, now say that the Guardian is awake.
- [ ] Scan (Q) by the bowl: it says what it is.

## Step 22: the Salvager

He hands out the expeditions now, under his upturned boat in the Camp. The boat lies where the Expedition Hall stood, and the board beside its door is gone. Everything about the jobs themselves is as it was.

1. Import `Documents/Salvager/Salvager.fbx` with the 3D Importer (Scale Unit: Stud) and put the folder into `ServerStorage.Art`. It must be called exactly `Salvager`. If the importer says "429", wait a minute and import again.
2. Run this once in the command bar:

```lua
for _, p in game.ServerStorage.Art.Salvager:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

Until it is imported, a boat and a man of plain blocks stand there, and everything works with them too.

**The boat**

- [ ] It lies on the left of the way north, open to the square, with nothing standing in it or in front of it. The road out to the Guardian is free.
- [ ] You can't walk through the crates, the counter or the back wall, you can walk in beside the counter, and you don't get stuck. (All of it is unseen blocks, so tell me where you bump into nothing, or walk through something.)
- [ ] In the evening the porthole and the lamps light up, and he can be seen at any time of the day.

**The Salvager**

- [ ] Walk up: he waves his brass arm and calls something out, which stands over his head for a few seconds. His head follows you.
- [ ] Head and arm move without gaps at the neck and the elbow.
- [ ] **Jobs** (E) opens the same menu as before. It stands over his counter and doesn't cover his face, on a phone either. There is no Talk: he only has work for you.
- [ ] On the board behind him hangs one paper for each job of the day. It is gone once that job is paid, and there are three again the next day (`TestExpeditionDay`).
- [ ] Take a job and close the menu: he has a word about it. Come back when it is done and take your pay: he rings his bell.
- [ ] In a save where the Groundskeeper still sleeps there are no jobs, and he says why.

## Step 23: the Buried Foundry, first floor to play

A dungeon under the valley. A floor is three rooms full of machines and then a boss, every floor is harder than the last, and there is no end to them. This step has no new art: the rooms are plain stone and the machines are the ones we have, made bigger, stronger and more. It is here to find out whether the fighting is fun. **Nothing to import.**

(Since Step 35 the only way down is the stone in the Camp, and all you need is the Restorer's Blade.) Three switches sit on Workspace, under **Attributes**, once the game runs:

- `TestDungeon`: tick it to go straight in, whatever you have beaten and wherever you are. It unticks itself.
- `TestDungeonRoom`: the room that run starts in. 4 is the first boss, 5 is the second floor, 8 is the second boss.
- `TestDungeonEasy`: tick it first, and everything in there has a tenth of its health.

**The way down**

- [ ] "Go down" (E) shows at the stone in the Camp. The screen goes black, and you stand in a short passage that looks into the first room.

**A room**

- [ ] It is dark and warm, lit by the molten metal along the walls, and light enough to fight in.
- [ ] The gate falls shut behind you. Embers rise where each machine is about to come out, so none of them surprises you.
- [ ] The line at the top says the floor, the room, how many machines are left, and your time.
- [ ] They find their way to you from everywhere, and none gets stuck or comes out inside a wall.
- [ ] When the last one falls, the gate ahead lifts and a little of your health comes back. None comes back while you fight.

**The bosses**

- [ ] Room 4 is the Scrap King: a huge Scavenger that charges and slams, and calls small ones twice.
- [ ] Room 8 is the Two Sentinels, who fight together. Both share one bar, low on the screen.
- [ ] After a boss a light stands in the middle. "Go back up" ends the run. The open gate leads down a slope to the next floor.

**The end of a run**

- [ ] If you fall, you wake in front of the stone in the Camp, and you see how far you came and whether it is your best.
- [ ] The prompt at the stone shows your best run. It is still there after you leave and come back.
- [ ] Afterwards the valley's own light and music are back.

**What I would like to know**

- [ ] Is it fun? Is one floor too easy, right, or too hard at your level? Which room or boss was the worst?
- [ ] Is a floor too long or too short? (Playing it with the switches off, look at the time on the result.)

## Step 24: the Salvager's weekly goods

Something to do with all the material a finished player carries around. Every week he has five colours for your blade: one cheap, three that take most of a full storage, and one that also takes things you have to make first. Everybody sees the same five, and on Monday (midnight UTC) come five others. There are fifteen, so after three weeks they come round again. **Nothing to import.**

`TestExpeditionDay` (Workspace, under **Attributes**) turns the weeks too: put 7 more on it, and he has next week's goods.

**Buying**

- [ ] His menu has two pages now: Jobs and Goods.
- [ ] Goods shows five colours, each with a small stone in its colour, and a line says when the next ones come.
- [ ] Choose one: on the right your own sword turns slowly in that colour. Is it easy to see, and all of it in the picture?
- [ ] The price shows how much of each you have. What you have too little of is red, and then you can't buy it.
- [ ] "Buy it" takes the material. The blade in your hand changes at once, the bell rings, and he has a word about it.

**Wearing**

- [ ] The Journal has a page called Looks, with your titles, your swords and your colours. (Titles and swords stood on Echo's page before.)
- [ ] Change the colour there, on both of your swords. "Its own colour" brings back the red.
- [ ] Swing, charge and dive: everything the sword leaves in the air has its colour. So do the seams, the gems and the light it throws.
- [ ] Leave and come back: your colours and your choice are still there. Another player sees your colour too.

**What I would like to know**

- [ ] Which colours do you like, and which should go or change?
- [ ] Are the prices right? They should be something to save up for, not something to grind.

## Step 25: wider rooms, and a place for every floor

The dungeon has a place for every floor now: the Buried Foundry, the Drowned Halls and the Unfinished Giants. The rooms are much wider, and the middle is kept free for you and them. The walls are plain stone until you import the pieces of Step 27b.

The switches from Step 23 work as before: `TestDungeonRoom` 4 is the first boss, 5 the Drowned Halls, 9 the Unfinished Giants.

**The rooms**

- [ ] No gaps in the walls, the floor, the roof or at the doors, and nothing flickers or floats.
- [ ] You have room: walk, dash and jump right across the floor without bumping into anything. So has the Scrap King when he charges and slams.
- [ ] The stairs down to the next floor: no bumps, no hole in the walls.
- [ ] Are the rooms too large now, or right?

**The floors**

- [ ] The name of each floor shows as you come into it, and the light goes over into the new one.
- [ ] Every floor has music of its own, and so has its boss.

**The sounds.** I chose them by their descriptions and could not listen to them, so your ears decide.

- [ ] The gate falling and lifting, the hiss before a machine comes out, the last one down, the boss coming, the boss beaten.
- [ ] Between fights you hear the place itself: burners and hammers in the Foundry, drips and wind in the Drowned Halls, a hollow wind around the Giants.
- [ ] Is anything too loud, too quiet, or wrong for what it is? Its name in the list above is enough.
- [ ] The music, for each floor: does it fit? The third floor's boss already has the music I would give the swordswoman, a fast violin by Vivaldi. `TestDungeonRoom` 12 takes you there.

## Step 26: blessings and twists

No run is like the last one now. After every room you choose one of three blessings, and a boss you have beaten before comes back changed. Nothing to import.

**For trying things out** (Workspace attributes, as in Step 23):

- `TestDungeonTwist`: write the name of a twist in it, and every boss has that one: `Burning`, `Plated`, `Hasty`, `Doubled`, `Mending`, `Quaking`, `Loud` or `Bursting`. Empty it for the usual way.
- `InfiniteHealth` helps when you only want to look at them.

**Choosing a blessing**

- [ ] After a room, three stones of light rise out of the floor, each with its name and what it does. You can read them all from the middle of the room.
- [ ] You take one, and the other two are gone. It stands in small letters under the line at the top, and a second one of the same kind counts up (Ember II).
- [ ] You can walk on without taking any. The stones go out as the next gate falls.
- [ ] After a boss the light that leads up and the three stones don't get in each other's way.
- [ ] When you come back up, all of them are gone, and the next run begins without any.

**What they do**

- [ ] Wave: the third blow of a combo sends a bow of light across the room.
- [ ] Ember: what you strike burns for three seconds.
- [ ] Leap: a jagged light goes on to another machine close by.
- [ ] Burst: a machine that falls hurts the ones around it. In a crowd it runs along.
- [ ] Heavy Hand: a charged blow throws small ones back.
- [ ] Quick Feet: you can dash again much sooner.
- [ ] Not Yet: the blow that would fell you doesn't, once.
- [ ] Does any of them feel useless? Does any make it too easy?

**The twists**

- [ ] The first time you meet a boss it is as it always was. Once you have beaten it, its name has a twist in it.
- [ ] Burning: where it charged or landed the floor burns for five seconds, and you see where it is safe.
- [ ] Plated: a brass shell closes over it. Blows hardly hurt it until a charged one breaks the shell.
- [ ] Doubled: the small one is a nuisance, and no second boss.
- [ ] Mending: its bar climbs again if you stay away for seven seconds.
- [ ] Quaking: stones run out from where it lands. You can jump over them or dash through them.
- [ ] Bursting: what it called bursts a moment after it falls, and the circle shows how far.
- [ ] Is one of them unfair, or not worth having?

## Step 27: the swordswoman of the third floor

The third floor has a boss of its own: the Unfinished Daughter. This step is her fight, and her body.

Import first: open `~/Documents/Swordswoman/Swordswoman.fbx` in the 3D Importer (Scale Unit = Stud, the same settings as WardenReach). This one goes in **ReplicatedStorage > Art** (not ServerStorage), because each screen draws her. Make sure it is named `Swordswoman`. If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. Without it she is a plain figure of blocks. If a piece is missing, the Output window says which one.

- [ ] Her left half is rough stone with chisel marks, her right half is finished, and her coat closes at the front.
- [ ] No gaps at her elbows, knees, hips or neck, and no knee comes through her coat, while she fights.
- [ ] The light on the edge of her sword lies on the blade and not beside it.

**To go straight to her**: set the Workspace attribute `TestDungeonRoom` to 12, then tick `TestDungeon`. `TestDungeonEasy` gives her a tenth of her health, `InfiniteHealth` lets you watch all of it.

**How she moves**

- [ ] She stands with her head bowed when the gate falls, looks up, says one line, and begins. She never stands still after that. The line is another one if you have fallen to her before, and another again once you have beaten her.
- [ ] Her feet step when she walks, forwards and sideways, and nothing about her floats.
- [ ] Her hair and her coat, in front too, trail after her and swing on when she stops. In a blow they fly.
- [ ] Every blow has her sword arm out straight.
- [ ] One cut flows into the next: her body goes first, the sword last, and what is left of a cut carries her on into the next one.
- [ ] Nothing jumps from one place to another, or jerks, between two of her moves.

**Her attacks.** A glint at the point of her sword comes a quarter of a second before each blow: that is when to dash.

- [ ] Two cuts and a turn on her heel. The turn comes later than you expect.
- [ ] One cut that she holds back, low on her left. If you dash at once, it catches you.
- [ ] From far away: a lunge straight through where you stand. One step to the side is enough.
- [ ] She leaps out of reach. Cracks run through the floor under her and follow you, and once they burn bright they stay where they are: get off them.
- [ ] Stand too close, and she springs back and comes straight at you again.
- [ ] Below about 70% of her health: the dance. She rises, holds her sword up, and comes at you in three storms of cuts with a breath between them. After it she is open for longer than at any other time.
- [ ] What you see is what hits you: no blow lands while the sword is somewhere else.
- [ ] Every blow of hers that lands gives her a little of her health back, and you see thin threads of light run from you to her.

**What her blows leave in the air**

- [ ] The edge of her sword lights up as she winds up, and gold comes off it as she strikes.
- [ ] A cut leaves a crescent of light where the point of the sword went. The one she holds back gathers light first, and its crescent is the largest.
- [ ] The lunge: a line of light along her whole way, chips of the floor on both sides, and her likeness here and there on it.
- [ ] The leap: the cracks burn white as she lands, and slabs of stone break out of the floor and sink back.
- [ ] The dance: crescents on every side of her.
- [ ] You can still see her and her sword through all of it, and it runs smoothly, on a phone too (a phone gets less of it).

**Her end**

- [ ] She says two words, lowers her sword, grows still and turns back to stone. She stays standing there until you leave the room.

**Tell me**

- [ ] Too hard, too easy, or right for the end of a run? Which attack feels unfair?
- [ ] Is the dance clear enough that you know what to do the second time?
- [ ] The music there is Vivaldi's Winter for now. There are three others to choose from, one with a woman's voice.

## Step 27b: the Buried Foundry's rooms

The dungeon gets its walls, floors, gates and stairs, and the first floor its moulds, its furnace, its crane and the glowing metal.

**Import first**, both into **ServerStorage > Art**, with the 3D Importer (Scale Unit = Stud):

1. `~/Documents/DungeonKit/DungeonKit.fbx`, named `DungeonKit`: what all the floors are made of.
2. `~/Documents/FoundryKit/FoundryKit.fbx`, named `FoundryKit`: what stands in the first floor.
3. Then run this once in the command bar, and save:

```lua
for _, k in { "DungeonKit", "FoundryKit" } do for _, p in game.ServerStorage.Art[k]:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end end
```

If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. There is no harm in a kit coming in turned half round: the game sees it and turns it back.

The switches from Step 23 work as before. `TestDungeon` starts in the first room, and `TestDungeonRoom` 4 is the Scrap King's.

**The rooms**

- [ ] No gaps, nothing flickers, and nothing floats or stands inside something else. Look at the upper corners of a room too.
- [ ] The gate drops behind you and lifts ahead of you, and disappears in the wall over the door. The stone over the door is dark while it is shut and turns teal when the way is open.
- [ ] The metal runs down out of the wall and along both sides, and glows. The two grates lead over it to a door in a side wall.
- [ ] The crane goes to and fro over your head, and what it carries swings with it. It doesn't run through the hooks.
- [ ] The Scrap King's room has the furnace across from you, and the way out is always on one side.
- [ ] You and he have the whole middle of the room. You can't get stuck behind a mould.
- [ ] The way from room to room, and the stairs down to the next floor: no hole in the walls or the roof, and you walk down without bumps.
- [ ] Is it bright enough to fight, and does it still feel like a foundry under the ground? Too dark, too orange or too grey, all of that is quickly changed.

**The other floors** (`TestDungeonRoom` 5 and 9) have the same walls for now, without the foundry's things. Their own pieces come later.

**On a phone**: does the first floor still run smoothly?

## Step 28: armour from the bosses

Every boss you beat in the dungeon leaves one thing now, with the chances you fixed. There are twelve sets of four pieces, and every set is of one rarity. Any boss can leave a piece of any set, one at a time, and you can wear them mixed.

| Rarity | From the first day | Later, one each Monday |
|---|---|---|
| Common | Scrap King, Ashwalker | |
| Uncommon | Two Sentinels, Tidebound | Lanternkeeper (first) |
| Rare | Bloomwarden | Gearwright (second) |
| Epic | Stormcaller | Frostbound (third) |
| Legendary | Unfinished Daughter | Sunforged (fourth) |
| Restorer | What the Restorers wore | |

**Import first**, all three into **ReplicatedStorage > Art**, with the 3D Importer (Scale Unit = Stud, and no "Import as Single Mesh"):

1. `~/Documents/Armour/Armour.fbx`, named `Armour`: Scrap King, Two Sentinels, Unfinished Daughter, and what the Restorers wore.
2. `~/Documents/ArmourFirstDay/ArmourFirstDay.fbx`, named `ArmourFirstDay`: Ashwalker, Tidebound, Bloomwarden, Stormcaller.
3. `~/Documents/ArmourMondays/ArmourMondays.fbx`, named `ArmourMondays`: Lanternkeeper, Gearwright, Frostbound, Sunforged.
4. Then run this once in the command bar, and save:

```lua
for _, k in { "Armour", "ArmourFirstDay", "ArmourMondays" } do for _, p in game.ReplicatedStorage.Art[k]:GetDescendants() do if p:IsA("MeshPart") then p.Anchored = true p.CanCollide = false p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end end
```

If Studio says "429" or "RESOURCE_EXHAUSTED", wait a minute and import again. A set that isn't imported is a plain stand-in of blocks.

**For trying things out** (Workspace attributes, as in Step 23):

- `TestArmour`: write a rarity in it (`Common`, `Uncommon`, `Rare`, `Epic`, `Legendary` or `Restorer`), and every boss leaves a piece of that one. Empty it for the real chances.
- `TestArmourAll`: tick it to be given all 48 pieces.
- `TestArmourSets`: how many of the four Monday sets are open, 0 to 4. The Mondays start counting when the game is released: I set the date then.
- `TestDungeonRoom` 4, 8 and 12 are the three bosses, and `TestDungeonEasy` makes them quick.

**After a boss**

- [ ] A moment after it falls, the piece rises out of the floor between you and it, in the light of its rarity. It turns there, and then it comes to you.
- [ ] Its name shows at the top with the rarity over it in the same colour, and under it how much of its set you have.
- [ ] The first piece for a place (head, body, arms, legs) is on you at once. Later ones wait in the Journal.
- [ ] A piece you have already falls apart, and you get resources for it. A Legendary or Restorer piece is always one you are missing, until you have them all.
- [ ] Sometimes there is no piece, only resources.
- [ ] When you come back up, the result names the new pieces you found.

**On you**

- [ ] It fits your figure, moves with your arms and legs, and stays on when you walk, dash, fight and come back after a fall.
- [ ] Pieces of different sets go together, without gaps between them. The shoulders belong to the arms.
- [ ] The Restorers' mantle and the Daughter's coat are stiff. Run, jump and dash in them: tell me if the legs come through so much that it bothers you.
- [ ] Bend and run: nothing of your own arms, legs or body sticks out of a finished piece, and all of it is back when you take the piece off.
- [ ] A helmet hides your hair and hat, and they come back when you take it off. The Daughter's Circlet and the Gearwright's Eyeglass leave your hair as it is.
- [ ] Your sword and pick still hang on your back without cutting through the armour.

**In the Journal**

- [ ] The tab Armour is there once you have been in the dungeon.
- [ ] Its first line, What the bosses leave, shows the chances for each floor, this week's set (it comes twice as often as another of its rarity), and how many bosses you have beaten since your last Legendary piece.
- [ ] The sets you have something of come first, the rarest on top, with what is still missing. The others wait below.
- [ ] Choose a piece, or a whole set: you see yourself wearing it, turning slowly, also when you haven't found it yet. Wear it and Take it off do what they say.
- [ ] `TestExpeditionDay` 7 is a week later: another set is this week's.
- [ ] It is easy to read on a phone, too.

**Tell me**

- [ ] The names and the lines about the pieces are mine, and so is which set has which rarity. What would you change?
- [ ] Is the moment when a piece comes up big enough for a Legendary one?

## Step 29: the boards, and the quick way down

A stone stands in the Camp now, behind you to the right as you arrive. It shows the ten best runs of the week and takes you straight down. It is made of plain parts for now. Nothing to import.

**In Studio.** The board needs Studio to be allowed to save: Game Settings, Security, "Enable Studio Access to API Services". Studio has a board of its own, so nothing you try gets onto the real one.

- [ ] The stone doesn't stand in anybody's way, and nothing of the Camp runs into it.
- [ ] When you go in by the stone you come back up at the stone, also after a fall.
- [ ] A run that begins in room 1 is on the stone a few seconds after its first boss, or when it ends. (`TestDungeonRoom` has to be 1 for that.)
- [ ] A longer run is higher, and between two of the same length the faster one. A worse run changes nothing.
- [ ] Your own line is teal. You can read it all from where the board catches your eye.

**The best of all time, and your friends.** Roblox makes these two boards itself. They only work in the published game, and you have to switch them on once:

1. Publish the game and clear at least one room in it, so that the store exists.
2. Open the [Creator Hub](https://create.roblox.com/dashboard/creations) and choose the game.
3. Register the ordered data store `DungeonRooms` for the leaderboard, and switch the leaderboard on. ([Roblox's guide](https://create.roblox.com/docs/players/leaderboards))
4. In the game, press T at the stone ("All runs"). Roblox's list of players opens with those boards in it, and closes when you walk away.

## Step 30: the Scrap King himself

The first floor's boss has a body of his own now: a king without legs who pulls himself along on two huge fists. He drags a robe of scrap behind him, and small Scavengers sleep in it.

Import first: open `~/Documents/ScrapKing/ScrapKing.fbx` in the 3D Importer (Scale Unit = Stud, the same settings as the swordswoman). It goes in **ReplicatedStorage > Art** and has to be named `ScrapKing`. Without it he is a figure of rusty blocks that moves in the same way. If a piece is missing, the Output window says which one.

**To go straight to him**: set the Workspace attribute `TestDungeonRoom` to 4, then tick `TestDungeon`. `InfiniteHealth` lets you watch all of it.

**How he moves**

- [ ] He lies slumped over his fists when the gate falls. Then his head comes up, the furnace in his chest lights, and he roars.
- [ ] He walks on his fists, one after the other, and a fist that is on the floor stays where it is until he lifts it.
- [ ] The robe drags along behind him, swings out when he turns, and never folds up under him.
- [ ] No gaps at his shoulders, elbows, wrists, waist or neck, and none between the pieces of the robe.
- [ ] You can't walk through him, and he never throws you about by standing there.

**His attacks.** The furnace burns brighter before each blow. Where something will come down, an orange mark shows it.

- [ ] One fist low over the floor from one side to the other, then the other fist back. Jump over it, dash through it, or be behind him.
- [ ] Both fists up over his head, and down in front of him.
- [ ] From far away he digs his fists in, throws himself flat and slides at you with sparks under him. One step to the side is enough. Below about 65% of his health he turns round and slides back at once.
- [ ] He throws himself off the floor on his arms and comes down on you with everything he has.
- [ ] Below about half: fist, fist, fist, fist, and then both. After that he is open for longer than at any other time.
- [ ] At 70% and at 35% he beats on the floor. Sleepers climb out of his robe, are missing from it afterwards, and four small Scavengers come up around him.
- [ ] What you see is what hits you: no blow lands while the fist is somewhere else.

**His end**

- [ ] He rears up once more, sinks down over his fists and goes dark. He lies there until you leave the room.

**Tell me**

- Is he too slow, too quick, or right? He should be heavy, but never boring.
- Does he hit too hard for the first boss of a run?

## Step 31: the Two Sentinels

The second floor's boss is a pair now: a tall one with a glaive and a broad one with a shield. They fight together, and each of them has bones, feet and attacks of its own.

Import first: open `~/Documents/TwoSentinels/TwoSentinels.fbx` in the 3D Importer (Scale Unit = Stud, the same settings as the Scrap King). It goes in **ReplicatedStorage > Art** and has to be named `TwoSentinels`; both of them are in that one file. Without it they are figures of pale blocks that move in the same way.

**To go straight to them**: set the Workspace attribute `TestDungeonRoom` to 8, then tick `TestDungeon`. `InfiniteHealth` lets you watch all of it.

**How they move**

- [ ] They stand there as statues, then their heads come up.
- [ ] A foot that is on the floor stays where it is until it is lifted. No sliding, forwards, sideways or backwards.
- [ ] They come at you from two sides and don't walk through each other.
- [ ] Only one of them attacks at a time. While it does, the other one goes round you and waits.

**The glaive**

- [ ] All the way across you, back again, and then a thrust straight ahead. Its arm is straight as the blade goes past. The sweeps can be jumped, the thrust can't: step to the side.
- [ ] From further off, one long lunge.
- [ ] It leaps and comes down on the orange mark blade first.
- [ ] Below about 60% it spins twice with the glaive at the end of its arm. Jump, or be far enough away.

**The shield**

- [ ] A blow with the back of its arm across you, then the shield straight into you.
- [ ] From far away it runs at you behind the shield with sparks under it. The one with the glaive may leap at you right after that.
- [ ] It lifts the shield over its head and drives the rim into the floor.
- [ ] Hit it from the front while it waits: the shield rings, teal sparks fly and it takes only about a third. From the side or from behind it takes all of it.
- [ ] A charged blow knocks the shield aside for three seconds. Then it takes all of it from the front too.

**Their end**

- [ ] The first one goes down behind its weapon and goes dark. From then on the other one is a little quicker.
- [ ] The armour and the way on come only after both are down.

**Tell me**

- Is it clear which of the two attacks next?
- Is it fun to get round the shield, or a nuisance?

## Step 32: the Drowned Halls

The second floor is no longer bare stone. A river runs along both sides of every room, and the stone masons who made the giants stand in it and still work.

**Import first**: `~/Documents/HallsKit/HallsKit.fbx` into **ServerStorage > Art**, with the 3D Importer (Scale Unit = Stud), named `HallsKit`. Then run this once in the command bar, and save:

```lua
for _, p in game.ServerStorage.Art.HallsKit:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

It needs the `DungeonKit` from Step 27b too: that is what the walls and floors are made of.

**To go straight there**: `TestDungeonRoom` 5 is the first of its rooms, 8 the Two Sentinels.

**The rooms**

- [ ] The dry floor in the middle is empty and as wide as in the Foundry. Dark water lies at both sides, behind a low edge of stone.
- [ ] You can step into the water and out again anywhere. Where the way out is at a side, a bridge leads over it.
- [ ] Every room has a fallen giant's face on one side, and a hand under a falling stream on the other.
- [ ] No gaps under the walls, at the bridge or in the roof, and nothing flickers or floats.
- [ ] Nobody can stand on the face, the hand or the masons.

**The water and the light**

- [ ] The streams come out of their openings and end in the river, not beside it.
- [ ] Pale light comes down in one place where the roof is broken. It is soft at its edges.
- [ ] The lamps give teal light on the walls near them.
- [ ] In the boss's room the great face weeps. The water runs down its cheeks and falls into the trough.

**Tell me**

- Is it bright enough to fight in?
- Is the falling water too loud next to the music?

## Step 33: two gates, a second mending, and double pay

After the first and the second room of every floor there are two gates now, and you choose. Nothing to import.

**For trying things out** (Workspace attributes, as in Step 23):

- `TestDungeonGate`: write `Machines`, `Swarm`, `Champion` or `Quiet` in it, and that is what waits behind the gate straight ahead. Empty it for the usual way.
- `TestDungeonRoom` still says which room you start in, and `TestDungeonEasy` makes everything fall quickly.

**Two gates**

- [ ] Once a room is cleared, its name stands over each of the two gates in its own colour, with what waits there and what it gives. You can read both from the middle of the room.
- [ ] Hold E at one of them and it lifts. The other stays shut for good, and the writing over both is gone.
- [ ] The game doesn't stutter at that moment (the next room is built just then).
- [ ] The third room of a floor and the boss's room have one gate, as before.
- [ ] No gate stands behind a pillar, a hand or a mould, on any of the floors.

**What waits behind them**

- [ ] Machines: the room as you know it, and one blessing.
- [ ] A Swarm: three waves of small ones, a great many. Afterwards half of what you lost comes back, and you choose one blessing.
- [ ] A Champion: one large machine with a name, a bar, the boss's music and always a twist. There are two of them, the Counter (a Sentinel) and the Hoarder (a Scavenger). You choose a blessing twice, one after the other.
- [ ] A Quiet Room: nothing comes. After a moment most of your health is back and you find resources. No blessing, and the clock at the top stands still. There is one on a floor at most.
- [ ] Is one of the four always the best choice, or never worth it?
- [ ] Is a champion too strong for the first floor, or over too quickly?

**A second mending**

- [ ] The Salvager's page "Goods" has "A second mending" at the bottom, once you have been down in the dungeon. You can have three.
- [ ] In a run it stands in small letters under the line at the top.
- [ ] The blow that would fell you gets you up again with 50% health instead, once in a run. "Not Yet" is used up before it.
- [ ] If you are never felled, you keep it for the next run.

**Double pay**

- [ ] The first time you go down on a day (days change at 00:00 UTC, like the expeditions), the prompt says that it pays double, and so does a line as you arrive.
- [ ] On such a run every machine gives twice the experience, and the resources of bosses and quiet rooms are twice as many. Armour comes no more often than otherwise.
- [ ] It is used up once you have beaten the first boss. If you fall before that, the next run still pays double.

## Step 34: going down with friends

Up to four can go down into the dungeon together. Nothing to import. In Studio you can play both sides yourself:

1. In the dropdown of testing modes at the top, choose **Server & Clients**, with 2 clients.
2. Press Play (F7). Three windows open: one is the server, the other two are the players.
3. The two players are new and have no blade yet. In the server's window, click Workspace and tick `TestDungeonOpen`: while it is ticked, the stone in the Camp lets anybody go down.
4. To stop, press End Session in any of the windows.

`TestDungeon` (in the server's window too) takes everybody who is there straight in, and `TestDungeonRoom`, `TestDungeonGate` and `TestDungeonEasy` work as before.

**At the stone**

- [ ] Alone at the stone you go down at once, as before.
- [ ] With somebody else near who may go down too, the first one to press waits twelve seconds. The prompt counts down, and says how many are coming.
- [ ] The others read who is going down, and their prompt says "Go with" and the name. Once all of them have said yes, you go at once.
- [ ] Whoever waits can press again to go without the others. Whoever walks away stays behind.

**Down there**

- [ ] All of you see the same rooms, machines, clock and gates. The gate falls once everybody is inside; whoever is slow is brought after the others in ten seconds.
- [ ] Each of you chooses blessings of your own, and nobody can take somebody else's.
- [ ] Whoever holds E at a gate chooses it for everybody.
- [ ] Machines and bosses last longer than for one player, but not twice as long for two. They don't strike harder.
- [ ] A boss turns from one of you to the other between two attacks. What it swings hits everybody it reaches.
- [ ] Each of you gets experience for every machine, and a roll of your own for armour.

**When somebody is felled**

- [ ] As long as a friend still stands, they don't leave the run. They lie there in a light, with their name over them, and nothing hurts them.
- [ ] A friend holds E beside them for two and a half seconds, and they are up with less than half of their health.
- [ ] The end of the fight gets them up too.
- [ ] When the last one who stands is felled, the run is over for all of you.
- [ ] One of you can go up by the light after a boss, or leave the game, and the others go on.
- [ ] Does somebody who lies there look right, or strange? (They lie on their back.)

Runs with friends count for your own best, but not for the boards: those are for whoever goes alone.

## Step 35: one way down, and blessings in their colours

Your wishes of 2 January. Nothing to import.

**The way down**

- [ ] The dark doorway in the Gate Lion's hall is gone, and the wall behind it is whole.
- [ ] The stone in the Camp is the only way down. "Go down" (E) shows as soon as you have the Restorer's Blade (the Groundskeeper's gift), whatever your level and whether the Lion is beaten or not.
- [ ] Without the blade there is no "Go down". The last line on the stone says what you need, and from which level it is a fair fight.
- [ ] You come back up at the stone, also after a fall.

**The colours**

- [ ] Each of the three stones after a room has a colour of its own, and so have its name and the light on the floor. The same blessing has the same colour every time.
- [ ] The line at the top shows the ones you have in the same colours.
- [ ] What they do has that colour too: the Wave is blue, Ember orange, Leap yellow, Burst red. Harvest is a green light round you, Clean Step a violet one, and Thorns strike back with purple sparks.
- [ ] You can tell them apart on all three floors.

| Colour | Blessing | Colour | Blessing |
| --- | --- | --- | --- |
| Blue | Wave | Lime | Quick Feet |
| Orange | Ember | Violet | Clean Step |
| Yellow | Leap | Green | Harvest |
| Red | Burst | Grey | Stone Skin |
| White | Sharp Edge | Purple | Thorns |
| Bronze | Heavy Hand | Pink | Not Yet |

**The words**

- [ ] Every blessing says its number, such as "+20% damage" or "-16% damage taken". When you have it already, the stone shows what both together give ("+40% damage").
- [ ] The gates say how much of your lost health comes back, in percent.

## Step 36: the Unfinished Giants

The third floor is the workshop where the last giants were being carved when everything stopped. The swordswoman's own room shows the block she was made from.

**Import first**: `~/Documents/GiantsKit/GiantsKit.fbx` into **ServerStorage > Art**, with the 3D Importer (Scale Unit = Stud), named `GiantsKit`. Then run this once in the command bar, and save:

```lua
for _, p in game.ServerStorage.Art.GiantsKit:GetDescendants() do if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise p.CollisionFidelity = Enum.CollisionFidelity.Box end end
```

**To go straight there**: `TestDungeonRoom` 9 is the first of its rooms, 12 the swordswoman.

**The rooms**

- [ ] The floor in the middle is empty. The knights, the blocks and the scaffolds stand at the sides, behind a track you can walk over.
- [ ] Every corner has something else in it: a finished knight, a great helmet, a hand, a place to work.
- [ ] Nothing floats, flickers or stands in a wall. The scaffolds fit round their knights.
- [ ] The light is cold and blue, and the lanterns are warm.
- [ ] Nobody can climb the knights, the blocks or the scaffolds.

**Her room**

- [ ] The great block stands across from you, with her outline shining in it. You see at once that it is her.
- [ ] She has room to dance, and nothing of the scenery is in her way.

**Tell me**

- Do the three floors feel like three different places?
- Is this one bright enough to see her blade coming?
