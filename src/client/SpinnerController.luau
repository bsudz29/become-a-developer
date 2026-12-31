--!strict

-- Turns decorative models (such as the store's roof fan) on this client only.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local SpinnerController = {}

local MAX_DISTANCE = 300
local initialized = false
local restingPivots: { [Model]: CFrame } = {}

function SpinnerController.Init()
	if initialized then
		return
	end
	initialized = true

	local function add(instance: Instance)
		if instance:IsA("Model") then
			restingPivots[instance] = instance:GetPivot()
		end
	end
	for _, instance in CollectionService:GetTagged(Config.SPINNER_TAG) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(Config.SPINNER_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.SPINNER_TAG):Connect(function(instance)
		restingPivots[instance :: Model] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		for model, pivot in restingPivots do
			if (camera.CFrame.Position - pivot.Position).Magnitude < MAX_DISTANCE then
				local speed = model:GetAttribute(Config.ATTR_SPIN_SPEED)
				local degrees = os.clock() * (if typeof(speed) == "number" then speed else 45) % 360
				model:PivotTo(pivot * CFrame.Angles(0, math.rad(degrees), 0))
			end
		end
	end)
end

return SpinnerController
