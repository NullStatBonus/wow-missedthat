-- AceConsole-3.0: Print and Printf of the library and of every addon that uses it.
local _, ns = ...
local Capture = ns.Capture
local LIB = "AceConsole-3.0"

local function keep(replaced, object, window, text)
    Capture.Record("aceconsole", replaced, { title = text, name = Capture.ObjectName(object), reply = true, window = window }, LIB)
end

-- The window named by the first argument. Asking the object itself could run code of the addon again.
local function isWindow(v)
    if type(v) ~= "table" then return false end
    for i = 1, NUM_CHAT_WINDOWS or 10 do if rawequal(v, _G["ChatFrame" .. i]) then return true end end
    return type(rawget(v, "AddMessage")) == "function"
end

-- The values of a call and the window it went to, or nil when this hook must not record it.
local function values(...)
    if Capture.AnyProtected(...) then return Capture.Refuse("aceconsole", LIB) end
    local first, from = ..., 1
    if isWindow(first) then
        if rawequal(first, ChatFrame2) or rawequal(first, COMBATLOG) then return end -- never recorded
        from = 2
    end
    local out = {}
    for i = from, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" then v = v == nil and "nil" or Capture.Plain(v) end
        if v == nil then return Capture.Leave("aceconsole", LIB) end -- an object: only the shown line has its text
        out[#out + 1] = v
    end
    return out, from == 2 and first or DEFAULT_CHAT_FRAME
end
local function onPrint(replaced, object, ...)
    local out, window = values(...)
    if out then keep(replaced, object, window, table.concat(out, " ")) end
end
local function onPrintf(replaced, object, ...)
    local out, window = values(...)
    if not out then return end
    local ok, text = pcall(string.format, unpack(out))
    if ok then keep(replaced, object, window, text) else Capture.Leave("aceconsole", LIB) end
end

local known = setmetatable({}, { __mode = "k" }) -- the library's own functions
Capture.Source("aceconsole", function()
    local ace = Capture.Library(LIB)
    if not ace then return end
    for _, method in ipairs({ "Print", "Printf" }) do if ace[method] then known[ace[method]] = true end end
    Capture.Attach(ace, "Print", onPrint); Capture.Attach(ace, "Printf", onPrintf)
    for object in pairs(ace.embeds or {}) do
        Capture.Attach(object, "Print", onPrint, known); Capture.Attach(object, "Printf", onPrintf, known)
    end
end)
