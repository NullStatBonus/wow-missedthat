-- What other addons may call. ProbeJoin is an invented addon that works with MissedThat.
local ct = ...
local H = require("capture_helpers")
local strict = { failOnError = true }
local function start(ctx)
    ctx.advance(1); ctx.ns.Interest.login = nil; H.load("ProbeJoin"); ctx.ns.Store.Clear()
    return ctx.ns.Store
end
local function titles(list) local out = {}; for i, n in ipairs(list) do out[i] = (n.entry or n).title end; return table.concat(out, ", ") end

ct.test("api: a notice is saved with its sender, and shows once", strict, function(ctx)
    local S = start(ctx)
    local sent, source = 0, ctx.ns.OnScreen.Source()
    local real = source.Send
    source.Send = function(n) sent = sent + 1; return real(n) end
    ctx.eq(ProbeJoin.why, nil, "registered"); ctx.eq(ProbeJoin.Tell({ title = "Auction expired", detail = "Iron Bar", category = "money" }), true, "sent")
    ctx.advance(1)
    local e = S.View()[1].entry
    ctx.eq(e.addon, "ProbeJoin", "sender"); ctx.eq(e.sure, "known", "certain"); ctx.eq(e.category, "money", "category"); ctx.eq(sent, 1, "one notice on screen")
    ProbeJoin.Tell({ title = "Another" }); ctx.advance(1); ctx.eq(sent, 2, "no five-minute pause for an addon that joined")
    ctx.eq(MissedThat.UnreadCount(), 2, "the number for other addons")
end)

