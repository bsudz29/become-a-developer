--!strict

-- Plug models for cable ends. The detailed models are Studio-built, in ReplicatedStorage.CablePlugs.
-- Each is built around the socket: -Z points out of it, and the cable starts at CableGeometry.PLUG_LENGTH.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)
local CableGeometry = require(script.Parent.CableGeometry)
local Types = require(script.Parent.Types)

local CablePlugs = {}

local function isPowerSource(attachment: Attachment?): boolean
	local current: Instance? = if attachment then attachment.Parent else nil
	while current do
		local deviceType = current:GetAttribute(Config.ATTR_DEVICE_TYPE)
		if typeof(deviceType) == "string" then
			local override = current:GetAttribute(Config.ATTR_IS_POWER_SOURCE)
			if typeof(override) == "boolean" then
				return override
			end
			return (Config.DEFAULT_POWER_SOURCES :: { [string]: boolean })[deviceType] == true
		end
		current = current.Parent
	end
	return false
end

local function buildPlainPlug(portType: Types.PortType): Model
	local model = Instance.new("Model")
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Material = Enum.Material.SmoothPlastic
	body.Color = CableGeometry.GetJacketColor(portType)
	body.Size = if portType == "Power" then Vector3.new(0.24, 0.24, 0.42) else Vector3.new(0.16, 0.13, 0.42)
	body.CFrame = CFrame.new(0, 0, -0.21)
	body.Parent = model
	return model
end

-- isFarEnd gives the plug for the loose end of a cable that starts at this attachment.
function CablePlugs.Create(portType: Types.PortType, attachment: Attachment?, isFarEnd: boolean?): Model
	local templates = ReplicatedStorage:FindFirstChild(Config.CABLE_PLUGS_FOLDER_NAME)
	local name = if portType == "Ethernet" then "Ethernet" elseif isPowerSource(attachment) ~= (isFarEnd == true) then "PowerWall" else "PowerMachine"
	local template = if templates then templates:FindFirstChild(name) else nil
	local plug = if template and template:IsA("Model") then template:Clone() else buildPlainPlug(portType)
	plug.WorldPivot = CFrame.identity
	for _, part in plug:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	return plug
end

return CablePlugs
