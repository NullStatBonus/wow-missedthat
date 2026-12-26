-- LibToast-1.0: toasts, also those that wait in its queue.
local _, ns = ...
local Capture = ns.Capture
local LIB = "LibToast-1.0"

-- builtOver: how many toasts were active when a template ran. LibToast throws an empty toast away, and this keeps it
-- from being confused with the one before it.
-- waiting: the senders of the queued toasts, first in, first out like LibToast's own queue. Never their words.
local builtOver, waiting = nil, {}

local function onTemplate() builtOver = #Capture.Library(LIB).active_toasts end

local function onToast(replaced, _, template)
    local lib = Capture.Library(LIB)
    local active, queue, over = lib.active_toasts, lib.queued_toasts, builtOver
    builtOver = nil
    local queued = {}
    while #waiting > #queue do queued[#queued + 1] = table.remove(waiting, 1) end
    if not over and #queued == 0 and #queue > #waiting then
        while #waiting < #queue - 1 do waiting[#waiting + 1] = {} end
        local sender = Capture.Sender()
        if replaced or sender.kind ~= "addon" then sender = {} end
        waiting[#waiting + 1] = sender
        Capture.Check(sender)
        return
    end
    if type(template) ~= "string" then return end -- LibSink sent it, and its own hook records it
    if not over or #active ~= over + 1 then
        if queued[1] then Capture.Leave("libtoast", LIB, queued) end -- an empty toast can still have printed something
        return
    end
    local toast = active[#active]
    local title, text = toast.title:GetText(), toast.text:GetText()
    Capture.Record("libtoast", replaced, { title = title, detail = text, queued = queued[1] and queued }, LIB)
end

Capture.Source("libtoast", function()
    local toast = Capture.Library(LIB)
    if not toast then return end
    Capture.Attach(toast, "Spawn", onToast); Capture.Attach(toast, "Register", Capture.Scan)
    for object in pairs(toast.embeds or {}) do
        Capture.Attach(object, "SpawnToast", onToast); Capture.Attach(object, "RegisterToast", Capture.Scan)
    end
    for template in pairs(toast.templates or {}) do Capture.Attach(toast.templates, template, onTemplate) end
end)
