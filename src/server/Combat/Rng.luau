-- Rng (ModuleScript)
-- A tiny seeded random number generator (xorshift32) written in plain Luau.
--
-- Why not Roblox's Random? Two reasons:
--   1. Its whole state is ONE number, so a run can be saved mid-fight and resumed with the
--      exact same shuffles (save-systems: save the generator state, not just the seed).
--   2. It runs outside Roblox too, so the combat rules can be tested with the Luau CLI.
--
-- The deck and the enemy AI each get their OWN generator, so adding a random visual
-- effect or a new AI roll never changes which cards you draw.

local Rng = {}
Rng.__index = Rng

local TWO_POW_32 = 4294967296

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

function Rng.new(seed: number): Rng
	local state = math.floor(math.abs(seed)) % TWO_POW_32
	if state == 0 then
		state = 0x9E3779B9 -- xorshift must never have a zero state
	end
	local self = setmetatable({ state = state }, Rng)
	-- Warm up so that nearby seeds (1, 2, 3...) do not give similar first numbers.
	for _ = 1, 8 do
		self:nextUInt32()
	end
	return self
end

function Rng.fromState(state: number): Rng
	return setmetatable({ state = state }, Rng)
end

function Rng.nextUInt32(self: Rng): number
	local x = self.state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.state = x
	return x
end

-- A float in [0, 1).
function Rng.nextNumber(self: Rng): number
	return self:nextUInt32() / TWO_POW_32
end

-- A whole number from min to max, BOTH ends included.
function Rng.nextInteger(self: Rng, min: number, max: number): number
	return min + math.floor(self:nextNumber() * (max - min + 1))
end

-- Fisher-Yates shuffle, in place. j is picked from 1..i inclusive (card-game skill, refs §6).
function Rng.shuffle(self: Rng, list: { any })
	for i = #list, 2, -1 do
		local j = self:nextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Pick a key from a { [key] = weight } table. Keys are sorted first so the result never
-- depends on table iteration order (which would break replays).
function Rng.weightedPick(self: Rng, weights: { [string]: number }): string?
	local keys = {}
	local total = 0
	for key, weight in weights do
		if weight > 0 then
			table.insert(keys, key)
			total += weight
		end
	end
	if total <= 0 then
		return nil
	end
	table.sort(keys)
	local roll = self:nextNumber() * total
	for _, key in keys do
		roll -= weights[key]
		if roll < 0 then
			return key
		end
	end
	return keys[#keys]
end

return Rng
