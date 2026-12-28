local _, ns = ...
ns.LibThatThatPins = {
    -- Release candidate for 1.0.21, not published. Replace it with the published 1.0.21 before MissedThat is released.
    {major="LibThatThat-1.0", minor=21, sha256="c2ce04e08ba256851faba83913bd32465927b7714e69a598289d7577d4c6f764", revision="102093382f1b1a2659e2a3e22c52f2cfc0545cc4"},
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
