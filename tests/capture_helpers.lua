-- Shared by the test_capture files. The senders are invented addons from prototypes/capture-probe. The libraries are the real ones.

local function load(name) local ok, why = C_AddOns.LoadAddOn(name); assert(ok, name .. ": " .. tostring(why)) end
local function senders() load("ProbeSender"); ProbeSender.embed() end
-- What was recorded since the last call, oldest first.
local function drain(ctx)
    ctx.advance(0.5)
    local S, out = ctx.ns.Store, {}
    for _, row in ipairs((S.View({ hidden = true }))) do table.insert(out, 1, row.entry) end
    S.Clear()
    return out
end
local function one(ctx, what, method, text, sender)
    local log = drain(ctx)
    ctx.eq(#log, 1, what .. ": entries")
    ctx.eq(log[1].method, method, what .. ": method")
    ctx.eq(log[1].detail or log[1].title, text, what .. ": text")
    ctx.eq(log[1].addon, sender, what .. ": sender")
    ctx.eq(log[1].count, 1, what .. ": recorded once")
    return log[1]
end
local function healthy(ctx) ctx.eq(ctx.ns.Capture.errors, 0, "errors " .. tostring(ctx.ns.Capture.lastError)) end

return { load = load, senders = senders, drain = drain, one = one, healthy = healthy }
