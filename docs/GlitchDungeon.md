# Glitch Dungeon: system overview

You play **Byte**, a bug inside a corrupted old video game, fighting through broken genre
levels (Platformer Ruins, Broken Racer, Lost RPG) to delete **The Crash**. It is a roguelike
deckbuilder: every name, card, enemy and piece of art here is original.

## The systems and how they connect

```
                         ┌───────────────── server (trusted) ─────────────────┐
 Client (LocalScript)    │                                                    │
 ┌──────────────┐  PlayCard(cardUid, targetUid)   ┌───────────────┐          │
 │  CombatUI    │ ─────────────────────────────▶  │ CombatService │ checks   │
 │  (draws the  │  EndTurn / StartCombat          │  (remotes,    │ rate,    │
 │  fight, drag │                                 │  one engine   │ types,   │
 │  & tap)      │ ◀─────────────────────────────  │  per player)  │ state    │
 └──────────────┘  CombatUpdate(snapshot, events) └──────┬────────┘          │
                   CombatError(reason)                   │                   │
                                                  ┌──────▼────────┐          │
                                                  │ CombatEngine  │ rules    │
                                                  │ deck, hand,   │          │
                                                  │ RAM, turns,   │          │
                                                  │ win/lose      │          │
                                                  └──┬─────┬──────┘          │
                                    ┌────────────────┘     └─────────┐       │
                              ┌─────▼─────┐                   ┌──────▼────┐  │
                              │ Effects   │  one interpreter  │ EnemyAI   │  │
                              │ (ops)     │  for every card,  │ (intents) │  │
                              └─────┬─────┘  move and relic   └───────────┘  │
                                    │                                        │
                                    ▼ reads                                  │
             Config (data): Cards · Enemies · Statuses · CombatRules         │
                         └───────────────────────────────────────────────────┘
```

| System | Status | Where it lives |
|---|---|---|
| Combat: deck, hand, draw 5, 3 RAM, discard and reshuffle, Exhaust, hand limit 10 | **Built** | `CombatEngine` |
| Data-driven effects (Damage, Block, ApplyStatus, Draw, GainRam, LoseHp) | **Built** | `Effects` + `Config/Cards` |
| Enemy intents (shown a turn ahead, real numbers after statuses) | **Built** | `EnemyAI`, `Config/Enemies` |
| Statuses (Overclock, Lagged, Exposed, Virus), Block clearing each turn | **Built** | `Config/Statuses` |
| Win / lose, play again | **Built** | `CombatEngine`, `CombatUI` |
| Combat screen: fanned hand, hover lift, drag or tap to play, keyword tooltips, damage numbers, screen shake, draw/discard tweens | **Built** | `CombatUI`, `Feel` |
| Glitch mutations (Overclocked / Scrambled / Corrupted, Patch at save points) | Data and engine support ready: each card lists its `mutations`, the engine plays a mutated card correctly, and the `CardPlayed` hook is where the roll goes | next |
| Relics (cheat codes) | Hook points ready: `CombatStart`, `PlayerTurnStart`, `CardPlayed`, `CombatEnd` | next |
| Run map (~15 floors, fight / elite / save point / pop-up shop / mystery / boss) | Not started | next |
| Rewards (1 of 3 cards or skip, gold), The Antivirus elite | Not started | next |
| Saving (meta-progression + resume mid-run) | Not started. The RNG state is one number so a run can be saved and resumed exactly | next |

### Why it is built this way

- **Server-authoritative.** The server holds the deck, shuffles, RAM and HP and resolves every card.
  The client only says "play card X on target Y" or "end turn". Requests are rate-limited and
  type-checked before the engine sees them. The client never receives the draw pile order.
- **Data, not code, for content.** A card is a table of effect ops. Adding a card is adding data.
  Mutations and upgrades are partial overrides on the same table, so the glitch system will not
  need new card code.
- **Pure rules engine.** `CombatEngine` has no Instances, so it is tested outside Roblox
  (`tests/combat.spec.luau`, 21 tests including 10,000 random actions that check no card is lost
  or duplicated, shuffle fairness, replay from a seed and a balance bot).
- **Seeded RNG with separate streams** for the deck and the enemy AI, so saves and future daily
  seeded runs replay exactly.

