--!strict

-- The rules of a playable simulator: click piles for coins, sell them, open the next zone, beat the boss.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Paper = require(script.Parent.Paper)
local PlaytestTools = require(script.Parent.PlaytestTools)

type PileState = { pile: SimulatorWorld.Pile, left: number, refillsAt: number }
type Pet = {
	model: Model,
	position: Vector3,
	side: number,
	interval: number,
	nextAt: number,
	target: PileState?, -- walking to this pile to take a coin
}

local CLICK_DISTANCE = 20
local REFILL_SECONDS = 4
local PET_REACH = 26
local SELL_RADIUS = 4.2
local GATE_PRICES = { [2] = 25, [3] = 150 }
local GOLEM_HEALTH = 30
local GOLEM_COINS = 500
local FLAT = Vector3.new(1, 0, 1)

local function makeSign(parent: BasePart, height: number, width: number): TextLabel
	local sign = Instance.new("BillboardGui")
	sign.LightInfluence = 0
	sign.MaxDistance = 90
	sign.Size = UDim2.fromScale(width, 2.4)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Paper.MARKER
	label.Size = UDim2.fromScale(1, 1)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextStrokeTransparency = 0.2
	label.Parent = sign
	-- Straight up from the part's middle, however the part is turned.
	local spot = Instance.new("Attachment")
	spot.Parent = parent
	spot.WorldPosition = parent.Position + Vector3.new(0, height, 0)
	sign.Parent = spot
	return label
end

