-- The notices of one character, and the player's rules for all characters.
local _, ns = ...

local VERSION = 1
local Store = { cap = 5000, keep = 7 * 86400, maxTimes = 20, now = time, off = {} }
ns.Store = Store

ns.URGENCY = { "very_low", "low", "normal", "high", "emergency" }
ns.CATEGORIES = { "combat", "group", "loot", "money", "quests", "world", "skills", "supplies", "addons", "other" }
ns.DRAWERS = { "alert", "error", "reply", "chat" }
ns.TYPES = { "event", "question", "error", "status", "update", "reply" }

local rank, isType, isDrawer = {}, {}, {}
for i, id in ipairs(ns.URGENCY) do rank[id] = i end
for _, id in ipairs(ns.TYPES) do isType[id] = true end
for _, id in ipairs(ns.DRAWERS) do isDrawer[id] = true end

-- Fields a caller can give, and the longest text that is saved.
-- kind: the sender's own name for this kind of notice. by: who sent it, when that is another addon than the one it is for.
local LONGEST = { addon = 100, name = 100, by = 100, kind = 200, method = 20, sure = 20, type = 20, category = 40,
    title = 255, detail = 1000, urgency = 20, result = 20, id = 40, key = 100 }
local LONGEST_IMAGE = 260 -- half a path shows nothing, so a longer one is left out

-- Which stem() made the keys of the rules for lines alike. When stem() changes, raise this and keep the old one to find older rules.
local STEM = 1

local db, rules, list, index, trimmed
local cache = {} -- [entry] = { like, text }: worked out when first needed, emptied by Store.Look

-- WoW Forever can mark a value as protected. Nothing may compare, search or save one.
function ns.Protected(value) return issecretvalue ~= nil and issecretvalue(value) or false end

