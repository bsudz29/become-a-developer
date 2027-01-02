--!strict

-- The developers a player can hire, sitting down. Used at their desks and in the Team window's pictures.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local makePart = require(ReplicatedStorage.Shared.MakePart)
local RunnerRig = require(script.Parent.RunnerRig)

export type Person = { rig: RunnerRig.Rig, extras: { { part: Part, offset: CFrame } } }
-- Offsets are from the middle of the head, which is 1.2 studs wide and faces +X.
type Extra = { size: Vector3, offset: CFrame, color: Color3 }
type Outfit = { look: RunnerRig.Look, hair: Color3?, extras: { Extra } }

local rgb = Color3.fromRGB
local DARK = rgb(34, 36, 42)
local EYES: { Extra } = {
	{ size = Vector3.new(0.06, 0.24, 0.13), offset = CFrame.new(0.6, 0.06, -0.24), color = DARK },
	{ size = Vector3.new(0.06, 0.24, 0.13), offset = CFrame.new(0.6, 0.06, 0.24), color = DARK },
}

local OUTFITS: { [string]: Outfit } = {
	-- Hood down and glasses
	scripter = {
		look = { skin = rgb(234, 184, 146), shirt = rgb(54, 84, 138), pants = rgb(44, 48, 58) },
		hair = rgb(62, 42, 30),
		extras = {
			{ size = Vector3.new(0.08, 0.1, 1.24), offset = CFrame.new(0.63, 0.2, 0), color = DARK },
			{ size = Vector3.new(0.08, 0.1, 0.42), offset = CFrame.new(0.63, -0.12, -0.28), color = DARK },
			{ size = Vector3.new(0.08, 0.1, 0.42), offset = CFrame.new(0.63, -0.12, 0.28), color = DARK },
			{ size = Vector3.new(0.5, 0.5, 1.5), offset = CFrame.new(-0.62, -0.72, 0), color = rgb(42, 66, 110) },
		},
	},
	-- A hard hat
	builder = {
		look = { skin = rgb(142, 96, 68), shirt = rgb(232, 126, 40), pants = rgb(62, 72, 84) },
		extras = {
			{ size = Vector3.new(1.34, 0.42, 1.34), offset = CFrame.new(0, 0.68, 0), color = rgb(246, 200, 46) },
			{ size = Vector3.new(0.9, 0.2, 0.9), offset = CFrame.new(0, 0.96, 0), color = rgb(246, 200, 46) },
			{ size = Vector3.new(0.5, 0.1, 1.34), offset = CFrame.new(0.8, 0.5, 0), color = rgb(222, 174, 30) },
		},
	},
	-- A beret
	artist = {
		look = { skin = rgb(240, 204, 160), shirt = rgb(238, 238, 240), pants = rgb(112, 70, 128) },
		hair = rgb(176, 74, 48),
		extras = {
			{ size = Vector3.new(1.5, 0.3, 1.5), offset = CFrame.new(-0.06, 0.84, 0.1) * CFrame.Angles(math.rad(10), 0, 0), color = rgb(200, 48, 62) },
			{ size = Vector3.new(0.14, 0.2, 0.14), offset = CFrame.new(-0.06, 1.05, 0.06), color = rgb(200, 48, 62) },
		},
	},
	-- Headphones
	sound_designer = {
		look = { skin = rgb(204, 142, 100), shirt = rgb(62, 164, 128), pants = rgb(40, 62, 110) },
		hair = rgb(30, 28, 32),
		extras = {
			{ size = Vector3.new(0.3, 0.14, 1.6), offset = CFrame.new(0, 0.92, 0), color = rgb(228, 230, 234) },
			{ size = Vector3.new(0.3, 0.7, 0.14), offset = CFrame.new(0, 0.55, -0.74), color = rgb(228, 230, 234) },
			{ size = Vector3.new(0.3, 0.7, 0.14), offset = CFrame.new(0, 0.55, 0.74), color = rgb(228, 230, 234) },
			{ size = Vector3.new(0.6, 0.66, 0.24), offset = CFrame.new(0, 0, -0.72), color = rgb(214, 58, 72) },
			{ size = Vector3.new(0.6, 0.66, 0.24), offset = CFrame.new(0, 0, 0.72), color = rgb(214, 58, 72) },
		},
	},
}
-- The glass office's team
OUTFITS.game_designer = {
	-- A pencil behind the ear
	look = { skin = rgb(240, 204, 160), shirt = rgb(98, 76, 170), pants = rgb(50, 52, 64) },
	hair = rgb(222, 182, 96),
	extras = {
		{ size = Vector3.new(0.9, 0.14, 0.14), offset = CFrame.new(0.1, 0.3, 0.7) * CFrame.Angles(0, 0, 0.25), color = rgb(246, 200, 46) },
		{ size = Vector3.new(0.14, 0.14, 0.14), offset = CFrame.new(-0.4, 0.17, 0.7) * CFrame.Angles(0, 0, 0.25), color = rgb(236, 120, 130) },
		{ size = Vector3.new(0.34, 1, 1.36), offset = CFrame.new(-0.6, -0.3, 0), color = rgb(222, 182, 96) },
	},
}
OUTFITS.marketer = {
	-- Sunglasses and a tie
	look = { skin = rgb(142, 96, 68), shirt = rgb(244, 244, 246), pants = rgb(36, 40, 52) },
	hair = rgb(26, 22, 24),
	extras = {
		{ size = Vector3.new(0.1, 0.3, 1.16), offset = CFrame.new(0.64, 0.08, 0), color = DARK },
		{ size = Vector3.new(0.08, 1.1, 0.28), offset = CFrame.new(0.56, -1.3, 0), color = rgb(206, 50, 60) },
		{ size = Vector3.new(0.1, 0.24, 0.36), offset = CFrame.new(0.56, -0.74, 0), color = rgb(206, 50, 60) },
	},
}
OUTFITS.community_manager = {
	-- A headset with a microphone, and a ponytail
	look = { skin = rgb(204, 142, 100), shirt = rgb(240, 128, 148), pants = rgb(70, 88, 130) },
	hair = rgb(86, 48, 34),
	extras = {
		{ size = Vector3.new(0.24, 0.12, 1.4), offset = CFrame.new(0, 0.84, 0), color = DARK },
		{ size = Vector3.new(0.4, 0.44, 0.18), offset = CFrame.new(0, 0, 0.68), color = DARK },
		{ size = Vector3.new(0.7, 0.08, 0.08), offset = CFrame.new(0.4, -0.3, 0.66), color = DARK },
		{ size = Vector3.new(0.14, 0.14, 0.2), offset = CFrame.new(0.72, -0.32, 0.54), color = DARK },
		{ size = Vector3.new(0.4, 1.3, 0.44), offset = CFrame.new(-0.84, -0.1, 0), color = rgb(86, 48, 34) },
	},
}
OUTFITS.server_engineer = {
	-- A cap and a beard
	look = { skin = rgb(234, 184, 146), shirt = rgb(64, 110, 92), pants = rgb(62, 58, 56) },
	extras = {
		{ size = Vector3.new(1.32, 0.5, 1.32), offset = CFrame.new(0, 0.6, 0), color = rgb(40, 62, 110) },
		{ size = Vector3.new(0.7, 0.12, 1.2), offset = CFrame.new(0.9, 0.42, 0), color = rgb(32, 50, 92) },
		{ size = Vector3.new(0.4, 0.44, 1.28), offset = CFrame.new(0.46, -0.46, 0), color = rgb(140, 76, 42) },
		{ size = Vector3.new(0.5, 0.5, 0.06), offset = CFrame.new(0.1, -0.1, 0.62), color = rgb(140, 76, 42) },
		{ size = Vector3.new(0.5, 0.5, 0.06), offset = CFrame.new(0.1, -0.1, -0.62), color = rgb(140, 76, 42) },
	},
}
local HAIR: { { size: Vector3, offset: CFrame } } = {
	{ size = Vector3.new(1.28, 0.28, 1.28), offset = CFrame.new(-0.02, 0.62, 0) },
	{ size = Vector3.new(0.3, 0.9, 1.28), offset = CFrame.new(-0.52, 0.26, 0) },
}

