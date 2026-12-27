local _, ns = ...
ns.LibThatThatPins = {
    -- Release candidate for 1.0.21, not published. Replace it with the published 1.0.21 before MissedThat is released.
    {major="LibThatThat-1.0", minor=21, sha256="12d89d74cff88ac9f7e8dc99435a60aa6b4590069be55b5c93b5726f033968da", revision="6067c7a9d5d4c65f698e5a119dc1969acd2fcb7f"},
}
-- Look up the current provider at use time, including after a LibStub upgrade.
function ns.LTTProvider(minimum, ...)
    local stub = _G.LibStub
    if type(stub) ~= "table" then return nil, "missing" end
    local ok, lib, minor = pcall(stub.GetLibrary, stub, "LibThatThat-1.0", true)
    if not ok or type(lib) ~= "table" or type(minor) ~= "number" then return nil, "missing" end
    if minor < minimum then return nil, "older" end
    for i = 1, select("#", ...) do
        local method = select(i, ...)
        if type(lib[method]) ~= "function" then return nil, method end
    end
    return lib, minor
end
