--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

type PortTarget = {
	attachment: Attachment,
	deviceId: string,
	portId: string,
	portType: Types.PortType,
}

local WiringController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local currentSnapshot: Types.PlotSnapshot? = nil

local activeStartPort: PortTarget? = nil
local previewAnchor: BasePart? = nil
local previewStartAtt: Attachment? = nil
local previewEndAtt: Attachment? = nil
local previewBeam: Beam? = nil
local renderConn: RBXScriptConnection? = nil
local portMarkers: { [Attachment]: BillboardGui } = {}

local function makePortKey(deviceId: string, portId: string): string
	return `{deviceId}:{portId}`
end

local function isPortOccupied(deviceId: string, portId: string): (boolean, boolean)
	if not currentSnapshot then
		return false, false
	end
	local key = makePortKey(deviceId, portId)
	for _, conn in currentSnapshot.connections do
		local keyA = makePortKey(conn.a.deviceId, conn.a.portId)
		local keyB = makePortKey(conn.b.deviceId, conn.b.portId)
		if keyA == key or keyB == key then
			return true, conn.locked
		end
	end
	return false, false
end

local function getPortTarget(attachment: Attachment): PortTarget?
	local ownerId = attachment:GetAttribute(Config.ATTR_OWNER_USER_ID)
	if ownerId ~= localPlayer.UserId then
		return nil
	end
	local deviceId = attachment:GetAttribute(Config.ATTR_DEVICE_ID)
	local portId = attachment:GetAttribute(Config.ATTR_PORT_ID)
	local portType = attachment:GetAttribute(Config.ATTR_PORT_TYPE)
	if typeof(deviceId) ~= "string" or typeof(portId) ~= "string" then
		return nil
	end
	if portType ~= "Power" and portType ~= "Ethernet" then
		return nil
	end
	return {
		attachment = attachment,
		deviceId = deviceId,
		portId = portId,
		portType = portType :: Types.PortType,
	}
end

local function getOrCreateMarker(attachment: Attachment, portType: Types.PortType): BillboardGui
	local existing = portMarkers[attachment]
	if existing and existing.Parent then
		return existing
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "PortMarker"
	gui.Size = UDim2.fromOffset(18, 18)
	gui.AlwaysOnTop = true
	gui.MaxDistance = Config.PORT_INTERACT_DISTANCE + 8
	gui.Adornee = attachment

	local dot = Instance.new("TextLabel")
	dot.Name = "Dot"
	dot.Size = UDim2.fromScale(1, 1)
	dot.BackgroundColor3 = Config.CABLE_COLORS[portType]
	dot.BorderSizePixel = 0
	dot.Font = Enum.Font.GothamBlack
	dot.Text = if portType == "Power" then "⚡" else "E"
	dot.TextColor3 = Color3.fromRGB(16, 18, 24)
	dot.TextSize = 11
	dot.Parent = gui

	local corner = Instance.new("UICorner")
	-- Distinguish shapes as well as color: rounded square for Power, circle for Ethernet
	corner.CornerRadius = if portType == "Power" then UDim.new(0, 4) else UDim.new(1, 0)
	corner.Parent = dot

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = dot

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	portMarkers[attachment] = gui
	return gui
end

local function updatePortHighlights()
	for attachment, gui in portMarkers do
		if not attachment.Parent then
			gui:Destroy()
			portMarkers[attachment] = nil
		end
	end

	for _, instance in CollectionService:GetTagged(Config.PORT_TAG) do
		if not instance:IsA("Attachment") then
			continue
		end
		local target = getPortTarget(instance)
		if not target then
			local old = portMarkers[instance]
			if old then
				old:Destroy()
				portMarkers[instance] = nil
			end
			continue
		end

		local gui = getOrCreateMarker(instance, target.portType)
		local dot = gui:FindFirstChild("Dot")
		if dot and dot:IsA("TextLabel") then
			local occupied = isPortOccupied(target.deviceId, target.portId)
			if activeStartPort then
				if activeStartPort.attachment == instance then
					dot.BackgroundColor3 = Color3.new(1, 1, 1)
					gui.Size = UDim2.fromOffset(22, 22)
				elseif activeStartPort.portType == target.portType and not occupied then
					dot.BackgroundColor3 = Config.HIGHLIGHT_COMPATIBLE_COLOR
					gui.Size = UDim2.fromOffset(22, 22)
				else
					dot.BackgroundColor3 = Config.HIGHLIGHT_OCCUPIED_COLOR
					gui.Size = UDim2.fromOffset(14, 14)
				end
			else
				dot.BackgroundColor3 = Config.CABLE_COLORS[target.portType]
				gui.Size = if occupied then UDim2.fromOffset(16, 16) else UDim2.fromOffset(20, 20)
			end
		end
	end
end

local function findNearestPortToRay(screenPos: Vector2): PortTarget?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end

	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local bestTarget: PortTarget? = nil
	local bestScore = 1.6 -- studs from pointer ray

	for _, instance in CollectionService:GetTagged(Config.PORT_TAG) do
		if not instance:IsA("Attachment") then
			continue
		end
		local target = getPortTarget(instance)
		if not target then
			continue
		end

		local worldPos = instance.WorldPosition
		local camDist = (worldPos - camera.CFrame.Position).Magnitude
		if camDist > Config.PORT_INTERACT_DISTANCE + 12 then
			continue
		end

		local toPoint = worldPos - ray.Origin
		local projection = toPoint:Dot(ray.Direction)
		if projection <= 0 then
			continue
		end

		local closestPoint = ray.Origin + ray.Direction * projection
		local distToRay = (worldPos - closestPoint).Magnitude
		if distToRay < bestScore then
			bestScore = distToRay
			bestTarget = target
		end
	end

	return bestTarget
