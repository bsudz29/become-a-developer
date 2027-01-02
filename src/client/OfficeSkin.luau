--!strict

-- Turns the shack's paper UI into the office's old game website look after the first rebirth.
-- The other controllers keep using Paper; this swaps their colors and fonts as they appear on screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rebirths = require(ReplicatedStorage.Shared.Rebirths)
local Paper = require(script.Parent.Paper)

local OfficeSkin = {}

local PANEL = Color3.fromRGB(250, 251, 252)
local BUTTON = Color3.fromRGB(227, 230, 235)
local EDGE = Color3.fromRGB(138, 144, 153)
local SITE_BLUE = Color3.fromRGB(109, 153, 203)
local INK = Color3.fromRGB(27, 27, 27)
local SMALLER_TEXT = 0.84 -- Arimo is wider than the handwriting fonts
local INSTALL_SECONDS = 2.6

-- The PC screens have their own designs.
local SKIPPED: { [string]: boolean } = {
	StudioBoard = true,
	StudioBoardBackdrop = true,
	StudioSoftware = true,
	StudioSoftwareBackdrop = true,
	StudioInstaller = true,
	OfficeHud = true,
	WallCover = true,
	KioskFace = true, -- the signs on the street look the same to everyone
}
local PAPER_ONLY: { [string]: boolean } = { Tape = true, Pin = true, Shadow = true }
-- Panels that get the website's blue strip along the top.
local SITE_PANELS: { [string]: boolean } = { Dialog = true, InspectModal = true, ShelfCard = true, Card = true }

local newColors: { [string]: Color3 } = {
	[Paper.STICKY:ToHex()] = Color3.fromRGB(205, 228, 253),
	[Paper.CARD:ToHex()] = PANEL,
	[Paper.PHOTO:ToHex()] = PANEL,
	[Paper.TAPE:ToHex()] = BUTTON,
	[Paper.CARDBOARD:ToHex()] = PANEL,
	[Paper.INK:ToHex()] = INK,
	[Paper.MUTED:ToHex()] = Color3.fromRGB(88, 92, 98),
	[Paper.GREEN:ToHex()] = Color3.fromRGB(19, 122, 35),
	[Paper.RED:ToHex()] = Color3.fromRGB(184, 40, 34),
	[Paper.BLUE:ToHex()] = Color3.fromRGB(0, 86, 163),
	[Paper.GREEN_TAG:ToHex()] = Color3.fromRGB(56, 146, 30),
	[Paper.RED_TAG:ToHex()] = Color3.fromRGB(190, 54, 46),
	[Paper.OFF_TAG:ToHex()] = Color3.fromRGB(112, 116, 123),
}

local localPlayer = Players.LocalPlayer
local initialized = false
local isOffice = false

-- Every new color is outside the table's keys, so converting twice changes nothing.
local function convertColor(object: any, property: string)
	local function convert()
		local new = newColors[(object[property] :: Color3):ToHex()]
		if new then
			object[property] = new
		end
	end
	convert()
	object:GetPropertyChangedSignal(property):Connect(convert)
end

local function addStrip(panel: GuiObject)
	if panel:FindFirstChildOfClass("UIListLayout") or panel:FindFirstChild("SiteStrip") then
		return
	end
	local padding = panel:FindFirstChildOfClass("UIPadding")
	local left = if padding then padding.PaddingLeft.Offset else 0
	local right = if padding then padding.PaddingRight.Offset else 0
	local top = if padding then padding.PaddingTop.Offset else 0
	local strip = Instance.new("Frame")
	strip.Name = "SiteStrip"
	strip.BackgroundColor3 = SITE_BLUE
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(-left, -top)
	strip.Size = UDim2.new(1, left + right, 0, 6)
	strip.Parent = panel
end

