--!strict

-- Replaces Roblox's default interaction prompts with taped paper tags.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Paper = require(script.Parent.Paper)

local PromptController = {}

local initialized = false

local function getKeyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "Tap"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (string.gsub(prompt.GamepadKeyCode.Name, "Button", ""))
	end
	local text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return if text ~= "" then text else prompt.KeyboardKeyCode.Name
end

local function showPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	local parent = prompt.Parent
	if not parent or not (parent:IsA("PVInstance") or parent:IsA("Attachment")) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PaperPrompt"
	gui.Active = true
	gui.Adornee = parent
	gui.AlwaysOnTop = true
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(260, 56)
	gui.SizeOffset = Vector2.new(prompt.UIOffset.X / 260, prompt.UIOffset.Y / 56)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- The whole tag is a button, so it can be tapped or clicked.
	local tag = Instance.new("TextButton")
	tag.Name = "Tag"
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.AutoButtonColor = false
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.BackgroundColor3 = Paper.TAPE
	tag.BorderSizePixel = 0
	tag.Position = UDim2.fromScale(0.5, 0.5)
	tag.Rotation = -1.4
	tag.Size = UDim2.fromOffset(0, 46)
	tag.Text = ""
	tag.Parent = gui
	Paper.Border(tag, Color3.fromRGB(150, 138, 100), 1)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = tag
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 9)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Parent = tag

	local key = Paper.Label(tag, getKeyText(prompt, inputType), Paper.MARKER, 20, Paper.CARD)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.BackgroundColor3 = Paper.INK
	key.BackgroundTransparency = 0
	key.Size = UDim2.fromOffset(32, 32)
	key.TextXAlignment = Enum.TextXAlignment.Center

	local hasObject = prompt.ObjectText ~= ""
	local text = Paper.Label(tag, "", Paper.HAND, 18, Paper.INK)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.LayoutOrder = 2
	text.LineHeight = 0.9
	text.Size = UDim2.fromOffset(0, 42)
	local function refreshText()
		text.Text = if hasObject then `{prompt.ObjectText}\n{prompt.ActionText}` else prompt.ActionText
	end
	refreshText()

	tag.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldBegin()
		end
	end)
	tag.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldEnd()
		end
	end)
	local changed = prompt:GetPropertyChangedSignal("ActionText"):Connect(refreshText)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	prompt.PromptHidden:Once(function()
		changed:Disconnect()
		gui:Destroy()
	end)
end

function PromptController.Init()
	if initialized then
		return
	end
	initialized = true

	local function useCustomStyle(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			instance.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			showPrompt(prompt, inputType)
		end
	end)
	Workspace.DescendantAdded:Connect(useCustomStyle)
	for _, descendant in Workspace:GetDescendants() do
		useCustomStyle(descendant)
	end
end

return PromptController
