--!strict

-- The obby running in the PC's game view: a runner clears every stage the player has added.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Themes = require(ReplicatedStorage.Shared.Themes)
local GameCrowd = require(script.Parent.GameCrowd)
local GameGraphics = require(script.Parent.GameGraphics)
local ObbyPath = require(script.Parent.ObbyPath)
local RunnerRig = require(script.Parent.RunnerRig)

local CROWN_Y = ObbyCourse.CROWN_Y

-- Each step returns the text for the corner badge and the banner, if there is any.
return function(world: WorldModel, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, gpuTier: number): (number, Camera, number) -> (string?, string?)
	local course = ObbyCourse.Build(world, picks, layout, theme)
	local rig = RunnerRig.Build(world)
	local path = ObbyPath.New(picks, layout)
	local stepGraphics = GameGraphics.Dress(world, theme, gpuTier)
	local stepCrowd = GameCrowd.New(world, "obby", picks, layout)
	local clock = 0
	local cameraPosition = Vector3.new(6, 7.5, 22)

	return function(dt: number, camera: Camera, crowd: number): (string?, string?)
		local speedMult = if GameTypes.HasFeature(picks, "speed_pad") then 1.22 else 1.0
		clock = (clock + dt * speedMult) % path.duration
		local moment = ObbyPath.Sample(path, clock)
		local activeSeg, x, y, swing = moment.segment, moment.x, moment.y, moment.swing
		local celebrate = activeSeg.kind == "celebrate"
		stepGraphics(dt)
		stepCrowd(dt * speedMult, crowd - 1, 0)

		RunnerRig.Pose(rig, CFrame.new(x, y, 0), swing, celebrate)

		-- Moving platform stays directly beneath the runner during ride segments
		if course.moving then
			local mCenter = if activeSeg.kind == "ride"
				then x
				elseif x < 10.6 then 10.6
				else 13.4
			course.moving.CFrame = CFrame.new(mCenter, -0.7, 0)
		end

		-- Checkpoint flips green once runner passes x=27
		if course.checkpointFlag then
			course.checkpointFlag.Color = if x >= 27.0
				then Color3.fromRGB(64, 178, 92)
				else Color3.fromRGB(72, 128, 198)
		end

		-- Laser gently pulses
		if course.laser then
			course.laser.Transparency = 0.08 + 0.18 * (0.5 + 0.5 * math.sin(clock * 8))
		end

		-- Spinning bumper
		if course.spinner then
			course.spinner.CFrame = CFrame.new(course.spinner.Position) * CFrame.Angles(0, clock * 2.2, 0)
		end

		-- Crown gently bobs and rotates
		if course.crown then
			course.crown.CFrame = CFrame.new(84, CROWN_Y + 3.0 + math.sin(clock * 3) * 0.45, 0)
				* CFrame.Angles(0, clock * 1.8, 0)
		end

		-- Smooth 3/4 following camera that pulls back slightly as course expands upward
		local extraDist = if GameTypes.HasFeature(picks, "elevated_stairs") then 4.5 else 0
		local desiredPos = Vector3.new(x + 2.5, y + 7.5, 22 + extraDist)
		cameraPosition = cameraPosition:Lerp(desiredPos, math.min(1, dt * 6))
		camera.CFrame = CFrame.lookAt(cameraPosition, Vector3.new(x + 1.5, y + 2.4, 0))

		local badge: string? = nil
		if GameTypes.HasFeature(picks, "mini_menu") then
			local totalStages = if GameTypes.HasFeature(picks, "elevated_stairs") then 5 else 3
			badge = `Stage {math.min(totalStages, activeSeg.stageNum)} / {totalStages}`
		end
		return badge, if celebrate then "Course clear" else nil
	end
end
