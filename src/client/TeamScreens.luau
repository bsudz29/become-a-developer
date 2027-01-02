--!strict

-- What's on a hired developer's monitor: code, blocks, paint, and so on. Each returns a function that moves it.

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

-- A level plan: rooms that appear, then a path through them.
local function plan(screen: Frame): Step
	screen.BackgroundColor3 = rgb(36, 74, 128)
	for index = 1, 8 do
		box(screen, index * 21, 0, 1, SIZE.Y, rgb(58, 98, 156))
		box(screen, 0, index * 14, SIZE.X, 1, rgb(58, 98, 156))
	end
	local rooms: { Frame } = {}
	for _, room in { { 16, 62, 40, 36 }, { 70, 62, 44, 36 }, { 70, 14, 44, 34 }, { 128, 14, 46, 84 } } do
		local frame = box(screen, room[1], room[2], room[3], room[4], rgb(222, 232, 246))
		table.insert(rooms, frame)
	end
	local dots: { Frame } = {}
	for _, spot in { { 33, 77 }, { 60, 77 }, { 89, 77 }, { 89, 52 }, { 89, 28 }, { 118, 28 }, { 148, 28 }, { 148, 76 } } do
		table.insert(dots, box(screen, spot[1], spot[2], 7, 7, rgb(226, 72, 66)))
	end
	return function(clock: number)
		local drawn = clock * 1.3 % (#rooms + #dots + 3)
		for index, room in rooms do
			room.Visible = drawn >= index
		end
		for index, dot in dots do
			dot.Visible = drawn >= #rooms + index
		end
	end
end

-- A chart that keeps climbing.
local function chart(screen: Frame): Step
	screen.BackgroundColor3 = rgb(250, 250, 252)
	box(screen, 16, 98, 164, 3, rgb(150, 156, 170))
	box(screen, 16, 10, 3, 90, rgb(150, 156, 170))
	local bars: { Frame } = {}
	for index = 1, 7 do
		local bar = box(screen, 4 + index * 22, 98, 15, 10, if index == 7 then rgb(238, 120, 60) else rgb(76, 140, 226))
		bar.AnchorPoint = Vector2.new(0, 1)
		table.insert(bars, bar)
	end
	return function(clock: number)
		local grown = clock * 1.5 % (#bars + 3)
		for index, bar in bars do
			bar.Size = UDim2.fromOffset(15, (10 + index * 10.5) * math.clamp(grown - index + 1, 0, 1))
		end
	end
end

-- A chat, with messages coming in from fans.
local function chat(screen: Frame): Step
	screen.BackgroundColor3 = rgb(244, 238, 250)
	local widths, colors = { 96, 72, 112, 60, 88 }, { rgb(240, 128, 148), rgb(110, 150, 236), rgb(92, 190, 130) }
	local lines: { Frame } = {}
	for index, width in widths do
		local isReply = index % 2 == 0
		local bubble = box(screen, if isReply then 178 - width else 12, 8 + (index - 1) * 21, width, 15, colors[(index - 1) % #colors + 1])
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = bubble
		table.insert(lines, bubble)
	end
	return function(clock: number)
		local sent = clock * 1.1 % (#lines + 2)
		for index, line in lines do
			line.Visible = sent >= index - 0.5
		end
	end
end

-- A rack of servers with blinking lights.
local function servers(screen: Frame): Step
	screen.BackgroundColor3 = rgb(20, 26, 32)
	local lights: { Frame } = {}
	for row = 0, 4 do
		box(screen, 24, 10 + row * 20, 142, 15, rgb(56, 66, 78))
		for index = 0, 5 do
			table.insert(lights, box(screen, 34 + index * 12, 15 + row * 20, 6, 5, rgb(86, 226, 130)))
		end
		box(screen, 118, 16 + row * 20, 38, 3, rgb(96, 110, 126))
	end
	return function(clock: number)
		for index, light in lights do
			light.BackgroundTransparency = if math.noise(clock * 2.4, index * 3.7) > -0.1 then 0 else 0.75
		end
	end
end

local SCREENS: { [string]: (Frame) -> Step } = {
	scripter = code,
	builder = blocks,
	artist = paint,
	sound_designer = sound,
	game_designer = plan,
	marketer = chart,
	community_manager = chat,
	server_engineer = servers,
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
