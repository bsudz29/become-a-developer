--!strict

-- Which skin is hot right now. It depends only on the clock, so every server features the same one.

local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)
local Themes = require(script.Parent.Themes)

-- Steps through the list out of order. It shares no factor with 12, so every skin has a turn before any repeats.
local STRIDE = 5

local Trending = {}

-- Returns the skin's ID and the seconds until the next one. Periods start at midnight UTC.
function Trending.Get(): (string, number)
	local now = Workspace:GetServerTimeNow()
	local period = now // Config.TREND_SECONDS
	local index = (period * STRIDE) % #Themes.List + 1
	return Themes.List[index].id, (period + 1) * Config.TREND_SECONDS - now
end

-- Adds `percent` when `theme` is hot; see Team.GetTrendPercent. Rounds the bonus up, so even one player's cash shows it.
function Trending.Apply(cash: number, theme: string, percent: number): number
	local hot = Trending.Get()
	return if theme == hot then cash + math.ceil(cash * percent / 100) else cash
end

return Trending
