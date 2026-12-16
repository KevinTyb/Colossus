# M1 playtest: restore the Groundskeeper

M1 exit criterion: a tester restores the placeholder Groundskeeper in under 15 minutes, and the state survives leaving and rejoining.

## Setup (once)

1. `rokit install`, then `rojo serve` and connect the Rojo plugin in Studio.
2. For real saving in Studio: **Game Settings → Security → Enable Studio Access to API Services**. Without it, ProfileStore uses an in-memory store and progress lasts only for one play session.
3. The server builds the greybox when the game starts (it removes the template Baseplate and SpawnLocation). Nothing is saved into the place file, so edit mode stays empty.

## The loop

1. Spawn in the Restorer's Camp facing north. The Guardian (about 105 studs tall) is visible about 300 studs away.
2. Follow the west road to the **Forgotten Grove** (about 14 s walking, 9 s sprinting). Hold **Left Shift** to sprint (left stick on a gamepad, the Sprint button on touch screens).
3. Mine (hold E on the deposits):
   - Iron Vein (rust, 3 nodes): 3 Iron each
   - Copper Vein (copper, 2 nodes): 3 Copper each
   - Scrap Pile (dark brass, 3 nodes): 2 Mechanical Scrap each
   - Soft Crystal Cluster (teal glass, hidden behind rocks at the north-west edge): 1 Energy Crystal each
   Each node has a short personal cooldown (1 s, 2 s for crystals).
4. Recover the **Groundskeeper Core** from the broken workbench in the abandoned workshop (north-east edge of the Grove).
5. Repair the four components on the Groundskeeper (prompts appear on each part):
   - Structural Frame: 10 Iron, 5 Mechanical Scrap (side panel; the missing panel and leg plate return)
   - Damaged Actuator: 5 Copper, 5 Iron (arms; they lift)
   - Energy System: 5 Energy Crystals (back housing; the spine lights teal)
   - Central Core: the Groundskeeper Core (belly lantern; it glows)
6. **Awaken** at the head when all four are done. Placeholder awakening: teal pulse, glowing eyes, flower ring, a reward of 10 Iron, 10 Copper and 10 Mechanical Scrap.

The objective panel (top right) shows what each component still needs. The storage panel (top left) shows counts out of the 500 per-stack capacity.

## Checks

| Check | Expected |
| --- | --- |
| Time from spawn to awakening | Under 15 minutes (about 2 to 3 for someone who knows the way) |
| Trip between Camp and the Grove, Quarry or Basin | About 12 to 15 s walking, 8 to 9 s sprinting |
| Leave and rejoin after repairing 2 components | The same 2 stay repaired, inventory unchanged |
| Rejoin after awakening | Eyes glow, flowers present, no Awaken prompt, objective shows "awake" |
| Two players (Test → Clients and Servers, 2 players) | Each sees only their own repairs on the same Groundskeeper |
| Mine the same node repeatedly | Nothing added during its cooldown |
| Pick up the core twice | Second pickup is hidden and refused |
| Install the core, rejoin | Core pickup stays hidden |

## Known placeholder limits

- Arm lift and colour changes are client-side per player; the collision shape stays the dormant one for everyone.
- No scanner, crafting, XP or Tier II gauntlet yet (M2).
- Caverns, Ruins and the research complex are blocked out and sealed.

## Playtest log

- **16 Dec 2026, first run.** Trips between areas took 16 to 24 s at walk speed and felt too long; the whole loop took 2 to 3 minutes. Fixed by packing the areas closer (Grove and Quarry about 35% nearer, spawn 300 studs from the Guardian) and adding sprint at 26.
