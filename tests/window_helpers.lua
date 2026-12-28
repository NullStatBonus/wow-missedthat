-- Shared by the test_window files, which are split by topic so that none needs more than CheckThat's 300 seconds.
local function start(ctx)
    local ns, clock = ctx.ns, { at = 1000000000 }
    ns.Store.now = function() return clock.at end
    ns.Interest.login = nil -- the time after a login is over
    ns.Store.Load(); ns.Store.Clear()
    return ns.Store, ns.Window, clock
end
local function note(addon, title, more)
    local n = { addon = addon, method = "chat", title = title }
    for k, v in pairs(more or {}) do n[k] = v end
    return n
end
-- What the visible rows say, from top to bottom.
local function shown(ctx)
    ctx.advance(0.6)
    local out = {}
    for _, b in ipairs(ctx.ns.Window.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row then out[#out + 1] = row.text or row.row.entry.title end
    end
    return table.concat(out, " / ")
end
local function click(ctx, title)
    for _, b in ipairs(ctx.ns.Window.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row and (row.text or row.row.entry.title):find(title, 1, true) then b:Click(); ctx.advance(0.1); return end
    end
    error("no row " .. title)
end
local function pick(ctx, control, title)
    control.buttons[1]:Click(); ctx.advance(0.1)
    for _, b in ipairs(ctx.ns.Window.Parts().menu.buttons) do
        if b:IsShown() and b.title:GetText():find(title, 1, true) then b:Click(); ctx.advance(0.1); return end
    end
    error("no choice " .. title)
end
-- Opens the list of places from a row, and picks one.
local function move(ctx, title, to)
    for _, b in ipairs(ctx.ns.Window.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row and row.row and row.row.entry.title:find(title, 1, true) then return pick(ctx, b.move, to) end
    end
    error("no row " .. title)
end
local function place(ctx, to) pick(ctx, ctx.ns.Window.Parts().rule.hide, to) end
local function go(ctx, id) ctx.ns.Window.Go(id); ctx.advance(0.1) end
local strict = { failOnError = true }

return { start = start, note = note, shown = shown, click = click, pick = pick, move = move, place = place, go = go, strict = strict }
