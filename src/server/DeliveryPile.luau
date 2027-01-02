--!strict

-- The boxes waiting in a studio after an order. Everyone can see them, but only the owner gets a prompt.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryBoxes = require(script.Parent.CarryBoxes)
local PlotService = require(script.Parent.PlotService)

local DeliveryPile = {}

local MODEL_NAME = "DeliveryPile"
local MOST_BOXES = 4 -- a bigger delivery looks the same; the prompt says how many are left
local PALLET_SIZE = Vector3.new(3.4, 0.3, 3.4)

-- The Builder can mark the place with a tagged part in the studio template. Otherwise it's the back left corner.
local function getSpot(plot: PlotService.PlotRecord): CFrame
	for _, descendant in plot.model:GetDescendants() do
		if descendant:IsA("BasePart") and CollectionService:HasTag(descendant, Config.DELIVERY_SPOT_TAG) then
			return descendant.CFrame * CFrame.new(0, -descendant.Size.Y * 0.5, 0)
		end
	end
	return plot.model:GetPivot() * CFrame.new(Config.DELIVERY_OFFSET)
end

-- `kinds` is every box waiting, with the next one to pick up first. None removes the pile.
function DeliveryPile.Show(plot: PlotService.PlotRecord, kinds: { CarryBoxes.BoxKind }, nextName: string)
	local old = plot.model:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	if #kinds == 0 then
		return
	end
	local spot = getSpot(plot)
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local pallet = Instance.new("Part")
	pallet.Name = "Pallet"
	pallet.Anchored = true
	pallet.CFrame = spot * CFrame.new(0, PALLET_SIZE.Y * 0.5, 0)
	pallet.Color = Color3.fromRGB(160, 122, 78)
	pallet.Material = Enum.Material.WoodPlanks
	pallet.Size = PALLET_SIZE
	pallet.Parent = model
	model.PrimaryPart = pallet

	-- The next box to pick up is on top.
	local height = PALLET_SIZE.Y
	for index = math.min(#kinds, MOST_BOXES), 1, -1 do
		local box = CarryBoxes.New(kinds[index])
		for _, part in box:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		box:PivotTo(spot * CFrame.new(0, height, 0) * CFrame.Angles(0, math.rad(if index % 2 == 0 then 4 else -5), 0))
		box.Parent = model
		height += CarryBoxes.GetHeight(kinds[index])
	end
	model:SetAttribute(Config.ATTR_DELIVERY_COUNT, #kinds)
	model:SetAttribute(Config.ATTR_DELIVERY_NEXT, nextName)
	CollectionService:AddTag(model, Config.DELIVERY_PILE_TAG)
	model.Parent = plot.model
end

return DeliveryPile
