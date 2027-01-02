--!strict

-- How visits are written and which plaques they earn. A plaque counts visits to every game the studio has ever had.

local Visits = {}

Visits.MILESTONES = { 100, 1000, 100000, 1000000 } -- each has a plaque in the studio templates

-- 950, 1.2K, 35K, 1.4M. Always rounds down, so a milestone never shows early.
function Visits.Format(count: number): string
	for _, unit in { { size = 1000000, letter = "M" }, { size = 1000, letter = "K" } } do
		if count >= unit.size then
			local amount = count / unit.size
			local short = if amount < 10 then math.floor(amount * 10) / 10 else math.floor(amount)
			return `{short}{unit.letter}`
		end
	end
	return tostring(math.floor(count))
end

-- "1 visit", "1.2K visits"
function Visits.Describe(text: string): string
	return if text == "1" then "1 visit" else `{text} visits`
end

-- How many milestones a total has passed.
function Visits.CountEarned(total: number): number
	local earned = 0
	for _, milestone in Visits.MILESTONES do
		if total >= milestone then
			earned += 1
		end
	end
	return earned
end

return Visits
