--!strict

-- The shack's hand-made UI style: paper, sticky notes, cardboard, tape, pins, and marker.

local Paper = {
	STICKY = Color3.fromRGB(255, 232, 115),
	CARD = Color3.fromRGB(253, 251, 241),
	PHOTO = Color3.fromRGB(248, 246, 239),
	TAPE = Color3.fromRGB(239, 230, 194),
	CARDBOARD = Color3.fromRGB(190, 144, 95),
	CORK = Color3.fromRGB(178, 126, 74),
	WOOD = Color3.fromRGB(91, 58, 32),
	INK = Color3.fromRGB(38, 33, 28),
	MUTED = Color3.fromRGB(100, 88, 74),
	GREEN = Color3.fromRGB(38, 112, 45),
	RED = Color3.fromRGB(176, 42, 28),
	BLUE = Color3.fromRGB(38, 80, 134),
	GREEN_TAG = Color3.fromRGB(52, 138, 60),
	RED_TAG = Color3.fromRGB(184, 58, 44),
	OFF_TAG = Color3.fromRGB(150, 138, 118),
	MARKER = Enum.Font.PermanentMarker, -- capitals only; for headings, prices, and buttons
	HAND = Enum.Font.PatrickHand, -- for anything longer
}

export type Sheet = { holder: Frame, sheet: Frame }

local TAPE_TRANSPARENCY = 0.12

local function makeFrame(parent: Instance, name: string, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function round(parent: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = parent
end

-- A sheet with a soft shadow. Move and rotate `holder`; put content in `sheet`.
function Paper.Sheet(parent: Instance, name: string, color: Color3, rotation: number): Sheet
	local holder = makeFrame(parent, name, color)
	holder.BackgroundTransparency = 1
	holder.Rotation = rotation
	local shadow = makeFrame(holder, "Shadow", Color3.new(0, 0, 0))
	shadow.BackgroundTransparency = 0.72
	shadow.Position = UDim2.fromOffset(3, 5)
	shadow.Size = UDim2.fromScale(1, 1)
	local sheet = makeFrame(holder, "Sheet", color)
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.ZIndex = 2
	return { holder = holder, sheet = sheet }
end

function Paper.Tape(parent: Instance, position: UDim2, rotation: number, width: number)
	local tape = makeFrame(parent, "Tape", Color3.fromRGB(233, 220, 174))
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.BackgroundTransparency = TAPE_TRANSPARENCY
	tape.Position = position
	tape.Rotation = rotation
	tape.Size = UDim2.fromOffset(width, 20)
	tape.ZIndex = 5
end

function Paper.Pin(parent: Instance, position: UDim2)
	local pin = makeFrame(parent, "Pin", Color3.fromRGB(198, 42, 28))
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = position
	pin.Size = UDim2.fromOffset(15, 15)
	pin.ZIndex = 5
	round(pin)
	local shine = makeFrame(pin, "Shine", Color3.fromRGB(255, 176, 164))
	shine.Position = UDim2.fromOffset(4, 3)
	shine.Size = UDim2.fromOffset(4, 4)
	round(shine)
end

function Paper.Label(parent: Instance, text: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

-- Draws an outline around a button or box. A plain UIStroke would outline its text instead.
function Paper.Border(parent: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.LineJoinMode = Enum.LineJoinMode.Miter
	stroke.Thickness = thickness
	stroke.Parent = parent
end

function Paper.StyleButton(button: TextButton, color: Color3)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Paper.MARKER
	button.TextColor3 = Color3.new(1, 1, 1)
	Paper.Border(button, Paper.CARD, 2)
end

function Paper.Button(parent: Instance, name: string, text: string, size: number, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.TextSize = size
	Paper.StyleButton(button, color)
	button.Parent = parent
	return button
end

-- 272 seconds becomes 4:32.
function Paper.Clock(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- 18720 seconds becomes 5h 12m. The last hour counts down by the second.
function Paper.Countdown(seconds: number): string
	if seconds <= 3600 then
		return Paper.Clock(seconds)
	end
	local minutes = math.ceil(seconds / 60)
	return `{minutes // 60}h {minutes % 60}m`
end

-- 12500 -> "$12,500"
function Paper.Money(amount: number): string
	local digits = string.reverse(tostring(math.floor(amount)))
	local grouped = string.reverse((string.gsub(digits, "(%d%d%d)", "%1,")))
	return `${(string.gsub(grouped, "^,", ""))}`
end

-- Turns a plain panel into a taped-up piece of paper.
function Paper.StylePanel(panel: GuiObject, color: Color3)
	panel.BackgroundColor3 = color
	panel.BackgroundTransparency = 0
	panel.BorderSizePixel = 0
	Paper.Border(panel, color:Lerp(Color3.new(0, 0, 0), 0.32), 1)
end

-- Flecks that make a flat brown frame read as cork. The seed keeps them in the same place every time.
function Paper.Cork(parent: Instance, count: number)
	local random = Random.new(7)
	for _ = 1, count do
		local isDark = random:NextNumber() < 0.6
		local fleck = makeFrame(parent, "Fleck", if isDark then Color3.fromRGB(118, 74, 36) else Color3.fromRGB(214, 168, 112))
		fleck.BackgroundTransparency = random:NextNumber(0.35, 0.75)
		fleck.Position = UDim2.fromScale(random:NextNumber(), random:NextNumber())
		fleck.Rotation = random:NextNumber(0, 180)
		fleck.Size = UDim2.fromOffset(random:NextInteger(3, 11), random:NextInteger(2, 4))
		round(fleck)
	end
end

return Paper
