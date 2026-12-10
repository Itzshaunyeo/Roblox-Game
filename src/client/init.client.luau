-- Client (LocalScript) — StarterPlayer.StarterPlayerScripts.Client
-- Connects the combat screen to the server. It only SENDS requests ("play card X on Y",
-- "end turn") and SHOWS what the server answers. All rules run on the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatUI = require(script.Combat.CombatUI)

local remotes = ReplicatedStorage:WaitForChild("CombatRemotes")

local ui = CombatUI.new({
	playCard = function(cardUid: number, targetUid: number?)
		remotes.PlayCard:FireServer(cardUid, targetUid)
	end,
	endTurn = function()
		remotes.EndTurn:FireServer()
	end,
	startCombat = function()
		remotes.StartCombat:FireServer()
	end,
})

remotes:WaitForChild("CombatUpdate").OnClientEvent:Connect(function(snapshot, events)
	ui:render(snapshot, events)
end)

remotes:WaitForChild("CombatError").OnClientEvent:Connect(function(reason)
	ui:showError(reason)
end)

-- Until the run map exists, jump straight into the test fight.
remotes:WaitForChild("StartCombat"):FireServer()
