--!strict

-- The little players shown in the PC preview and, as a crowd, in the playable games.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local makePart = require(ReplicatedStorage.Shared.MakePart)
local Moves = require(ReplicatedStorage.Shared.Moves)

export type Rig = {
	head: Part,
	torso: Part,
	leftArm: Part,
	rightArm: Part,
	leftLeg: Part,
	rightLeg: Part,
	scale: number,
}

export type Look = { skin: Color3, shirt: Color3, pants: Color3 }

local MAIN_LOOK: Look = {
	skin = Color3.fromRGB(240, 204, 96),
	shirt = Color3.fromRGB(58, 118, 182),
	pants = Color3.fromRGB(62, 72, 84),
}

local RunnerRig = {}

function RunnerRig.Build(parent: Instance, look: Look?, scale: number?): Rig
	local model = Instance.new("Model")
	model.Name = "Runner"
	model.Parent = parent

	local colors = look or MAIN_LOOK
	local skin, shirt, pants = colors.skin, colors.shirt, colors.pants

	local size = scale or 1
	local function limb(name: string, fullSize: Vector3, color: Color3): Part
		local part = makePart(model, name, fullSize * size, CFrame.identity, color)
		part.CanQuery = false -- never in the way of a click
		part.CanTouch = false
		return part
	end

	return {
		head = limb("Head", Vector3.new(1.2, 1.2, 1.2), skin),
		torso = limb("Torso", Vector3.new(1.0, 2.0, 2.0), shirt),
		leftArm = limb("LeftArm", Vector3.new(0.85, 1.9, 0.85), skin),
		rightArm = limb("RightArm", Vector3.new(0.85, 1.9, 0.85), skin),
		leftLeg = limb("LeftLeg", Vector3.new(0.9, 2.0, 0.9), pants),
		rightLeg = limb("RightLeg", Vector3.new(0.9, 2.0, 0.9), pants),
		scale = size,
	}
end

-- `feet` is where the runner stands. The runner faces its +X.
function RunnerRig.Pose(rig: Rig, feet: CFrame, legSwing: number, celebrate: boolean)
	local scale = rig.scale
	local function offset(x: number, y: number, z: number): CFrame
		return CFrame.new(x * scale, y * scale, z * scale)
	end
	rig.torso.CFrame = feet * offset(0, 3.0, 0)
	rig.head.CFrame = feet * offset(0, 4.6, 0)

	local legPivotL = feet * offset(0, 2.0, -0.5) * CFrame.Angles(0, 0, legSwing)
	rig.leftLeg.CFrame = legPivotL * offset(0, -1.0, 0)
	local legPivotR = feet * offset(0, 2.0, 0.5) * CFrame.Angles(0, 0, -legSwing)
	rig.rightLeg.CFrame = legPivotR * offset(0, -1.0, 0)

	local armAngleL = if celebrate then math.rad(155) else -legSwing
	local armAngleR = if celebrate then math.rad(155) else legSwing
	local armPivotL = feet * offset(0, 3.85, -1.42) * CFrame.Angles(0, 0, armAngleL)
	rig.leftArm.CFrame = armPivotL * offset(0, -0.8, 0)
	local armPivotR = feet * offset(0, 3.85, 1.42) * CFrame.Angles(0, 0, armAngleR)
	rig.rightArm.CFrame = armPivotR * offset(0, -0.8, 0)
end

-- `feet` is where the runner stands, facing its +X.
function RunnerRig.PoseMove(rig: Rig, feet: CFrame, pose: Moves.Pose)
	local scale = rig.scale
	local function offset(x: number, y: number, z: number): CFrame
		return CFrame.new(x * scale, y * scale, z * scale)
	end
	local base = feet * offset(0, pose.lift, 0) * CFrame.Angles(0, pose.turn, 0)
	local body = base * offset(0, 2, pose.side) * CFrame.Angles(pose.tilt, 0, -pose.lean)
	rig.torso.CFrame = body * offset(0, 1, 0)
	rig.head.CFrame = body * offset(0, 2.6, 0)
	rig.leftArm.CFrame = body * offset(0, 1.85, -1.42) * CFrame.Angles(pose.leftOut, 0, 0) * CFrame.Angles(0, 0, pose.leftArm) * offset(0, -0.8, 0)
	rig.rightArm.CFrame = body * offset(0, 1.85, 1.42) * CFrame.Angles(-pose.rightOut, 0, 0) * CFrame.Angles(0, 0, pose.rightArm) * offset(0, -0.8, 0)
	rig.leftLeg.CFrame = base * offset(0, 2, pose.side * 0.5 - 0.5) * CFrame.Angles(0, 0, pose.leftLeg) * offset(0, -1, 0)
	rig.rightLeg.CFrame = base * offset(0, 2, pose.side * 0.5 + 0.5) * CFrame.Angles(0, 0, pose.rightLeg) * offset(0, -1, 0)
end

-- `seat` is the top of a chair. The runner faces its +X. Arm angles are 0 hanging down and 90 degrees straight ahead.
function RunnerRig.PoseSeated(rig: Rig, seat: CFrame, lean: number, nod: number, leftArm: number, rightArm: number)
	local scale = rig.scale
	local function offset(x: number, y: number, z: number): CFrame
		return CFrame.new(x * scale, y * scale, z * scale)
	end
	local body = seat * CFrame.Angles(0, 0, lean)
	rig.torso.CFrame = body * offset(0, 1.1, 0)
	rig.head.CFrame = body * offset(0, 2.1, 0) * CFrame.Angles(0, 0, nod) * offset(0, 0.6, 0)
	rig.leftArm.CFrame = body * offset(0, 1.95, -1.42) * CFrame.Angles(0, 0, leftArm) * offset(0, -0.8, 0)
	rig.rightArm.CFrame = body * offset(0, 1.95, 1.42) * CFrame.Angles(0, 0, rightArm) * offset(0, -0.8, 0)
	rig.leftLeg.CFrame = seat * offset(0.75, 0.45, -0.5) * CFrame.Angles(0, 0, math.pi / 2)
	rig.rightLeg.CFrame = seat * offset(0.75, 0.45, 0.5) * CFrame.Angles(0, 0, math.pi / 2)
end

function RunnerRig.SetTransparency(rig: Rig, transparency: number)
	if rig.head.Transparency ~= transparency then
		for _, part in { rig.head, rig.torso, rig.leftArm, rig.rightArm, rig.leftLeg, rig.rightLeg } do
			part.Transparency = transparency
		end
	end
end

return RunnerRig
