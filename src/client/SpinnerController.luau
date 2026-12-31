--!strict

-- Turns decorative models (such as the store's roof fan) on this client only.
-- Distant models can stream in piece by piece, so every position comes from saved attributes, never from
-- where the parts happen to be: SpinPivot on the model, and SpinOffset on each part.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local SpinnerController = {}

local MAX_DISTANCE = 300
local DEFAULT_SPEED = 45
local initialized = false

function SpinnerController.Init()
	if initialized then
		return
	end
	initialized = true

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		for _, model in CollectionService:GetTagged(Config.SPINNER_TAG) do
			local pivot = model:GetAttribute(Config.ATTR_SPIN_PIVOT)
			if typeof(pivot) ~= "CFrame" or (camera.CFrame.Position - pivot.Position).Magnitude > MAX_DISTANCE then
				continue
			end
			local speed = model:GetAttribute(Config.ATTR_SPIN_SPEED)
			local degrees = os.clock() * (if typeof(speed) == "number" then speed else DEFAULT_SPEED) % 360
			local turned = pivot * CFrame.Angles(0, math.rad(degrees), 0)
			for _, part in model:GetChildren() do
				local offset = part:GetAttribute(Config.ATTR_SPIN_OFFSET)
				if part:IsA("BasePart") and typeof(offset) == "CFrame" then
					part.CFrame = turned * offset
				end
			end
		end
	end)
end

return SpinnerController
