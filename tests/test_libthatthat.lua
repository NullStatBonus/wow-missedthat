local ct = ...

-- The embedded library already has shared notices. These tests use a stand-in, so they start the listener afresh.
local function fresh(ctx)
    LibStub("LibThatThat-1.0").ObserveNotices = nil
    local sources = ctx.ns.Capture.sources
    for i = #sources, 1, -1 do if sources[i].id == "libthatthat" then table.remove(sources, i) end end
    assert(loadfile(package.path:match("^(.-)/%?%.lua") .. "/../MissedThat/Sources/LibThatThat.lua"))("MissedThat", ctx.ns)
end

-- A bus as the design describes it: stored events come on the next update, later ones when they happen.
local function start(ctx, stored)
    local ns, bus, clock = ctx.ns, { ids = {} }, { at = 1000000000 }
    fresh(ctx)
    ns.Store.now = function() return clock.at end
    ns.Interest.login = nil
    ns.Store.Load(); ns.Store.Clear()
    LibStub("LibThatThat-1.0").ObserveNotices = function(id, callback)
        bus.ids[#bus.ids + 1] = id
        bus.tell = function(event, r) callback(event, r); if not bus.hold then ctx.advance(0.1) end end
        C_Timer.After(0, function() for _, s in ipairs(stored or {}) do callback(s[1], s[2]) end end)
        return { Release = function() end }
    end
    ctx.advance(1); ns.Capture.Scan(); ctx.advance(0.1)
    return ns.Store, bus, clock
end
local function record(id, title, more)
    local r = { id = id, source = "KeepThat", sourceTitle = "KeepThat", type = "stock", title = title, urgency = "normal", requested = "normal", category = "supplies", count = 1 }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end
local function all(S) return (S.View({ hidden = true })) end

ct.test("libthatthat: nothing happens without shared notices, and one listener with them", function(ctx)
    fresh(ctx); ctx.ns.Capture.Scan(); ctx.eq(ctx.ns.Capture.errors, 0, "no bus")
    local S, bus = start(ctx); ctx.ns.Capture.Scan()
    ctx.eq(#bus.ids, 1, "once"); ctx.eq(bus.ids[1], "MissedThat", "name")
end)

ct.test("libthatthat: stored notices and new ones are kept once", function(ctx)
    local S, bus = start(ctx, { { "waited", record(1, "Low on arrows") }, { "shown", record(1, "Low on arrows") } })
    bus.tell("expired", record(1, "Low on arrows"))
    local rows = all(S); local e = rows[1].entry
    ctx.eq(#rows, 1, "one"); ctx.eq(e.count, 1, "once"); ctx.eq(e.result, "shown", "shown, then over"); ctx.eq(e.addon, "KeepThat", "sender")
    ctx.eq(S.Category(e), "supplies", "category"); ctx.eq(e.type, "event", "its own kind name is no type"); ctx.eq(S.Summary().new, 1, "counts")
end)

ct.test("libthatthat: news about a notice takes its place, and repeats count", function(ctx)
    local S, bus = start(ctx)
    bus.tell("shown", record(1, "3 sold")); bus.tell("updated", record(1, "5 sold", { count = 2 }))
    ctx.eq(#all(S), 1, "one"); ctx.eq(all(S)[1].entry.title, "5 sold", "the newest"); ctx.eq(all(S)[1].entry.result, "shown", "still shown")
    ctx.eq(all(S)[1].count, 2, "count from the sender")
    bus.tell("waited", record(2, "5 sold")); bus.tell("expired", record(1, "5 sold")); ctx.eq(#all(S), 2, "another with the same words")
    ctx.eq(all(S)[1].entry.result, "waited", "its own result"); ctx.eq(#ctx.ns.Interest.Fold(all(S)).alert, 1, "one row in the list")
    bus.tell("shown", record(2, "5 sold")); bus.tell("waited", record(2, "5 sold")); bus.tell("cancelled", record(2, "5 sold")); ctx.eq(all(S)[1].entry.result, "shown", "it was seen")
    S.SetRule(all(S)[2].entry, "addon", "group", false); ctx.eq(all(S)[2].count, 2, "listed each, with its count"); ctx.eq(#ctx.ns.Interest.Fold(all(S)).alert, 2, "and on its own row"); S.SetRule(all(S)[2].entry, "addon", "group", nil)
    S.Load(); ctx.eq(all(S)[2].count, 2, "the count stays after a reload")
end)

ct.test("libthatthat: another addon's notice, an unknown category, and results", function(ctx)
    local S, bus = start(ctx)
    bus.tell("muted", record(1, "a", { origin = "SellThat", originTitle = "Sell That", category = "pets" }))
    local e = all(S)[1].entry
    ctx.eq(e.addon, "SellThat", "sent for"); ctx.eq(S.Category(e), "pets", "as sent"); ctx.ok(S.Hidden(e), "muted by the player"); S.SetRule(e, "addon", "hide", false); ctx.ok(not S.Hidden(e), "unless always shown"); S.Look()
    bus.tell("skipped", record(2, "b")); ctx.eq(all(S)[1].entry.result, "skipped", "never shown"); ctx.eq(S.Summary().new, 1, "missed, so it counts")
    ctx.ns.Interest.login = true; bus.tell("shown", record(3, "c")); ctx.eq(S.Summary().new, 2, "meant for the player, also at a login")
end)

ct.test("libthatthat: player chat, protected values, odd records and the switch", function(ctx)
    local S, bus = start(ctx)
    bus.tell("shown", record(1, "|Hplayer:X|h[X]|h says hi")); ctx.eq(#all(S), 0, "a player link")
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 400, text = "private" } }); bus.tell("shown", record(2, "hi")); bus.tell("expired", record(2, "hi")); ctx.eq(#all(S), 0, "with a whisper")
    ctx.advance(1); bus.tell("expired", record(2, "hi")); ctx.eq(#all(S), 0, "also not later")
    bus.tell("shown", nil); bus.tell("shown", {}); bus.tell("shown", record(3, 5)); ctx.eq(#all(S), 0, "odd records"); ctx.eq(ctx.ns.Capture.errors, 0, "no errors")
    bus.hold = true; bus.tell("shown", record(7, "then a whisper"))
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 401, text = "private" } })
    ctx.advance(1); bus.hold = nil; ctx.eq(#all(S), 0, "chat after it in the same frame")
    bus.hold = true; bus.tell("shown", record(8, "then deleted")); S.Clear(); ctx.advance(1); bus.hold = nil; ctx.eq(#all(S), 0, "history deleted in the same frame")
    bus.tell("updated", record(8, "then deleted")); ctx.eq(#all(S), 0, "and it stays deleted")
    bus.tell("shown", record(9, "kept")); S.Clear(); bus.tell("updated", record(9, "kept")); ctx.eq(#all(S), 0, "also when it was saved before")
    S.off.libthatthat = true; bus.tell("shown", record(4, "off")); ctx.eq(#all(S), 0, "switched off"); S.off.libthatthat = nil
    bus.tell("expired", record(4, "off")); ctx.eq(#all(S), 0, "also its end")
    bus.tell("shown", record(6, "capped", { requested = "emergency", urgency = "low" })); ctx.eq(all(S)[1].entry.urgency, "low", "the player's limit"); S.Clear()
    ctx.ns.Protected = function(v) return v == "SECRET" end; bus.tell("shown", record(5, "x", { detail = "SECRET" })); ctx.eq(#all(S), 0, "protected")
end)

ct.test("libthatthat: a temporary notice, such as a demo, is never kept", function(ctx)
    local S, bus = start(ctx, { { "shown", record(1, "Stored sample", { temporary = true }) } })
    bus.tell("shown", record(2, "Sample", { temporary = true })); bus.tell("updated", record(2, "Sample again", { temporary = true }))
    bus.tell("expired", record(2, "Sample again", { temporary = true }))
    ctx.eq(#all(S), 0, "none"); ctx.eq(S.Summary().new, 0, "not counted")
    bus.tell("shown", record(3, "Real", { temporary = false })); ctx.eq(#all(S), 1, "a real one is kept")
end)

ct.test("libthatthat: a rule for lines like it follows the sender's own kind, not the words", function(ctx)
    local S, bus = start(ctx)
    bus.tell("shown", record(1, "Low on arrows")); local e = all(S)[1].entry
    ctx.eq(e.kind, "stock", "kept as sent"); S.SetRule(e, "like", "hide", true)
    bus.tell("shown", record(2, "Pfeile gehen aus")); ctx.ok(S.Hidden(all(S)[1].entry), "other words, same kind")
    bus.tell("shown", record(3, "Low on arrows", { type = "bank" })); ctx.ok(not S.Hidden(all(S)[1].entry), "same words, other kind")
    ctx.eq(#ctx.ns.Interest.Fold(all(S)).alert, 3, "other words keep their own row")
    S.Load(); ctx.ok(S.Hidden(all(S)[2].entry), "also after a reload")
end)

ct.test("libthatthat: sent before we listened, unknown news, and who really sent it", function(ctx)
    local S, bus, clock = start(ctx, { { "shown", record(1, "Early", { at = 999999400 }) } })
    ctx.eq(all(S)[1].entry.at, 999999400, "the time it was sent")
    bus.tell("glowing", record(2, "What is this")); ctx.eq(#all(S), 1, "news this version does not know")
    bus.tell("shown", record(2, "What is this")); bus.tell("glowing", record(2, "What is this")); ctx.eq(all(S)[1].entry.result, "shown", "nor does it change one")
    bus.tell("shown", record(3, "Sold", { origin = "SellThat", originTitle = "Sell That" }))
    ctx.eq(all(S)[1].entry.by, "KeepThat", "the real sender"); ctx.eq(all(S)[2].entry.by, nil, "not for its own")
    local W = ctx.ns.Window; W.Show(); ctx.advance(0.6)
    for _, b in ipairs(W.Parts().list.buttons) do if b:IsShown() and b.boundRow and b.boundRow.row and b.boundRow.row.entry.by then b:Click(); break end end
    ctx.advance(0.1); ctx.ok(W.Parts().text.from:GetText():find("From Sell That, sent by KeepThat.", 1, true), W.Parts().text.from:GetText())
    bus.tell("expired", record(3, "Sold")); bus.tell("updated", record(3, "Sold again")); ctx.eq(#all(S), 3, "nothing after its end"); ctx.eq(all(S)[1].entry.title, "Sold", "same words")
end)

ct.test("libthatthat: a bad update, an end while switched off, and two senders with the same kind", function(ctx)
    local S, bus = start(ctx)
    bus.tell("shown", record(1, "Fine")); bus.tell("updated", record(1, "  ")); ctx.eq(#all(S), 1, "a blank update takes nothing away")
    S.off.libthatthat = true; bus.tell("expired", record(1, "Fine")); S.off.libthatthat = nil
    bus.tell("updated", record(1, "After its end")); ctx.eq(all(S)[1].entry.title, "Fine", "it was over")
    bus.tell("shown", record(2, "From B", { origin = "SellThat", originTitle = "Sell That", source = "B", sourceTitle = "B" })); S.SetRule(all(S)[1].entry, "like", "hide", true)
    bus.tell("shown", record(3, "From C", { origin = "SellThat", originTitle = "Sell That", source = "C", sourceTitle = "C" }))
    ctx.ok(not S.Hidden(all(S)[1].entry), "another sender has its own rule"); ctx.ok(S.Hidden(all(S)[2].entry), "the first one stays hidden")
    bus.tell("shown", record(4, "Its own word", { source = "SellThat", sourceTitle = "Sell That", type = "B:stock" }))
    ctx.ok(not S.Hidden(all(S)[1].entry), "a word of its own that looks like a sender has its own rule too")
end)

ct.test("libthatthat: a notice that its sender marks as private is never kept", function(ctx)
    local S, bus = start(ctx, { { "shown", record(1, "Stored secret", { private = true }) } })
    bus.tell("shown", record(2, "Secret", { private = true })); bus.tell("updated", record(2, "Secret again", { private = true })); bus.tell("expired", record(2, "Secret again", { private = true }))
    ctx.eq(#all(S), 0, "none"); ctx.eq(S.Summary().new, 0, "not counted")
    bus.tell("shown", record(3, "Open")); bus.tell("updated", record(3, "Now secret", { private = true }))
    ctx.eq(#all(S), 1, "one"); ctx.eq(all(S)[1].entry.title, "Open", "private news about it stays out")
end)

ct.test("libthatthat: only chat from the frame a notice can be from keeps it out", function(ctx)
    local function whisper(n) ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = n, text = "private" } }) end
    local S, bus = start(ctx); bus.hold = true
    C_Timer.After(0, function() -- the simulator runs this with the clock of the frame before
        local real = GetTime; GetTime = function() return real() + 0.02 end; whisper(500); GetTime = real
    end); bus.tell("shown", record(1, "Before the chat")); ctx.advance(1)
    ctx.eq(#all(S), 1, "chat one frame later has nothing to do with it")
    whisper(501); bus.tell("shown", record(2, "Same frame")); ctx.advance(1); ctx.eq(#all(S), 1, "chat before it in the frame")
    bus.tell("shown", record(3, "Same frame")); whisper(502); ctx.advance(1); ctx.eq(#all(S), 1, "chat after it in the frame")
    whisper(503); C_Timer.After(0, function() bus.tell("shown", record(4, "A frame later")) end); ctx.advance(1); ctx.eq(#all(S), 1, "sent with the chat, told a frame later")
end)

ct.test("libthatthat: chat while we start says nothing about notices from before", function(ctx)
    local real = time
    fresh(ctx)
    ctx.ns.Store.now = function() return real() end; ctx.ns.Interest.login = nil; ctx.ns.Store.Load(); ctx.ns.Store.Clear()
    LibStub("LibThatThat-1.0").ObserveNotices = function(_, callback)
        C_Timer.After(0, function()
            ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 600, text = "private" } })
            callback("shown", record(1, "A minute ago", { at = real() - 60 })); callback("shown", record(2, "Just now", { at = real() }))
            callback("updated", record(1, "Changed with the chat", { at = real() - 60 }))
        end)
        return { Release = function() end }
    end
    ctx.ns.Capture.Scan(); ctx.advance(1)
    ctx.eq(#all(ctx.ns.Store), 1, "one"); ctx.eq(all(ctx.ns.Store)[1].entry.title, "A minute ago", "the old one stays, what is new may belong to the chat")
end)
