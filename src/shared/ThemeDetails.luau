--!strict

-- Decorates one platform or island with its skin's edging. Players never touch these parts, and clicks pass
-- through them.

local Themes = require(script.Parent.Themes)
local makePart = require(script.Parent.MakePart)

local LIFT = 0.06 -- how far flat details rise above the surface

-- `top` is the middle of the platform's top surface. The platform is `length` along X and `depth` along Z.
return function(parent: Instance, theme: Themes.Theme, top: CFrame, length: number, depth: number)
	local detail = theme.detail
	if not detail then
		return
	end
	local second = detail.second or detail.color
	local function add(name: string, size: Vector3, place: CFrame, color: Color3, material: Enum.Material?): Part
		local part = makePart(parent, name, size, top * place, color, material or detail.material)
		part.CanQuery = false
		part.CanTouch = false
		return part
	end
	local flatY = LIFT - 0.15

	if detail.kind == "edges" then
		for _, side in { -1, 1 } do
			local color = if side == 1 then detail.color else second
			add("Edge", Vector3.new(length, 0.3, 0.3), CFrame.new(0, flatY, side * (depth / 2 - 0.13)), color)
			add("Edge", Vector3.new(0.3, 0.3, depth - 0.6), CFrame.new(side * (length / 2 - 0.13), flatY, 0), color)
		end
	elseif detail.kind == "blocks" then
		local count = math.clamp(math.round(length), 4, 12)
		local width = length / count
		for _, side in { -1, 1 } do
			for row = 1, detail.rows or 1 do
				for index = 1, count do
					local color = if (index + row) % 2 == 0 then detail.color else second
					local z = side * (depth / 2 + 0.02 - (row - 0.5) * 0.5)
					add("Block", Vector3.new(width, 0.3, 0.5), CFrame.new(-length / 2 + (index - 0.5) * width, flatY, z), color)
				end
			end
		end
	elseif detail.kind == "studs" then
		local count = math.clamp(math.round(length / 1.6), 2, 12)
		local spacing = length / count
		local width = math.min(0.9, spacing * 0.6)
		for _, side in { -1, 1 } do
			for index = 1, count do
				local place = CFrame.new(-length / 2 + (index - 0.5) * spacing, 0.08, side * (depth / 2 - 0.65))
				local stud = add("Stud", Vector3.new(0.3, width, width), place * CFrame.Angles(0, 0, math.pi / 2), detail.color)
				stud.Shape = Enum.PartType.Cylinder
			end
		end
	elseif detail.kind == "cracks" then
		-- Two jagged seams along the length. The seed keeps them the same in every picture and run.
		local random = Random.new(math.round(length * 10))
		local count = math.clamp(math.round(length / 2), 3, 10)
		for _, side in { -1, 1 } do
			local from = Vector3.new(-length / 2, flatY, side * depth * 0.3)
			for index = 1, count do
				local to = Vector3.new(-length / 2 + index * length / count, flatY, side * depth * random:NextNumber(0.2, 0.44))
				add("Crack", Vector3.new(0.22, 0.3, (to - from).Magnitude + 0.12), CFrame.lookAt((from + to) / 2, to), detail.color)
				from = to
			end
		end
	elseif detail.kind == "spikes" then
		-- Jagged teeth hanging off the sides, below where players stand.
		local count = math.clamp(math.round(length / 1.3), 3, 14)
		local spacing = length / count
		for _, side in { -1, 1 } do
			for index = 1, count do
				local size = spacing * (if index % 2 == 0 then 0.95 else 0.65)
				local place = CFrame.new(-length / 2 + (index - 0.5) * spacing, -size * 0.55, side * depth / 2)
				add("Spike", Vector3.new(size, size, 0.35), place * CFrame.Angles(0, 0, math.pi / 4), detail.color)
			end
		end
	elseif detail.kind == "lanterns" then
		for _, side in { -1, 1 } do
			local place = CFrame.new(side * (length / 2 - 0.5), 0, -side * (depth / 2 - 0.4))
			add("LanternPost", Vector3.new(0.25, 2.6, 0.25), place * CFrame.new(0, 1.3, 0), theme.wood.color, theme.wood.material)
			add("Lantern", Vector3.new(0.7, 0.85, 0.7), place * CFrame.new(0, 2.9, 0), detail.color, Enum.Material.Neon)
			add("LanternCap", Vector3.new(0.9, 0.2, 0.9), place * CFrame.new(0, 3.4, 0), theme.wood.color, theme.wood.material)
		end
	end
end
