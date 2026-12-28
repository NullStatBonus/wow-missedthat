-- The saved place and size of the history window.
local ct = ...
local H = require("window_helpers")
local start, note, strict = H.start, H.note, H.strict

ct.test("window: its place is kept, and logging out counts as closing", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one"))
    W.Show(); W.view.frame:SetSize(700, 500); ctx.fire("PLAYER_LOGOUT")
    ctx.eq(MissedThatDB.window.width, 700, "width"); ctx.eq(S.Summary().new, 0, "read")
    ctx.reload()
    ctx.ns.Window.Show(); ctx.eq(math.floor(ctx.ns.Window.view.frame:GetWidth() + 0.5), 700, "width after a reload")
end)

ct.test("window: a smaller window opens again at the same place and size", { failOnError = true }, function(ctx)
    local W, O = ctx.ns.Window, ctx.ns.Settings
    W.Show(); O.Open("appearance"); O.themes.SetLook({ scale = 0.8 }); ctx.advance(1)
    local f = W.view.frame
    ctx.ok(math.abs(f:GetScale() - 0.8) < 0.001, "smaller"); f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -90); ctx.advance(0.1)
    local x, y, w = f:GetLeft(), f:GetTop(), f:GetWidth()
    W.view.Close(); ctx.reload(); W = ctx.ns.Window; W.Show(); ctx.advance(0.5); f = W.view.frame
    ctx.ok(math.abs(f:GetScale() - 0.8) < 0.001, "still smaller"); ctx.ok(math.abs(f:GetLeft() - x) < 1, "left " .. f:GetLeft() .. " " .. x); ctx.ok(math.abs(f:GetTop() - y) < 1, "top " .. f:GetTop() .. " " .. y); ctx.ok(math.abs(f:GetWidth() - w) < 1, "width")
end)

-- Closes the window at one size setting, and returns its frame after a reload at 100%.
local function sized(ctx, before, after)
    local W, O = ctx.ns.Window, ctx.ns.Settings
    local function scale(v) O.Open("appearance"); O.themes.SetLook({ scale = v }); ctx.advance(1) end
    -- What the corner of the window does when the player pulls it.
    local function pull(w, h) local f = W.view.frame; f:StartSizing("BOTTOMRIGHT"); f:SetSize(w, h); f:StopMovingOrSizing(); ctx.advance(0.1) end
    W.Show(); ctx.advance(0.3); if before then before(pull) end
    scale(2.5); local small = W.view.frame:GetWidth()
    if after then after(pull) end
    W.view.Close(); ctx.reload(); W, O = ctx.ns.Window, ctx.ns.Settings
    W.Show(); ctx.advance(0.3); W.view.Close() -- opened and closed again at 250%
    scale(false); ctx.reload(); W = ctx.ns.Window; W.Show(); ctx.advance(0.3)
    local f = W.view.frame
    ctx.eq(f:GetScale(), 1, "100%")
    return math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5), small
end
ct.test("window size: closing at 250% does not save the frame that was made smaller to fit", strict, function(ctx)
    local w, h, small = sized(ctx)
    ctx.ok(small < 799, "smaller at 250%: " .. small); ctx.eq(w, 800, "width"); ctx.eq(h, 620, "height")
end)

ct.test("window size: what the player pulled at 100% stays after closing at 250%", strict, function(ctx)
    local w, h, small = sized(ctx, function(pull) pull(790, 600) end)
    ctx.ok(small < 789, "smaller at 250%: " .. small); ctx.eq(w, 790, "width"); ctx.eq(h, 600, "height")
end)

ct.test("window size: what the player pulled at 250% stays", strict, function(ctx)
    local w, h = sized(ctx, nil, function(pull) pull(390, 350) end)
    ctx.eq(w, 390, "width"); ctx.eq(h, 350, "height")
end)
