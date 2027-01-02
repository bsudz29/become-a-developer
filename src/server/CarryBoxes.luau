--!strict

-- Boxes shown on a player while they carry hardware or parts. The models are Studio-built, in
-- ServerStorage.CarryBoxes: Server, Switch, Outlet, Rack, and Parts. Each has its pivot at the bottom centre, front at -Z.

local ServerStorage = game:GetService("ServerStorage")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local CarryBoxes = {}

export type BoxKind = "Server" | "Switch" | "Outlet" | "Rack" | "Parts"

local FALLBACK_SIZES: { [BoxKind]: Vector3 } = {
	Server = Vector3.new(2.7, 1.05, 2.9),
	Switch = Vector3.new(2.3, 0.75, 1.5),
	Outlet = Vector3.new(2.05, 0.55, 0.95),
	Rack = Vector3.new(3.5, 1.35, 3.75),
	Parts = Vector3.new(1.8, 1.25, 1.05),
}

function CarryBoxes.GetKind(deviceType: string): BoxKind
	if deviceType == "Shelf" then
		return "Rack"
	end
	return if deviceType == "Server" or deviceType == "Switch" or deviceType == "Rack" then deviceType else "Outlet"
end

local function buildPlainBox(kind: BoxKind): Model
	local model = Instance.new("Model")
	local part = Instance.new("Part")
	part.Name = "Body"
	part.Size = FALLBACK_SIZES[kind]
	part.Color = Color3.fromRGB(176, 132, 84)
	part.Material = Enum.Material.Cardboard
	part.CFrame = CFrame.new(0, part.Size.Y * 0.5, 0)
	part.Parent = model
	return model
end

function CarryBoxes.GetDepth(kind: BoxKind): number
	return FALLBACK_SIZES[kind].Z
end

function CarryBoxes.GetHeight(kind: BoxKind): number
	return FALLBACK_SIZES[kind].Y
end

-- The pivot is at the bottom centre.
function CarryBoxes.New(kind: BoxKind): Model
	local folder = ServerStorage:FindFirstChild(Config.CARRY_BOXES_FOLDER_NAME)
	local template = if folder then folder:FindFirstChild(kind) else nil
	if template and template:IsA("Model") then
		return template:Clone()
	end
	local box = buildPlainBox(kind)
	box.WorldPivot = CFrame.identity
	return box
end

-- offset places the bottom centre of the box, relative to the root part.
function CarryBoxes.Attach(character: Model, root: BasePart, kind: BoxKind, name: string, offset: CFrame): Model
	local box = CarryBoxes.New(kind)
	box.Name = name
	box:PivotTo(root.CFrame * offset)
	for _, part in box:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			part.Anchored = false
		end
	end
	box.Parent = character
	return box
end

return CarryBoxes