-- The words of a text, without colors, links and pictures. Two bars are one written bar, and start no code.
function ns.Plain(text)
    return (text:gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|n", " "):gsub("\1", "|"))
end
-- Plain words for a text on the screen, where one bar starts a code.
function ns.Literal(text) return (text:gsub("|", "||")) end

-- A long text loses its links and colors first, because half a link breaks the line that shows it.
local function short(text, most)
    if #text <= most then return text end
    text = ns.Plain(text)
    if #text <= most then return text end
    local after, cut = text:byte(most + 1), text:sub(1, most)
    -- The next byte belongs to the last letter: leave that letter out.
    if after >= 128 and after < 192 then cut = cut:gsub("[\192-\255][\128-\191]*$", "") end
    return cut
end

local function keyOf(e)
    return table.concat({ e.addon or e.name or "", e.method, e.later and e.later.type or e.type, e.category or "", e.title, e.detail or "", e.id or "", e.moment or "" }, "\1")
end

local function cached(e)
    local c = cache[e]
    if not c then c = {}; cache[e] = c end
    return c
end

-- A title without what changes from time to time: numbers, linked names, and the words after a last colon.
-- Those words count when little stands before them: "Addon: Error: this" and "Addon: Error: that" are two things.
local function stem(title)
    local s = ns.Plain((title:gsub("|H(%a+).-|h.-|h", "<%1>"))):gsub("%d+", "#"):gsub("#[.,#]*#", "#")
    local head = s:match("^(.*): ")
    if not head then return s end
    local body = head:match("^%[.-%]%s*(.+)$") or head:match("^[^:]-: (.+)$")
    return (body and #body >= 14 or not body and #head >= 30) and head .. ": *" or s
end

-- Lines of one kind are alike.
local function likeOf(e)
    local c = cached(e)
    c.like = c.like or (e.addon or e.name or "") .. "\n" .. e.method .. "\n" .. e.type .. "\n" .. stem(e.title)
    return c.like
end
Store.Like = likeOf

-- What a rule for lines alike is saved under. The sender's own kind does not change with the words or the language.
local function ruleKey(e)
    return e.kind and (e.addon or e.name or "") .. "\n" .. e.method .. "\nkind\n" .. e.kind or likeOf(e)
end

local function forget(e)
    local key = keyOf(e)
    if index[key] == e then index[key] = nil end
    cache[e] = nil
end

-- Drop what is older than 7 days. Checked at most once a minute.
local function trim()
    local now = Store.now()
    if trimmed and now >= trimmed and now < trimmed + 60 then return end
    trimmed = now
    local oldest, kept = now - Store.keep, {}
    for _, e in ipairs(list) do
        if e.at > oldest then
            -- Times that are no longer in the list are older than the first one, so they are gone too.
            while e.times and e.times[1] <= oldest do table.remove(e.times, 1); e.count = #e.times end
            if e.times and #e.times < 2 then e.times, e.count = nil, 1 end
            kept[#kept + 1] = e
        else
            forget(e)
        end
    end
    list, db.entries = kept, kept
end

-- A whole number that adding 1 still changes.
local function number(v) return type(v) == "number" and v >= 0 and v < 2 ^ 52 and v % 1 == 0 end
local function text(v) return v == nil or type(v) == "string" end

local function allowed(field, value)
    if ns.Protected(value) then return end
    if field == "hide" or field == "group" or field == "toast" then return type(value) == "boolean" end
    if field == "urgency" then return rank[value] ~= nil end
    if field == "drawer" then return isDrawer[value] == true end
    return field == "category" and type(value) == "string"
end
-- A later version can save choices and words that this one does not know. They stay, and count as not chosen here.
local function damaged(field, value)
    if field == "hide" or field == "group" or field == "toast" then return type(value) ~= "boolean" end
    return (field == "urgency" or field == "category" or field == "drawer") and type(value) ~= "string"
end
local function chosen(rule, field)
    local value = rule and rule[field]
    if value ~= nil and allowed(field, value) then return value end
end

-- Puts aside a word that this version does not know, and takes it back once it does.
local function understand(e, later, field, words, default)
    if words[later[field]] then e[field], later[field] = later[field], nil
    elseif not words[e[field]] then later[field], e[field] = e[field], default end
end

-- A saved entry that another program or a crash damaged is dropped.
local function sound(e)
    if type(e) ~= "table" or type(e.title) ~= "string" or type(e.method) ~= "string" then return end
    if not (number(e.at) and number(e.seq) and type(e.type) == "string" and type(e.urgency) == "string") then return end
    for field in pairs(LONGEST) do if not text(e[field]) then return end end
    local times = {}
    for _, at in pairs(type(e.times) == "table" and e.times or {}) do if number(at) then times[#times + 1] = at end end
    table.sort(times)
    local total = #times
    while #times > Store.maxTimes do table.remove(times, 1) end
    e.times = #times > 1 and times or nil
    if e.times then e.at = times[#times] end
    -- A notice with an ID has its count from its sender, not from times.
    if not e.times then e.count = e.id and number(e.count) and math.max(1, e.count) or 1 elseif not number(e.count) or e.count < total then e.count = total end
    if not number(e.fresh) then e.fresh = nil end
    if type(e.image) ~= "string" and not number(e.image) then e.image = nil end
    for _, field in ipairs({ "session", "known", "often", "moment", "read", "keep" }) do if not number(e[field]) then e[field] = nil end end
    e.login, e.first, e.busy = e.login == true or nil, e.first == true or nil, e.busy == true or nil
    e.front = e.front == true or nil
    e.opens, e.listed, e.toasted = e.opens == true or nil, e.listed == true or nil, e.toasted == true or nil
    local later = type(e.later) == "table" and e.later or {}
    understand(e, later, "type", isType, "event"); understand(e, later, "urgency", rank, "normal")
    e.later = next(later) and later or nil
    return true
end

-- Data from a newer version stays as it is. This session then uses an empty table that is not saved.
local function open(saved)
    if type(saved) ~= "table" then return { version = VERSION }, true end
    if number(saved.version) and saved.version > VERSION then return { version = VERSION }, false end
    saved.version = VERSION
    return saved, true
end

function Store.Load()
    local known = type(MissedThatDB) == "table"
    local account, save = open(MissedThatDB)
    -- A player from before Classic became the first look keeps Black, which was never saved as a choice.
    if account.theme == nil then account.theme = known and "black" or "classic" end
    if save then MissedThatDB = account end
    Store.readOnly = not save
    Store.newer = not save and "account" or nil -- which saved data came from a newer version
    Store.account = account
    if type(account.rules) ~= "table" then account.rules = {} end
    rules = account.rules
    if type(account.off) ~= "table" then account.off = {} end
    Store.off = account.off -- [capture method] = true: the player turned it off
    -- What the player turned off cannot be read, so nothing is recorded.
    if Store.newer then Store.off = setmetatable({}, { __index = function() return true end }) end
    if not number(rules.stem) then rules.stem = STEM end
    for _, scope in ipairs({ "addon", "like" }) do
        if type(rules[scope]) ~= "table" then rules[scope] = {} end
        for key, rule in pairs(rules[scope]) do
            for field, value in pairs(type(rule) == "table" and rule or {}) do
                if damaged(field, value) then rule[field] = nil end
            end
            if type(rule) ~= "table" or next(rule) == nil then rules[scope][key] = nil end
        end
    end

    db, save = open(MissedThatHistory)
    if save then MissedThatHistory = db end
    Store.readOnly = Store.readOnly or not save
    Store.newer = Store.newer or not save and "history" or nil
    list, index, cache, trimmed = {}, {}, {}, nil
    local now, last = Store.now(), 0
    for _, e in pairs(type(db.entries) == "table" and db.entries or {}) do
        if sound(e) then
            -- A clock that was wrong for a while must not keep an entry forever.
            if e.at > now + 86400 then e.at, e.times, e.count = now, nil, 1 end
            list[#list + 1] = e
            last = math.max(last, e.seq)
        end
    end
    table.sort(list, function(a, b) return a.seq < b.seq end)
    while #list > Store.cap do table.remove(list, 1) end
    for _, e in ipairs(list) do index[keyOf(e)] = e end
    Store.loaded = #list -- how many came back from the last session
    db.seq = math.max(number(db.seq) and db.seq or 0, last)
    db.seen = math.min(number(db.seen) and db.seen or 0, db.seq)
    if not number(db.moment) then db.moment = 0 end
    Store.LoadNeeds()
    if not number(db.lookedAt) then db.lookedAt = nil end
    ns.Interest.Load()
    trim()
end

-- Save one notice. Returns its entry, or nil and a reason.
function Store.Add(notice)
    if not db then return nil, "loading" end
    local new = {}
    for field, most in pairs(LONGEST) do
        local v = notice[field]
        if ns.Protected(v) then return nil, "protected" end
        if type(v) == "string" and v ~= "" then new[field] = short(v, most) end
    end
    local image = notice.image
    if ns.Protected(image) then return nil, "protected" end
    if type(image) == "string" and #image <= LONGEST_IMAGE or number(image) then new.image = image end
    if ns.Protected(notice.sent) then return nil, "protected" end
    new.listed = notice.listed == true or nil -- one of the lines in Known.lua
    new.opens = notice.opens == true or nil -- its addon can open something for it
    new.moment = number(notice.moment) and notice.moment or nil -- the same line in another fight is another entry
    if not new.title or not new.title:find("%S") then return nil, "title" end
    if not new.method then return nil, "method" end
    if not isType[new.type] then new.type = "event" end
    if not rank[new.urgency] then new.urgency = new.method == "raid" and "high" or "normal" end

    trim()
    -- Times never go backwards, also when the clock does.
    local now, key, last = Store.now(), keyOf(new), list[#list]
    if number(notice.sent) and notice.sent < now then now = notice.sent end -- it came before we listened
    if last and last.at > now then now = last.at end
    local e = index[key]
    if e and e.at > now then now = e.at end
    local waits = e and Store.IsNew(e) and ns.Interest.Front(e)
    if e then
        for i = #list, 1, -1 do if list[i] == e then table.remove(list, i); break end end
        e.times = e.times or { e.at }
        e.times[#e.times + 1] = now
        if #e.times > Store.maxTimes then table.remove(e.times, 1) end
        e.fresh = Store.IsNew(e) and (e.fresh or 1) + 1 or 1 -- how many came in since the last look
        -- An urgent one that waits unread stays urgent.
        if not (waits and rank[e.urgency] > rank[new.urgency]) then e.urgency = new.urgency end
        e.count, e.result, e.image, e.later = e.count + 1, new.result, new.image, nil
    else
        e, new.count = new, 1
        index[key] = e
    end
    db.seq = db.seq + 1
    e.at, e.seq = now, db.seq
    ns.Interest.Note(e, waits, notice.clues)
    list[#list + 1] = e
    while #list > Store.cap do forget(table.remove(list, 1)) end
    if Store.added then Store.added() end
    return e
end

function Store.Remove(e)
    for i = #list, 1, -1 do if list[i] == e then forget(table.remove(list, i)); return end end
end

-- What the player chose. A choice for lines like this one wins over a choice for the addon.
function Store.Rule(e, field)
    local own = chosen(next(rules.like) and rules.like[ruleKey(e)], field)
    if own ~= nil then return own end
    return chosen(e.addon and rules.addon[e.addon], field)
end

-- scope is "addon" or "like". field is hide, group, urgency, category, drawer or toast. nil removes the choice.
-- Returns the old choice, so that the player can undo.
function Store.SetRule(e, scope, field, value)
    if ns.Protected(value) or value ~= nil and damaged(field, value) then return end -- undo can bring back a choice of a later version
    if not e.addon then scope = "like" end
    local all, key = rules[scope], scope == "addon" and e.addon or ruleKey(e)
    local rule = all[key] or {}
    local old = rule[field]
    rule[field] = value
    all[key] = next(rule) ~= nil and rule or nil
    return old
end

-- Whether a notice is still in the history. It can expire, or be deleted, while the window shows it.
function Store.Has(e) return index[keyOf(e)] == e end

-- What the player chose for exactly this scope.
function Store.Chosen(e, scope, field)
    return chosen(rules[scope][scope == "addon" and e.addon or ruleKey(e)], field)
end

function Store.Urgency(e)
    return Store.Rule(e, "urgency") or e.urgency
end
function Store.Category(e) return Store.Rule(e, "category") or e.category or "other" end
function Store.Hidden(e)
    local hide = Store.Rule(e, "hide")
    if hide == nil then return e.result == "muted" end
    return hide
end
function Store.IsNew(e) return e.seq > math.max(db.seen, e.read or 0) end
-- Read on its own, while older ones are still new.
function Store.ReadAlone(e) return e.seq > db.seen and not Store.IsNew(e) end
function Store.Read(e) e.read = e.seq end

local function matches(e, filter, words)
    if filter.busy and not e.busy then return end
    if filter.moment and e.moment ~= filter.moment then return end
    if filter.toast and Store.Rule(e, "toast") ~= true then return end
    if filter.type and e.type ~= filter.type then return end
    if filter.addon and (e.addon or "") ~= filter.addon then return end
    if filter.urgency and rank[Store.Urgency(e)] < rank[filter.urgency] then return end
    if filter.category and Store.Category(e) ~= filter.category then return end
    if words then
        local c = cached(e)
        c.text = c.text or strlower(ns.Plain(e.title .. "\n" .. (e.detail or "")) .. "\n" .. (e.name or "") .. "\n" .. (e.addon or ""))
        if not c.text:find(words, 1, true) then return end
    end
    return true
end

-- The rows to show, newest first, and how many notices are hidden.
-- filter: search, addon ("" for unknown), type, urgency (this or higher), category, hidden (true shows them too), new (true leaves out what is read).
function Store.View(filter)
    local safe = {}
    for field, value in pairs(filter or {}) do if not ns.Protected(value) then safe[field] = value end end
    filter = safe
    trim()
    local words = strlower(strtrim(filter.search or ""))
    words = words ~= "" and words or nil
    local rows, hidden, apart = {}, 0, false
    for i = #list, 1, -1 do
        local e = list[i]
        if filter.new and e.seq <= db.seen then break end
        local hide = Store.Hidden(e)
        if hide and (not filter.new or Store.IsNew(e)) then hidden = hidden + 1 end
        if (filter.hidden or not hide) and (not filter.new or Store.IsNew(e)) and matches(e, filter, words) then
            if Store.Rule(e, "group") == false and not e.id then
                local times = e.times or { e.at }
                apart = apart or #times > 1
                for n = #times, 1, -1 do
                    local at = times[n]
                    rows[#rows + 1] = { entry = e, at = at, count = 1, hidden = hide, order = #rows,
                        nth = e.count - #times + n, -- stays the same when more repeats arrive
                        new = Store.IsNew(e) and n > #times - (e.fresh or 1) }
                end
            else
                rows[#rows + 1] = { entry = e, at = e.at, count = e.count, hidden = hide, order = #rows, new = Store.IsNew(e) }
            end
        end
    end
    if apart then
        table.sort(rows, function(a, b) 
            if a.at ~= b.at then return a.at > b.at end
            if a.new ~= b.new then return a.new end
            return a.order < b.order
        end)
    end
    return rows, hidden
end

-- What came in since the player last looked. Only Alerts count, without hidden ones, and notices of one kind count once.
function Store.Summary()
    trim()
    local sum, addons = { new = 0, urgent = 0, questions = 0, addons = 0, lookedAt = db.lookedAt, total = #list }, {}
    for _, r in ipairs(ns.Interest.Fold((Store.View({ new = true }))).alert) do
        local e = r.entry
        if r.counts then
            sum.new = sum.new + 1
            if rank[Store.Urgency(e)] >= rank.high then sum.urgent = sum.urgent + 1 end
            if e.type == "question" then sum.questions = sum.questions + 1 end
            local from = e.addon or ""
            if not addons[from] then addons[from] = true; sum.addons = sum.addons + 1 end
        end
    end
    return sum
end

-- The player closed the window: everything so far is read.
function Store.Look()
    db.seen, db.lookedAt = db.seq, Store.now()
    cache = {}
end

-- Delete the history of this character. Rules stay.
Store.cleared = 0 -- so that a source can drop what it still holds
function Store.Clear()
    list, index, cache = {}, {}, {}
    db.entries, db.seen = list, db.seq
    db.needs, db.pending = {}, nil
    Store.cleared = Store.cleared + 1
end

-- Fights and absences --------------------------------------------------------------------------------------

-- The number of a new one. Saved, so that the entries of an old one are never taken for it.
function Store.NextMoment() db.moment = db.moment + 1; return db.moment end
-- pending: { id, kind } of the one that the player has not looked at yet.
function Store.Pending(new)
    if new ~= nil then db.pending = new or nil end
    local p = db.pending
    return type(p) == "table" and number(p.id) and type(p.kind) == "string" and p or nil
end
-- Moves an entry into a fight or absence after it was saved.
function Store.Join(e, moment)
    if e.moment or not Store.Has(e) then return end
    index[keyOf(e)] = nil
    e.moment = moment
    index[keyOf(e)] = e
end

-- What still needs the player ------------------------------------------------------------------------------

-- These live apart from the history, as copies, so that neither its 7 days nor its limit can take them.
-- who: player or addon. expires: when it runs out. nr: its number, which the entry it came from keeps as keep.
local NEEDS, EACH = 200, 50 -- in all, and for one addon
Store.ranOutFor = 86400 -- how long one that ran out stays listed
local COPY = { "addon", "name", "by", "kind", "method", "sure", "type", "category", "title", "detail", "urgency", "image", "key", "opens" }
Store.finishedFor = 30 * 86400 -- how long a key that the player finished stays finished

function Store.LoadNeeds()
    local good = {}
    for _, n in pairs(type(db.needs) == "table" and db.needs or {}) do
        local ok = type(n) == "table" and type(n.title) == "string" and type(n.method) == "string" and number(n.at) and number(n.nr)
            and isType[n.type] and rank[n.urgency] and (n.expires == nil or number(n.expires))
        for field in pairs(LONGEST) do ok = ok and text(n[field]) end
        if ok then
            if type(n.image) ~= "string" and not number(n.image) then n.image = nil end
            if n.who ~= "addon" then n.who = "player" end
            good[#good + 1] = n
        end
    end
    db.needs = good
    if type(db.finished) ~= "table" then db.finished = {} end
    for key, at in pairs(db.finished) do if not number(at) or at + Store.finishedFor < Store.now() then db.finished[key] = nil end end
    if not number(db.needId) then db.needId = 0 end
    for _, n in ipairs(good) do db.needId = math.max(db.needId, n.nr) end
end

local function needAt(test) for i, n in ipairs(db.needs) do if test(n) then return i, n end end end
function Store.RanOut(n) return n.expires ~= nil and n.expires <= Store.now() end

-- The list, what runs out first on top, then the newest.
function Store.Needs()
    local now, out = Store.now(), {}
    for i = #db.needs, 1, -1 do
        local n = db.needs[i]
        if n.expires and n.expires + Store.ranOutFor <= now then table.remove(db.needs, i) else out[#out + 1] = n end
    end
    table.sort(out, function(a, b)
        local x, y = a.expires or math.huge, b.expires or math.huge
        if x ~= y then return x < y end
        return a.nr > b.nr
    end)
    return out
end

-- Keeps a notice until it is done. The same key of the same addon takes the place of the old one.
-- Returns it, or nil and a reason.
function Store.Keep(e, who, expires)
    if who == "addon" and e.key and db.finished[(e.addon or "") .. "\1" .. e.key] then return nil, "finished" end
    if ns.Protected(expires) or expires ~= nil and not number(expires) then expires = nil end
    local at, old
    if e.key then at, old = needAt(function(n) return n.key == e.key and n.addon == e.addon end)
    elseif e.keep then at, old = needAt(function(n) return n.nr == e.keep end) end
    if not old then
        local same = 0
        for _, n in ipairs(db.needs) do if n.who == "addon" and n.addon == e.addon then same = same + 1 end end
        if #db.needs >= NEEDS or who == "addon" and same >= EACH then return nil, "full" end
    end
    local n = { nr = old and old.nr or db.needId + 1, at = old and old.at or Store.now(), who = old and old.who or who, expires = expires }
    for _, field in ipairs(COPY) do n[field] = e[field] end
    db.needId = math.max(db.needId, n.nr)
    db.needs[at or #db.needs + 1] = n
    e.keep = n.nr
    return n
end
function Store.Kept(e) return e.keep and select(2, needAt(function(n) return n.nr == e.keep end)) or nil end
-- by: player when they finished it. Its addon cannot bring that key back.
function Store.Done(nr, by)
    local at, n = needAt(function(one) return one.nr == nr end)
    if at then
        table.remove(db.needs, at)
        if by == "player" and n.key then db.finished[(n.addon or "") .. "\1" .. n.key] = Store.now() end
    end
    return n
end
-- For the addon that sent it. It can only reach its own.
function Store.DoneKey(addon, key)
    local _, n = needAt(function(one) return one.addon == addon and one.key == key end)
    return n and Store.Done(n.nr)
end
function Store.HasKey(addon, key) return needAt(function(one) return one.addon == addon and one.key == key end) ~= nil end
-- The newest saved notice with this key, other than one.
function Store.FindKey(addon, key, one)
    for i = #list, 1, -1 do local e = list[i]; if e.key == key and e.addon == addon and e ~= one then return e end end
end
