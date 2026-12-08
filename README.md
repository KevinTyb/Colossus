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

Game code is managed through Git and Rojo. World geometry, terrain and unmanaged assets are developed in Roblox Studio.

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

bash tests/run.sh

## Engineering Principles

- Server-authoritative gameplay and progression
- Explicit Luau type checking
- Modular and reusable gameplay systems
- Automated testing where practical
- Consistent formatting and static analysis
- Incremental development and frequent playtesting
- Maintainable foundations for future content

## Project Status

Pre-production — development environment and infrastructure setup.

## Ownership

Private project. All rights reserved.