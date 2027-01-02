--!strict

-- Extras an owner can switch on or off in their published game, for free and at any time. Each trades how many
-- players want to join against the cash each one brings. The numbers here only affect hosting, never a run.

local GameTypes = require(script.Parent.GameTypes)

export type Toggle = {
	id: string, -- saved, so never rename one
	gameType: string,
	name: string,
	summary: string,
	players: number, -- added to how many players want to join
	cash: number, -- added to the cash per player
	replacedBy: string?, -- an update that already does this, so the toggle stops counting
}
export type Toggles = { [string]: boolean } -- only the ones that are on

local TOGGLES: { Toggle } = {
	{
		id = "skip_stage",
		gameType = "obby",
		name = "Skip Stage",
		summary = "Signs that take a player to the next stage, once per run.",
		players = -2,
		cash = 1,
	},
	{
		id = "coin_zone",
		gameType = "simulator",
		name = "2x Coin Zone",
		summary = "The first pile on each island is worth double.",
		players = 3,
		cash = -1,
	},
	{
		id = "starter_pet",
		gameType = "simulator",
		name = "Starter Pet",
		summary = "Every player starts with a pup that fetches coins.",
		players = 2,
		cash = -1,
		replacedBy = "pet_pup",
	},
	{
		id = "starter_cash",
		gameType = "tycoon",
		name = "Starter Cash",
		summary = "Every player starts with $100 to spend.",
		players = 4,
		cash = -2,
	},
	{
		id = "double_cash",
		gameType = "tycoon",
		name = "2x Cash Pad",
		summary = "A gold pad that doubles a player's cash for 20 seconds.",
		players = -3,
		cash = 2,
	},
	{
		id = "glowing_keys",
		gameType = "horror",
		name = "Glowing Keys",
		summary = "A beam of light shows where each key is.",
		players = 6,
		cash = -3,
	},
	{
		id = "nightmare_mode",
		gameType = "horror",
		name = "Nightmare Mode",
		summary = "A darker house, and everything in it is faster.",
		players = -5,
		cash = 4,
	},
}

local GameToggles = {}

function GameToggles.GetFor(gameType: string): { Toggle }
	local found: { Toggle } = {}
	for _, toggle in TOGGLES do
		if toggle.gameType == gameType then
			table.insert(found, toggle)
		end
	end
	return found
end

function GameToggles.Exists(gameType: string, id: any): boolean
	for _, toggle in TOGGLES do
		if toggle.id == id and toggle.gameType == gameType then
			return true
		end
	end
	return false
end

function GameToggles.IsReplaced(toggle: Toggle, picks: GameTypes.Picks): boolean
	return toggle.replacedBy ~= nil and GameTypes.HasFeature(picks, toggle.replacedBy)
end

-- Everything in the game: its updates, then the toggles that are on. Worlds are built from this.
function GameToggles.AddTo(picks: GameTypes.Picks, toggles: Toggles): GameTypes.Picks
	local all = table.clone(picks)
	for _, toggle in TOGGLES do
		if toggles[toggle.id] and not GameToggles.IsReplaced(toggle, picks) then
			table.insert(all, toggle.id)
		end
	end
	return all
end

-- Returns extra players and extra cash per player. Either can be negative.
function GameToggles.GetBonuses(picks: GameTypes.Picks, toggles: Toggles): (number, number)
	local players, cash = 0, 0
	for _, toggle in TOGGLES do
		if toggles[toggle.id] and not GameToggles.IsReplaced(toggle, picks) then
			players += toggle.players
			cash += toggle.cash
		end
	end
	return players, cash
end

-- Saves from before toggles have none, so everything is off.
function GameToggles.Read(gameType: string, raw: any): Toggles
	local toggles: Toggles = {}
	if typeof(raw) == "table" then
		for _, toggle in GameToggles.GetFor(gameType) do
			if raw[toggle.id] == true then
				toggles[toggle.id] = true
			end
		end
	end
	return toggles
end

return GameToggles
