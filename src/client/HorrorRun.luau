--!strict

-- The rules of a playable horror game: find the keys in the dark, keep away from whatever lives in the house,
-- and leave by the back door. Getting caught sends players to the front door, but they keep their keys.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local PlaytestTools = require(script.Parent.PlaytestTools)

-- Something that hunts the player. Positions are on the floor, in the game's own space.
type Hunter = {
	model: Model,
	name: string,
	headHeight: number,
	position: Vector3,
	facing: Vector3,
	route: { Vector3 },
	nextRouteAt: number,
	wakesAt: number, -- harmless until then
	isHunting: boolean,
	losesAt: number, -- when it gives up, unless it sees the player again
}

local KEY_RADIUS = 3
local CATCH_RADIUS = 2.6
local CLOSET_RADIUS = 1.5
local FUSE_RADIUS = 3.6
local BOOKCASE_RADIUS = 3.8
local PORTRAIT_RADIUS = 4.5
local PORTRAIT_WAIT_SECONDS = 25
local SIGHT = 32
local MEMORY_SECONDS = 2.5 -- it still knows where the player is after losing sight of them
local REST_SECONDS = 5 -- after a start or a catch
local CAMERA_BINDING = "HorrorScare"
local SCARE_SECONDS = 0.9 -- face to face after being caught
-- Shares of the player's own walking speed, so running away always works.
local WANDER_SPEED, HUNT_SPEED, DOLL_SPEED, NIGHTMARE_SPEED = 0.5, 0.8, 0.7, 0.1
local CAMERA_ZOOM = 9 -- close enough to stay inside the rooms
local DARK = Color3.fromRGB(30, 30, 42)
local FLASH = Color3.fromRGB(150, 160, 200)
local FLAT = Vector3.new(1, 0, 1)
local KEY_COLOR = Color3.fromRGB(255, 220, 92)
local BAD_COLOR = Color3.fromRGB(255, 96, 84)
local GOOD_COLOR = Color3.fromRGB(122, 236, 150)

