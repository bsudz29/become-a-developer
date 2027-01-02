--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

export type RemoteSet = {
	Folder: Folder,
	ConnectCable: RemoteEvent,
	DisconnectCable: RemoteEvent,
	PlotStateUpdated: RemoteEvent,
	GetPlotState: RemoteFunction,
	PublishGame: RemoteFunction,
	SelectGame: RemoteFunction,
	ReleaseUpdate: RemoteFunction,
	FinishSprint: RemoteFunction,
	SetTheme: RemoteFunction,
	SetToggle: RemoteFunction,
	SaveCover: RemoteFunction,
	SetHolding: RemoteFunction,
	StartLaunch: RemoteFunction,
	StartPlaytest: RemoteEvent,
	FinishPlaytest: RemoteFunction,
	HostingStateUpdated: RemoteEvent,
	GetHostingState: RemoteFunction,
	RenameStudio: RemoteFunction,
	MoveUp: RemoteFunction,
	RequestPurchase: RemoteFunction,
	RequestPlaceItem: RemoteFunction,
	RequestMoveDevice: RemoteFunction,
	CarriedItemUpdated: RemoteEvent,
	GetCarriedItem: RemoteFunction,
	HireDev: RemoteFunction,
	RecordMove: RemoteFunction,
	BuyParts: RemoteFunction,
	OrderHardware: RemoteFunction,
	PickUpDelivery: RemoteFunction,
	InstallPart: RemoteFunction,
	RemovePart: RemoteFunction,
	SetMachinePower: RemoteFunction,
	BuildStateUpdated: RemoteEvent,
	GetBuildState: RemoteFunction,
	GetKiosk: RemoteFunction,
	StartVisit: RemoteFunction,
	SetLike: RemoteFunction,
	SendTip: RemoteFunction,
	KioskNotice: RemoteEvent,
	PlaqueEarned: RemoteEvent,
}

local cachedRemotes: RemoteSet? = nil

local function getOrCreateChild(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if RunService:IsServer() then
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = parent
		return inst
	end
	return parent:WaitForChild(name)
end

local function getRemotes(): RemoteSet
	if cachedRemotes then
		return cachedRemotes
	end

	local folder: Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			folder = existing
		else
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end

	local remotes: RemoteSet = {
		Folder = folder,
		ConnectCable = getOrCreateChild(folder, "RemoteEvent", "ConnectCable") :: RemoteEvent,
		DisconnectCable = getOrCreateChild(folder, "RemoteEvent", "DisconnectCable") :: RemoteEvent,
		PlotStateUpdated = getOrCreateChild(folder, "RemoteEvent", "PlotStateUpdated") :: RemoteEvent,
		GetPlotState = getOrCreateChild(folder, "RemoteFunction", "GetPlotState") :: RemoteFunction,
		PublishGame = getOrCreateChild(folder, "RemoteFunction", "PublishGame") :: RemoteFunction,
		SelectGame = getOrCreateChild(folder, "RemoteFunction", "SelectGame") :: RemoteFunction,
		ReleaseUpdate = getOrCreateChild(folder, "RemoteFunction", "ReleaseUpdate") :: RemoteFunction,
		FinishSprint = getOrCreateChild(folder, "RemoteFunction", "FinishSprint") :: RemoteFunction,
		SetTheme = getOrCreateChild(folder, "RemoteFunction", "SetTheme") :: RemoteFunction,
		SetToggle = getOrCreateChild(folder, "RemoteFunction", "SetToggle") :: RemoteFunction,
		SaveCover = getOrCreateChild(folder, "RemoteFunction", "SaveCover") :: RemoteFunction,
		SetHolding = getOrCreateChild(folder, "RemoteFunction", "SetHolding") :: RemoteFunction,
		StartLaunch = getOrCreateChild(folder, "RemoteFunction", "StartLaunch") :: RemoteFunction,
		StartPlaytest = getOrCreateChild(folder, "RemoteEvent", "StartPlaytest") :: RemoteEvent,
		FinishPlaytest = getOrCreateChild(folder, "RemoteFunction", "FinishPlaytest") :: RemoteFunction,
		HostingStateUpdated = getOrCreateChild(folder, "RemoteEvent", "HostingStateUpdated") :: RemoteEvent,
		GetHostingState = getOrCreateChild(folder, "RemoteFunction", "GetHostingState") :: RemoteFunction,
		RenameStudio = getOrCreateChild(folder, "RemoteFunction", "RenameStudio") :: RemoteFunction,
		MoveUp = getOrCreateChild(folder, "RemoteFunction", "MoveUp") :: RemoteFunction,
		RequestPurchase = getOrCreateChild(folder, "RemoteFunction", "RequestPurchase") :: RemoteFunction,
		RequestPlaceItem = getOrCreateChild(folder, "RemoteFunction", "RequestPlaceItem") :: RemoteFunction,
		RequestMoveDevice = getOrCreateChild(folder, "RemoteFunction", "RequestMoveDevice") :: RemoteFunction,
		CarriedItemUpdated = getOrCreateChild(folder, "RemoteEvent", "CarriedItemUpdated") :: RemoteEvent,
		GetCarriedItem = getOrCreateChild(folder, "RemoteFunction", "GetCarriedItem") :: RemoteFunction,
		HireDev = getOrCreateChild(folder, "RemoteFunction", "HireDev") :: RemoteFunction,
		RecordMove = getOrCreateChild(folder, "RemoteFunction", "RecordMove") :: RemoteFunction,
		BuyParts = getOrCreateChild(folder, "RemoteFunction", "BuyParts") :: RemoteFunction,
		OrderHardware = getOrCreateChild(folder, "RemoteFunction", "OrderHardware") :: RemoteFunction,
		PickUpDelivery = getOrCreateChild(folder, "RemoteFunction", "PickUpDelivery") :: RemoteFunction,
		InstallPart = getOrCreateChild(folder, "RemoteFunction", "InstallPart") :: RemoteFunction,
		RemovePart = getOrCreateChild(folder, "RemoteFunction", "RemovePart") :: RemoteFunction,
		SetMachinePower = getOrCreateChild(folder, "RemoteFunction", "SetMachinePower") :: RemoteFunction,
		BuildStateUpdated = getOrCreateChild(folder, "RemoteEvent", "BuildStateUpdated") :: RemoteEvent,
		GetBuildState = getOrCreateChild(folder, "RemoteFunction", "GetBuildState") :: RemoteFunction,
		GetKiosk = getOrCreateChild(folder, "RemoteFunction", "GetKiosk") :: RemoteFunction,
		StartVisit = getOrCreateChild(folder, "RemoteFunction", "StartVisit") :: RemoteFunction,
		SetLike = getOrCreateChild(folder, "RemoteFunction", "SetLike") :: RemoteFunction,
		SendTip = getOrCreateChild(folder, "RemoteFunction", "SendTip") :: RemoteFunction,
		KioskNotice = getOrCreateChild(folder, "RemoteEvent", "KioskNotice") :: RemoteEvent,
		PlaqueEarned = getOrCreateChild(folder, "RemoteEvent", "PlaqueEarned") :: RemoteEvent,
	}

	cachedRemotes = remotes
	return remotes
end

return {
	Get = getRemotes,
}
