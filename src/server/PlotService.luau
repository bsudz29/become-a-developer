--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local TextFilter = require(script.Parent.TextFilter)

export type PlotRecord = {
	plotId: string,
	ownerUserId: number,
	marker: BasePart,
	model: Model,
	entranceSpawn: BasePart?,
}

local PlotService = {}

local markersById: { [string]: BasePart } = {}
local plotsByUserId: { [number]: PlotRecord } = {}
local ownerByPlotId: { [string]: number } = {}
local activePlotsFolder: Folder? = nil
local warnedMissingTemplate = false
local warnedMissingSpawns = false
local initialized = false
local nextRenameByPlayer: { [Player]: number } = {}
local RENAME_INTERVAL_SECONDS = 60

local characterConnections: { [Player]: RBXScriptConnection } = {}

local function setStudioName(player: Player, model: Model, name: string)
	local sign = model:FindFirstChild(Config.STUDIO_NAME_SIGN, true)
	local label = if sign then sign:FindFirstChildWhichIsA("TextLabel", true) else nil
	if label then
		label.Text = name
	end
	player:SetAttribute(Config.ATTR_STUDIO_NAME, name)
end

local function getOrCreateActivePlotsFolder(): Folder
	if activePlotsFolder and activePlotsFolder.Parent then
		return activePlotsFolder
	end
	local existing = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		activePlotsFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = Config.ACTIVE_PLOTS_FOLDER_NAME
	folder.Parent = Workspace
	activePlotsFolder = folder
	return folder
end

local function refreshMarkers()
	table.clear(markersById)
	local spawnsFolder = Workspace:FindFirstChild(Config.PLOT_SPAWNS_FOLDER_NAME)
	if not spawnsFolder then
		if not warnedMissingSpawns then
			warnedMissingSpawns = true
			warn(
				`[PlotService] Missing Workspace.{Config.PLOT_SPAWNS_FOLDER_NAME} folder. `
					.. "Create plot marker BaseParts there in Team Create."
			)
		end
		return
	end

	local children = spawnsFolder:GetChildren()
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)

	for _, child in children do
		if child:IsA("BasePart") then
			markersById[child.Name] = child
		end
	end
end

local function findFreeMarker(): (string?, BasePart?)
	refreshMarkers()
	local ids: { string } = {}
	for plotId in markersById do
		table.insert(ids, plotId)
	end
	table.sort(ids)

	for _, plotId in ids do
		if ownerByPlotId[plotId] == nil then
			return plotId, markersById[plotId]
		end
	end
	return nil, nil
end

-- A building that reaches the street, like the warehouse, has an OpenFront attribute. Its lot's front fence is hidden.
local function showFrontFence(plotId: string, isShown: boolean)
	local town = Workspace:FindFirstChild("Town")
	local lots = if town then town:FindFirstChild("Lots") else nil
	local lot = if lots then lots:FindFirstChild((string.gsub(plotId, "Plot", "Lot"))) else nil
	local fence = if lot then lot:FindFirstChild(Config.FRONT_FENCE_NAME) else nil
	for _, part in if fence then fence:GetDescendants() else {} do
		if part:IsA("BasePart") then
			part.Transparency = if isShown then 0 else 1
			part.CanCollide = isShown
			part.CanQuery = isShown
		end
	end
end

local function teleportCharacterToPlot(character: Model, plot: PlotRecord)
	local targetCFrame: CFrame
	if plot.entranceSpawn then
		targetCFrame = plot.entranceSpawn.CFrame + Vector3.new(0, 3, 0)
	else
		targetCFrame = plot.marker.CFrame * CFrame.new(0, 3, 10)
	end

	task.defer(function()
		if not character.Parent then
			return
		end
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart and rootPart:IsA("BasePart") then
			character:PivotTo(targetCFrame)
		end
	end)
end

local function mountPlot(player: Player, plotId: string, marker: BasePart, clone: Model): PlotRecord
	clone.Name = `{plotId}_{player.UserId}`
	clone:SetAttribute(Config.ATTR_PLOT_ID, plotId)
	clone:SetAttribute(Config.ATTR_OWNER_USER_ID, player.UserId)
	clone:PivotTo(marker.CFrame)
	local studioName = player:GetAttribute(Config.ATTR_STUDIO_NAME)
	setStudioName(player, clone, if typeof(studioName) == "string" then studioName else Config.DEFAULT_STUDIO_NAME)
	local entrance = clone:FindFirstChild(Config.ENTRANCE_SPAWN_NAME, true)
	local record: PlotRecord = {
		plotId = plotId,
		ownerUserId = player.UserId,
		marker = marker,
		model = clone,
		entranceSpawn = if entrance and entrance:IsA("BasePart") then entrance else nil,
	}
	plotsByUserId[player.UserId] = record
	ownerByPlotId[plotId] = player.UserId
	showFrontFence(plotId, clone:GetAttribute(Config.ATTR_OPEN_FRONT) ~= true)
	-- Stays loaded while players are far away in a game.
	clone.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	clone.Parent = getOrCreateActivePlotsFolder()
	if player.Character then
		teleportCharacterToPlot(player.Character, record)
	end
	return record