return function(playtest: PlaytestTools.Playtest): PlaytestTools.Run
	local picks, layout, origin = playtest.picks, playtest.layout, playtest.origin
	local world = SimulatorWorld.Build(playtest.folder, picks, layout, playtest.theme, origin)
	local bagSize = if GameTypes.HasFeature(picks, "big_backpack") then 25 else 10
	local sellMultiplier = if GameTypes.HasFeature(picks, "golden_sell_pad") then 2 else 1
	local speed = if GameTypes.HasFeature(picks, "speed_shoes") then 1.35 else 1

	local piles: { PileState } = {}
	local pets: { Pet } = {}
	local openZones: { [number]: boolean } = {}
	local gateSigns: { [number]: TextLabel } = {}
	local bagCount, bagValue, coins = 0, 0, 0
	local golemHealth = GOLEM_HEALTH
	local golemShakesUntil = 0
	local isBeaten = false
	local lastZone = 1 -- the island the player was on last, to send them back to
	local golemPlace = SimulatorWorld.GetZoneFrame(layout, 3) * CFrame.new(SimulatorWorld.GOLEM_SPOT)
	local hint, hintEndsAt = "", 0

	local function popup(text: string, position: Vector3, color: Color3)
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Size = Vector3.one * 0.2
		anchor.Transparency = 1
		anchor.CFrame = origin * CFrame.new(position)
		anchor.Parent = playtest.folder
		local label = makeSign(anchor, 0, 5)
		label.Text = text
		label.TextColor3 = color
		local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(anchor, info, { CFrame = anchor.CFrame * CFrame.new(0, 3.5, 0) }):Play()
		TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.9, function()
			anchor:Destroy()
		end)
	end

	local function showHint(text: string, seconds: number)
		hint = text
		hintEndsAt = os.clock() + seconds
	end

	-- `quiet` is for pets, which shouldn't nag about a full bag.
	local function takeCoin(state: PileState, quiet: boolean)
		if state.left <= 0 or not openZones[state.pile.zone] then
			return
		end
		if bagCount >= bagSize then
			if not quiet then
				showHint("Bag full! Sell at the pad", 2)
			end
			return
		end
		state.left -= 1
		if state.left == 0 then
			state.refillsAt = os.clock() + REFILL_SECONDS
		end
		SimulatorWorld.ShowPile(state.pile, state.left)
		bagCount += 1
		-- A 2x Coin Zone and a 2x Coins event don't stack.
		local value = state.pile.value * (if playtest.isEventOn() and not state.pile.isDouble then 2 else 1)
		bagValue += value
		popup(`+{value}`, state.pile.position + Vector3.new(0, 3, 0), Color3.fromRGB(255, 220, 92))
	end

	local function hitGolem()
		if isBeaten or not openZones[3] then
			return
		end
		golemHealth -= 1
		golemShakesUntil = os.clock() + 0.15
		if golemHealth <= 0 then
			isBeaten = true
			coins += GOLEM_COINS
			popup(`+{GOLEM_COINS}`, golemPlace.Position + Vector3.new(0, 7, 0), Color3.fromRGB(255, 220, 92))
			PlaytestTools.Celebrate(playtest, playtest.root.Position)
		end
	end

	local function onClick(part: BasePart, distance: number, action: () -> ())
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = distance
		detector.MouseClick:Connect(action)
		detector.Parent = part
	end

	for _, pile in world.piles do
		local state: PileState = { pile = pile, left = #pile.coins, refillsAt = 0 }
		table.insert(piles, state)
		onClick(pile.hitbox, CLICK_DISTANCE, function()
			takeCoin(state, false)
		end)
	end
	makeSign(world.sellPad, 8, 6).Text = "SELL"
	for zone, gate in world.gates do
		gateSigns[zone] = makeSign(gate, 1, 8)
	end
	local golemSign: TextLabel? = nil
	if world.golemHitbox then
		onClick(world.golemHitbox, CLICK_DISTANCE + 4, hitGolem)
		golemSign = makeSign(world.golemHitbox, 6.5, 13)
	end
	local function addPet(model: Model?, interval: number, side: number)
		if model then
			table.insert(pets, { model = model, position = SimulatorWorld.SPAWN_SPOT, side = side, interval = interval, nextAt = 0 })
		end
	end
	addPet(world.pup, 2.2, 1)
	addPet(world.dragon, 1.1, -1)

	local function restart()
		bagCount, bagValue, coins = 0, 0, 0
		golemHealth = GOLEM_HEALTH
		isBeaten = false
		lastZone = 1
		showHint("Click the coins, then sell them", 5)
		for _, state in piles do
			state.left = #state.pile.coins
			SimulatorWorld.ShowPile(state.pile, state.left)
		end
		table.clear(openZones)
		openZones[1] = true
		for zone, gate in world.gates do
			gate.CanCollide = true
			gate.Transparency = 0.35
			gateSigns[zone].Text = `{SimulatorWorld.Zones[zone].name}\n{GATE_PRICES[zone]} coins`
		end
		for _, pet in pets do
			pet.position = SimulatorWorld.SPAWN_SPOT
			pet.target = nil
			pet.nextAt = os.clock() + pet.interval
		end
		playtest.humanoid.WalkSpeed = playtest.walkSpeed * speed
		PlaytestTools.SendTo(playtest, SimulatorWorld.SPAWN_SPOT)
	end

	local function findPileFor(position: Vector3): PileState?
		local best: PileState? = nil
		local bestDistance = PET_REACH
		for _, state in piles do
			local distance = ((state.pile.position - position) * FLAT).Magnitude
			if state.left > 0 and openZones[state.pile.zone] and distance < bestDistance then
				best, bestDistance = state, distance
			end
		end
		return best
	end

	local function stepPets(dt: number, now: number, position: Vector3, ground: number)
		local facing = origin:VectorToObjectSpace(playtest.root.CFrame.LookVector) * FLAT
		if facing.Magnitude < 0.1 then
			facing = Vector3.xAxis
		end
		facing = facing.Unit
		local side = Vector3.new(-facing.Z, 0, facing.X)
		for _, pet in pets do
			if not pet.target and now >= pet.nextAt and bagCount < bagSize then
				pet.target = findPileFor(position)
			end
			local target = pet.target
			local goal = if target
				then target.pile.position
				else position * FLAT - facing * 1.5 + side * pet.side * 4.5 + Vector3.new(0, ground, 0)
			local before = pet.position
			if (goal - before).Magnitude > 60 then
				pet.position = goal
			else
				pet.position = before:Lerp(goal, math.min(1, dt * 6))
			end
			if target and ((target.pile.position - pet.position) * FLAT).Magnitude < 2.2 then
				takeCoin(target, true)
				pet.target = nil
				pet.nextAt = now + pet.interval
			end
			local move = (goal - before) * FLAT
			local look = if move.Magnitude > 0.6 then move.Unit else facing
			local hop = math.abs(math.sin(now * 8 + pet.side)) * (if move.Magnitude > 0.6 then 0.7 else 0.12)
			local place = pet.position + Vector3.new(0, hop, 0)
			pet.model:PivotTo(origin * CFrame.lookAlong(place, look))
		end
	end

	local function step(dt: number): (string, boolean)
		local now = os.clock()
		local position, footY = PlaytestTools.GetPosition(playtest)
		for zone in SimulatorWorld.Zones do
			local place = SimulatorWorld.GetZoneFrame(layout, zone):PointToObjectSpace(position)
			if openZones[zone] and footY > -2 and place.X > 0 and place.X < SimulatorWorld.ZONE_LENGTH
				and math.abs(place.Z) < SimulatorWorld.HALF_DEPTH
			then
				lastZone = zone
			end
		end
		if position.Y < -14 then
			local spot = if lastZone == 1
				then SimulatorWorld.SPAWN_SPOT
				else SimulatorWorld.GetZoneFrame(layout, lastZone) * Vector3.new(3, 0, 0)
			PlaytestTools.SendTo(playtest, spot)
			position = spot
		end

		for _, state in piles do
			if state.left == 0 and now >= state.refillsAt then
				state.left = #state.pile.coins
				SimulatorWorld.ShowPile(state.pile, state.left)
			end
		end

		if bagCount > 0 and math.abs(footY) < 2
			and ((position - world.sellSpot) * FLAT).Magnitude < SELL_RADIUS
		then
			local earned = bagValue * sellMultiplier
			coins += earned
			bagCount, bagValue = 0, 0
			popup(`Sold for {earned}`, world.sellSpot + Vector3.new(0, 5, 0), Color3.fromRGB(120, 236, 140))
		end

		for zone, gate in world.gates do
			local place = origin:PointToObjectSpace(gate.Position)
			local offset = gate.CFrame:PointToObjectSpace(playtest.root.Position)
			local isNear = math.abs(offset.X) < 4 and math.abs(offset.Z) < 5
			if isNear and not openZones[zone] then
				local price = GATE_PRICES[zone]
				if coins >= price then
					coins -= price
					openZones[zone] = true
					gate.CanCollide = false
					gate.Transparency = 1
					gateSigns[zone].Text = ""
					popup("Unlocked!", place + Vector3.new(0, 4, 0), Color3.new(1, 1, 1))
				else
					showHint(`{price - coins} more coins to open this`, 2)
				end
			end
		end

		if world.golem then
			local place = golemPlace * CFrame.Angles(0, math.pi / 2, 0)
			local shake = if now < golemShakesUntil then math.sin(now * 80) * 0.2 else 0
			local fall = if isBeaten then 1.45 else 0
			world.golem:PivotTo(origin * place * CFrame.new(shake, 0, 0) * CFrame.Angles(fall, 0, 0))
			if world.golemHitbox then
				world.golemHitbox.CanCollide = not isBeaten
			end
			if golemSign then
				golemSign.Text = if isBeaten then "" else `Coin Golem\n{golemHealth} / {GOLEM_HEALTH}`
			end
		end
		stepPets(dt, now, position, math.max(0, footY))

		if now < hintEndsAt and hint ~= "" then
			return hint, isBeaten
		end
		return `Bag {bagCount} / {bagSize}  •  {coins} coins`, isBeaten
	end

	return { restart = restart, step = step }
end
