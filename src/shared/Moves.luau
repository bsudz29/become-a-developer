--!strict

-- The moves a player can record on the motion capture stage. Their own avatar plays one of Roblox's animations. The
-- blocky people in their games follow the poses here, which are close to it.

export type Move = {
	id: string, -- saved
	name: string,
	animation: string, -- for avatars with 15 parts
	oldAnimation: string, -- for avatars with 6
}
-- Angles are in radians. Arms hang down at 0 and point straight ahead at 90 degrees.
export type Pose = {
	lift: number, -- studs off the ground
	side: number, -- studs toward the right
	turn: number,
	tilt: number, -- toward the right
	lean: number, -- forward
	leftArm: number,
	rightArm: number,
	leftOut: number, -- away from the body
	rightOut: number,
	leftLeg: number,
	rightLeg: number,
}

local Moves = {}

Moves.List = {
	{ id = "groove", name = "Groove", animation = "rbxassetid://507771019", oldAnimation = "rbxassetid://182435998" },
	{ id = "shuffle", name = "Shuffle", animation = "rbxassetid://507776043", oldAnimation = "rbxassetid://182436842" },
	{ id = "bounce", name = "Bounce", animation = "rbxassetid://507777268", oldAnimation = "rbxassetid://182436935" },
	{ id = "cheer", name = "Cheer", animation = "rbxassetid://507770677", oldAnimation = "rbxassetid://129423030" },
	{ id = "wave", name = "Big Wave", animation = "rbxassetid://507770239", oldAnimation = "rbxassetid://128777973" },
	{ id = "laugh", name = "Big Laugh", animation = "rbxassetid://507770818", oldAnimation = "rbxassetid://129423131" },
} :: { Move }

function Moves.Get(id: any): Move?
	for _, move in Moves.List do
		if move.id == id then
			return move
		end
	end
	return nil
end

local function stand(): Pose
	return {
		lift = 0, side = 0, turn = 0, tilt = 0, lean = 0,
		leftArm = 0, rightArm = 0, leftOut = 0, rightOut = 0, leftLeg = 0, rightLeg = 0,
	}
end

local POSES: { [string]: (pose: Pose, clock: number) -> () } = {
	groove = function(pose, clock)
		local beat = math.sin(clock * 6)
		pose.side = beat * 0.35
		pose.tilt = beat * 0.14
		pose.lift = math.abs(math.cos(clock * 6)) * 0.12
		pose.leftArm = math.rad(70) - beat * math.rad(38)
		pose.rightArm = math.rad(70) + beat * math.rad(38)
		pose.leftLeg = math.max(0, beat) * 0.35
		pose.rightLeg = math.max(0, -beat) * 0.35
	end,
	shuffle = function(pose, clock)
		local beat = math.sin(clock * 10)
		pose.turn = math.sin(clock * 2.5) * 0.9
		pose.lift = math.abs(beat) * 0.15
		pose.leftLeg, pose.rightLeg = beat * 0.6, -beat * 0.6
		pose.leftArm, pose.rightArm = -beat * 0.9, beat * 0.9
		pose.leftOut, pose.rightOut = 0.25, 0.25
	end,
	bounce = function(pose, clock)
		local hop = math.abs(math.sin(clock * 5))
		pose.lift = hop * 0.7
		pose.turn = math.sin(clock * 2.5) * 0.35
		pose.leftArm = math.rad(60 + hop * 70)
		pose.rightArm = pose.leftArm
		pose.leftOut, pose.rightOut = 0.3, 0.3
		pose.leftLeg, pose.rightLeg = hop * 0.25, -hop * 0.25
	end,
	cheer = function(pose, clock)
		local hop = math.max(0, math.sin(clock * 9))
		pose.lift = hop * 0.55
		pose.leftArm = math.rad(160) + math.sin(clock * 18) * 0.12
		pose.rightArm = pose.leftArm
		pose.leftOut, pose.rightOut = 0.35, 0.35
	end,
	wave = function(pose, clock)
		pose.tilt = math.sin(clock * 3.5) * 0.06
		pose.rightOut = math.rad(145) + math.sin(clock * 7) * math.rad(24)
		pose.leftOut = 0.12
	end,
	laugh = function(pose, clock)
		local shake = math.sin(clock * 20)
		pose.lean = 0.24 + math.sin(clock * 2.2) * 0.2
		pose.lift = math.abs(shake) * 0.07
		pose.leftArm = math.rad(52) + shake * 0.06
		pose.rightArm = math.rad(52) - shake * 0.06
	end,
}

-- How someone stands at a moment in a move. An unknown move stands still.
function Moves.GetPose(id: string, clock: number): Pose
	local pose = stand()
	local fill = POSES[id]
	if fill then
		fill(pose, clock)
	end
	return pose
end

return Moves
