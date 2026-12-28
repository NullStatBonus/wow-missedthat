local ct = ...
local strict = { failOnError = true }

local function listen(ctx)
    local facts, entries = {}, {}
    CheckThat = { Report = function(addon, key, value) ctx.eq(addon, "MissedThat", "addon"); facts[key] = value; return true end,
        Entry = function(_, key, fn) entries[key] = fn; return true end, Commands = function() return true end }
    ctx.fire("PLAYER_LOGIN")
    return facts, entries
end

ct.test("checkthat: what the player does is reported as counts and choices", strict, function(ctx)
    local facts, entries = listen(ctx)
    local S, W, O = ctx.ns.Store, ctx.ns.Window, ctx.ns.Settings
    ctx.ns.Interest.login = nil; S.Clear()
    S.Add({ addon = "DBM", method = "chat", title = "Secret plans of Khara" }); S.Add({ addon = "Guide", method = "chat", title = "Step 1" })
    S.Load(); ctx.advance(6); ctx.eq(facts.loaded, 2, "saved notices")
    ctx.eq(entries.version(), 100, "version"); ctx.eq(entries.whispers("khara"), 0, "a plan cannot search for other words")
    ctx.ns.Minimap.button:Click("LeftButton"); ctx.advance(0.1)
    ctx.eq(facts.minimap, "left", "button"); ctx.eq(facts.window, "open", "window")
    local p = W.Parts()
    local box = p.tools.search.inputs.value
    box:SetFocus(); ctx.type(box, "khara"); ctx.advance(0.5); ctx.eq(facts["filter.search"], true, "search")
    p.tools.clear.buttons[1]:Click(); ctx.advance(0.5)
    for _, b in ipairs(p.list.buttons) do if b:IsShown() and b.boundRow.kind == "notice" then b:Click(); break end end
    ctx.advance(0.1); p.rule.hide.buttons[1]:Click(); ctx.advance(0.1)
    for _, b in ipairs(p.menu.buttons) do if b:IsShown() and b.title:GetText():find("Hide", 1, true) then b:Click(); break end end
    ctx.eq(facts["rule.hidden"], 1, "rule")
    p.foot.undo.buttons[1]:Click(); ctx.eq(facts.undo, 1, "undo")
    ctx.ns.Minimap.button:GetScript("OnClick")(ctx.ns.Minimap.button, "RightButton"); ctx.eq(facts.minimap, "right", "right-click"); ctx.eq(facts.settings, "home", "settings")
    O.Open("appearance"); O.themes.Select("frostguard"); ctx.eq(facts.theme, "frostguard", "theme")
    W.view.Close(); ctx.combat(true); ctx.ns.Minimap.button:Click("LeftButton"); ctx.eq(facts.window, "in a fight", "in a fight"); ctx.combat(false)
    for key, value in pairs(facts) do ctx.ok(not tostring(value):lower():find("khara", 1, true), "no text of a notice in " .. key) end
end)

ct.test("checkthat: a whisper is reported without its words, and is not kept", strict, function(ctx)
    local facts, entries = listen(ctx)
    local function whisper(guid, text, id) ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = guid, lineID = id, text = text } }) end
    whisper("Player-1-2", "missedthat privacy check", 400); ctx.eq(facts.whisper, nil, "from someone else")
    whisper(UnitGUID("player"), "hello", 401); ctx.eq(facts.whisper, nil, "other words")
    whisper(UnitGUID("player"), "MissedThat privacy check", 402)
    ctx.eq(facts.whisper, true, "that it came"); ctx.advance(1); ctx.eq(entries.whispers(), 0, "not kept")
    ctx.ns.Store.Add({ addon = "X", method = "chat", title = "missedthat privacy check" }); ctx.eq(entries.whispers(), 1, "a kept one would be found")
end)

ct.test("checkthat: without it, everything works the same", { failOnError = true, checkThat = "missing" }, function(ctx)
    CheckThat = nil
    ctx.ns.Window.Show(); ctx.ns.Settings.Open("sources"); ctx.eq(ctx.ns.Settings.window.id, "sources", "no error")
end)