local TeamPeople = {}

function TeamPeople.Build(parent: Instance, roleId: string, scale: number): Person?
	local outfit = OUTFITS[roleId]
	if not outfit then
		return nil
	end
	local rig = RunnerRig.Build(parent, outfit.look, scale)
	local person: Person = { rig = rig, extras = {} }
	local function add(size: Vector3, offset: CFrame, color: Color3)
		local part = makePart(rig.head.Parent :: Instance, "Extra", size * scale, CFrame.identity, color)
		part.CanQuery = false
		part.CanTouch = false
		table.insert(person.extras, { part = part, offset = CFrame.new(offset.Position * scale) * offset.Rotation })
	end
	for _, extra in EYES do
		add(extra.size, extra.offset, extra.color)
	end
	if outfit.hair then
		for _, piece in HAIR do
			add(piece.size, piece.offset, outfit.hair)
		end
	end
	for _, extra in outfit.extras do
		add(extra.size, extra.offset, extra.color)
	end
	return person
end

-- `seat` is the middle of the chair's seat, facing the desk. Time moves the hands, or the breathing when idle.
function TeamPeople.Pose(person: Person, seat: CFrame, isWorking: boolean, clock: number)
	local leftArm, rightArm, lean, nod
	if isWorking then
		leftArm = math.rad(70 + 7 * math.sin(clock * 17))
		rightArm = math.rad(70 + 7 * math.sin(clock * 14 + 2))
		lean, nod = math.rad(-4), math.rad(-5 + 3 * math.sin(clock * 1.7))
	else
		local breath = math.sin(clock * 1.3)
		leftArm, rightArm = math.rad(38 + 2 * breath), math.rad(38 + 2 * breath)
		lean, nod = math.rad(13 + breath), math.rad(4)
	end
	RunnerRig.PoseSeated(person.rig, seat * CFrame.Angles(0, math.pi / 2, 0), lean, nod, leftArm, rightArm)
	local head = person.rig.head.CFrame
	for _, extra in person.extras do
		extra.part.CFrame = head * extra.offset
	end
end

return TeamPeople
