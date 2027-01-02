--!strict

-- What everyone else can know about a studio's game: enough to build it. The server writes it as one line of text
-- in an attribute on the plot, so the line changes only when the game would look different.

local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)

export type ShownGame = { gameType: string, theme: string, picks: GameTypes.Picks, layout: Placements.Layout, move: string? }

local ShownGame = {}

function ShownGame.Write(from: { gameType: string, theme: string, picks: GameTypes.Picks, layout: Placements.Layout, move: string? }): string
	return `{from.gameType};{Themes.Get(from.theme).id};{from.move or ""};{Placements.GetKey(from.picks, from.layout)}`
end

function ShownGame.Read(text: string): ShownGame?
	local gameType, theme, move, updates = string.match(text, "^([%w_]+);([%w_]+);([%w_]*);(.*)$")
	if not gameType or not theme or not move or not updates then
		return nil
	end
	local picks: GameTypes.Picks = {}
	local layout: Placements.Layout = {}
	for id, spotId in string.gmatch(updates, "([%w_]+)@?([%w_]*)") do
		table.insert(picks, id)
		if spotId ~= "" then
			layout[id] = spotId
		end
	end
	return { gameType = gameType, theme = theme, picks = picks, layout = layout, move = if move ~= "" then move else nil }
end

return ShownGame
