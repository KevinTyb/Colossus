# Colossus

![CI](https://github.com/KevinTyb/colossus/actions/workflows/ci.yml/badge.svg)

A Roblox simulation RPG centred around exploration, resource gathering, crafting, combat, and restoring ancient Colossi.

Players explore distinct regions, gather resources, develop their abilities, discover companions, and awaken dormant giants to progress through the world.

## Initial Region — Verdant Valley

The initial release focuses on Verdant Valley, establishing the core gameplay loop and reusable systems that will support future regions and expansions.

## Development Stack

- Luau — game programming language
- Roblox Studio — game engine and world development
- Rojo — filesystem synchronisation
- Rokit — toolchain version management
- StyLua — code formatting
- Selene — static analysis
- Luau Language Server — type checking
- Lune — standalone scripting and testing
- Wally — dependency management
- Git and GitHub — version control

## Architecture

The project follows a server-authoritative client-server architecture.

- `src/server` — authoritative gameplay logic and services
- `src/client` — player input, interfaces, controllers and visual effects
- `src/shared` — shared configuration, types and utilities
- `tests` — automated tests
- `docs` — design and technical documentation

Game code is managed through Git and Rojo. World geometry, terrain and unmanaged assets are developed in Roblox Studio. Until then, the M1 greybox is built from code at server start (`src/server/World`).

### Layout

- `src/shared/Config` — data: items, quest items, Colossi, resource nodes, recipes, levels, gauntlet tiers, scanner, player flags
- `src/shared/Inventory`, `Restoration`, `Gathering`, `Crafting`, `Progression`, `Objectives`, `QuestItems`, `PlayerData` — pure game rules, no Roblox services, tested in Lune
- `src/shared/Net/Remotes.luau` — remote event names and payload types
- `src/server/Services` — PlayerDataService (ProfileStore saves), ResourceNodeService, RestorationService, CraftingService, ProgressionService (XP), ScannerService (reveals hidden deposits), GauntletService (the gauntlet on each hand; `GauntletMesh` uses `ServerStorage.Art.Gauntlet_T1`/`_T2` when the place has them), WorldService
- `src/server/World` — greybox builder, the placeholder Groundskeeper, and `GroundskeeperMesh` / `GuardianMesh`, which use the final art from `ServerStorage.Art.Groundskeeper` / `.Guardian` when the place has it; `Kit` places props from art kits such as `ServerStorage.Art.GroveKit` and `.CampKit`
- `src/client/Controllers` — HUD with the next objective, crafting panel, Restorer's Guide (controls and basics at the Camp notice board), scanner, first-sight camera hint, awakening cinematic, personal Colossus visuals, sprint, ambience
- `vendor` — third-party code (ProfileStore), excluded from lint and type checks

Players act through ProximityPrompts, whose events fire on the server, so clients never send items or amounts. The only client request with an argument is crafting, which names a recipe; the server checks the recipe, the player's level and items, and that they stand at a workbench. Restoration state is personal: the server owns it, and each client draws it on the shared geometry.

## Getting Started

Install Rokit and Roblox Studio before setting up the project.

Install the pinned development tools:

```bash
rokit install
```

Start the Rojo development server:

```bash
rojo serve
```

Connect to the development server through the Rojo plugin in Roblox Studio.

## Development Commands

Format source code:

```bash
stylua src
```

Check formatting:

```bash
stylua --check src
```

Run static analysis:

```bash
selene src
```

Generate a Rojo source map:

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

Build a test place:

```bash
rojo build -o /tmp/colossus-test.rbxlx
```

Run the tests:

```bash
bash tests/run.sh
```

Playtest M1: see [`docs/M1-Playtest.md`](docs/M1-Playtest.md).

## Engineering Principles

- Server-authoritative gameplay and progression
- Explicit Luau type checking
- Modular and reusable gameplay systems
- Automated testing where practical
- Consistent formatting and static analysis
- Incremental development and frequent playtesting
- Maintainable foundations for future content

## Project Status

M1 prototype — core restoration loop on a greybox valley. See [`PROGRESS.md`](PROGRESS.md).

## Ownership

Private project. All rights reserved.