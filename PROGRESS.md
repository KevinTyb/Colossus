# Progress

Tracks milestones and hours for Verdant Valley. The hours feed the cut-line check at the end of M4: if M0 to M4 take more than 175 hours, or the main story isn't finished, Echo (M6) moves to the first update.

## Milestones

| Milestone | Planned hours | Actual hours | Status |
| --- | --- | --- | --- |
| M0 Foundations | 10 to 15 | 5 | Code done, art setup pending |
| M1 Prototype: core restoration loop | 15 to 25 | 0 | Code done, playtest pending |
| M2 First awakening slice | 25 to 35 | 0 | Not started |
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
- [ ] Playtest in Studio against the exit criterion (see `docs/M1-Playtest.md`)
