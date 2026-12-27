local _, ns = ...
ns.LibThatThatPins = {
    -- Release candidate for 1.0.21, not published. Replace it with the published 1.0.21 before MissedThat is released.
    {major="LibThatThat-1.0", minor=21, sha256="8efcba2109a2ccd5f98da9fbad3adefd7d51cf82beee47e954883035b928e904", revision="c7dd32d6ab845b6d645a8511262bcb90afff5bc2"},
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
