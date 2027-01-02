--!strict

-- Small copies of a studio owner's friends, for the crowd in the miniature above that studio. Each client loads its
-- own. Anything that can't be loaded is left out, and plain runners fill in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Moves = require(ReplicatedStorage.Shared.Moves)

local MAX_FRIENDS = 3

export type Avatar = { model: Model, root: BasePart, joints: { [string]: Motor6D }, scale: number }

local FriendAvatars = {}

local loaded: { [number]: { Model } } = {} -- by the owner's user ID; fills in as avatars arrive

local function makeModel(userId: number): Model
	local description = Players:GetHumanoidDescriptionFromUserIdAsync(userId)
	local model = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R6)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Sound") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = item.Name == "HumanoidRootPart"
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
		elseif item:IsA("Humanoid") then
			-- It's only there to dress the model.
			item.EvaluateStateMachine = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	model.Name = "Friend"
	return model
end

local function load(ownerUserId: number, models: { Model })
	local ok, page = pcall(function()
		return Players:GetFriendsAsync(ownerUserId):GetCurrentPage()
	end)
	if not ok then
		return
	end
	Random.new():Shuffle(page)
	for index = 1, math.min(MAX_FRIENDS, #page) do
		local made, model = pcall(makeModel, page[index].Id)
		if loaded[ownerUserId] ~= models then
			-- The owner left while this was loading.
			if made then
				model:Destroy()
			end
			return
		elseif made then
			table.insert(models, model)
		end
	end
end

-- The avatars that are ready so far. The first call starts loading them.
function FriendAvatars.Get(ownerUserId: number): { Model }
	local models = loaded[ownerUserId]
	if not models then
		models = {}
		loaded[ownerUserId] = models
		task.spawn(load, ownerUserId, models)
	end
	return models
end

-- Lets go of everyone whose studio isn't in `owners` anymore.
function FriendAvatars.Keep(owners: { [number]: boolean })
	for ownerUserId, models in loaded do
		if not owners[ownerUserId] then
			loaded[ownerUserId] = nil
			for _, model in models do
				model:Destroy()
			end
		end
	end
end

function FriendAvatars.Copy(model: Model, parent: Instance, scale: number): Avatar?
	local copy = model:Clone()
	local root = copy:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	copy:ScaleTo(scale)
	local joints: { [string]: Motor6D } = {}
	for _, item in copy:GetDescendants() do
		if item:IsA("Motor6D") then
			joints[item.Name] = item
		end
	end
	copy.Parent = parent
	return { model = copy, root = root, joints = joints, scale = scale }
end

-- Matches RunnerRig.Pose: `feet` is where the avatar stands, facing its +X.
function FriendAvatars.Pose(avatar: Avatar, feet: CFrame, legSwing: number, celebrate: boolean)
	avatar.root.CFrame = feet * CFrame.new(0, 3 * avatar.scale, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	local function turn(name: string, angle: number)
		local joint = avatar.joints[name]
		if joint then
			joint.Transform = CFrame.Angles(0, 0, angle)
		end
	end
	-- The left and right joints mirror each other, so equal angles swing opposite ways.
	turn("Right Shoulder", if celebrate then math.rad(155) else legSwing)
	turn("Left Shoulder", if celebrate then -math.rad(155) else legSwing)
	turn("Right Hip", -legSwing)
	turn("Left Hip", -legSwing)
end

-- Matches RunnerRig.PoseMove.
function FriendAvatars.PoseMove(avatar: Avatar, feet: CFrame, pose: Moves.Pose)
	avatar.root.CFrame = feet
		* CFrame.new(0, (3 + pose.lift) * avatar.scale, pose.side * avatar.scale)
		* CFrame.Angles(0, pose.turn - math.pi / 2, 0)
		* CFrame.Angles(-pose.lean, 0, -pose.tilt)
	local function turn(name: string, forward: number, out: number)
		local joint = avatar.joints[name]
		if joint then
			joint.Transform = CFrame.Angles(-out, 0, 0) * CFrame.Angles(0, 0, forward)
		end
	end
	turn("Right Shoulder", pose.rightArm, pose.rightOut)
	turn("Left Shoulder", -pose.leftArm, pose.leftOut)
	turn("Right Hip", pose.rightLeg, 0)
	turn("Left Hip", -pose.leftLeg, 0)
end

return FriendAvatars
