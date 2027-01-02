--!strict

-- Puts hired developers at their desks. Every client builds and moves its own copies, only for offices in range.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Team = require(ReplicatedStorage.Shared.Team)
local TeamPeople = require(script.Parent.TeamPeople)
local TeamScreens = require(script.Parent.TeamScreens)

type Entry = {
	holder: Folder,
	plot: Instance,
	role: Team.Role,
	person: TeamPeople.Person,
	seat: BasePart,
	stepScreen: (clock: number) -> (),
	bubble: BillboardGui,
	text: TextLabel,
	task: string?, -- the update they're working on
	waited: number,
	offset: number, -- so they don't all type in step
}

local SCALE = 0.92
local SHOW_DISTANCE = 90
local HIDE_DISTANCE = 105 -- a little farther, so one at the edge doesn't flicker
local CHECK_SECONDS = 0.5
local FRAME_SECONDS = 1 / 30
local IDLE_FRAME_SECONDS = 1 / 10

local TeamController = {}

local entries: { [Instance]: Entry } = {}
local initialized = false

local function makeBubble(parent: Instance, head: BasePart): (BillboardGui, TextLabel)
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "TaskBubble"
	bubble.Adornee = head
	bubble.Enabled = false
	bubble.LightInfluence = 0
	bubble.MaxDistance = 45
	bubble.Size = UDim2.fromScale(3, 0.95) -- studs, so bubbles at neighboring desks never overlap
	bubble.StudsOffsetWorldSpace = Vector3.new(0, 1.75, 0)
	bubble.Parent = parent
	local text = Instance.new("TextLabel")
	text.BackgroundColor3 = Color3.new(1, 1, 1)
	text.BorderSizePixel = 0
	text.Font = Enum.Font.ArimoBold
	text.Size = UDim2.fromScale(1, 1)
	text.TextColor3 = Color3.fromRGB(27, 27, 27)
	text.TextScaled = true
	text.Parent = bubble
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = text
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.Parent = text
	return bubble, text
end

local function remove(desk: Instance)
	local entry = entries[desk]
	if entry then
		entries[desk] = nil
		entry.holder:Destroy()
	end
end

local function findPlot(desk: Instance): Instance?
	local current = desk.Parent
	while current and current ~= Workspace do
		if current:GetAttribute(Config.ATTR_OWNER_USER_ID) ~= nil then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function isHired(plot: Instance, roleId: string): boolean
	local team = plot:GetAttribute(Config.ATTR_TEAM)
	return typeof(team) == "string" and table.find(string.split(team, ","), roleId) ~= nil
end

local function build(desk: Instance, parent: Folder): Entry?
	local plot, role = findPlot(desk), Team.Get(desk:GetAttribute(Config.ATTR_ROLE_ID))
	local seat, screen = desk:FindFirstChild("Seat", true), desk:FindFirstChild("Screen", true)
	if not plot or not role or not isHired(plot, role.id)
		or not (seat and seat:IsA("BasePart")) or not (screen and screen:IsA("BasePart"))
	then
		return nil
	end
	local holder = Instance.new("Folder")
	holder.Name = role.id
	local person = TeamPeople.Build(holder, role.id, SCALE)
	if not person then
		return nil
	end
	local bubble, text = makeBubble(holder, person.rig.head)
	holder.Parent = parent
	return {
		holder = holder,
		plot = plot,
		role = role,
		person = person,
		seat = seat,
		stepScreen = TeamScreens.New(holder, screen, role.id),
		bubble = bubble,
		text = text,
		waited = math.huge, -- sits down on the first frame
		offset = table.find(Team.List, role) :: number * 7.3,
	}
end

local function checkAll(parent: Folder)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	for desk, entry in entries do
		if not desk:IsDescendantOf(Workspace) or not entry.seat:IsDescendantOf(desk) or not isHired(entry.plot, entry.role.id) then
			remove(desk)
		end
	end
	for _, desk in CollectionService:GetTagged(Config.TEAM_DESK_TAG) do
		if not desk:IsA("Model") or not desk:IsDescendantOf(Workspace) then
			continue
		end
		local entry = entries[desk]
		local distance = (desk:GetPivot().Position - camera.CFrame.Position).Magnitude
		if distance > (if entry then HIDE_DISTANCE else SHOW_DISTANCE) then
			remove(desk)
		elseif not entry then
			entry = build(desk, parent)
			if entry then
				entries[desk] = entry
			end
		end
		if entry then
			local id = entry.plot:GetAttribute(Config.ATTR_TEAM_TASK)
			local feature = if typeof(id) == "string" then GameTypes.GetFeature(id) else nil
			entry.task = if feature then feature.name else nil
			entry.bubble.Enabled = feature ~= nil
			if feature then
				entry.text.Text = `{entry.role.verb}\n{feature.name}`
			end
		end
	end
end

local function stepAll(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	for _, entry in entries do
		entry.waited += dt
		local isWorking = entry.task ~= nil
		if entry.waited < (if isWorking then FRAME_SECONDS else IDLE_FRAME_SECONDS) then
			continue
		end
		local _, isOnScreen = camera:WorldToViewportPoint(entry.person.rig.head.Position)
		-- Until the first pose, nobody is where the camera could see them.
		if not isOnScreen and entry.waited < 1 then
			continue
		end
		entry.waited = 0
		local clock = now + entry.offset
		TeamPeople.Pose(entry.person, entry.seat.CFrame * CFrame.new(0, entry.seat.Size.Y / 2, 0), isWorking, clock)
		if isWorking then
			entry.stepScreen(clock)
		end
	end
end

function TeamController.Init()
	if initialized then
		return
	end
	initialized = true

	local parent = Instance.new("Folder")
	parent.Name = "TeamPeople"
	parent.Parent = Workspace
	task.spawn(function()
		while true do
			checkAll(parent)
			task.wait(CHECK_SECONDS)
		end
	end)
	RunService.RenderStepped:Connect(stepAll)
end

return TeamController
