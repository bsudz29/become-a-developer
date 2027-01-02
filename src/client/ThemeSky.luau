--!strict

-- The sky of the skin being played. It changes Lighting on this player's screen only, and puts it all back after.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Themes = require(ReplicatedStorage.Shared.Themes)

type Change = { object: any, property: string, old: any }

local ThemeSky = {}

local changes: { Change } = {}
local addedAtmosphere: Atmosphere? = nil

local function set(object: any, property: string, value: any)
	table.insert(changes, { object = object, property = property, old = object[property] })
	object[property] = value
end

function ThemeSky.Restore()
	for _, change in changes do
		change.object[change.property] = change.old
	end
	table.clear(changes)
	if addedAtmosphere then
		addedAtmosphere:Destroy()
		addedAtmosphere = nil
	end
end

function ThemeSky.Apply(theme: Themes.Theme)
	ThemeSky.Restore()
	local mood = theme.mood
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
		made.Parent = Lighting
		addedAtmosphere = made
		atmosphere = made
	end
	set(atmosphere, "Color", mood.air)
	set(atmosphere, "Decay", mood.glow)
	set(atmosphere, "Haze", mood.haze)
	set(atmosphere, "Density", mood.density)
	set(atmosphere, "Glare", 0)
end

return ThemeSky