local function convert(instance: Instance)
	if instance:IsA("UIStroke") then
		instance.Color = EDGE
		instance.Thickness = 1
		return
	elseif not instance:IsA("GuiObject") then
		return
	end
	if PAPER_ONLY[instance.Name] then
		instance.Visible = false
		return
	end
	if instance.Name ~= "PencilIcon" then
		instance.Rotation = 0
	end
	if SITE_PANELS[instance.Name] then
		addStrip(instance)
	end
	convertColor(instance, "BackgroundColor3")
	if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		convertColor(instance, "TextColor3")
		local function convertFont()
			if instance.Font == Paper.MARKER then
				instance.Font = Enum.Font.ArimoBold
				instance.TextSize = math.floor(instance.TextSize * SMALLER_TEXT + 0.5)
			elseif instance.Font == Paper.HAND then
				instance.Font = Enum.Font.Arimo
				instance.TextSize = math.floor(instance.TextSize * SMALLER_TEXT + 0.5)
			end
		end
		convertFont()
		instance:GetPropertyChangedSignal("Font"):Connect(convertFont)
	end
end

local function convertGui(gui: Instance)
	if SKIPPED[gui.Name] or not gui:IsA("LayerCollector") then
		return
	end
	for _, descendant in gui:GetDescendants() do
		convert(descendant)
	end
	gui.DescendantAdded:Connect(function(descendant)
		-- Wait until the code creating it has set its colors.
		task.defer(convert, descendant)
	end)
end

local function applySkin()
	if isOffice then
		return
	end
	isOffice = true
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	for _, gui in playerGui:GetChildren() do
		convertGui(gui)
	end
	playerGui.ChildAdded:Connect(convertGui)
end

-- A short "installing" window that covers the switch when the player rebirths.
local function showInstaller(message: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "StudioInstaller"
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.BackgroundColor3 = PANEL
	window.BorderSizePixel = 0
	window.Position = UDim2.fromScale(0.5, 0.42)
	window.Size = UDim2.fromOffset(340, 128)
	window.Parent = gui
	Paper.Border(window, EDGE, 1)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(47, 59, 76)
	bar.BorderSizePixel = 0
	bar.Size = UDim2.new(1, 0, 0, 30)
	bar.Parent = window
	local title = Paper.Label(bar, "Blok Studio Setup", Enum.Font.ArimoBold, 15, Color3.new(1, 1, 1))
	title.Position = UDim2.fromOffset(12, 0)
	title.Size = UDim2.new(1, -24, 1, 0)
	local status = Paper.Label(window, message, Enum.Font.Arimo, 15, INK)
	status.Position = UDim2.fromOffset(16, 42)
	status.Size = UDim2.new(1, -32, 0, 24)
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.new(1, 1, 1)
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(16, 78)
	track.Size = UDim2.new(1, -32, 0, 24)
	track.Parent = window
	Paper.Border(track, EDGE, 1)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(51, 153, 255)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	TweenService:Create(fill, TweenInfo.new(INSTALL_SECONDS, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 1) }):Play()
	task.delay(INSTALL_SECONDS, function()
		status.Text = "Done. Open the PC to try it."
		task.wait(1.8)
		gui:Destroy()
	end)
end

function OfficeSkin.Init()
	if initialized then
		return
	end
	initialized = true
	local lastLevel: number? = nil -- nil until the save loads
	if localPlayer:GetAttribute(Config.ATTR_REBIRTH_LEVEL) ~= nil then
		lastLevel = Rebirths.GetLevel(localPlayer)
	end
	local function update()
		local level = Rebirths.GetLevel(localPlayer)
		if level >= 1 then
			-- Going up means the player rebirthed just now, instead of loading into the building.
			if lastLevel and lastLevel < level then
				showInstaller(if level == 1 then "New office, new computers. Installing..." else "Bigger studio, new computers. Installing...")
			end
			applySkin()
		end
		if localPlayer:GetAttribute(Config.ATTR_REBIRTH_LEVEL) ~= nil then
			lastLevel = level
		end
	end
	update()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_REBIRTH_LEVEL):Connect(update)
end

return OfficeSkin
