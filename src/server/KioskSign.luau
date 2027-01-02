--!strict

-- The wooden Play Now sign outside a studio. Each client draws the game on its board; see KioskController.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local makePart = require(ReplicatedStorage.Shared.MakePart)
local PlotService = require(script.Parent.PlotService)

local KioskSign = {}

local WOOD = Color3.fromRGB(112, 74, 46)
local DARK_WOOD = Color3.fromRGB(82, 53, 33)
local BUTTON_RED = Color3.fromRGB(200, 54, 44)
local GOLD = Color3.fromRGB(245, 196, 48)

-- The Builder can mark the place with a tagged part in the studio template. The sign faces its front.
local function getSpot(plot: PlotService.PlotRecord): CFrame
	for _, descendant in plot.model:GetDescendants() do
		if descendant:IsA("BasePart") and CollectionService:HasTag(descendant, Config.KIOSK_SPOT_TAG) then
			return descendant.CFrame * CFrame.new(0, -descendant.Size.Y * 0.5, 0)
		end
	end
	return plot.model:GetPivot() * CFrame.new(Config.KIOSK_OFFSET)
end

-- Its pivot is on the ground, and it faces the pivot's look direction.
function KioskSign.New(plot: PlotService.PlotRecord): Model
	local spot = getSpot(plot)
	local sign = Instance.new("Model")
	sign.Name = "PlayKiosk"
	local function add(name: string, size: Vector3, place: CFrame, color: Color3, material: Enum.Material): Part
		local part = makePart(sign, name, size, spot * place, color, material)
		part.CanCollide = true
		return part
	end
	for _, x in { -3.1, 3.1 } do
		add("Post", Vector3.new(0.5, 8.4, 0.5), CFrame.new(x, 3.7, 0.1), DARK_WOOD, Enum.Material.Wood)
	end
	local board = add("Board", Vector3.new(5.7, 4.9, 0.3), CFrame.new(0, 4.55, 0), WOOD, Enum.Material.WoodPlanks)
	for _, side in { -1, 1 } do
		add("Roof", Vector3.new(4.1, 0.22, 1.7), CFrame.new(side * 1.85, 7.95, 0) * CFrame.Angles(0, 0, -side * 0.32), DARK_WOOD, Enum.Material.WoodPlanks)
	end
	-- An arcade button on a little shelf, to press for a game.
	add("Shelf", Vector3.new(2.6, 0.25, 1.1), CFrame.new(0, 1.9, -0.55), DARK_WOOD, Enum.Material.Wood)
	for _, piece in { { "Ring", 1.15, 0.16, 2.1, GOLD }, { "Button", 0.8, 0.35, 2.25, BUTTON_RED } } :: { { any } } do
		local disc = add(piece[1], Vector3.new(piece[3], piece[2], piece[2]), CFrame.new(0, piece[4], -0.55) * CFrame.Angles(0, 0, math.pi / 2), piece[5], Enum.Material.SmoothPlastic)
		disc.Shape = Enum.PartType.Cylinder
	end
	sign.PrimaryPart = board
	sign:SetAttribute(Config.ATTR_OWNER_USER_ID, plot.ownerUserId)
	return sign
end

return KioskSign
