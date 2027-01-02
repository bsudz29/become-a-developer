--!strict

-- What dev PC parts do to the player's own game. Each tier runs from 0 (the original part) to 3 (Elite).
-- GPU effects are drawn by GameGraphics. Nothing here changes hazards, controls, or hosting.

-- How many people can be seen in the game at once, by RAM tier.
local CROWD_SIZES: { [number]: number } = { [0] = 1, [1] = 3, [2] = 6, [3] = 10 }
-- How often the preview and the other players move, by CPU tier. Missing means every frame.
local FRAME_RATES: { [number]: number } = { [0] = 12, [1] = 24 }

local PcEffects = {}

-- Never more than are really online.
function PcEffects.GetCrowd(ramTier: number, activePlayers: number): number
	return math.min(CROWD_SIZES[ramTier] or CROWD_SIZES[0], activePlayers)
end

-- Returns a function that turns frame times into steps at the CPU's speed: 0 means don't move yet.
function PcEffects.MakeStepper(cpuTier: number): (number) -> number
	local rate = FRAME_RATES[cpuTier]
	local waiting = 0
	return function(dt: number): number
		waiting += dt
		if rate and waiting < 1 / rate then
			return 0
		end
		local step = waiting
		waiting = 0
		return step
	end
end

-- For the parts shop. Empty for parts that don't go in the dev PC.
function PcEffects.Describe(kind: string, tier: number): string
	if kind == "PcGpu" then
		return if tier >= 3 then "Glow, sparkles, and shine" elseif tier == 2 then "Scenery and lights" else "More detail"
	elseif kind == "PcCpu" then
		return if FRAME_RATES[tier] then "Smoother motion" else "Perfectly smooth motion"
	end
	return if kind == "PcRam" then `See up to {CROWD_SIZES[tier]} players` else ""
end

return PcEffects
