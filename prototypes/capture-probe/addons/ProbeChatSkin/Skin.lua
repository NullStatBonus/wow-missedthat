-- Replaces the chat frame's AddMessage, as chat skins do.
local old = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, text, ...) old(self, "[12:00] " .. tostring(text), ...) end
