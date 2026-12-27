-- The settings window. LibThatThat draws it, with the same pages and order as the sibling addons.
local name, ns = ...
local L, S = ns.L, ns.Store
local O = {}
ns.Settings = O

-- Every window follows the player's theme. Black is the default. The same choices as in the sibling addons.
local function themes()
    if O.themes == nil then
        local lib = ns.LTTProvider(20, "NewThemes")
        O.themes = lib and lib.NewThemes({ get = function() return S.account.theme or "black" end, set = function(id) S.account.theme = id; ns.Report("theme", id); return true end,
            themes = { { id = "black", title = L["Black"], style = { ["surface.panel.fill"] = { 0, 0, 0 }, ["toast.panel.fill"] = { 0, 0, 0 } } } },
            strings = { title = L["Theme"], help = L["Changes the colors of every MissedThat window."], classic = L["Classic"], applying = L["Applying theme"] } }) or false
    end
    return O.themes or nil
end
-- Adds the window colors to the options of a window.
function O.Dress(options)
    local all = themes()
    if all then options.style = all.Style() else options.rgb, options.popupRgb = { 0, 0, 0 }, { 0, 0, 0 } end
    return options
end

local function check(key, title, help, get, set)
    return { kind = "check", fieldKey = key, title = title, help = help, get = get, set = set }
end
-- A sentence that reports the current state.
local function live(say)
    return { create = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        local s = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        s:SetPoint("TOPLEFT"); s:SetJustifyH("LEFT"); s:SetWordWrap(true)
        return { frame = f, Refresh = function(width)
            s:SetWidth(width); s:SetText(say())
            f:SetSize(width, s:GetStringHeight() + 6)
            return f:GetHeight()
        end }
    end }
end

function O.AskClear()
    O.ask = O.ask or assert(ns.LTTProvider(20, "NewConfirmation").NewConfirmation(UIParent, O.Dress({})))
    O.ask.Open({ title = L["Delete this history?"], label = L["Delete"], confirmTitle = L["Delete"],
        summary = L["This deletes all recorded notices of this character. Your rules stay."],
        confirm = function() S.Clear(); ns.Changed(true); O.Refresh() end })
end

O.COMMANDS = {
    { "/missedthat", L["Open or close the history."] }, { "/missedthat settings", L["Open settings."] },
    { "/missedthat settings <page>", L["Open one page: home, sources, screen, appearance, advanced or about."] },
}

local function sources()
    local items = { { heading = L["What to record"], rule = true } }
    for _, source in ipairs(ns.Window.SOURCES) do
        local id = source[1]
        local item = check(id, source[2], source[3], function() return not S.off[id] end, function(on) S.off[id] = not on or nil end)
        -- Shared notices are listed once the loaded library has them. Another addon can bring a newer one at any time.
        if id == "libthatthat" then item.visible = function() return ns.LTTProvider(20, "ObserveNotices") ~= nil end end
        items[#items + 1] = item
    end
    items[#items + 1] = { description = L["Player chat, whispers and protected text are never saved."] }
    return items
end

local function pages(lib)
    local about, list
    return {
        assert(lib.NewFormPage({ id = "home", title = L["Home"], group = L["Setup"], items = {
            { heading = L["History"], rule = true },
            live(function()
                local new = S.Summary().new
                return new > 0 and L["%d new"]:format(new) or L["Nothing new since you last looked"]
            end),
            { actions = { { title = L["Open the history"], run = function() ns.Window.Show() end } } },
            { heading = L["What to show first"], rule = true },
            check("fold", L["Fold login and routine lines"], L["They stay one click away, and search always finds them."],
                function() return not S.account.noFold end, function(on) S.account.noFold = not on or nil; ns.Changed(true) end),
            { heading = L["Minimap"], rule = true },
            check("minimap", L["Show the minimap button"], L["Click it to open the history, right-click for settings."],
                function() return not S.account.noMinimap end, function(on) S.account.noMinimap = not on or nil; ns.Minimap.Refresh() end),
        } })),
        assert(lib.NewFormPage({ id = "sources", title = L["Sources"], group = L["Setup"], items = sources() })),
        assert(lib.NewFormPage({ id = "screen", title = L["On screen"], group = L["Display"], items = ns.OnScreen.Items() })),
        assert(lib.NewFormPage({ id = "appearance", title = L["Appearance"], group = L["Display"], items = {
            { heading = L["Theme"], rule = true },
            themes() and themes().Field() or { description = L["Update LibThatThat to choose a theme."] },
        } })),
        assert(lib.NewFormPage({ id = "advanced", title = L["Advanced"], group = L["Addon"], items = {
            { heading = L["Kept on this computer"], rule = true },
            live(function() return L["%d of %d notices. Those older than %d days are removed."]:format(S.Summary().total, S.cap, S.keep / 86400) end),
            { actions = { { title = L["Delete history for this character"], run = O.AskClear } } },
        } })),
        assert(lib.NewTabbedPage({ id = "about", title = L["About"], group = L["Addon"], tabs = {
            { id = "summary", title = L["About"], render = function(body, width)
                about = about or assert(lib.NewAbout(body, width, ns.LibThatThatPins, {
                    heading = L["MissedThat · Version %s"]:format(tostring(C_AddOns.GetAddOnMetadata(name, "Version"))),
                    purpose = L["Shows the notices from your addons that you missed."],
                    gettingStarted = L["Getting started"], guide = L["Click the minimap button, or type /missedthat, to open the history."],
                    libraries = L["Libraries"], library = L["Library"], status = L["Status"], libraryHelp = L["Compare the included versions with the ones loaded now."],
                    embedded = L["Embedded"], active = L["Active"], missing = L["Missing"], older = L["Older"], newer = L["Newer"], matching = L["Matching"] }))
                about.Refresh(width)
                return about.height
            end },
            { id = "cli", title = L["CLI"], render = function(body, width)
                if not list then list = assert(lib.NewCommandList(body, O.COMMANDS)); list.frame:SetPoint("TOPLEFT") end
                return assert(list.Refresh(width))
            end },
        } })),
    }
end

-- Home and Advanced report the current state.
function O.Refresh()
    if O.window and O.window.frame:IsShown() and (O.window.id == "home" or O.window.id == "advanced") then O.window.Refresh() end
end

function O.Open(page)
    if not O.window then
        local lib, why = ns.LTTProvider(20, "NewSettingsWindow", "NewFormPage", "NewTabbedPage", "NewAbout", "NewCommandList", "NewConfirmation")
        if not lib then print("MissedThat: " .. L["The window cannot open: %s"]:format(tostring(why))); return end
        O.window = assert(lib.NewSettingsWindow(O.Dress({ app = name, title = L["MissedThat"], addonTitle = L["Addon"], native = true, width = 760, height = 520,
            icon = "Interface\\AddOns\\MissedThat\\Media\\icon.tga", formLayout = { headings = "rule", actions = "flow", maxWidth = 600 }, pages = pages(lib) })))
    end
    page = strlower(strtrim(page or ""))
    O.window.Open(O.window.HasPage(page) and page or "home")
    ns.Report("settings", O.window.id)
end

-- The entry in the game's own settings. It cannot be added in combat.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(self)
    if InCombatLockdown() then return end
    local lib = ns.LTTProvider(20, "NewSettingsLauncher")
    O.launcher = lib and lib.NewSettingsLauncher({ Open = O.Open, HasPage = function(id) return id == "home" end },
        { app = name, title = L["MissedThat"], action = L["Open settings"] })
    if O.launcher or not lib then self:UnregisterAllEvents() end
end)
