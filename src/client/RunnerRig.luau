--!strict

-- The little players shown in the PC preview and, as a crowd, in the playable games.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local makePart = require(ReplicatedStorage.Shared.MakePart)

export type Rig = {
	head: Part,
	torso: Part,
	leftArm: Part,
	rightArm: Part,
	leftLeg: Part,
	rightLeg: Part,
}

export type Look = { skin: Color3, shirt: Color3, pants: Color3 }

local MAIN_LOOK: Look = {
	skin = Color3.fromRGB(240, 204, 96),
	shirt = Color3.fromRGB(58, 118, 182),
	pants = Color3.fromRGB(62, 72, 84),
}

local RunnerRig = {}

function RunnerRig.Build(parent: Instance, look: Look?): Rig
	local model = Instance.new("Model")
	model.Name = "Runner"
	model.Parent = parent

	local colors = look or MAIN_LOOK
	local skin, shirt, pants = colors.skin, colors.shirt, colors.pants

	local function limb(name: string, size: Vector3, color: Color3): Part
		local part = makePart(model, name, size, CFrame.identity, color)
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
	}
end

-- `feet` is where the runner stands. The runner faces its +X.
function RunnerRig.Pose(rig: Rig, feet: CFrame, legSwing: number, celebrate: boolean)
	rig.torso.CFrame = feet * CFrame.new(0, 3.0, 0)
	rig.head.CFrame = feet * CFrame.new(0, 4.6, 0)

	local legPivotL = feet * CFrame.new(0, 2.0, -0.5) * CFrame.Angles(0, 0, legSwing)
	rig.leftLeg.CFrame = legPivotL * CFrame.new(0, -1.0, 0)
	local legPivotR = feet * CFrame.new(0, 2.0, 0.5) * CFrame.Angles(0, 0, -legSwing)
	rig.rightLeg.CFrame = legPivotR * CFrame.new(0, -1.0, 0)

	local armAngleL = if celebrate then math.rad(155) else -legSwing
	local armAngleR = if celebrate then math.rad(155) else legSwing
	local armPivotL = feet * CFrame.new(0, 3.85, -1.42) * CFrame.Angles(0, 0, armAngleL)
	rig.leftArm.CFrame = armPivotL * CFrame.new(0, -0.8, 0)
	local armPivotR = feet * CFrame.new(0, 3.85, 1.42) * CFrame.Angles(0, 0, armAngleR)
	rig.rightArm.CFrame = armPivotR * CFrame.new(0, -0.8, 0)
end

function RunnerRig.SetTransparency(rig: Rig, transparency: number)
	if rig.head.Transparency ~= transparency then
		for _, part in { rig.head, rig.torso, rig.leftArm, rig.rightArm, rig.leftLeg, rig.rightLeg } do
			part.Transparency = transparency
		end
	end
end

return RunnerRig
