--!strict

-- What the player does to seat each kind of part. Positions are relative to the slot: +X points out of the case.
export type Step = {
	hint: string,
	markers: { Vector3 }, -- every marker must be tapped to finish the step
	lift: number, -- how far the part sits from its slot once the step is done
	tilt: number?, -- degrees, once the step is done
	sound: string,
	needsMatch: boolean?, -- the gold marks must line up first
	effect: ("Paste" | "Lever" | "Screws")?,
}

export type Plan = {
	startLift: number,
	startTilt: number?,
	startAside: number?, -- how far down the part waits during the first step, so it does not hide the slot
	turnStep: number?, -- quarter turns per press; nil means the part can't be turned
	steps: { Step },
}

local CLICK = "rbxasset://sounds/clickfast.wav"
local SNAP = "rbxasset://sounds/snap.mp3"
local SWITCH = "rbxasset://sounds/switch.wav"

local SeatingSteps: { [string]: Plan } = {
	Motherboard = {
		startLift = 0.12,
		steps = {
			{
				hint = "Tighten the four screws.",
				markers = {
					Vector3.new(0.1, 0.6, 0.62),
					Vector3.new(0.1, 0.6, -0.62),
					Vector3.new(0.1, -0.6, 0.62),
					Vector3.new(0.1, -0.6, -0.62),
				},
				lift = 0,
				sound = CLICK,
				effect = "Screws",
			},
		},
	},
	Cpu = {
		startLift = 0.45,
		turnStep = 1,
		steps = {
			{
				hint = "Turn the CPU until the gold marks match, then lower it.",
				markers = { Vector3.new(0.5, 0, 0) },
				lift = 0,
				sound = CLICK,
				needsMatch = true,
			},
			{ hint = "Close the lever.", markers = { Vector3.new(0.3, 0.3, 0.28) }, lift = 0, sound = SNAP, effect = "Lever" },
		},
	},
	Cooler = {
		startLift = 0.9,
		startAside = 1,
		steps = {
			{ hint = "Add a dot of thermal paste.", markers = { Vector3.new(0.05, 0, 0) }, lift = 0.9, sound = CLICK, effect = "Paste" },
			{ hint = "Press the cooler onto the CPU.", markers = { Vector3.new(0.7, 0, 0) }, lift = 0, sound = SNAP },
			{
				hint = "Tighten both screws.",
				markers = { Vector3.new(0.6, 0.24, 0), Vector3.new(0.6, -0.24, 0) },
				lift = 0,
				sound = CLICK,
				effect = "Screws",
			},
		},
	},
	Ram = {
		startLift = 0.4,
		turnStep = 2,
		steps = {
			{
				hint = "Match the gold marks, then press the bottom end.",
				markers = { Vector3.new(0.4, -0.32, 0) },
				lift = 0.12,
				tilt = 6,
				sound = SNAP,
				needsMatch = true,
			},
			{ hint = "Press the top end until it clicks.", markers = { Vector3.new(0.4, 0.32, 0) }, lift = 0, tilt = 0, sound = SNAP },
		},
	},
	Storage = {
		startLift = 0.12,
		startTilt = 20,
		steps = {
			{ hint = "Press the drive flat.", markers = { Vector3.new(0.2, 0, -0.3) }, lift = 0, tilt = 0, sound = SNAP },
			{ hint = "Tighten the screw.", markers = { Vector3.new(0.12, 0, -0.46) }, lift = 0, sound = CLICK, effect = "Screws" },
		},
	},
	PowerSupply = {
		startLift = 1.1,
		steps = {
			{ hint = "Push the power supply in.", markers = { Vector3.new(0.75, 0.3, 0) }, lift = 0, sound = SWITCH },
			{
				hint = "Tighten both screws.",
				markers = { Vector3.new(0.7, 0.5, 0.34), Vector3.new(0.7, 0.1, 0.34) },
				lift = 0,
				sound = CLICK,
				effect = "Screws",
			},
		},
	},
}

return table.freeze(SeatingSteps)
