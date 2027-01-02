--!strict

-- The rules for running more than one game in a studio.

local Portfolio = {}

local SLOTS: { [number]: number } = { [0] = 1, [1] = 2, [2] = 3, [3] = 4, [4] = 4, [5] = 4, [6] = 5 } -- by building level

-- How many games a studio can have live at once.
function Portfolio.GetSlots(buildingLevel: number): number
	return SLOTS[buildingLevel] or SLOTS[0]
end

-- Splits the studio's player slots between its games. `wanted` is how many players want each one.
-- When there isn't room for everyone, each slot goes to the game with the most players per slot it already has.
-- Popular games get more, and every game with players gets at least one slot while there are enough.
function Portfolio.ShareSlots(wanted: { number }, capacity: number): { number }
	local total = 0
	for _, players in wanted do
		total += players
	end
	if total <= capacity then
		return table.clone(wanted)
	end
	local shares = table.create(#wanted, 0)
	for _ = 1, capacity do
		local best, bestNeed = 1, -1
		for index, players in wanted do
			local need = if players == 0 then 0 elseif shares[index] == 0 then math.huge else players / shares[index]
			-- Several games can be waiting for their first slot. The busiest goes first.
			if need > bestNeed or (need == bestNeed and players > wanted[best]) then
				best, bestNeed = index, need
			end
		end
		shares[best] += 1
	end
	return shares
end

return Portfolio
