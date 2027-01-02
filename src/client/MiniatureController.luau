--!strict

-- Shows each nearby studio's game above it. Every client builds and moves its own copies, only for studios in range.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ShownGame = require(ReplicatedStorage.Shared.ShownGame)
local FriendAvatars = require(script.Parent.FriendAvatars)
local GameMiniature = require(script.Parent.GameMiniature)

type Entry = { miniature: GameMiniature.Miniature, text: string, ownerUserId: number, waited: number }

local SHOW_DISTANCE = 130
local HIDE_DISTANCE = 150 -- a little farther, so one at the edge doesn't flicker
local CHECK_SECONDS = 0.5
local FRAME_SECONDS = 1 / 30
local CLOSE = 40 -- always keeps moving this near, even with its middle off screen

local MiniatureController = {}

local entries: { [Model]: Entry } = {}
local initialized = false

local function getCameraPosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function remove(plot: Model)
	local entry = entries[plot]
	if entry then
		entries[plot] = nil
		entry.miniature.destroy()
	end
end

-- Brings one plot's miniature up to date. Returns true if it built one, which takes a moment.
local function check(plot: Model, parent: Folder): boolean
	local text, ownerUserId = plot:GetAttribute(Config.ATTR_SHOWN_GAME), plot:GetAttribute(Config.ATTR_OWNER_USER_ID)
	local entry = entries[plot]
	local distance = (plot:GetPivot().Position - getCameraPosition()).Magnitude
	if typeof(text) ~= "string" or typeof(ownerUserId) ~= "number" or distance > (if entry then HIDE_DISTANCE else SHOW_DISTANCE) then
		remove(plot)
		return false
	elseif entry and entry.text == text then
		return false
	end
	local shown = ShownGame.Read(text)
	remove(plot)
	if not shown then
		return false
	end
	local offset = plot:GetAttribute(Config.ATTR_MINIATURE_OFFSET)
	local frame = plot:GetPivot() * CFrame.new(if typeof(offset) == "Vector3" then offset else Vector3.zero)
	entries[plot] = {
		miniature = GameMiniature.New(parent, frame, shown),
		text = text,
		ownerUserId = ownerUserId,
		waited = FRAME_SECONDS, -- people appear on the first frame
	}
	return true
end

local function checkAll(parent: Folder)
	local plots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	local owners: { [number]: boolean } = {}
	for _, plot in if plots then plots:GetChildren() else {} do
		local ownerUserId = plot:GetAttribute(Config.ATTR_OWNER_USER_ID)
		if typeof(ownerUserId) == "number" then
			owners[ownerUserId] = true
		end
		if plot:IsA("Model") and check(plot, parent) then
			task.wait() -- one a frame
		end
	end
	for plot in entries do
		if not plot.Parent then
			remove(plot)
		end
	end
	FriendAvatars.Keep(owners)
end

local function stepAll(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	for plot, entry in entries do
		entry.waited += dt
		if entry.waited < FRAME_SECONDS then
			continue
		end
		local _, isOnScreen = camera:WorldToViewportPoint(entry.miniature.position)
		if not isOnScreen and (entry.miniature.position - camera.CFrame.Position).Magnitude > CLOSE then
			continue
		end
		local players = plot:GetAttribute(Config.ATTR_SHOWN_PLAYERS)
		entry.miniature.step(
			math.min(entry.waited, 0.25),
			if typeof(players) == "number" then players else 0,
			FriendAvatars.Get(entry.ownerUserId)
		)
		entry.waited = 0
	end
end

function MiniatureController.Init()
	if initialized then
		return
	end
	initialized = true

	local parent = Instance.new("Folder")
	parent.Name = "Miniatures"
	parent.Parent = Workspace

	task.spawn(function()
		while true do
			checkAll(parent)
			task.wait(CHECK_SECONDS)
		end
	end)
	RunService.RenderStepped:Connect(stepAll)
end

return MiniatureController
