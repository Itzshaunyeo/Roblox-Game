-- Test harness: runs the game's ModuleScripts OUTSIDE Roblox with Lune (https://lune-org.github.io).
-- It fakes just enough of Roblox (script.Parent, require(Instance), warn) for the pure-logic
-- modules. Modules that use real Instances (CombatService, client UI) are not loaded here.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Harness = {}

local cache = {}
local makeNode

local function fileFor(path: string): string?
	if fs.isFile(path .. ".luau") then
		return path .. ".luau"
	elseif fs.isFile(path .. "/init.luau") then
		return path .. "/init.luau"
	end
	return nil
end

local function requireNode(node)
	local path = rawget(node, "__path")
	if cache[path] ~= nil then
		return cache[path]
	end
	local file = fileFor(path)
	assert(file, "no module at " .. path)
	local env = setmetatable({
		script = node,
		require = function(target)
			if type(target) == "table" and rawget(target, "__path") then
				return requireNode(target)
			end
			return require(target)
		end,
		warn = function(...)
			Harness.warnings += 1
			if Harness.printWarnings then
				print("[warn]", ...)
			end
		end,
	}, { __index = getfenv(1) })
	local chunk = luau.load(fs.readFile(file), { debugName = file, environment = env })
	local result = chunk()
	cache[path] = result
	return result
end

function makeNode(path: string, parentPath: string?)
	return setmetatable({ __path = path }, {
		__index = function(self, key)
			if key == "Parent" then
				local parent = string.match(path, "^(.*)/[^/]+$")
				return parent and makeNode(parent)
			elseif key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, name)
					return self[name]
				end
			end
			return makeNode(path .. "/" .. key)
		end,
	})
end

Harness.warnings = 0
Harness.printWarnings = false
Harness.Shared = makeNode("src/shared") -- ReplicatedStorage.Shared
Harness.Server = makeNode("src/server") -- ServerScriptService.Server
Harness.require = requireNode

-- Everything CombatEngine.new needs, the same way CombatService builds it.
function Harness.defs()
	local config = Harness.Shared.Config
	return {
		cards = requireNode(config.Cards),
		enemies = requireNode(config.Enemies),
		statuses = requireNode(config.Statuses),
		rules = requireNode(config.CombatRules),
		resolver = requireNode(Harness.Shared.Combat.CardResolver),
		effects = requireNode(Harness.Server.Combat.Effects),
	}
end

-- Stable text of any table (keys sorted), for comparing states.
function Harness.serialize(value): string
	if type(value) ~= "table" then
		return tostring(value)
	end
	local keys = {}
	for key in value do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, key in keys do
		table.insert(parts, tostring(key) .. "=" .. Harness.serialize(value[key]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

return Harness
