--!strict

-- Lights up the visit plaques on each studio's wall, and tells the owner when they earn one.
-- The plaques themselves are models in the studio templates. Each needs the tag, a Visits attribute, and a Plate.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Visits = require(ReplicatedStorage.Shared.Visits)
local HostingService = require(script.Parent.HostingService)
local PlotService = require(script.Parent.PlotService)

local EARNED_COLORS: { Color3 } = {
	Color3.fromRGB(186, 118, 64), -- bronze
	Color3.fromRGB(196, 202, 210), -- silver
	Color3.fromRGB(240, 190, 56), -- gold
	Color3.fromRGB(128, 226, 240), -- diamond
}
local EARNED_INK = Color3.fromRGB(44, 32, 20)

local PlaqueService = {}

local shown: { [Player]: { plot: Model, earned: number } } = {}
local initialized = false

local function light(plaque: Instance, earned: number)
	local index = table.find(Visits.MILESTONES, plaque:GetAttribute(Config.ATTR_VISITS))
	local plate = plaque:FindFirstChild("Plate")
	if not index or index > earned or not plate or not plate:IsA("BasePart") then
		return -- the template's look is an empty plaque
	end
	plate.Color = EARNED_COLORS[index]
	plate.Material = Enum.Material.Metal
	for _, descendant in plate:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.TextColor3 = EARNED_INK
			descendant.TextTransparency = 0
		end
	end
end

local function refresh(player: Player)
	local plot = PlotService.GetPlot(player)
	if not plot then
		return
	end
	local earned = Visits.CountEarned(HostingService.GetTotalVisits(player))
	local last = shown[player]
	if last and last.plot == plot.model and last.earned == earned then
		return
	end
	shown[player] = { plot = plot.model, earned = earned }
	for _, descendant in plot.model:GetDescendants() do
		if CollectionService:HasTag(descendant, Config.VISIT_PLAQUE_TAG) then
			light(descendant, earned)
		end
	end
	-- Not when they first join, or after a move hangs the same plaques in a new building.
	if last and earned > last.earned then
		Remotes.Get().PlaqueEarned:FireClient(player, Visits.MILESTONES[earned])
	end
end

function PlaqueService.StopPlayer(player: Player)
	shown[player] = nil
end

function PlaqueService.Init()
	if initialized then
		return
	end
	initialized = true
	HostingService.OnChanged(refresh)
end

return PlaqueService
