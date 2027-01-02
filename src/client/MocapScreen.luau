--!strict

-- The big screen behind the motion capture stage. It draws whoever is performing as a stick figure, from where their
-- avatar's joints really are. With nobody there it shows a figure with its arms out.

local Players = game:GetService("Players")

export type Screen = {
	step: (character: Model?, title: string?) -> (), -- `title` is the move being recorded
	destroy: () -> (),
}
type Bone = { from: Vector3, to: Vector3 }

local PIXELS_PER_STUD = 40
local FIGURE_HEIGHT = 7.2 -- studs, filling the screen from top to bottom
local LINE = Color3.fromRGB(86, 232, 214)
local DOT = Color3.fromRGB(255, 255, 255)
local RED = Color3.fromRGB(255, 74, 66)
local MOST_BONES = 14

local MocapScreen = {}

local function getEnd(part: BasePart, side: number): Vector3
	return part.CFrame * Vector3.new(0, part.Size.Y / 2 * side, 0)
end

-- Works for avatars with 15 parts or 6. A missing part just leaves its lines out.
function MocapScreen.GetBones(character: Model): { Bone }
	local function find(name: string): BasePart?
		local part = character:FindFirstChild(name)
		return if part and part:IsA("BasePart") then part else nil
	end
	local bones: { Bone } = {}
	local chest, hips, head = find("UpperTorso") or find("Torso"), find("LowerTorso") or find("Torso"), find("Head")
	if not chest or not hips then
		return bones
	end
	local neck = getEnd(chest, 0.9)
	local waist = if chest == hips then getEnd(chest, -1) else hips.Position
	if head then
		table.insert(bones, { from = neck, to = head.Position })
	end
	table.insert(bones, { from = neck, to = waist })
	for _, side in { "Left", "Right" } do
		for _, limb in {
			{ root = neck, upper = `{side}UpperArm`, last = `{side}Hand`, whole = `{side} Arm` },
			{ root = waist, upper = `{side}UpperLeg`, last = `{side}Foot`, whole = `{side} Leg` },
		} do
			local upper, last, whole = find(limb.upper), find(limb.last), find(limb.whole)
			if upper and last then
				local top, bend = getEnd(upper, 0.8), getEnd(upper, -1)
				table.insert(bones, { from = limb.root, to = top })
				table.insert(bones, { from = top, to = bend })
				table.insert(bones, { from = bend, to = last.Position })
			elseif whole then
				table.insert(bones, { from = limb.root, to = getEnd(whole, 0.9) })
				table.insert(bones, { from = getEnd(whole, 0.9), to = getEnd(whole, -1) })
			end
		end
	end
	return bones
end

-- In the stage's own space, standing on the ground.
local function getWaitingBones(): { Bone }
	local function at(x: number, y: number): Vector3
		return Vector3.new(x, y, 0)
	end
	local bones: { Bone } = { { from = at(0, 4), to = at(0, 4.9) }, { from = at(0, 4), to = at(0, 2.2) } }
	for _, side in { -1, 1 } do
		table.insert(bones, { from = at(0, 4), to = at(side * 0.9, 4) })
		table.insert(bones, { from = at(side * 0.9, 4), to = at(side * 2, 4) })
		table.insert(bones, { from = at(side * 2, 4), to = at(side * 3.1, 4) })
		table.insert(bones, { from = at(0, 2.2), to = at(side * 0.5, 2) })
		table.insert(bones, { from = at(side * 0.5, 2), to = at(side * 0.6, 1.1) })
		table.insert(bones, { from = at(side * 0.6, 1.1), to = at(side * 0.6, 0.15) })
	end
	return bones
end

-- `spot` is where the performer stands, facing its front.
function MocapScreen.New(display: BasePart, spot: BasePart): Screen
	local gui = Instance.new("SurfaceGui")
	gui.Name = "MocapScreen"
	gui.Adornee = display
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.ResetOnSpawn = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local size = Vector2.new(display.Size.X, display.Size.Y) * PIXELS_PER_STUD
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(13, 20, 30)
	back.BorderSizePixel = 0
	back.ClipsDescendants = true
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = gui

	local function addFrame(color: Color3, zIndex: number): Frame
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.ZIndex = zIndex
		frame.Parent = back
		return frame
	end
	local pixels = size.Y / FIGURE_HEIGHT -- for each stud of the figure
	for line = 0, math.floor(size.X / pixels / 1.5) do
		local frame = addFrame(Color3.fromRGB(26, 42, 56), 1)
		frame.Position = UDim2.fromOffset(size.X / 2 + (line - math.floor(size.X / pixels / 3)) * 1.5 * pixels, size.Y / 2)
		frame.Size = UDim2.fromOffset(2, size.Y)
	end
	for line = 0, 4 do
		local frame = addFrame(Color3.fromRGB(26, 42, 56), 1)
		frame.Position = UDim2.fromOffset(size.X / 2, size.Y * 0.93 - line * 1.5 * pixels)
		frame.Size = UDim2.fromOffset(size.X, 2)
	end
	local function addLabel(x: number, alignment: Enum.TextXAlignment): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.ArimoBold
		label.Position = UDim2.fromScale(x, 0.03)
		label.Size = UDim2.fromScale(0.45, 0.1)
		label.TextColor3 = LINE
		label.TextScaled = true
		label.TextXAlignment = alignment
		label.ZIndex = 5
		label.Parent = back
		return label
	end
	local name, state = addLabel(0.03, Enum.TextXAlignment.Left), addLabel(0.52, Enum.TextXAlignment.Right)

	local lines: { Frame }, dots: { Frame } = {}, {}
	for _ = 1, MOST_BONES do
		table.insert(lines, addFrame(LINE, 3))
		local dot = addFrame(DOT, 4)
		dot.Size = UDim2.fromOffset(pixels * 0.24, pixels * 0.24)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = dot
		table.insert(dots, dot)
	end

	-- Seen from in front, like a mirror of the person on the stage.
	local function draw(bones: { Bone })
		local function toScreen(point: Vector3): Vector2
			return Vector2.new(size.X / 2 - point.X * pixels, size.Y * 0.93 - point.Y * pixels)
		end
		for index, line in lines do
			local bone, dot = bones[index], dots[index]
			line.Visible = bone ~= nil
			dot.Visible = bone ~= nil
			if bone then
				local from, to = toScreen(bone.from), toScreen(bone.to)
				local middle, across = (from + to) / 2, to - from
				line.Position = UDim2.fromOffset(middle.X, middle.Y)
				line.Size = UDim2.fromOffset(across.Magnitude, pixels * 0.1)
				line.Rotation = math.deg(math.atan2(across.Y, across.X))
				dot.Position = UDim2.fromOffset(to.X, to.Y)
			end
		end
	end
	local waiting = getWaitingBones()
	local isWaiting = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return {
		step = function(character: Model?, title: string?)
			if not character or not title then
				if not isWaiting then
					isWaiting = true
					name.Text, state.Text = "MOTION CAPTURE", "Ready"
					state.TextColor3 = LINE
					draw(waiting)
				end
				return
			end
			isWaiting = false
			name.Text = string.upper(title)
			state.Text = if os.clock() % 1 < 0.6 then "REC" else ""
			state.TextColor3 = RED
			local ground = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)
			local bones = MocapScreen.GetBones(character)
			for _, bone in bones do
				bone.from = ground:PointToObjectSpace(bone.from)
				bone.to = ground:PointToObjectSpace(bone.to)
			end
			draw(bones)
		end,
		destroy = function()
			gui:Destroy()
		end,
	}
end

return MocapScreen
