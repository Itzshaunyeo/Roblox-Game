-- Server (Script) — ServerScriptService.Server
-- The only server Script. It starts each system's ModuleScript in order.

local CombatService = require(script.Combat.CombatService)

CombatService.init()
print("[Glitch Dungeon] server ready")
