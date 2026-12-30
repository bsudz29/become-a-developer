--!strict

export type ObbyFeature = {
	version: number,
	id: string,
	name: string,
	summary: string,
}

local FEATURES: { ObbyFeature } = {
	{
		version = 1,
		id = "base_course",
		name = "Base Obby",
		summary = "Classic jump platforms from spawn to the finish pad.",
	},
	{
		version = 2,
		id = "moving_platform",
		name = "Moving Platform",
		summary = "Adds a sliding bridge over the main gap.",
	},
	{
		version = 3,
		id = "laser_bar",
		name = "Laser Sweeper",
		summary = "Adds a glowing hazard bar players jump over.",
	},
	{
		version = 4,
		id = "checkpoint_flag",
		name = "Checkpoint Flag",
		summary = "Adds a mid-course checkpoint pad and waving flag.",
	},
	{
		version = 5,
		id = "mini_menu",
		name = "In-Game HUD",
		summary = "Adds a mini stage counter and menu bar inside the preview.",
	},
	{
		version = 6,
		id = "speed_pad",
		name = "Speed Boost Pad",
		summary = "Adds a glowing boost strip near the final jump.",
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
		name = `Bonus Stage #{version - #FEATURES}`,
		summary = "Adds extra polish and replayable jumps to keep players coming back.",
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
