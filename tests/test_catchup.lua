-- The reminder, the panel, and the moments of the game.
local ct = ...
local H = require("capture_helpers")
local strict = { failOnError = true }
local function start(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    return ctx.ns.Store, ctx.ns.CatchUp, ctx.ns.Moments
end
local function say(ctx, text) ProbeSender.chat(text); ctx.advance(0.5) end
local function fight(ctx, ...)
    ctx.combat(true); ctx.advance(3)
    for _, text in ipairs({ ... }) do say(ctx, text) end
    ctx.combat(false); ctx.advance(ctx.ns.Moments.SETTLE + 0.5)
end
-- What the visible rows say.
local function shown(U)
    local out = {}
    for _, b in ipairs(U.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row then out[#out + 1] = row.text or (row.need or row.row.entry).title end
    end
    return table.concat(out, " / ")
end
local function press(ctx, U, title, id)
    for _, b in ipairs(U.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row and not row.text and (row.need or row.row.entry).title == title then
            local c = b.missedThat.buttons[id]
            ctx.ok(c.frame:IsShown(), id .. " is there"); c.buttons[1]:Click(); ctx.advance(0.3); return
        end
    end
    error("no row " .. title)
end

ct.test("catchup: reminder, panel, keep, dismiss and done", strict, function(ctx)
    local S, U = start(ctx)
    S.account.remind = "always"
    fight(ctx, "one", "two", "three")
    local r = U.Parts().reminder
    ctx.ok(r:IsShown(), "reminder"); ctx.eq(r.title:GetText(), "3 notices during the fight.", "words"); ctx.eq(U.IsShown(), false, "the panel never opens by itself")
    r.button:Click(); ctx.advance(0.5)
    ctx.ok(U.IsShown() and not r:IsShown(), "panel in place of the reminder"); ctx.eq(shown(U), "You missed / three / two / one", "rows")
    press(ctx, U, "two", "keep"); ctx.eq(shown(U), "To do (1) / two / You missed / three / one", "kept")
    press(ctx, U, "three", "dismiss"); ctx.eq(shown(U), "To do (1) / two / You missed / one", "dismissed"); ctx.eq(#(S.View()), 3, "the history has all")
    U.Parts().parts.clear.buttons[1]:Click(); ctx.advance(0.3); ctx.eq(shown(U), "two", "cleared, and the kept one stays")
    press(ctx, U, "two", "done"); ctx.eq(shown(U), "Nothing left here. To add something, open the history and press To do beside a notice.", "done")
end)

ct.test("catchup: a new fight closes it, and nothing is lost", strict, function(ctx)
    local S, U = start(ctx)
    S.account.remind = "always"
    fight(ctx, "one"); U.Open(); ctx.advance(0.3)
    ctx.combat(true); ctx.eq(U.IsShown(), false, "closed by the fight"); ctx.advance(3); say(ctx, "two"); ctx.combat(false); ctx.advance(3)
    ctx.eq(U.Parts().reminder.title:GetText(), "2 notices during the fight.", "both"); U.Open(); ctx.advance(0.3); ctx.eq(shown(U), "You missed / two / one", "rows")
    CloseSpecialWindows(); ctx.eq(U.IsShown(), false, "Escape closes it"); ctx.advance(0.3); U.Open(); ctx.eq(shown(U), "Nothing left here. To add something, open the history and press To do beside a notice.", "the player closed it, so it is read")
end)

ct.test("catchup: it goes by itself, or stays, and sound and taskbar are a choice", strict, function(ctx)
    local S, U = start(ctx)
    local sounds, flashes, play, flash = 0, 0, PlaySound, FlashClientIcon
    PlaySound = function(id, ...) if id == (SOUNDKIT.TELL_MESSAGE or 3081) then sounds = sounds + 1 end; return play(id, ...) end; FlashClientIcon = function() if debugstack():find("CatchUp.lua", 1, true) then flashes = flashes + 1 end end -- the game flashes at the start of a fight
    S.account.remind = "always"; fight(ctx, "one"); ctx.eq(sounds, 0, "no sound at first"); ctx.eq(flashes, 0, "no flash at first")
    ctx.advance(U.STAY + 1); ctx.eq(U.Parts().reminder:IsShown(), false, "goes")
    S.account.remindStay, S.account.remindSound, S.account.remindFlash = true, true, true
    fight(ctx, "two"); ctx.advance(U.STAY * 3); ctx.ok(U.Parts().reminder:IsShown(), "stays"); ctx.eq(sounds, 1, "one sound"); ctx.eq(flashes, 1, "one flash")
    U.Parts().reminder.button:Click("RightButton"); ctx.eq(U.Parts().reminder:IsShown(), false, "right-click closes"); ctx.eq(U.IsShown(), false, "and opens nothing")
    PlaySound, FlashClientIcon = play, flash
end)

ct.test("game: a summon waits, and is over when it is taken back", strict, function(ctx)
    local S = start(ctx)
    local real = C_SummonInfo.GetSummonConfirmTimeLeft
    C_SummonInfo.GetSummonConfirmTimeLeft = function() return 120 end
    ctx.fire("CONFIRM_SUMMON", 0, false); ctx.advance(0.5)
    ctx.eq(S.Needs()[1] and S.Needs()[1].title, "A summon is waiting for you.", "needs you"); ctx.eq(ctx.ns.CatchUp.Left(S.Needs()[1]):find("min left") ~= nil, true, "time")
    ctx.fire("CANCEL_SUMMON"); ctx.eq(#S.Needs(), 0, "over")
    S.off["game.summon"] = true; ctx.fire("CONFIRM_SUMMON", 0, false); ctx.advance(0.5); ctx.eq(#S.Needs(), 0, "turned off")
    C_SummonInfo.GetSummonConfirmTimeLeft = real
end)

ct.test("game: mail that runs out, without its sender or subject", strict, function(ctx)
    local S = start(ctx)
    local items, info = GetInboxNumItems, GetInboxHeaderInfo
    local box = { { 0, 2.5, 1 }, { 50, 0.5 }, { 0, 1 }, { 0, 20, 3 } }
    GetInboxNumItems = function() return #box end
    GetInboxHeaderInfo = function(i) return "icon", "paper", "Scout", "private", box[i][1], 0, box[i][2], box[i][3] end
    ctx.fire("MAIL_INBOX_UPDATE"); ctx.advance(0.5); ctx.fire("MAIL_INBOX_UPDATE"); ctx.advance(0.5)
    ctx.eq(#S.Needs(), 1, "one line"); ctx.eq(S.Needs()[1].title, "2 letters with items or money run out soon.", "only those with something inside")
    ctx.eq(ctx.ns.CatchUp.Left(S.Needs()[1]):find("11 h") ~= nil or ctx.ns.CatchUp.Left(S.Needs()[1]):find("12 h") ~= nil, true, "the first one counts")
    box = {}; ctx.fire("MAIL_INBOX_UPDATE"); ctx.eq(#S.Needs(), 0, "taken out")
    GetInboxNumItems, GetInboxHeaderInfo = items, info
end)

ct.test("catchup: what comes while the panel is open stays new when it closes", strict, function(ctx)
    local S, U, M = start(ctx)
    S.account.remind = "always"; fight(ctx, "one"); U.Open(); ctx.advance(0.5)
    ctx.combat(true); ctx.advance(0.1); U.Open(); ctx.advance(0.5); ctx.ok(U.IsShown(), "opened in the fight")
    S.Add({ addon = "ProbeSender", method = "chat", title = "late", moment = M.Id() }); U.Close()
    ctx.eq(#M.Rows(), 1, "one is left"); ctx.eq(M.Rows()[1].entry.title, "late", "the one that was not shown"); ctx.combat(false)
end)

ct.test("game: a new summon comes after the last one was finished, and one taken back at once is not kept", strict, function(ctx)
    local S = start(ctx)
    local real = C_SummonInfo.GetSummonConfirmTimeLeft
    C_SummonInfo.GetSummonConfirmTimeLeft = function() return 120 end
    ctx.fire("CONFIRM_SUMMON", 0, false); ctx.advance(0.5); S.Done(S.Needs()[1].nr, "player")
    ctx.fire("CONFIRM_SUMMON", 0, false); ctx.advance(0.5); ctx.eq(#S.Needs(), 1, "again"); ctx.fire("CANCEL_SUMMON"); ctx.advance(0.5)
    ctx.fire("CONFIRM_SUMMON", 0, false); ctx.fire("CANCEL_SUMMON"); ctx.advance(0.5); ctx.eq(#S.Needs(), 0, "over before it was saved")
    C_SummonInfo.GetSummonConfirmTimeLeft = real
end)

ct.test("catchup: To do stands on every row of the history, says what it added, and undoes it", strict, function(ctx)
    local S, U = start(ctx)
    local W = ctx.ns.Window
    S.Add({ addon = "ProbeSender", method = "chat", title = "Buy arrows", urgency = "high" }); W.Show(); ctx.advance(0.6)
    local function row() for _, b in ipairs(W.Parts().list.buttons) do if b:IsShown() and b.boundRow and b.boundRow.row then return b end end end
    local p = W.Parts()
    ctx.ok(row().todo.frame:IsShown(), "the button is there without opening anything"); ctx.ok(row().todo.GetText():find("To do", 1, true), "its words")
    row().todo.buttons[1]:Click(); ctx.advance(0.6)
    ctx.eq(S.Needs()[1].title, "Buy arrows", "on the list"); ctx.ok(p.foot.text:GetText():find("Added to To do: Buy arrows", 1, true), "said which one"); ctx.ok(row().todo.GetText():find("Done", 1, true), "now it says Done")
    p.foot.undo.buttons[1]:Click(); ctx.advance(0.6); ctx.eq(#S.Needs(), 0, "undone")
    row().todo.buttons[1]:Click(); ctx.advance(0.6); U.Open(); ctx.advance(0.5); ctx.eq(shown(U), "Buy arrows", "in the panel"); press(ctx, U, "Buy arrows", "done"); ctx.eq(#S.Needs(), 0, "done")
    ctx.advance(0.6); ctx.eq(p.foot.text:GetText(), "Nothing is hidden", "nothing left to undo")
end)
