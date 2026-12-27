local _, ns = ...
ns.LibThatThatPins = {
    -- Release candidate for 1.0.21, not published. Replace it with the published 1.0.21 before MissedThat is released.
    {major="LibThatThat-1.0", minor=21, sha256="382084d1bd7df42ea89af624d21a6196f23690918902493e1fff50574b74f15b", revision="f727807ca634218054b625834776c4075e8e4e4a"},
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
