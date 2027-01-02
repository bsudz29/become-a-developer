--!strict

-- The rules of a playable tycoon: step on buttons to buy machines, collect the cash they make, and buy everything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local PlaytestTools = require(script.Parent.PlaytestTools)
local TycoonBelt = require(script.Parent.TycoonBelt)

local BUTTONS_SHOWN = 3 -- the next few things to buy
local STARTER_CASH = 100
local DOUBLE_SECONDS = 20
local DOUBLE_WAIT_SECONDS = 40 -- after it ends
local RUSH_SPEED = 2 -- during the owner's event
local CASH_COLOR = Color3.fromRGB(120, 236, 140)
local FLAT = Vector3.new(1, 0, 1)

return function(playtest: PlaytestTools.Playtest): PlaytestTools.Run
	local picks, origin = playtest.picks, playtest.origin
	local world = TycoonWorld.Build(playtest.folder, picks, playtest.layout, playtest.theme, origin)
	local belt = TycoonBelt.New(playtest.folder, world, function(place: CFrame): CFrame
		return origin * place
	end)
	local bought: { [string]: boolean } = {}
	local signs: { [string]: TextLabel } = {}
	local cash, waiting = 0, 0 -- waiting is in the collector
	local doubleEndsAt, doubleReadyAt = 0, 0
	local hint, hintEndsAt = "", 0
	local isBeaten = false

	for _, item in world.items do
		signs[item.id] = PlaytestTools.MakeSign(item.button, 2.6, 7)
	end
	local collectSign = PlaytestTools.MakeSign(world.collectPad, 4, 7)
	local doubleSign = if world.doublePad then PlaytestTools.MakeSign(world.doublePad, 3, 7) else nil

	local function isBought(id: string): boolean
		return bought[id] == true
	end

	local function showButtons()
		local shown = 0
		for _, item in world.items do
			local isShown = not bought[item.id] and shown < BUTTONS_SHOWN
			if isShown then
				shown += 1
			end
			TycoonWorld.ShowButton(item, isShown)
			signs[item.id].Text = if not isShown then "" elseif item.price == 0 then `{item.name}\nFree` else `{item.name}\n${item.price}`
		end
	end

	local function buy(item: TycoonWorld.Item)
		cash -= item.price
		bought[item.id] = true
		TycoonWorld.SetBought(item, true)
		PlaytestTools.Popup(playtest, if item.price == 0 then `{item.name}!` else `-${item.price}`, item.spot + Vector3.new(0, 3, 0), Color3.new(1, 1, 1))
		showButtons()
		for _, each in world.items do
			if not bought[each.id] then
				return
			end
		end
		isBeaten = true
		PlaytestTools.Celebrate(playtest, playtest.root.Position)
	end

	local function restart()
		cash = if GameTypes.HasFeature(picks, "starter_cash") then STARTER_CASH else 0
		waiting = 0
		doubleEndsAt, doubleReadyAt = 0, 0
		isBeaten = false
		hint, hintEndsAt = "Step on a button to buy it", os.clock() + 5
		table.clear(bought)
		belt.clear()
		for _, item in world.items do
			TycoonWorld.SetBought(item, false)
		end
		showButtons()
		PlaytestTools.SendTo(playtest, TycoonWorld.SPAWN_SPOT)
	end

	local function step(dt: number): (string, boolean)
		local now = os.clock()
		local position, footY = PlaytestTools.GetPosition(playtest)
		if position.Y < -14 then
			PlaytestTools.SendTo(playtest, TycoonWorld.SPAWN_SPOT)
			position = TycoonWorld.SPAWN_SPOT
		end
		local function isOn(spot: Vector3, radius: number): boolean
			return math.abs(footY - spot.Y) < 2 and ((position - spot) * FLAT).Magnitude < radius
		end

		waiting += belt.step(dt, isBought, if playtest.isEventOn() then RUSH_SPEED else 1)
		local isDoubled = now < doubleEndsAt
		local isAutomatic = world.hasAutoCollector and bought.auto_collector == true
		if waiting > 0 and (isAutomatic or isOn(world.collectSpot, TycoonWorld.COLLECT_RADIUS)) then
			local earned = waiting * (if isDoubled then 2 else 1)
			cash += earned
			waiting = 0
			PlaytestTools.Popup(playtest, `+${earned}`, world.collectSpot + Vector3.new(0, 3, 0), CASH_COLOR)
		end
		collectSign.Text = if isAutomatic then "" else `Collect\n${waiting}`

		if doubleSign then
			if now >= doubleReadyAt and isOn(TycoonWorld.DOUBLE_SPOT, TycoonWorld.BUTTON_RADIUS) then
				doubleEndsAt = now + DOUBLE_SECONDS
				doubleReadyAt = doubleEndsAt + DOUBLE_WAIT_SECONDS
				isDoubled = true
			end
			doubleSign.Text = if isDoubled then `2x Cash\n{math.ceil(doubleEndsAt - now)}s`
				elseif now < doubleReadyAt then `2x Cash\nback in {math.ceil(doubleReadyAt - now)}s`
				else "2x Cash\nStep here"
		end

		local shown = 0
		for _, item in world.items do
			if not bought[item.id] and shown < BUTTONS_SHOWN then
				shown += 1
				if isOn(item.spot, TycoonWorld.BUTTON_RADIUS) then
					if cash >= item.price then
						buy(item)
						break -- what can be bought just changed
					end
					hint, hintEndsAt = `{item.name} needs ${item.price - cash} more`, now + 1.5
				end
			end
		end

		if isBeaten then
			return `Tycoon complete!  •  ${cash}`, true
		elseif now < hintEndsAt then
			return hint, false
		end
		return if waiting > 0 then `${cash}  •  ${waiting} to collect` else `${cash}`, false
	end

	return { restart = restart, step = step }
end
