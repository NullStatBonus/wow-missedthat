-- Text the player sees. A missing translation shows the English key.
local _, ns = ...
local translated = {}
ns.L = setmetatable(translated[GetLocale()] or {}, { __index = function(_, key) return key end })
