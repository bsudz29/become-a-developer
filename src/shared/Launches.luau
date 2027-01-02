--!strict

-- Big launches: two or three held updates shipped together, or a timed event in the live game. Both count down,
-- then bring a rush of players. Times and crowd sizes are in Config.

local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)

export type Kind = "bundle" | "event"
export type Event = { name: string, summary: string }

local EVENTS: { [string]: Event } = {
	obby = { name = "Obby Race", summary = "Three, two, one, go! Race your own course for the best time." },
	simulator = { name = "2x Coins", summary = "Every coin is worth double. Piles in a 2x Coin Zone stay at double." },
	tycoon = { name = "Brick Rush", summary = "Every dropper works twice as fast, so factories fill up quickly." },
	horror = { name = "Lights Out", summary = "Every lamp goes dark, and everything in the house gets faster." },
}

local Launches = {
	FEWEST_UPDATES = 2,
	MOST_UPDATES = 3,
}

function Launches.GetEvent(gameType: string): Event
	return EVENTS[gameType]
end

-- The live game plus its held updates, which is what the next update gets added to.
function Launches.Combine(
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	held: GameTypes.Picks,
	heldLayout: Placements.Layout
): (GameTypes.Picks, Placements.Layout)
	local allPicks, all = table.clone(picks), table.clone(layout)
	table.move(held, 1, #held, #allPicks + 1, allPicks)
	for id, spotId in heldLayout do
		all[id] = spotId
	end
	return allPicks, all
end

-- Takes the last `count` updates back out, for reading saves. Returns live picks and layout, then held ones.
function Launches.Split(
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	count: number
): (GameTypes.Picks, Placements.Layout, GameTypes.Picks, Placements.Layout)
	local first = #picks - count
	local live = table.move(picks, 1, first, 1, {})
	local held = table.move(picks, first + 1, #picks, 1, {})
	local liveLayout: Placements.Layout, heldLayout: Placements.Layout = {}, {}
	for id, spotId in layout do
		if GameTypes.HasFeature(live, id) then
			liveLayout[id] = spotId
		else
			heldLayout[id] = spotId
		end
	end
	return live, liveLayout, held, heldLayout
end

-- Why another update can't be started, or nil if the launch isn't in the way.
function Launches.GetBlock(heldCount: number, launching: Kind?): string?
	if launching == "bundle" then
		return "Your big update is launching!"
	elseif heldCount >= Launches.MOST_UPDATES then
		return `Ship your {heldCount} updates to add more.`
	end
	return nil
end

return Launches
