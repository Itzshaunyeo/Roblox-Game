-- CombatService (ModuleScript)
-- The bridge between players and CombatEngine. It owns:
--   * the remotes in ReplicatedStorage.CombatRemotes (created here, nothing to make by hand)
--   * one CombatEngine per player
--   * checking every request before it reaches the engine (roblox-networking skill:
--     rate limit -> types -> state -> rules; the client only sends WHAT it wants to do)
--
-- Client -> server (RemoteEvent, intent only):
--   StartCombat:FireServer()                     start the test fight (until the map exists)
--   PlayCard:FireServer(cardUid, targetUid?)     "play card X on target Y"
--   EndTurn:FireServer()
-- Server -> client:
--   CombatUpdate:FireClient(player, snapshot, events)   what the player may see + what happened
--   CombatError:FireClient(player, reason)               a request was refused (UI feedback)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")

local CombatEngine = require(script.Parent.CombatEngine)
local Effects = require(script.Parent.Effects)

local DEFS = {
	cards = require(Config.Cards),
	enemies = require(Config.Enemies),
	statuses = require(Config.Statuses),
	rules = require(Config.CombatRules),
	resolver = require(Shared.Combat.CardResolver),
	effects = Effects,
}

local CombatService = {}

local sessions: { [Player]: any } = {}

-- Token bucket per player: a few quick clicks are fine, spam is dropped.
local BUCKET_SIZE, REFILL_PER_SECOND = 8, 4
local buckets: { [Player]: { tokens: number, updatedAt: number } } = {}

local function allowRequest(player: Player): boolean
	local now = os.clock()
	local bucket = buckets[player] or { tokens = BUCKET_SIZE, updatedAt = now }
	bucket.tokens = math.min(BUCKET_SIZE, bucket.tokens + (now - bucket.updatedAt) * REFILL_PER_SECOND)
	bucket.updatedAt = now
	buckets[player] = bucket
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- A whole, finite, small number. Anything else from the client is rejected.
local function isUid(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 0 and value < 1e6 and value % 1 == 0
end

local remotes = {}

local function makeRemotes()
	local folder = Instance.new("Folder")
	folder.Name = "CombatRemotes"
	for _, name in { "StartCombat", "PlayCard", "EndTurn", "CombatUpdate", "CombatError" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	folder.Parent = ReplicatedStorage -- parent last, so clients see it complete
end

local function sendUpdate(player: Player, engine)
	remotes.CombatUpdate:FireClient(player, engine:snapshot(), engine:takeEvents())
end

local function refuse(player: Player, reason: string)
	remotes.CombatError:FireClient(player, reason)
end

-- Start a fight for this player. Later the run/map system will call this with real options.
function CombatService.startCombat(player: Player, options)
	local engine = CombatEngine.new(DEFS, options)
	sessions[player] = engine
	engine:start()
	sendUpdate(player, engine)
	return engine
end

function CombatService.getEngine(player: Player)
	return sessions[player]
end

local function onStartCombat(player: Player)
	if not allowRequest(player) then
		return
	end
	local current = sessions[player]
	if current and not current:isOver() then
		sendUpdate(player, current) -- already fighting: just resend the state (e.g. UI reload)
		return
	end
	local rules = DEFS.rules
	CombatService.startCombat(player, {
		seed = Random.new():NextInteger(1, 2 ^ 31 - 1),
		deck = rules.StarterDeck,
		enemyIds = rules.TestEncounter,
	})
end

local function onPlayCard(player: Player, cardUid: unknown, targetUid: unknown)
	if not allowRequest(player) then
		return
	end
	if not isUid(cardUid) or (targetUid ~= nil and not isUid(targetUid)) then
		return
	end
	local engine = sessions[player]
	if not engine then
		return refuse(player, "no_combat")
	end
	local ok, reason = engine:playCard(cardUid :: number, targetUid :: number?)
	if not ok then
		engine:takeEvents()
		refuse(player, reason or "refused")
	end
	sendUpdate(player, engine)
end

local function onEndTurn(player: Player)
	if not allowRequest(player) then
		return
	end
	local engine = sessions[player]
	if not engine then
		return refuse(player, "no_combat")
	end
	local ok, reason = engine:endTurn()
	if not ok then
		refuse(player, reason or "refused")
	end
	sendUpdate(player, engine)
end

function CombatService.init()
	makeRemotes()
	remotes.StartCombat.OnServerEvent:Connect(onStartCombat)
	remotes.PlayCard.OnServerEvent:Connect(onPlayCard)
	remotes.EndTurn.OnServerEvent:Connect(onEndTurn)
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		buckets[player] = nil
	end)
end

return CombatService