return function(playtest: PlaytestTools.Playtest): PlaytestTools.Run
	local picks, origin = playtest.picks, playtest.origin
	local player = Players.LocalPlayer
	local world = HorrorWorld.Build(playtest.folder, picks, playtest.layout, playtest.theme, origin, true)
	local sections = world.sections
	local isNightmare = GameTypes.HasFeature(picks, "nightmare_mode")
	local needsPower = GameTypes.HasFeature(picks, "fuse_box")
	local hasStorm = GameTypes.HasFeature(picks, "thunderstorm")
	local random = Random.new()

	local keySpots: { Vector3 } = {}
	local hasKey: { boolean } = {}
	local keyCount = 0
	local isPowered, isOpen, isBeaten, foundSecret = false, false, false, false
	local doorOpen, caseOpen = 0, 0 -- 0 to 1, as they swing and slide
	local startedAt, finishedAt = 0, 0
	local portraitReadyAt, portraitAt = 0, -math.huge
	local scare: { hunter: Hunter, endsAt: number, cameraType: Enum.CameraType }? = nil
	local nextBoltAt, boltAt = 0, -math.huge
	local hint, hintEndsAt = "", 0
	local hunters: { Hunter } = {}

	local function addHunter(model: Model?, name: string, headHeight: number)
		if model then
			table.insert(hunters, {
				model = model, name = name, headHeight = headHeight, position = Vector3.zero, facing = Vector3.xAxis,
				route = {}, nextRouteAt = 0, wakesAt = 0, isHunting = false, losesAt = 0,
			})
		end
	end
	addHunter(world.lurker, "The Lurker", 7.3)
	addHunter(world.doll, "The doll", 2.9)
	local doll = if world.doll then hunters[#hunters] else nil

	---- The flashlight, and a little light around the player so nobody gets stuck in the dark
	local torch = Instance.new("Part")
	torch.Name = "Flashlight"
	torch.Anchored = true
	torch.CanCollide = false
	torch.CanQuery = false
	torch.CanTouch = false
	torch.Size = Vector3.one * 0.2
	torch.Transparency = 1
	torch.Parent = playtest.folder
	local beam = Instance.new("SpotLight")
	beam.Angle = if isNightmare then 42 else 62
	beam.Brightness = if isNightmare then 2.2 else 3.2
	beam.Color = Color3.fromRGB(255, 244, 220)
	beam.Face = Enum.NormalId.Front
	beam.Range = if isNightmare then 30 else 44
	beam.Shadows = true
	beam.Parent = torch
	local near = Instance.new("PointLight")
	near.Brightness = if isNightmare then 0.15 else 0.35
	near.Color = Color3.fromRGB(190, 200, 240)
	near.Range = 12
	near.Shadows = false
	near.Parent = torch

	if hasStorm then
		for _, spot in world.rainSpots do
			local cloud = Instance.new("Part")
			cloud.Name = "Rain"
			cloud.Anchored = true
			cloud.CanCollide = false
			cloud.CanQuery = false
			cloud.Size = spot.size
			cloud.Transparency = 1
			cloud.CFrame = origin * spot.place
			local rain = Instance.new("ParticleEmitter")
			rain.Color = ColorSequence.new(Color3.fromRGB(170, 190, 220))
			rain.EmissionDirection = Enum.NormalId.Bottom
			rain.Lifetime = NumberRange.new(0.34)
			rain.LightInfluence = 0.3
			rain.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
			rain.Rate = spot.size.Z * 6
			rain.Size = NumberSequence.new(0.5)
			rain.Speed = NumberRange.new(48)
			rain.Squash = NumberSequence.new(3)
			rain.Transparency = NumberSequence.new(0.55)
			rain.Parent = cloud
			cloud.Parent = playtest.folder
		end
	end

	local oldZoom = player.CameraMaxZoomDistance
	player.CameraMaxZoomDistance = math.max(CAMERA_ZOOM, player.CameraMinZoomDistance)

	local function showHint(text: string, seconds: number)
		hint, hintEndsAt = text, os.clock() + seconds
	end
	local function endScare()
		local camera = Workspace.CurrentCamera
		if scare and camera then
			camera.CameraType = scare.cameraType
			playtest.root.Anchored = false
		end
		RunService:UnbindFromRenderStep(CAMERA_BINDING)
		scare = nil
	end
	local function getSpeed(share: number): number
		local bonus = if isNightmare then NIGHTMARE_SPEED else 0
		if playtest.isEventOn() then
			bonus += 0.05
		end
		return playtest.walkSpeed * (share + bonus)
	end

	-- Sends a hunter somewhere far from the player to start again.
	local function rest(hunter: Hunter, from: Vector3, now: number)
		hunter.isHunting = false
		hunter.wakesAt = now + REST_SECONDS
		hunter.route = {}
		if hunter == doll then
			hunter.position = world.dollSpot
			hunter.facing = HorrorWorld.GetDollFrame(world.dollSpot).LookVector
			return
		end
		local farthest, distance = world.dollSpot, -1
		for section = 1, sections do
			for _, row in { -1, 1 } do
				local spot = HorrorPlan.GetSpot({ section = section, row = row })
				if (spot - from).Magnitude > distance then
					farthest, distance = spot, (spot - from).Magnitude
				end
			end
		end
		hunter.position = farthest
	end

	local function restart()
		local now = os.clock()
		endScare()
		keyCount = 0
		isPowered, isOpen, isBeaten, foundSecret = not needsPower, false, false, false
		doorOpen, caseOpen = 0, 0
		startedAt, portraitReadyAt, portraitAt = now, 0, -math.huge
		nextBoltAt = now + 4
		-- One key to a room, in different rooms every time.
		local rooms: { { Vector3 } } = {}
		for section = 1, sections do
			for _, row in { -1, 1 } do
				table.insert(rooms, HorrorPlan.GetKeySpots(section, row))
			end
		end
		random:Shuffle(rooms)
		for index, key in world.keys do
			hasKey[index] = false
			keySpots[index] = rooms[index][random:NextInteger(1, 2)]
			key.Parent = playtest.folder
		end
		for _, hunter in hunters do
			rest(hunter, HorrorPlan.SPAWN_SPOT, now)
		end
		HorrorWorld.SetExitOpen(world, origin, 0, true)
		if world.bookcase then
			world.bookcase:PivotTo(origin * HorrorWorld.GetBookcaseFrame(world, 0))
		end
		showHint(`Find {#world.keys} keys, then the back door`, 5)
		PlaytestTools.SendTo(playtest, HorrorPlan.SPAWN_SPOT)
	end

	local scareView = CFrame.identity
	local function catch(hunter: Hunter, now: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		scare = { hunter = hunter, endsAt = now + SCARE_SECONDS, cameraType = camera.CameraType }
		-- Set last in every frame, or the normal camera takes over again.
		RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Last.Value, function()
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = scareView
		end)
		PlaytestTools.SendTo(playtest, HorrorPlan.SPAWN_SPOT) -- out of the camera's way
		playtest.root.Anchored = true
	end

	-- The camera stares at whatever caught the player, then they wake up at the front door.
	local function stepScare(now: number): boolean
		local current = scare
		local camera = Workspace.CurrentCamera
		if not current or not camera then
			return false
		end
		local hunter = current.hunter
		if now >= current.endsAt then
			endScare()
			local position = PlaytestTools.GetPosition(playtest)
			for _, each in hunters do
				rest(each, position, now)
			end
			showHint(`{hunter.name} got you! You kept your keys`, 3)
			PlaytestTools.SendTo(playtest, HorrorPlan.SPAWN_SPOT)
			return false
		end
		local left = (current.endsAt - now) / SCARE_SECONDS
		local head = origin * CFrame.lookAlong(hunter.position + Vector3.new(0, hunter.headHeight, 0), hunter.facing)
		local shake = CFrame.Angles(math.sin(now * 70) * 0.02, math.sin(now * 53) * 0.03, 0)
		local distance = 2.2 + left * 1.2
		scareView = CFrame.lookAt(head * Vector3.new(0, -0.1, -distance), head.Position) * shake
		torch.CFrame = scareView
		return true
	end

	local function walk(hunter: Hunter, distance: number)
		while distance > 0 and #hunter.route > 0 do
			local move = (hunter.route[1] - hunter.position) * FLAT
			if move.Magnitude <= distance then
				hunter.position = hunter.route[1]
				distance -= move.Magnitude
				table.remove(hunter.route, 1)
			else
				hunter.position += move.Unit * distance
				distance = 0
			end
			if move.Magnitude > 0.05 then
				hunter.facing = move.Unit
			end
		end
	end
	-- The model turns smoothly, even when its path doesn't.
	local function pose(hunter: Hunter, bob: number, dt: number)
		local look = origin:VectorToObjectSpace(hunter.model:GetPivot().LookVector) * FLAT
		look = look:Lerp(hunter.facing, math.min(1, dt * 9))
		if look.Magnitude < 0.05 then
			look = hunter.facing
		end
		hunter.model:PivotTo(origin * CFrame.lookAlong(hunter.position + Vector3.new(0, bob, 0), look))
	end

	local function stepLurker(hunter: Hunter, dt: number, now: number, position: Vector3, canBeSeen: boolean)
		local sees = canBeSeen and now >= hunter.wakesAt and (position - hunter.position).Magnitude < SIGHT
			and HorrorPlan.IsClear(hunter.position, position, sections)
		if sees then
			if not hunter.isHunting then
				showHint("It sees you. Run!", 2)
			end
			hunter.isHunting = true
			hunter.losesAt = now + MEMORY_SECONDS
		elseif hunter.isHunting and (not canBeSeen or now >= hunter.losesAt) then
			hunter.isHunting = false
			hunter.route = {}
		end
		if hunter.isHunting then
			if now >= hunter.nextRouteAt then
				hunter.nextRouteAt = now + 0.2
				hunter.route = HorrorPlan.GetRoute(hunter.position, position, sections) or {}
			end
		elseif #hunter.route == 0 then
			local goal = HorrorPlan.GetSpot({ section = random:NextInteger(1, sections), row = random:NextInteger(-1, 1) })
			hunter.route = HorrorPlan.GetRoute(hunter.position, goal, sections) or {}
		end
		walk(hunter, getSpeed(if hunter.isHunting then HUNT_SPEED else WANDER_SPEED) * dt)
		pose(hunter, 0.15 + math.sin(now * 3) * 0.15, dt)
	end

	-- It wakes up once someone has seen it, then follows them whenever they look away.
	local function stepDoll(hunter: Hunter, dt: number, now: number, position: Vector3, canBeSeen: boolean)
		local camera = Workspace.CurrentCamera
		local isWatched = false
		if camera then
			local _, isOnScreen = camera:WorldToViewportPoint(origin * (hunter.position + Vector3.new(0, 1.8, 0)))
			isWatched = isOnScreen and HorrorPlan.IsClear(position, hunter.position, sections)
		end
		if isWatched and canBeSeen and (position - hunter.position).Magnitude < SIGHT then
			hunter.isHunting = true
		end
		if hunter.isHunting and canBeSeen and not isWatched and now >= hunter.wakesAt then
			if now >= hunter.nextRouteAt then
				hunter.nextRouteAt = now + 0.2
				hunter.route = HorrorPlan.GetRoute(hunter.position, position, sections) or {}
			end
			walk(hunter, getSpeed(DOLL_SPEED) * dt)
		end
		hunter.model:PivotTo(origin * CFrame.lookAlong(hunter.position, hunter.facing))
	end

	local function stepPortrait(now: number, position: Vector3)
		local ghost = world.ghost
		if not ghost then
			return
		end
		local spot = world.portrait.Position
		if now >= portraitReadyAt and ((position - spot) * FLAT).Magnitude < PORTRAIT_RADIUS and math.abs(position.Z) < HorrorPlan.HALL_Z then
			portraitAt = now
			portraitReadyAt = now + PORTRAIT_WAIT_SECONDS
			PlaytestTools.Popup(playtest, "BOO!", spot + Vector3.new(0, 6, 0) + world.portrait.LookVector * 2, Color3.new(1, 1, 1))
		end
		local age = now - portraitAt
		local out = if age < 0.12 then age / 0.12 elseif age < 0.9 then 1 else math.max(0, 1 - (age - 0.9) * 2)
		ghost:ScaleTo(0.8 + out * 0.5)
		ghost:PivotTo(origin * world.portrait * CFrame.new(0, 2.4 - out * 1.6, 0.02 - out * 3.4) * CFrame.Angles(0, 0, math.sin(now * 30) * 0.06 * out))
	end

	local function stepLamps(now: number, position: Vector3)
		local isDark = playtest.isEventOn()
		for index, lamp in world.lamps do
			local share = if isDark then 0 elseif needsPower then (if isPowered then 1.3 else 0.35) elseif isNightmare then 0.55 else 1
			if lamp.isFlickering and share > 0 then
				local distance = ((position - lamp.spot) * FLAT).Magnitude
				if distance < 4.5 then
					share = 0
				elseif distance < 15 then
					share *= if math.noise(now * 9, index * 7.3) > -0.12 then 1 else 0.1
				end
			end
			HorrorWorld.SetLamp(lamp, share)
		end
	end

	-- ThemeSky puts the lighting back when the game ends.
	local function stepStorm(now: number)
		if not hasStorm then
			return
		end
		if now >= nextBoltAt then
			boltAt = now
			nextBoltAt = now + random:NextNumber(6, 14)
		end
		local age = now - boltAt
		local flash = if age < 0.1 then 1 elseif age < 0.18 then 0.1 elseif age < 0.3 then 0.8 else math.max(0, 0.8 - (age - 0.3) * 2.5)
		local glass = if isNightmare then Color3.fromRGB(170, 30, 40) else HorrorWorld.GLASS
		for _, pane in world.windows do
			pane.Color = glass:Lerp(Color3.fromRGB(235, 242, 255), flash)
		end
		Lighting.Ambient = DARK:Lerp(FLASH, flash * 0.55)
	end

	local function isNear(position: Vector3, spot: Vector3, radius: number): boolean
		return ((position - spot) * FLAT).Magnitude < radius
	end

	local function step(dt: number): (string, boolean)
		local now = os.clock()
		if stepScare(now) then
			return "Caught!", false
		end
		local position, footY = PlaytestTools.GetPosition(playtest)
		if position.Y < -14 then
			PlaytestTools.SendTo(playtest, HorrorPlan.SPAWN_SPOT)
			position = HorrorPlan.SPAWN_SPOT
		end

		local camera = Workspace.CurrentCamera
		if camera then
			torch.CFrame = CFrame.lookAlong(playtest.root.Position + Vector3.new(0, 1.4, 0), camera.CFrame.LookVector)
		end

		local isHidden = false
		for _, closet in world.closets do
			if math.abs(position.X - closet.X) < CLOSET_RADIUS and math.abs(position.Z - closet.Z) < CLOSET_RADIUS + 0.2 then
				isHidden = true
			end
		end

		for index, key in world.keys do
			if not hasKey[index] then
				if footY < 4 and isNear(position, keySpots[index], KEY_RADIUS) then
					hasKey[index] = true
					keyCount += 1
					key.Parent = nil
					PlaytestTools.Popup(playtest, `Key {keyCount} of {#world.keys}`, keySpots[index] + Vector3.new(0, 3, 0), KEY_COLOR)
					if keyCount == #world.keys then
						showHint(if isPowered then "That's all of them! Go to the back door" else "That's all of them! Now find the fuse box", 4)
					end
				else
					key:PivotTo(origin * HorrorWorld.GetKeyFrame(keySpots[index]) * CFrame.new(0, math.sin(now * 2.4 + index) * 0.25, 0) * CFrame.Angles(0, now * 1.6, 0))
				end
			end
		end

		if world.fuseBox and not isPowered and isNear(position, world.fuseSpot, FUSE_RADIUS) then
			isPowered = true
			PlaytestTools.Popup(playtest, "Power's back!", world.fuseSpot + Vector3.new(-1, 5.5, 0), GOOD_COLOR)
		end
		if world.fuseLight then
			world.fuseLight.Color = if isPowered then HorrorWorld.POWER_ON else HorrorWorld.POWER_OFF
		end
		local bookcase = world.bookcase
		if bookcase then
			if caseOpen > 0 or isNear(position, world.bookcaseSpot, BOOKCASE_RADIUS) then
				caseOpen = math.min(1, caseOpen + dt * 0.8)
				bookcase:PivotTo(origin * HorrorWorld.GetBookcaseFrame(world, caseOpen))
			end
			if not foundSecret and isNear(position, world.treasureSpot, KEY_RADIUS) then
				foundSecret = true
				PlaytestTools.Popup(playtest, "You found the treasure!", world.treasureSpot + Vector3.new(0, 4, 0), KEY_COLOR)
			end
		end

		if not isOpen and math.abs(position.Z) < 3 and math.abs(position.X - world.endX) < 5 then
			if keyCount < #world.keys then
				local left = #world.keys - keyCount
				showHint(if left == 1 then "Locked. Find 1 more key" else `Locked. Find {left} more keys`, 1.5)
			elseif not isPowered then
				showHint("The lock has no power. Find the fuse box", 1.5)
			else
				isOpen = true
			end
		end
		if isOpen and doorOpen < 1 then
			doorOpen = math.min(1, doorOpen + dt * 2)
			HorrorWorld.SetExitOpen(world, origin, doorOpen, true)
		end
		if isOpen and not isBeaten and position.X > world.endX + 3 and math.abs(position.Z) < 5 then
			isBeaten = true
			finishedAt = now
			PlaytestTools.Celebrate(playtest, playtest.root.Position)
		end

		local canBeSeen = not isBeaten and not isHidden and footY < 6 and HorrorPlan.GetCell(position, sections) ~= nil
		for _, hunter in hunters do
			if hunter == doll then
				stepDoll(hunter, dt, now, position, canBeSeen)
			else
				stepLurker(hunter, dt, now, position, canBeSeen)
			end
			if canBeSeen and hunter.isHunting and now >= hunter.wakesAt and isNear(position, hunter.position, CATCH_RADIUS)
				and HorrorPlan.IsClear(hunter.position, position, sections)
			then
				local toward = (position - hunter.position) * FLAT
				if toward.Magnitude > 0.1 then
					hunter.facing = toward.Unit
				end
				hunter.model:PivotTo(origin * CFrame.lookAlong(hunter.position, hunter.facing))
				PlaytestTools.Popup(playtest, "Caught!", hunter.position + Vector3.new(0, hunter.headHeight + 1, 0), BAD_COLOR)
				catch(hunter, now)
				stepScare(now)
				return "Caught!", false
			end
		end
		stepPortrait(now, position)
		stepLamps(now, position)
		stepStorm(now)

		if isBeaten then
			local secret = if foundSecret then "  •  Treasure found" else ""
			return string.format("You escaped in %d:%02d%s", (finishedAt - startedAt) // 60, (finishedAt - startedAt) % 60, secret), true
		elseif isHidden then
			return "Hiding. It can't see you", false
		elseif now < hintEndsAt then
			return hint, false
		end
		return `Keys {keyCount} / {#world.keys}{if isPowered then "" else "  •  No power"}`, false
	end

	return {
		restart = restart,
		step = step,
		stop = function()
			endScare()
			player.CameraMaxZoomDistance = oldZoom
		end,
	}
end
