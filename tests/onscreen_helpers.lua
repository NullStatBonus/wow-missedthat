-- Shared by the test_onscreen files, which are split by topic so that none needs more than CheckThat's 300 seconds.

-- ctx.keys: [fieldKey] = its place on the page. It belongs to one test, so nothing is left for the next one.
local function open(ctx)
    local O, lib = ctx.ns.Settings, LibStub("LibThatThat-1.0")
    local make = lib.NewFormPage
    lib.NewFormPage = function(host)
        if host.id == "screen" then ctx.keys = {}; for i, item in ipairs(host.items) do if item.fieldKey then ctx.keys[item.fieldKey] = i end end end
        return make(host)
    end
    ctx.advance(0.3); O.Open("screen"); ctx.advance(0.3)
    return ctx.ns.OnScreen, O
end
local function field(ctx, key)
    ctx.advance(0.3)
    local row = ctx.ns.Settings.window.form.rows[ctx.keys[key]]
    return row and row.frame:IsShown() and row or nil
end
-- What the player picks in a list.
local function pick(ctx, button, menu, title)
    button:Click(); ctx.advance(0.1)
    for _, b in ipairs(menu.buttons or menu.rows or {}) do
        if b:IsShown() and b.title:GetText():gsub("^%[.%] ", "") == title then b:Click(); ctx.advance(0.3); return end
    end
    local seen = {}
    for _, b in ipairs(menu.buttons or menu.rows or {}) do seen[#seen + 1] = tostring(b:IsShown()) .. ":" .. tostring(b.title:GetText()) end
    error("no choice " .. title .. " in " .. table.concat(seen, ", "))
end
local function choose(ctx, key, title) local row = field(ctx, key); pick(ctx, row.control, row.menu, title) end
-- The list and the switch in the row of a category.
local function group(ctx, c, title) local g = field(ctx, c).group; pick(ctx, g.buttons[1], g.menu, title) end
local function groupOf(ctx, c) return field(ctx, c).group.buttons[1].title:GetText() end
local function switch(ctx, c) field(ctx, c).shown.control:Click(); ctx.advance(0.3) end
local function layout(ctx, n) field(ctx, "layouts").buttons[n]:Click(); ctx.advance(0.3) end
-- What a player reads and clicks in the look of a group: find(row, title) is the smallest frame with that text.
local function find(row, title)
    local function look(f)
        for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText() == title then return f end end
        for _, c in ipairs({ f:GetChildren() }) do local got = c:IsVisible() and look(c); if got then return got end end
    end
    return row and look(row.frame) or nil
end
local function box(row, title)
    local function edit(f) for _, c in ipairs({ f:GetChildren() }) do local got = c:GetObjectType() == "EditBox" and c or edit(c); if got then return got end end end
    local f = assert(find(row, title), title); return edit(f)
end
local function value(ctx, key, title) return box(field(ctx, key), title):GetText() end
local function enter(ctx, key, title, text) local b = box(field(ctx, key), title); b:SetText(text); ctx.advance(0.1); b:GetScript("OnEnterPressed")(b); ctx.advance(0.3) end
local function press(ctx, key, title) assert(find(field(ctx, key), title), title):Click(); ctx.advance(0.3) end
-- The samples that were sent since the last call: [category] = detail.
local function samples(ctx)
    local lib, got = LibStub("LibThatThat-1.0"), {}
    local h = lib.ObserveNotices("Test", function(event, r) if r.type == "sample" and event ~= "cancelled" then got[r.category] = r.detail elseif r.type == "sample" then got[r.category] = nil end end)
    ctx.advance(0.1); h.Release(); return got
end
local function shown(ctx, words)
    for _, row in ipairs(ctx.ns.Settings.window.form.rows) do
        local label = row.title or row.frame
        local text = row.frame:IsShown() and label.GetText and label:GetText()
        if text and text:find(words, 1, true) then return true end
    end
end
local function join(id, category, saved) return assert(LibStub("LibThatThat-1.0").RegisterNotices(id, { title = id, saved = saved or {}, category = category })) end

return { open = open, field = field, choose = choose, group = group, groupOf = groupOf, switch = switch, layout = layout, find = find, value = value, enter = enter, press = press, samples = samples, shown = shown, join = join }
