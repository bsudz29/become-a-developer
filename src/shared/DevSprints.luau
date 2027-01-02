--!strict

-- The quick optional challenges that speed up an update while it builds. The server makes one for each update
-- and checks the answer. Logic blocks are a tiny script for the thing being built; key bursts are keys to press in order.

export type Sprint = {
	id: number, -- a late answer can't count for the next update
	kind: string, -- "blocks" or "keys"
	steps: { string }, -- the blocks in a random order, or the keys in the order to press them
}
export type Script = { goal: string, blocks: { string } }

local BURST_LENGTH = 5
local KEYS = { "F", "G", "H", "J" } -- not W, A, S, or D, which walk

-- By update ID. The goal has to make the order clear, because only this order counts.
local SCRIPTS: { [string]: Script } = {
	moving_platform = { goal = "Keep sliding: left, then right.", blocks = { "Forever", "Slide left", "Slide right" } },
	laser_bar = { goal = "Touching the laser sends players back.", blocks = { "When laser touched", "Send to checkpoint" } },
	checkpoint_flag = { goal = "Turn the flag green, then save the spot.", blocks = { "When flag touched", "Turn flag green", "Save the spot" } },
	mini_menu = { goal = "Count the stage, then show the number.", blocks = { "When stage reached", "Add 1 to stage", "Show stage" } },
	speed_pad = { goal = "Run fast, then slow back down.", blocks = { "When pad touched", "Run fast", "Wait, then slow down" } },
	elevated_stairs = { goal = "Place a step, then move up for the next.", blocks = { "Repeat 3 times", "Place a step", "Move up" } },
	spinner_hazard = { goal = "Keep spinning, then bump who it hits.", blocks = { "Forever", "Spin a little", "Bump who it hits" } },
	finish_arch = { goal = "Drop confetti, then play the fanfare.", blocks = { "When someone wins", "Drop confetti", "Play fanfare" } },
	crown_island = { goal = "Give the crown, then show the win.", blocks = { "When crown touched", "Give the crown", "Show \"You win!\"" } },
	bonus_levels = { goal = "Load a level, then take the player there.", blocks = { "When level beaten", "Load a new level", "Move player there" } },
	polish_pass = { goal = "Play a thud, then shake the screen.", blocks = { "When player lands", "Play a thud", "Shake the screen" } },

	big_backpack = { goal = "Everyone starts with the bigger bag.", blocks = { "When game starts", "Set bag size to 25" } },
	golden_sell_pad = { goal = "Pay double, then empty the bag.", blocks = { "When pad touched", "Pay double", "Empty the bag" } },
	pet_pup = { goal = "Keep finding a pile, then fetching a coin.", blocks = { "Forever", "Run to a pile", "Fetch a coin" } },
	beach_zone = { goal = "Take the coins, then open the gate.", blocks = { "When gate touched", "Take the coins", "Open the gate" } },
	lucky_gems = { goal = "Put the gem in the bag, then hide it.", blocks = { "When gem clicked", "Put gem in bag", "Hide the gem" } },
	speed_shoes = { goal = "Everyone starts out faster.", blocks = { "When game starts", "Set run speed to fast" } },
	pet_dragon = { goal = "Keep flying to a pile, then grabbing a coin.", blocks = { "Forever", "Fly to a pile", "Grab a coin" } },
	lava_zone = { goal = "Take the coins, then lower the bridge.", blocks = { "When gate touched", "Take the coins", "Lower the bridge" } },
	coin_golem = { goal = "Take 1 health, then shake the golem.", blocks = { "When golem clicked", "Take 1 health", "Shake the golem" } },
	new_season = { goal = "Reset the goals, then tell everyone.", blocks = { "When season starts", "Reset the goals", "Tell everyone" } },
	juicy_effects = { goal = "Make the coin pop, then add sparkles.", blocks = { "When coin collected", "Pop the coin", "Add sparkles" } },

	second_dropper = { goal = "Keep dropping a brick, then waiting.", blocks = { "Forever", "Drop a brick", "Wait 1 second" } },
	brick_upgrader = { goal = "Double the brick, then turn it blue.", blocks = { "When brick passes", "Double its value", "Turn it blue" } },
	fast_belt = { goal = "The belt starts out faster.", blocks = { "When game starts", "Set belt speed to fast" } },
	factory_walls = { goal = "Take the cash, then put up the walls.", blocks = { "When button touched", "Take the cash", "Put up the walls" } },
	gem_dropper = { goal = "Keep dropping a gem, then waiting.", blocks = { "Forever", "Drop a gem", "Wait 2 seconds" } },
	auto_collector = { goal = "Pay the owner, then remove the brick.", blocks = { "When brick arrives", "Pay the owner", "Remove the brick" } },
	laser_door = { goal = "Check who it is, then send strangers back.", blocks = { "When laser touched", "If not the owner", "Send them back" } },
	second_floor = { goal = "Take the cash, then build the stairs.", blocks = { "When button touched", "Take the cash", "Build the stairs" } },
	golden_statue = { goal = "Copy the owner, then paint it gold.", blocks = { "When button touched", "Copy the owner", "Paint it gold" } },
	new_wing = { goal = "Build the wing, then tell everyone.", blocks = { "When wing bought", "Build the wing", "Tell everyone" } },
	shiny_bricks = { goal = "Make the brick shine, then add value.", blocks = { "When brick drops", "Make it shine", "Add 1 to its value" } },

	the_lurker = { goal = "Look around, then chase who it sees.", blocks = { "Forever", "Look for players", "Chase the closest" } },
	flickering_lights = { goal = "Keep turning it off, then on again.", blocks = { "Forever", "Turn lamp off", "Turn lamp on" } },
	thunderstorm = { goal = "Flash the windows, then play thunder.", blocks = { "When lightning strikes", "Flash the windows", "Play thunder" } },
	haunted_portrait = { goal = "Jump out, then go back in the frame.", blocks = { "When player walks by", "Jump out", "Go back in the frame" } },
	hiding_closets = { goal = "Hide the player, then lose the Lurker.", blocks = { "When player steps in", "Hide the player", "Make the Lurker leave" } },
	east_wing = { goal = "Open the door, then hide a key inside.", blocks = { "When game starts", "Open the east door", "Hide the fourth key" } },
	creepy_doll = { goal = "Check nobody is looking, then move.", blocks = { "Forever", "If nobody is looking", "Move closer" } },
	fuse_box = { goal = "Turn on the power, then light the lamps.", blocks = { "When switch flipped", "Turn on the power", "Light every lamp" } },
	secret_room = { goal = "Slide the bookcase, then show the treasure.", blocks = { "When red book pulled", "Slide the bookcase", "Show the treasure" } },
	new_chapter = { goal = "Load the chapter, then lock the doors.", blocks = { "When chapter starts", "Load the house", "Lock the doors" } },
	better_scares = { goal = "Play a scream, then shake the screen.", blocks = { "When player caught", "Play a scream", "Shake the screen" } },
}

local DevSprints = { Keys = KEYS }

function DevSprints.GetScript(featureId: string): Script?
	return SCRIPTS[featureId]
end

function DevSprints.New(id: number, featureId: string, random: Random): Sprint
	local found = SCRIPTS[featureId]
	if found and random:NextNumber() < 0.5 then
		local steps = table.clone(found.blocks)
		random:Shuffle(steps)
		return { id = id, kind = "blocks", steps = steps }
	end
	local steps: { string } = {}
	for _ = 1, BURST_LENGTH do
		table.insert(steps, KEYS[random:NextInteger(1, #KEYS)])
	end
	return { id = id, kind = "keys", steps = steps }
end

-- `answer` can be anything, because it comes from a player.
function DevSprints.IsCorrect(sprint: Sprint, featureId: string, answer: any): boolean
	local expected = sprint.steps
	if sprint.kind == "blocks" then
		local found = SCRIPTS[featureId]
		if not found then
			return false
		end
		expected = found.blocks
	end
	if typeof(answer) ~= "table" or #answer ~= #expected then
		return false
	end
	for index, step in expected do
		if answer[index] ~= step then
			return false
		end
	end
	return true
end

return DevSprints
