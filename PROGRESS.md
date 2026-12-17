# Progress

Tracks milestones and hours for Verdant Valley. The hours feed the cut-line check at the end of M4: if M0 to M4 take more than 175 hours, or the main story isn't finished, Echo (M6) moves to the first update.

## Milestones

| Milestone | Planned hours | Actual hours | Status |
| --- | --- | --- | --- |
| M0 Foundations | 10 to 15 | 5 | Code done, art setup pending |
| M1 Prototype: core restoration loop | 15 to 25 | 0 | Done (16 Dec 2026) |
| M2 First awakening slice | 25 to 35 | 0 | Done except the timed new-player run (17 Dec 2026) |
| M3 The valley: exploration and combat | 30 to 40 | 0 | Not started |
| M4 The Guardian (cut-line check) | 30 to 40 | 0 | Not started |
| M5 After the awakening | 15 to 20 | 0 | Not started |
| M6 Echo | 12 to 18 | 0 | Not started |
| M7 Release polish | 25 to 35 | 0 | Not started |
| **Total** | **162 to 228** | **?** | |

## M0 Foundations

Tagged `v0.0.1`.

- [x] Studio on Fedora through Vinegar, VS Code, Git and GitHub
- [x] Pinned toolchain in `rokit.toml`: Rojo, StyLua, Selene, Lune, Wally, luau-lsp
- [x] Rojo live sync into Studio, Server, Client and Shared mapping
- [x] Strict Luau in `.luaurc` and every file
- [x] Lune unit tests (Cooldown, 7 tests)
- [x] CI: format, lint, strict type check, tests, Rojo build
- [x] Networking exercise: server-validated RemoteEvents tested with two clients
- [ ] Studio MCP and Blender MCP connected
- [ ] Art bible approved

## M1 Prototype: core restoration loop

Exit: a tester restores the placeholder Groundskeeper in under 15 minutes, and the state survives leaving and rejoining.

- [x] Inventory rules (pure Luau, tested in Lune)
- [x] InventoryService on the server (in PlayerDataService)
- [x] Resource nodes with server-side distance and cooldown checks
- [x] Restoration rules for the four Groundskeeper components (tested)
- [x] RestorationService and visual change per component
- [x] Saving inventory and restoration state per player (ProfileStore)
- [x] Placeholder awakening
- [x] Greybox valley and placeholder Groundskeeper
- [x] Playtest in Studio against the exit criterion (see `docs/M1-Playtest.md`). Passed 16 Dec 2026 after the travel and mining tweaks.

## M2 First awakening slice

Exit: moments 1 and 2 meet their quality bar on desktop and a low-end phone. A new tester reaches the awakening in 10 to 15 minutes without help, and everything survives leaving and rejoining.

- [x] Save schema v2 (XP and one-time flags) with a tested migration from M1 saves
- [x] XP and levels 1 to 10, shown in the HUD
- [x] Crafting rules, recipes for levels 1 to 3 and the Camp workbench
- [x] The Groundskeeper's frame needs a crafted Reinforced Frame (teaches crafting)
- [x] Scanner and the Grove crystal tutorial
- [x] Objective tracker
- [x] Tier II gauntlet granted on awakening (1.5x mining)
- [x] First-sight camera hint
- [x] Personal awakening cinematic (on placeholder models; the art pass replaces them)
- [x] Final art: Groundskeeper (Blender, 7,924 tris, two 1024 texture sets, imported to ServerStorage.Art)
- [x] Final art: Gauntlet I and II (Blender, under 3,000 tris each, one 512 set per tier, ServerStorage.Art.Gauntlet_T1/_T2)
- [x] Final art: dormant Guardian (Blender, 17,944 tris over 17 meshes, two 1024 sets, ServerStorage.Art.Guardian)
- [x] Final art: Forgotten Grove kit (14 props, 7,992 tris, one 1024 set, ServerStorage.Art.GroveKit)
- [x] Final art: Restorer's Camp kit (14 props, 10,128 tris, one 1024 set, ServerStorage.Art.CampKit)
- [x] Playtest polish: Restorer's Guide board, Basin terrain water, Grove variety (24-prop kit with landmark tree), World Gate (sealed) and Tinker's Shop with shopkeeper (ServerStorage.Art.CampExtras; shop function in M7)
- [x] Playtest on desktop and phone: Studio performance check (60 FPS, under 80k triangles in view) and a full run on a Galaxy S25. The HUD now fits phones (scaled panels, folding objective, level bar in the corner).
- [ ] One timed external playtest by a new player (see `docs/M2-Playtest.md`)
