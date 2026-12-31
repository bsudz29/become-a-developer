--!strict

-- The little player shown running around in the PC preview.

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

local RunnerRig = {}

function RunnerRig.Build(parent: Instance): Rig
	local model = Instance.new("Model")
	model.Name = "Runner"
	model.Parent = parent

	local skin = Color3.fromRGB(240, 204, 96)
	local shirt = Color3.fromRGB(58, 118, 182)
	local pants = Color3.fromRGB(62, 72, 84)

	local function limb(name: string, size: Vector3, color: Color3): Part
		return makePart(model, name, size, CFrame.identity, color)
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

return RunnerRig
