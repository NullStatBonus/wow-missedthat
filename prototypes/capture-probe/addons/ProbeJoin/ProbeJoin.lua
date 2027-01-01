-- The sample of docs/API.md. Without MissedThat it prints to chat.
local id = ...
ProbeJoin = { opened = {} }
local missed, why = nil, "no MissedThat"
if MissedThat and MissedThat.version == 1 then
    missed, why = MissedThat.Register(id, { open = function(key) ProbeJoin.opened[#ProbeJoin.opened + 1] = key end })
end
ProbeJoin.why = why

function ProbeJoin.Tell(notice)
    if missed then return missed.Send(notice) end
    print(notice.title)
end
function ProbeJoin.Finish(key) if missed then return missed.Done(key) end end
function ProbeJoin.Leave() if missed then missed.Release() end end
function ProbeJoin.Again() missed = MissedThat.Register(id) end
function ProbeJoin.Pretend(other) return MissedThat.Register(other) end
