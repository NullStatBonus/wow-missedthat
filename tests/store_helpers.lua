-- Shared by the test_store files, which are split by topic so that none needs more than CheckThat's 300 seconds.

-- A clock that the test moves.
local function open(ctx)
    local S = ctx.ns.Store
    local clock = { at = 1000000000 }
    S.now = function() return clock.at end
    ctx.ns.Interest.login = nil -- the time after a login is over
    S.Load()
    return S, clock
end
local function note(title, more)
    local n = { addon = "SellThat", method = "chat", title = title }
    for k, v in pairs(more or {}) do n[k] = v end
    return n
end
local function titles(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.entry.title .. (r.count > 1 and " x" .. r.count or "") end
    return table.concat(out, ", ")
end

return { open = open, note = note, titles = titles }
