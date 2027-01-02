--!strict

-- What's on a hired developer's monitor: code, blocks, paint, or sound. Each returns a function that moves it.

local SIZE = Vector2.new(190, 115)
local rgb = Color3.fromRGB

type Step = (clock: number) -> ()

local function box(parent: Instance, x: number, y: number, width: number, height: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.Parent = parent
	return frame
end

-- Lines of code that type themselves in.
local function code(screen: Frame): Step
	screen.BackgroundColor3 = rgb(28, 32, 42)
	local colors = { rgb(198, 120, 221), rgb(97, 175, 239), rgb(152, 195, 121), rgb(229, 192, 123) }
	local indents, widths = { 0, 1, 1, 2, 2, 1, 0 }, { 84, 110, 66, 92, 50, 74, 32 }
	local lines: { Frame } = {}
	for index, width in widths do
		table.insert(lines, box(screen, 12 + indents[index] * 16, 9 + (index - 1) * 15, width, 7, colors[(index - 1) % #colors + 1]))
	end
	return function(clock: number)
		local typed = clock * 1.6 % (#lines + 2)
		for index, line in lines do
			line.Size = UDim2.fromOffset(widths[index] * math.clamp(typed - index + 1, 0, 1), 7)
		end
	end
end

-- Blocks that stack up into a little tower.
local function blocks(screen: Frame): Step
	screen.BackgroundColor3 = rgb(150, 204, 240)
	box(screen, 0, 97, SIZE.X, 18, rgb(98, 176, 84))
	local colors = { rgb(214, 74, 66), rgb(246, 200, 46), rgb(70, 130, 214) }
	local stack: { Frame } = {}
	for index = 0, 8 do
		table.insert(stack, box(screen, 44 + index % 3 * 35, 72 - index // 3 * 26, 32, 24, colors[(index + index // 3) % 3 + 1]))
	end
	return function(clock: number)
		local placed = clock * 1.4 % (#stack + 3)
		for index, block in stack do
			block.Visible = placed >= index
		end
	end
end

-- A landscape being painted in, one color at a time.
local function paint(screen: Frame): Step
	screen.BackgroundColor3 = rgb(250, 247, 240)
	local sky = box(screen, 34, 8, 148, 62, rgb(255, 196, 140))
	local hills = box(screen, 34, 62, 148, 45, rgb(146, 108, 190))
	local sun = box(screen, 120, 22, 30, 30, rgb(255, 232, 120))
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = sun
	for index, color in { rgb(255, 196, 140), rgb(146, 108, 190), rgb(255, 232, 120), rgb(232, 96, 120) } do
		box(screen, 8, 10 + (index - 1) * 25, 18, 18, color)
	end
	return function(clock: number)
		local painted = clock * 0.55 % 4
		sky.Size = UDim2.fromOffset(148 * math.clamp(painted, 0, 1), 62)
		hills.Size = UDim2.fromOffset(148 * math.clamp(painted - 1, 0, 1), 45)
		sun.Visible = painted > 2.2
	end
end

-- A sound wave.
local function sound(screen: Frame): Step
	screen.BackgroundColor3 = rgb(24, 30, 36)
	local bars: { Frame } = {}
	for index = 1, 17 do
		local bar = box(screen, index * 10, SIZE.Y / 2, 6, 20, if index % 2 == 0 then rgb(86, 214, 150) else rgb(60, 176, 214))
		bar.AnchorPoint = Vector2.new(0, 0.5)
		table.insert(bars, bar)
	end
	return function(clock: number)
		for index, bar in bars do
			local height = 12 + 72 * math.abs(math.sin(clock * 3 + index * 0.9) * math.sin(clock * 1.3 + index * 0.35))
			bar.Size = UDim2.fromOffset(6, height)
		end
	end
end

local SCREENS: { [string]: (Frame) -> Step } = {
	scripter = code,
	builder = blocks,
	artist = paint,
	sound_designer = sound,
}

local TeamScreens = {}

-- Draws on the front of `monitor`. The picture stays wherever it is until stepped again.
function TeamScreens.New(parent: Instance, monitor: BasePart, roleId: string): Step
	local gui = Instance.new("SurfaceGui")
	gui.Name = "TeamScreen"
	gui.Adornee = monitor
	gui.CanvasSize = SIZE
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.MaxDistance = 70
	gui.Parent = parent
	local screen = box(gui, 0, 0, SIZE.X, SIZE.Y, rgb(28, 32, 42))
	screen.ClipsDescendants = true
	return SCREENS[roleId](screen)
end

return TeamScreens
