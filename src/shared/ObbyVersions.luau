--!strict

export type ObbyFeature = {
	version: number,
	id: string,
	name: string,
	expansion: string,
	summary: string,
}

local FEATURES: { ObbyFeature } = {
	{
		version = 1,
		id = "base_course",
		name = "Base Obby",
		expansion = "Starter Course",
		summary = "Three classic platforms from spawn to the finish pad.",
	},
	{
		version = 2,
		id = "moving_platform",
		name = "Moving Platform",
		expansion = "Starter Course",
		summary = "Adds a sliding yellow bridge across the first gap.",
	},
	{
		version = 3,
		id = "laser_bar",
		name = "Laser Sweeper",
		expansion = "Obstacle Wing",
		summary = "Adds a glowing hazard bar players jump over mid-course.",
	},
	{
		version = 4,
		id = "checkpoint_flag",
		name = "Checkpoint Flag",
		expansion = "Obstacle Wing",
		summary = "Adds a checkpoint pad that flips green when crossed.",
	},
	{
		version = 5,
		id = "mini_menu",
		name = "Stage Counter HUD",
		expansion = "Obstacle Wing",
		summary = "Adds a live stage counter overlay inside the preview.",
	},
	{
		version = 6,
		id = "speed_pad",
		name = "Speed Boost Pad",
		expansion = "Obstacle Wing",
		summary = "Adds a boost strip that speeds up the runner.",
	},
	{
		version = 7,
		id = "elevated_stairs",
		name = "Sky Stairs",
		expansion = "Sky Wing",
		summary = "Expands upward with floating steps above the finish pad.",
	},
	{
		version = 8,
		id = "spinner_hazard",
		name = "Spinning Bumper",
		expansion = "Sky Wing",
		summary = "Adds a rotating bumper obstacle on the upper deck.",
	},
	{
		version = 9,
		id = "finish_arch",
		name = "Victory Arch",
		expansion = "Sky Wing",
		summary = "Adds a truss archway framing the upper course.",
	},
	{
		version = 10,
		id = "crown_island",
		name = "Crown Island",
		expansion = "Grand Finale",
		summary = "Adds a high floating island with a spinning gold crown.",
	},
}

local function formatVersion(version: number): string
	local minor = math.max(0, version - 1)
	return `v1.{minor}`
end

local function getFeatureForVersion(version: number): ObbyFeature
	for _, feature in FEATURES do
		if feature.version == version then
			return feature
		end
	end
	if version <= 1 then
		return FEATURES[1]
	end
	return {
		version = version,
		id = `content_pack_{version}`,
		name = `Bonus Island #{version - #FEATURES}`,
		expansion = "Post-Launch",
		summary = "Adds extra polish and draws more players to your obby.",
	}
end

local function getNextFeature(currentVersion: number): ObbyFeature
	return getFeatureForVersion(currentVersion + 1)
end

local function getUnlockedFeatures(currentVersion: number): { ObbyFeature }
	local unlocked: { ObbyFeature } = {}
	for _, feature in FEATURES do
		if feature.version <= currentVersion then
			table.insert(unlocked, feature)
		end
	end
	return unlocked
end

local function hasFeature(currentVersion: number, id: string): boolean
	for _, feature in FEATURES do
		if feature.id == id then
			return currentVersion >= feature.version
		end
	end
	return false
end

return {
	Features = FEATURES,
	FormatVersion = formatVersion,
	GetFeatureForVersion = getFeatureForVersion,
	GetNextFeature = getNextFeature,
	GetUnlockedFeatures = getUnlockedFeatures,
	HasFeature = hasFeature,
}
