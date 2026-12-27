-- LibSink-2.0: whatever output the player chose for an addon. MissedThat is also an output of its own.
local _, ns = ...
local Capture = ns.Capture
local LIB, OUTPUT = "LibSink-2.0", "MissedThat"

-- Whether the player's output for this addon is the chat, so that the message is nowhere on screen.
local function onlyChat(sink, object)
    if not sink then return end
    local store = (sink.storageForAddon or {})[object]
    local output = sink.handlers and sink.handlers[sink.override] and sink.override or type(store) == "table" and store.sink20OutputSink
    return not ns.Protected(output) and output == "ChatFrame" or nil
end

-- Pour(text) of an addon that embeds the library, or Pour(addon, text) of the library itself.
local function onPour(replaced, object, text, more)
    if Capture.AnyProtected(object, text, more) then return Capture.Refuse("libsink", LIB) end
    if type(text) == "table" then object, text = text, more end
    Capture.Record("libsink", replaced, { title = text, name = Capture.ObjectName(object), reply = true, notice = onlyChat(Capture.Library(LIB), object) }, LIB)
end

local known = setmetatable({}, { __mode = "k" }) -- the library's own function
Capture.Source("libsink", function()
    local sink = Capture.Library(LIB)
    if not sink then return end
    if sink.Pour then known[sink.Pour] = true end
    Capture.Attach(sink, "Pour", onPour)
    for object in pairs(sink.embeds or {}) do Capture.Attach(object, "Pour", onPour, known) end
    if sink.handlers and not sink.handlers[OUTPUT] and sink.RegisterSink then
        -- The output itself does nothing: the hook on Pour keeps the message, whatever the output.
        sink:RegisterSink(OUTPUT, "MissedThat", ns.L["Keep it in the MissedThat history and show nothing."], function() end)
    end
end)
