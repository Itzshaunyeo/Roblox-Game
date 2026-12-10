# Glitch Dungeon (Roblox-Game)

An original roguelike deckbuilder for Roblox, built with [Rojo](https://rojo.space) and [Wally](https://wally.run).

## Setup

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder to get Rojo and Wally.
2. Run `wally install` to download packages into `Packages/`.
3. Install the Rojo plugin in Roblox Studio (`rojo plugin install`).
4. Run `rojo serve`, open a place in Studio, and click **Connect** in the Rojo plugin.

To build a place file without Studio: `rojo build -o Game.rbxlx`.

No Rojo? Paste `build/StudioInstaller.luau` into Studio's Command Bar and press Run. It creates the
same scripts. Rebuild it after changing `src/` with `python tools/build_studio_installer.py > build/StudioInstaller.luau`.

The design, every script's Studio location and how to add cards: [docs/GlitchDungeon.md](docs/GlitchDungeon.md).

## Tests

Rules tests run outside Roblox with [Lune](https://lune-org.github.io/docs): `lune run tests/combat.spec.luau`.

## Layout

| Folder | Ends up in |
| --- | --- |
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `Packages` (Wally) | `ReplicatedStorage.Packages` |
| `ServerPackages` (Wally) | `ServerStorage.ServerPackages` |

## AI skills

`.claude/skills/` holds Roblox and general game-dev skills for Claude Code. See `.claude/skills/SOURCE.md`.
