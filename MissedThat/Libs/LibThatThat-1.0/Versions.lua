local _, ns = ...
ns.LibThatThatPins = {
    -- Release candidate for 1.0.21, not published. Replace it with the published 1.0.21 before MissedThat is released.
    {major="LibThatThat-1.0", minor=21, sha256="c14aa19430231e24926f5b953d7ca4b4b1beb8f9ffb16cc0434599a5bb348c40", revision="5222a15e68322921c69156a7d75b411608b672e1"},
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
