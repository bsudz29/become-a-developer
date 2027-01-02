--!strict

-- Makes playing a game feel like leaving the studio for another game: a joining screen that covers the trip,
-- and no studio windows or buttons until the player comes back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Covers = require(ReplicatedStorage.Shared.Covers)
local CoverPicture = require(script.Parent.CoverPicture)

local FADE_IN_SECONDS = 0.2
local FADE_OUT_SECONDS = 0.4
local DOT_SECONDS = 0.35
local BACKGROUND = Color3.fromRGB(17, 18, 22)
-- The phone's thumbstick and jump button, and the screens used while playing.
local KEPT: { [string]: boolean } = { TouchGui = true, PlaytestUI = true, JoinScreen = true }

export type Info = {
	title: string,
	detail: string,
	gameType: string?,
	cover: Covers.Cover?, -- no picture without one
}

local JoinScreen = {}

local localPlayer = Players.LocalPlayer
local gui: ScreenGui? = nil
local group: CanvasGroup? = nil
local content: Frame? = nil
local dotsConnection: RBXScriptConnection? = nil
local showCount = 0 -- a newer screen cancels an older one's fade

local hidden: { [ScreenGui]: boolean } = {} -- whether each should be showing once the player is back
local hideConnections: { RBXScriptConnection } = {}
local hadPlayerList = false

local function makeLabel(parent: Instance, text: string, y: number, height: number, font: Enum.Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.Font = font
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function fill(frame: Frame, info: Info)
	frame:ClearAllChildren()
	local y = 0
	local cover, gameType = info.cover, info.gameType
	if cover and gameType then
		local picture = CoverPicture.Build(frame)
		picture.viewport.AnchorPoint = Vector2.new(0.5, 0)
		picture.viewport.Position = UDim2.fromScale(0.5, 0)
		picture.viewport.Size = UDim2.fromOffset(272, 153)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = picture.viewport
		picture.show(gameType, cover)
		y = 167
	end
	makeLabel(frame, info.title, y, 32, Enum.Font.GothamBold, 26, Color3.new(1, 1, 1)).Name = "Title"
	makeLabel(frame, info.detail, y + 34, 22, Enum.Font.Gotham, 16, Color3.fromRGB(176, 180, 190)).Name = "Detail"
	local dots = Instance.new("Frame")
	dots.BackgroundTransparency = 1
	dots.AnchorPoint = Vector2.new(0.5, 0)
	dots.Position = UDim2.new(0.5, 0, 0, y + 74)
	dots.Size = UDim2.fromOffset(52, 12)
	dots.Parent = frame
	local each: { Frame } = {}
	for index = 1, 3 do
		local dot = Instance.new("Frame")
		dot.BackgroundColor3 = Color3.new(1, 1, 1)
		dot.BorderSizePixel = 0
		dot.Position = UDim2.fromOffset((index - 1) * 20, 0)
		dot.Size = UDim2.fromOffset(12, 12)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = dot
		dot.Parent = dots
		each[index] = dot
	end
	frame.Size = UDim2.new(1, -40, 0, y + 90)
	if dotsConnection then
		dotsConnection:Disconnect()
	end
	dotsConnection = RunService.Heartbeat:Connect(function()
		local lit = math.floor(os.clock() / DOT_SECONDS) % 3 + 1
		for index, dot in each do
			dot.BackgroundTransparency = if index == lit then 0 else 0.65
		end
	end)
end

-- Yields until the screen covers everything.
function JoinScreen.Show(info: Info)
	local screen, canvas, frame = gui, group, content
	if not screen or not canvas or not frame then
		return
	end
	showCount += 1
	fill(frame, info)
	canvas.GroupTransparency = 1
	screen.Enabled = true
	TweenService:Create(canvas, TweenInfo.new(FADE_IN_SECONDS), { GroupTransparency = 0 }):Play()
	task.wait(FADE_IN_SECONDS + 0.05)
end

-- Fades out without yielding.
function JoinScreen.Hide()
	local screen, canvas, frame = gui, group, content
	if not screen or not canvas or not frame then
		return
	end
	local shown = showCount
	TweenService:Create(canvas, TweenInfo.new(FADE_OUT_SECONDS), { GroupTransparency = 1 }):Play()
	task.delay(FADE_OUT_SECONDS + 0.05, function()
		if showCount ~= shown then
			return
		end
		screen.Enabled = false
		frame:ClearAllChildren()
		if dotsConnection then
			dotsConnection:Disconnect()
			dotsConnection = nil
		end
	end)
end

local function hide(instance: Instance)
	if not instance:IsA("ScreenGui") or KEPT[instance.Name] then
		return
	end
	hidden[instance] = instance.Enabled
	instance.Enabled = false
	-- Something may open it while the player is away. It waits until they are back.
	table.insert(hideConnections, instance:GetPropertyChangedSignal("Enabled"):Connect(function()
		if instance.Enabled then
			hidden[instance] = true
			instance.Enabled = false
		end
	end))
end

function JoinScreen.HideStudio()
	JoinScreen.ShowStudio()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	for _, child in playerGui:GetChildren() do
		hide(child)
	end
	table.insert(hideConnections, playerGui.ChildAdded:Connect(hide))
	hadPlayerList = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end

function JoinScreen.ShowStudio()
	for _, connection in hideConnections do
		connection:Disconnect()
	end
	table.clear(hideConnections)
	for screen, wasShown in hidden do
		if wasShown and screen.Parent then
			screen.Enabled = true
		end
	end
	table.clear(hidden)
	if hadPlayerList then
		hadPlayerList = false
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end
end

function JoinScreen.Init()
	if gui then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "JoinScreen"
	screen.DisplayOrder = 1000
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.Enabled = false
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = "Cover"
	canvas.Active = true -- nothing underneath can be pressed
	canvas.BackgroundColor3 = BACKGROUND
	canvas.BorderSizePixel = 0
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = screen
	local frame = Instance.new("Frame")
	frame.Name = "Content"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Parent = canvas
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	gui, group, content = screen, canvas, frame
end

return JoinScreen
