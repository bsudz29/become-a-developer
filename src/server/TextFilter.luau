--!strict

-- Roblox's text filter, for anything a player typed that others can see.

local TextService = game:GetService("TextService")

local TextFilter = {}

-- Yields. Returns nil if the text couldn't be checked, in which case nobody else may see it.
function TextFilter.ForEveryone(text: string, userId: number): string?
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and filtered ~= "" then filtered else nil
end

return TextFilter
