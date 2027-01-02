--!strict

-- The sky of the skin being played, plus the glow and sun rays of the best GPU. It changes Lighting on this player's screen only, and puts it all back after.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Themes = require(ReplicatedStorage.Shared.Themes)

type Change = { object: any, property: string, old: any }

local NIGHT_AIR = Color3.fromRGB(16, 18, 30)
local NIGHT_AMBIENT = Color3.fromRGB(30, 30, 42)

local ThemeSky = {}

local changes: { Change } = {}
local added: { Instance } = {}

local function set(object: any, property: string, value: any)
	table.insert(changes, { object = object, property = property, old = object[property] })
	object[property] = value
end

function ThemeSky.Restore()
	for _, change in changes do
		change.object[change.property] = change.old
	end
	table.clear(changes)
	for _, instance in added do
		instance:Destroy()
	end
	table.clear(added)
end

local function add(instance: Instance)
	instance.Parent = Lighting
	table.insert(added, instance)
end

-- `isNight` is for horror, which is dark in every skin. The skin still tints the air.
function ThemeSky.Apply(theme: Themes.Theme, gpuTier: number, isNight: boolean?)
	ThemeSky.Restore()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		set(sky, "MoonAngularSize", 0) -- no ground hides it here, so it would show below the game
	end
	if gpuTier >= 3 then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.15
		bloom.Size = 20
		bloom.Threshold = 2
		add(bloom)
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.08
		rays.Spread = 0.7
		add(rays)
	end
	if gpuTier >= 2 then
		local color = Instance.new("ColorCorrectionEffect")
		color.Contrast = 0.06
		color.Saturation = 0.12
		add(color)
	end
	local mood = theme.mood
	if isNight then
		local air = if mood then mood.air else Color3.fromRGB(60, 70, 110)
		mood = { clock = 0, haze = 1.5, density = 0.3, air = NIGHT_AIR:Lerp(air, 0.2), glow = NIGHT_AIR, ambient = NIGHT_AMBIENT, brightness = 0.6, exposure = 0.1 }
	end
	if not mood then
		return
	end
	set(Lighting, "ClockTime", mood.clock)
	set(Lighting, "Brightness", mood.brightness)
	set(Lighting, "ExposureCompensation", mood.exposure or 0)
	set(Lighting, "Ambient", mood.ambient)
	set(Lighting, "OutdoorAmbient", mood.ambient)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local made = Instance.new("Atmosphere")
		add(made)
		atmosphere = made
	end
	set(atmosphere, "Color", mood.air)
	set(atmosphere, "Decay", mood.glow)
	set(atmosphere, "Haze", mood.haze)
	set(atmosphere, "Density", mood.density)
	set(atmosphere, "Glare", 0)
end

return ThemeSky