end

local function getPointerWorldPoint(screenPos: Vector2, fallbackPos: Vector3): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return fallbackPos
	end
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if localPlayer.Character then
		params.FilterDescendantsInstances = { localPlayer.Character }
	end
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 40, params)
	if hit then
		return hit.Position
	end
	return ray.Origin + ray.Direction * math.min(12, (fallbackPos - camera.CFrame.Position).Magnitude)
end

local function ensurePreviewObjects()
	if previewAnchor and previewAnchor.Parent then
		return
	end
	local downOrientation = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))

	local anchor = Instance.new("Part")
	anchor.Name = "LocalWirePreviewAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.identity
	anchor.Parent = Workspace

	local a0 = Instance.new("Attachment")
	a0.CFrame = downOrientation
	a0.Parent = anchor

	local a1 = Instance.new("Attachment")
	a1.CFrame = downOrientation
	a1.Parent = anchor

	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = Config.CABLE_WIDTH
	beam.Width1 = Config.CABLE_WIDTH
	beam.CurveSize0 = Config.CABLE_SAG
	beam.CurveSize1 = -Config.CABLE_SAG
	beam.Segments = Config.CABLE_SEGMENTS
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(0.25)
	beam.Enabled = false
	beam.Parent = anchor

	previewAnchor = anchor
	previewStartAtt = a0
	previewEndAtt = a1
	previewBeam = beam
end

local function stopDragging()
	activeStartPort = nil
	if previewBeam then
		previewBeam.Enabled = false
	end
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	updatePortHighlights()
end

local function startDragging(port: PortTarget)
	ensurePreviewObjects()
	activeStartPort = port

	if previewBeam then
		previewBeam.Color = ColorSequence.new(Config.CABLE_COLORS[port.portType])
		previewBeam.Enabled = true
	end

	if renderConn then
		renderConn:Disconnect()
	end
	renderConn = RunService.RenderStepped:Connect(function()
		local startPort = activeStartPort
		if not startPort or not startPort.attachment.Parent or not previewStartAtt or not previewEndAtt then
			stopDragging()
			return
		end

		local downOrientation = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
		local pointerPos = UserInputService:GetMouseLocation()
		local snapTarget = findNearestPortToRay(pointerPos)
		local endWorldPos = if snapTarget and snapTarget.portType == startPort.portType and snapTarget.attachment ~= startPort.attachment
			then snapTarget.attachment.WorldPosition
			else getPointerWorldPoint(pointerPos, startPort.attachment.WorldPosition)

		previewStartAtt.CFrame = CFrame.new(startPort.attachment.WorldPosition) * downOrientation
		previewEndAtt.CFrame = CFrame.new(endWorldPos) * downOrientation
	end)

	updatePortHighlights()
end

local function handlePointerActivate(screenPos: Vector2)
	if
		localPlayer:GetAttribute("InLayoutEditMode") == true
		or localPlayer:GetAttribute("IsCarryingHardware") == true
	then
		return
	end
	local clickedPort = findNearestPortToRay(screenPos)
	local startPort = activeStartPort

	if not startPort then
		if not clickedPort then
			return
		end
		local occupied, locked = isPortOccupied(clickedPort.deviceId, clickedPort.portId)
		if occupied then
			if not locked then
				Remotes.Get().DisconnectCable:FireServer(clickedPort.deviceId, clickedPort.portId)
			end
			return
		end
		startDragging(clickedPort)
		return
	end

	if not clickedPort or clickedPort.attachment == startPort.attachment then
		stopDragging()
		return
	end

	if clickedPort.portType == startPort.portType then
		local occupied = isPortOccupied(clickedPort.deviceId, clickedPort.portId)
		if not occupied then
			Remotes.Get().ConnectCable:FireServer(
				startPort.deviceId,
				startPort.portId,
				clickedPort.deviceId,
				clickedPort.portId
			)
		end
	end
	stopDragging()
end

function WiringController.GetSnapshot(): Types.PlotSnapshot?
	return currentSnapshot
end

function WiringController.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.PlotStateUpdated.OnClientEvent:Connect(function(snapshot: Types.PlotSnapshot)
		currentSnapshot = snapshot
		updatePortHighlights()
		print(
			`[WiringController] Plot '{snapshot.plotId}' updated: `
				.. `{snapshot.onlineServers} online server(s), {snapshot.totalCapacity} NPC slot(s)`
		)
	end)

	task.spawn(function()
		local initial = remotes.GetPlotState:InvokeServer()
		if initial then
			currentSnapshot = initial :: Types.PlotSnapshot
			updatePortHighlights()
		end
	end)

	CollectionService:GetInstanceAddedSignal(Config.PORT_TAG):Connect(function()
		updatePortHighlights()
	end)
	CollectionService:GetInstanceRemovedSignal(Config.PORT_TAG):Connect(function()
		updatePortHighlights()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			handlePointerActivate(UserInputService:GetMouseLocation())
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Escape then
			if activeStartPort then
				stopDragging()
			end
		end
	end)

	UserInputService.TouchTapInWorld:Connect(function(touchPosition: Vector2, processedByUI: boolean)
		if processedByUI then
			return
		end
		handlePointerActivate(touchPosition)
	end)

	updatePortHighlights()
end

return WiringController