end

local function assignPlot(player: Player, buildingLevel: number): PlotRecord?
	local existing = plotsByUserId[player.UserId]
	if existing then
		return existing
	end

	local templateName = Buildings.Get(buildingLevel).template
	local template = ServerStorage:FindFirstChild(templateName)
	if not template or not template:IsA("Model") or not template.Archivable then
		if not warnedMissingTemplate then
			warnedMissingTemplate = true
			warn(
				`[PlotService] Missing cloneable ServerStorage.{templateName} Model.`
			)
		end
		return nil
	end

	local plotId, marker = findFreeMarker()
	if not plotId or not marker then
		warn(`[PlotService] No free plot marker available for {player.Name}.`)
		return nil
	end

	return mountPlot(player, plotId, marker, template:Clone())
end

local function releasePlot(player: Player)
	local record = plotsByUserId[player.UserId]
	if not record then
		return
	end

	plotsByUserId[player.UserId] = nil
	showFrontFence(record.plotId, true)
	if ownerByPlotId[record.plotId] == player.UserId then
		ownerByPlotId[record.plotId] = nil
	end

	if record.model.Parent then
		record.model:Destroy()
	end
end

function PlotService.StartPlayer(player: Player, buildingLevel: number): PlotRecord?
	local plot = assignPlot(player, buildingLevel)
	if not plot then
		return nil
	end
	player:SetAttribute(Config.ATTR_BUILDING_LEVEL, buildingLevel)
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		local plot = plotsByUserId[player.UserId]
		if plot then
			teleportCharacterToPlot(character, plot)
		end
	end)

	return plot
end

function PlotService.StopPlayer(player: Player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
	nextRenameByPlayer[player] = nil
	releasePlot(player)
end

local function handleRenameStudio(player: Player, rawName: any): Types.ActionResult
	local plot = plotsByUserId[player.UserId]
	if not plot then
		return { ok = false, error = "Wait for your plot to load." }
	end
	if typeof(rawName) ~= "string" or #rawName > Config.MAX_STUDIO_NAME_LENGTH * 4 then
		return { ok = false, error = `Enter a name of 1–{Config.MAX_STUDIO_NAME_LENGTH} characters.` }
	end
	local name = string.match(rawName, "^%s*(.-)%s*$") or ""
	local length = utf8.len(name)
	if not length or length == 0 or length > Config.MAX_STUDIO_NAME_LENGTH or string.find(name, "%c") then
		return { ok = false, error = `Enter a single-line name of 1–{Config.MAX_STUDIO_NAME_LENGTH} characters.` }
	end
	if name == player:GetAttribute(Config.ATTR_STUDIO_NAME) then
		return { ok = true }
	end
	local now = os.clock()
	local availableAt = nextRenameByPlayer[player] or 0
	if now < availableAt then
		return { ok = false, error = `You can rename your studio again in {math.ceil(availableAt - now)}s.` }
	end
	nextRenameByPlayer[player] = now + RENAME_INTERVAL_SECONDS
	local filtered = TextFilter.ForEveryone(name, player.UserId)
	if not filtered then
		return { ok = false, error = "That name couldn't be checked. Try again in a minute." }
	end
	if plotsByUserId[player.UserId] ~= plot or not plot.model.Parent then
		return { ok = false, error = "Your plot is no longer available." }
	end
	setStudioName(player, plot.model, filtered)
	return { ok = true }
end

function PlotService.GetPlot(player: Player): PlotRecord?
	return plotsByUserId[player.UserId]
end

function PlotService.GetPlotByUserId(userId: number): PlotRecord?
	return plotsByUserId[userId]
end

-- Moves a player into the building for a level. Returns nil, with nothing changed, if it is missing.
function PlotService.MoveTo(player: Player, buildingLevel: number): PlotRecord?
	local plot = plotsByUserId[player.UserId]
	local template = ServerStorage:FindFirstChild(Buildings.Get(buildingLevel).template)
	if not plot or not template or not template:IsA("Model") or not template.Archivable then
		return nil
	end
	local building = template:Clone()
	releasePlot(player)
	local newPlot = mountPlot(player, plot.plotId, plot.marker, building)
	player:SetAttribute(Config.ATTR_BUILDING_LEVEL, buildingLevel)
	return newPlot
end

function PlotService.GetPlotForInstance(instance: Instance): PlotRecord?
	local current: Instance? = instance
	while current do
		if current:IsA("Model") then
			local ownerId = current:GetAttribute(Config.ATTR_OWNER_USER_ID)
			if typeof(ownerId) == "number" then
				return plotsByUserId[ownerId]
			end
		end
		current = current.Parent
	end
	return nil
end

function PlotService.IsOwner(player: Player, instance: Instance): boolean
	local plot = PlotService.GetPlotForInstance(instance)
	return plot ~= nil and plot.ownerUserId == player.UserId
end

function PlotService.Init()
	if initialized then
		return
	end
	initialized = true

	getOrCreateActivePlotsFolder()
	refreshMarkers()

	Remotes.Get().RenameStudio.OnServerInvoke = handleRenameStudio
end

return PlotService
