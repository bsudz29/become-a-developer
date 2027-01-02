--!strict

-- The things that live in the horror house. Each stands on its pivot and faces its -Z, and they all keep their own
-- colors in every skin, so players can always read them.

local makePart = require(script.Parent.MakePart)

local rgb = Color3.fromRGB
local NEON = Enum.Material.Neon

local HorrorFigures = {}

type Add = (name: string, size: Vector3, place: CFrame, color: Color3, material: Enum.Material?, isRound: boolean?) -> Part

local function start(parent: Instance, name: string, place: CFrame): (Model, Add)
	local model = Instance.new("Model")
	model.Name = name
	-- Moving this moves everything, at any scale.
	local root = makePart(model, "Root", Vector3.one * 0.2, place, rgb(0, 0, 0))
	root.Transparency = 1
	root.CanQuery = false
	model.PrimaryPart = root
	model.Parent = parent
	return model, function(partName, size, offset, color, material, isRound)
		local part = makePart(model, partName, size, place * offset, color, material)
		part.CanQuery = false
		part.CanTouch = false
		if isRound then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		return part
	end
end

-- Tall, thin, and mostly shadow. Its eyes are what players see first.
function HorrorFigures.BuildLurker(parent: Instance, place: CFrame): Model
	local model, add = start(parent, "Lurker", place)
	local shadow, edge, eye = rgb(24, 20, 34), rgb(40, 33, 56), rgb(255, 236, 150)
	for index, width in { 2.5, 2.1, 1.7 } do
		add("Cloak", Vector3.new(width, 1.5, width * 0.62), CFrame.new(0, index * 1.4 - 0.55, 0), if index == 2 then edge else shadow)
	end
	for x = -1, 1 do
		add("Tatter", Vector3.new(0.55, 0.9, 0.5), CFrame.new(x * 0.85, 0.3, (x % 2) * 0.3) * CFrame.Angles(0, 0, x * 0.2), shadow)
	end
	add("Chest", Vector3.new(1.9, 1.8, 1), CFrame.new(0, 5.2, 0.05), shadow)
	add("Shoulders", Vector3.new(2.9, 0.6, 1), CFrame.new(0, 6, 0.1), edge)
	add("Neck", Vector3.new(0.45, 0.8, 0.45), CFrame.new(0, 6.5, -0.1), shadow)
	add("Head", Vector3.new(1.35, 1.75, 1.35), CFrame.new(0, 7.35, -0.3), shadow, nil, true)
	for _, side in { -1, 1 } do
		add("Eye", Vector3.new(0.32, 0.42, 0.12), CFrame.new(side * 0.29, 7.5, -0.95), eye, NEON, true)
		add("UpperArm", Vector3.new(0.42, 2.5, 0.42), CFrame.new(side * 1.5, 4.95, -0.35) * CFrame.Angles(0.35, 0, side * 0.12), edge)
		add("LowerArm", Vector3.new(0.34, 2.5, 0.34), CFrame.new(side * 1.6, 3.1, -1.35) * CFrame.Angles(0.65, 0, 0), shadow)
		for finger = -1, 1 do
			add("Finger", Vector3.new(0.12, 1, 0.12), CFrame.new(side * 1.6 + finger * 0.18, 1.85, -2.15) * CFrame.Angles(0.5, 0, finger * 0.2), edge)
		end
	end
	return model
end

-- A porcelain doll in a red dress, about waist high.
function HorrorFigures.BuildDoll(parent: Instance, place: CFrame): Model
	local model, add = start(parent, "Doll", place)
	local dress, face, hair = rgb(168, 40, 52), rgb(244, 232, 222), rgb(46, 30, 28)
	for _, side in { -1, 1 } do
		add("Shoe", Vector3.new(0.36, 0.3, 0.55), CFrame.new(side * 0.28, 0.15, -0.08), rgb(28, 24, 26))
		add("Leg", Vector3.new(0.28, 0.7, 0.28), CFrame.new(side * 0.28, 0.6, 0), face)
		add("Arm", Vector3.new(0.28, 1, 0.28), CFrame.new(side * 0.75, 1.75, -0.35) * CFrame.Angles(0.9, 0, 0), face)
		add("Sleeve", Vector3.new(0.4, 0.45, 0.42), CFrame.new(side * 0.7, 2.05, -0.02), dress)
		add("Eye", Vector3.new(0.24, 0.3, 0.1), CFrame.new(side * 0.26, 3.02, -0.6), rgb(16, 14, 18), nil, true)
		add("EyeLight", Vector3.new(0.09, 0.09, 0.1), CFrame.new(side * 0.26, 3.06, -0.65), rgb(255, 70, 60), NEON)
		add("Cheek", Vector3.new(0.2, 0.14, 0.08), CFrame.new(side * 0.4, 2.76, -0.57), rgb(238, 150, 146), nil, true)
		add("Braid", Vector3.new(0.3, 1, 0.3), CFrame.new(side * 0.68, 2.55, 0.1), hair)
	end
	add("Skirt", Vector3.new(1.5, 0.75, 1.3), CFrame.new(0, 1.15, 0), dress)
	add("SkirtHem", Vector3.new(1.62, 0.14, 1.42), CFrame.new(0, 0.82, 0), face)
	add("Body", Vector3.new(1, 0.85, 0.75), CFrame.new(0, 1.9, 0), dress)
	add("Collar", Vector3.new(0.8, 0.14, 0.8), CFrame.new(0, 2.36, 0), face)
	add("Head", Vector3.new(1.25, 1.25, 1.2), CFrame.new(0, 2.95, 0), face, nil, true)
	add("Hair", Vector3.new(1.36, 0.85, 1.2), CFrame.new(0, 3.28, 0.14), hair, nil, true)
	add("Mouth", Vector3.new(0.3, 0.05, 0.06), CFrame.new(0, 2.62, -0.57), rgb(120, 24, 34))
	return model
end

-- A pale ghost with its arms up, for the portrait.
function HorrorFigures.BuildGhost(parent: Instance, place: CFrame): Model
	local model, add = start(parent, "Ghost", place)
	local sheet, dark = rgb(226, 238, 244), rgb(18, 20, 28)
	add("Body", Vector3.new(1.9, 2.4, 1.1), CFrame.new(0, 2.6, 0), sheet)
	add("Head", Vector3.new(1.9, 1.9, 1.5), CFrame.new(0, 4, 0), sheet, nil, true)
	for x = -1, 1 do
		add("Tail", Vector3.new(0.55, 1.1, 0.8), CFrame.new(x * 0.62, 1.05 - (x % 2) * 0.3, 0), sheet)
	end
	for _, side in { -1, 1 } do
		add("Arm", Vector3.new(0.5, 1.9, 0.5), CFrame.new(side * 1.3, 3.8, -0.6) * CFrame.Angles(0.7, 0, side * -0.5), sheet)
		add("Eye", Vector3.new(0.42, 0.6, 0.14), CFrame.new(side * 0.38, 4.2, -0.72), dark, nil, true)
	end
	add("Mouth", Vector3.new(0.6, 0.85, 0.14), CFrame.new(0, 3.4, -0.7), dark, nil, true)
	return model
end

return HorrorFigures