ct.test("api: needs, done, and the player's Done", strict, function(ctx)
    local S = start(ctx)
    ProbeJoin.Tell({ title = "Trade the ring", key = "ring", needs = true, expires = S.now() + 7200, open = true }); ctx.advance(1)
    ProbeJoin.Tell({ title = "Trade the ring soon", key = "ring", needs = true, expires = S.now() + 600, open = true }); ctx.advance(1)
    ctx.eq(titles(S.Needs()), "Trade the ring soon", "the same key takes its place"); ctx.eq(#(S.View()), 1, "also in the history")
    local n = S.Needs()[1]
    ctx.eq(n.expires and n.expires - S.now() > 590, true, "runs out"); ctx.ok(ctx.ns.API.CanOpen(n), "can open")
    ctx.ns.API.Open(n); ctx.eq(ProbeJoin.opened[1], "ring", "its addon got the key")
    ctx.eq(ProbeJoin.Finish("ring"), true, "done"); ctx.eq(ProbeJoin.Finish("ring"), false, "nothing left")
    ProbeJoin.Tell({ title = "Again", key = "ring", needs = true }); ctx.advance(1); ctx.eq(#S.Needs(), 1, "its addon may use the key again")
    S.Done(S.Needs()[1].nr, "player"); ProbeJoin.Tell({ title = "Nag", key = "ring", needs = true }); ctx.advance(1)
    ctx.eq(#S.Needs(), 0, "what the player finished does not come back")
end)

ct.test("api: nobody speaks for another addon, and bad calls get a reason", strict, function(ctx)
    local S = start(ctx)
    ctx.eq(select(2, ProbeJoin.Pretend("SellThat")), "caller", "another name"); ctx.eq(select(2, ProbeJoin.Pretend(5)), "id", "no name")
    local function why(n) return select(2, ProbeJoin.Tell(n)) end
    ctx.eq(why("x"), "notice", "no table"); ctx.eq(why({ title = " " }), "title", "blank"); ctx.eq(why({ title = "a", needs = true }), "key", "needs a key")
    ctx.eq(why({ title = "a", expires = 5 }), "expires", "past"); ctx.eq(why({ title = "a", key = 5 }), "key", "key"); ctx.eq(why({ title = "a", detail = {} }), "detail", "detail")
    for _, field in ipairs({ "key", "type", "category", "image" }) do ctx.eq(why({ title = "a", [field] = "|Hplayer:Scout|h[Scout]|h" }), field, "no player link in " .. field) end
    ctx.eq(why(setmetatable({}, { __index = function() error("trap") end })), "title", "no code of the caller runs")
    ProbeJoin.Tell({ title = "|Hplayer:Scout|h[Scout]|h says hi" }); ctx.advance(1); ctx.eq(#(S.View({ hidden = true })), 0, "player chat is not kept")
    ProbeJoin.Leave(); ctx.eq(why({ title = "late" }), "released", "released"); ctx.eq(ctx.ns.Capture.errors, 0, "no errors")
end)

ct.test("api: a flood is stopped, and comes back with time", strict, function(ctx)
    local S = start(ctx)
    local sent, why = 0, nil
    for i = 1, 40 do local ok, reason = ProbeJoin.Tell({ title = "n" .. i }); if ok then sent = sent + 1 else why = reason end end
    ctx.eq(sent, 10, "burst"); ctx.eq(why, "flood", "reason")
    ProbeJoin.Again(); ctx.eq(select(2, ProbeJoin.Tell({ title = "x" })), "flood", "a new registration does not help")
    ctx.advance(3); ctx.eq(ProbeJoin.Tell({ title = "later" }), true, "later")
    S.off.api = true; ctx.eq(select(2, ProbeJoin.Tell({ title = "x" })), "off", "the player turned it off")
end)

ct.test("api: protected text is refused", { clients = { "forever" }, failOnError = true }, function(ctx)
    start(ctx)
    ctx.eq(select(2, ProbeJoin.Tell({ title = secretwrap("private") })), "protected", "title")
    ctx.eq(select(2, ProbeJoin.Tell({ title = "a", detail = secretwrap("private") })), "protected", "detail")
end)

ct.test("api: private is shown and never saved", strict, function(ctx)
    local S = start(ctx)
    ctx.eq(ProbeJoin.Tell({ title = "Just for now", private = true }), true, "sent"); ctx.advance(1); ctx.eq(#(S.View({ hidden = true })), 0, "not saved")
    ctx.eq(select(2, ProbeJoin.Tell({ title = "a", key = "k", needs = true, private = true })), "private", "cannot wait")
end)

ct.test("api: a notice that comes both ways is kept once", strict, function(ctx)
    local S = start(ctx)
    local lib = assert(LibStub("LibThatThat-1.0").RegisterNotices("ProbeJoin", { title = "ProbeJoin", saved = {} }))
    for i, first in ipairs({ "lib", "api" }) do
        local n = { type = "won", key = "k" .. i, title = "You won " .. i, category = "money" }
        if first == "lib" then lib.Send(n); ctx.advance(0.1); ProbeJoin.Tell(n) else ProbeJoin.Tell(n); ctx.advance(0.1); lib.Send(n) end
        ctx.advance(1); ctx.eq(#(S.View({ hidden = true })), i, first .. " first")
    end
end)

ct.test("api: an author can check what came", strict, function(ctx)
    start(ctx)
    ProbeJoin.Tell({ title = "good" }); ProbeJoin.Tell({ title = "" })
    local id, good, bad, joined = ctx.ns.API.Check("probejoin")
    ctx.eq(id, "ProbeJoin", "found"); ctx.eq(good, 1, "good"); ctx.eq(bad, "title 1", "bad"); ctx.eq(joined, true, "registered")
    SlashCmdList.MISSEDTHAT("check ProbeJoin"); SlashCmdList.MISSEDTHAT("check Nobody")
end)

ct.test("api: two matters with the same words stay two, and one that is over at once is not kept", strict, function(ctx)
    local S = start(ctx)
    ProbeJoin.Tell({ title = "You won an item", key = "a", needs = true }); ProbeJoin.Tell({ title = "You won an item", key = "b", needs = true }); ctx.advance(1)
    ctx.eq(#S.Needs(), 2, "two"); ctx.eq(ProbeJoin.Finish("b"), true, "the second"); ctx.eq(S.Needs()[1].key, "a", "the first stays")
    ProbeJoin.Tell({ title = "Short", key = "c", needs = true }); ctx.eq(ProbeJoin.Finish("c"), true, "over in the same frame"); ctx.advance(1); ctx.eq(#S.Needs(), 1, "not kept")
end)

ct.test("api: a library on the way cannot take the name of the addon that called it", strict, function(ctx)
    start(ctx)
    local me, join = "[Interface/AddOns/MissedThat/API.lua]:1: in function\n", "[Interface/AddOns/ProbeJoin/ProbeJoin.lua]:5: in function\n"
    ctx.eq(ctx.ns.FindSender(me .. join).direct, "ProbeJoin", "itself"); ctx.eq(ctx.ns.FindSender(me .. join .. "[Interface/AddOns/Other/Libs/AceAddon-3.0/AceAddon-3.0.lua]:9: in function").direct, "ProbeJoin", "called by a library")
    local other = ctx.ns.FindSender(me .. "[Interface/AddOns/Other/Libs/Thing/Thing.lua]:2: in function\n" .. join)
    ctx.eq(other.addon, "ProbeJoin", "the line would be its"); ctx.ok(other.direct ~= "ProbeJoin", "but it did not call")
end)