## Every script: name, type and where it is in Studio

Rojo builds these from `src/` (see `default.project.json`). If you use Rojo you do not create any
of them by hand.

| Name | Type | Exact Studio location | File |
|---|---|---|---|
| Server | Script | ServerScriptService › Server | `src/server/init.server.luau` |
| Combat | Folder | ServerScriptService › Server › Combat | `src/server/Combat/` |
| CombatService | ModuleScript | ServerScriptService › Server › Combat › CombatService | `src/server/Combat/CombatService.luau` |
| CombatEngine | ModuleScript | ServerScriptService › Server › Combat › CombatEngine | `src/server/Combat/CombatEngine.luau` |
| Effects | ModuleScript | ServerScriptService › Server › Combat › Effects | `src/server/Combat/Effects.luau` |
| EnemyAI | ModuleScript | ServerScriptService › Server › Combat › EnemyAI | `src/server/Combat/EnemyAI.luau` |
| Rng | ModuleScript | ServerScriptService › Server › Combat › Rng | `src/server/Combat/Rng.luau` |
| Shared | Folder | ReplicatedStorage › Shared | `src/shared/` |
| Config | Folder | ReplicatedStorage › Shared › Config | `src/shared/Config/` |
| Cards | ModuleScript | ReplicatedStorage › Shared › Config › Cards | `src/shared/Config/Cards.luau` |
| Enemies | ModuleScript | ReplicatedStorage › Shared › Config › Enemies | `src/shared/Config/Enemies.luau` |
| Statuses | ModuleScript | ReplicatedStorage › Shared › Config › Statuses | `src/shared/Config/Statuses.luau` |
| CombatRules | ModuleScript | ReplicatedStorage › Shared › Config › CombatRules | `src/shared/Config/CombatRules.luau` |
| Combat | Folder | ReplicatedStorage › Shared › Combat | `src/shared/Combat/` |
| CardResolver | ModuleScript | ReplicatedStorage › Shared › Combat › CardResolver | `src/shared/Combat/CardResolver.luau` |
| Client | LocalScript | StarterPlayer › StarterPlayerScripts › Client | `src/client/init.client.luau` |
| Combat | Folder | StarterPlayer › StarterPlayerScripts › Client › Combat | `src/client/Combat/` |
| CombatUI | ModuleScript | StarterPlayer › StarterPlayerScripts › Client › Combat › CombatUI | `src/client/Combat/CombatUI.luau` |
| Feel | ModuleScript | StarterPlayer › StarterPlayerScripts › Client › Combat › Feel | `src/client/Combat/Feel.luau` |

**Made by code at runtime (do not create):** `ReplicatedStorage › CombatRemotes` (Folder) with
RemoteEvents `StartCombat`, `PlayCard`, `EndTurn`, `CombatUpdate`, `CombatError`, and
`PlayerGui › CombatGui` (the whole combat screen).

**Nothing to create by hand.** If you are not using Rojo, either paste
`build/StudioInstaller.luau` into the Command Bar (View › Command Bar in older Studio, at the
bottom of the window in newer Studio) and press Run, or create each row above with the same name,
type and parent and paste in the file's contents. Names must match exactly, because scripts find
each other by name.

## How to add things

- **A card:** copy an entry in `Config/Cards`, give it a new key, change the fields. To test it,
  put its id in `CombatRules.StarterDeck`.
- **A new kind of effect:** add one function to `Effects.ops`, then use `{ op = "YourOp", ... }`
  in any card or enemy move. Add a line to `CardResolver.describe` for its card text.
- **A status:** add an entry in `Config/Statuses` using the listed fields.
- **An enemy:** add an entry in `Config/Enemies` with moves and AI weights, and put its id in
  `CombatRules.TestEncounter` to fight it.

## Testing

- In Studio: press Play. The test fight starts on its own.
- Rules tests outside Roblox: install [Lune](https://lune-org.github.io/docs), then run
  `lune run tests/combat.spec.luau` from the repo root.

## Planned for later (not built yet)

More characters, card upgrades at save points (the `upgrade` data is already on every card),
co-op runs, daily seeded challenges (the seeded RNG is ready for it) and leaderboards.
