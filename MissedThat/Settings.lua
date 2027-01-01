-- The settings window. LibThatThat draws it, with the same pages and order as the sibling addons.
local name, ns = ...
local L, S = ns.L, ns.Store
local O = {}
ns.Settings = O

-- What the player changed on top of the theme: opacity, size and color. LibThatThat fills it.
local function look()
    if type(S.account.look) ~= "table" then S.account.look = {} end
    return S.account.look
end

-- Every window follows the player's theme. A new player starts with Classic. The same choices as in the sibling addons.
local function themes()
    if O.themes == nil then
        local lib = ns.LTTProvider(20, "NewThemes")
        O.themes = lib and lib.NewThemes({ id = name, addon = L["MissedThat"], saved = S.account, look = look, applied = function(style) ns.Window.Paint(style.look) end,
            get = function() return S.account.theme or "classic" end, set = function(id) S.account.theme = id; ns.Report("theme", id); return true end,
            themes = { { id = "black", title = L["Black"], style = { ["surface.panel.fill"] = { 0, 0, 0 }, ["toast.panel.fill"] = { 0, 0, 0 } } } },
            strings = { title = L["Theme"], help = L["Changes the colors of every MissedThat window."], classic = L["Classic"], applying = L["Applying theme"] } }) or false
    end
    return O.themes or nil
end
-- Adds the window colors to the options of a window.
function O.Dress(options)
    local all = themes()
    if all then options.style = all.Style() end
    return options
end

-- The opacity that the player chose for windows, or nil. An older LibThatThat has none.
function O.Look()
    local all = themes()
    return all and all.Style().look
end

local function check(key, title, help, get, set)
    return { kind = "check", fieldKey = key, title = title, help = help, get = get, set = set }
end
-- A sentence that reports the current state.
local function live(say, visible)
    return { visible = visible, create = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        local s = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        s:SetPoint("TOPLEFT"); s:SetJustifyH("LEFT"); s:SetWordWrap(true)
        return { frame = f, Refresh = function(width)
            s:SetWidth(width); s:SetText(say())
            f:SetSize(width, s:GetStringHeight())
            return f:GetHeight()
        end }
    end }
end

O.Live = live

function O.AskClear()
    O.ask = O.ask or assert(ns.LTTProvider(20, "NewConfirmation").NewConfirmation(UIParent, O.Dress({})))
    O.ask.Open({ title = L["Delete this history?"], label = L["Delete"], confirmTitle = L["Delete"],
        summary = L["This deletes all recorded notices of this character, and what still needs you. Your rules stay."],
        confirm = function() S.Clear(); ns.Changed(true); O.Refresh() end })
end

-- The rows of the CLI tab and of /mst help. /missedthat is another spelling and needs no row.
O.COMMANDS = {
    { "/mst", L["Open or close the history."] }, { "/mst missed", L["Open or close what you missed."] }, { "/mst settings <page>", L["Open a settings page."] }, { "/mst check <addon>", L["For addon authors: see what MissedThat received from an addon."] }, { "/mst help", L["List the commands."] },
}

local function sources()
    local items = { { heading = L["What to record"] } }
    for _, source in ipairs(ns.Window.SOURCES) do
        local id = source[1]
        if id == "game" then
            items[#items + 1] = { heading = source[2] }
            for _, kind in ipairs(ns.Game.KINDS) do
                local key = "game." .. kind[1]
                items[#items + 1] = check(key, kind[2], kind[3], function() return not S.off[key] end, function(on) S.off[key] = not on or nil end)
            end
        else
            local item = check(id, source[2], source[3], function() return not S.off[id] end, function(on) S.off[id] = not on or nil end)
            -- Shared notices are listed once the loaded library has them. Another addon can bring a newer one at any time.
            if id == "libthatthat" then item.visible = function() return ns.LTTProvider(20, "ObserveNotices") ~= nil end end
            items[#items + 1] = item
        end
    end
    items[#items + 1] = { description = L["Player chat, whispers and protected text are never saved."] }
    return items
end

local HELP = {
    home = L["Open the history and choose how to reach it."],
    sources = L["Choose which notices MissedThat records."],
    screen = L["Choose what shows on the screen, and which categories and addons get their own group."],
    appearance = L["Change the theme, and the place and look of notices."],
    advanced = L["See how much is kept, and delete the history of this character."],
    about = L["See the version, the included libraries and the chat commands."],
}

-- The two tabs that every addon with LibThatThat has. Another addon can bring an older copy without them.
local function appearance(lib)
    local all = themes()
    if not all or not all.SettingsTab then
        return assert(lib.NewFormPage({ id = "appearance", title = L["Appearance"], group = L["Display"], help = HELP.appearance, items = {
            { heading = L["Theme"] },
            all and all.Field() or { description = L["Update LibThatThat to choose a theme."] },
        } }))
    end
    local tabs = { assert(all.SettingsTab({ id = "theme", strings = L })) }
    -- That tab can change other addons, so it follows the lock of the page "On screen".
    if ns.OnScreen.Tunable() then
        tabs[2] = assert(ns.OnScreen.Source().SettingsTab({ id = "notices", strings = L, sample = function() ns.OnScreen.Sample() end, after = {
            { heading = L["Groups on screen"] },
            { description = L["Give a category its own group, or choose a quick layout."] },
            { actions = { { title = L["Groups and layouts"], run = function() O.Open("screen") end } } },
        } }))
    end
    local page = assert(lib.NewTabbedPage({ id = "appearance", title = L["Appearance"], group = L["Display"], help = HELP.appearance, tabs = tabs,
        get = function() return O.tab and tabs[2] and O.tab or "theme" end, set = function(id) O.tab = id; O.window.Refresh() end }))
    -- The page starts with its first tab again, as on the other pages.
    local render = page.render
    local function leave() O.tab = nil end
    function page.render(body, width, window, height) window.OnLeave(leave); return render(body, width, window, height) end
    return page
end

local function pages(lib)
    local about
    return {
        assert(lib.NewFormPage({ id = "home", title = L["Home"], group = L["Setup"], help = HELP.home, items = {
            { heading = L["History"] },
            live(function()
                local new = S.Summary().new
                return new > 0 and L["%d new"]:format(new) or L["Nothing new since you last looked"]
            end),
            { actions = { { title = L["Open the history"], run = function() ns.Window.Show() end } } },
            { heading = L["Minimap"] },
            check("minimap", L["Show the minimap button"], L["Click it to open the history, right-click for settings."],
                function() return not S.account.noMinimap end, function(on) S.account.noMinimap = not on or nil; ns.Minimap.Refresh() end),
        } })),
        assert(lib.NewFormPage({ id = "sources", title = L["Sources"], group = L["Setup"], help = HELP.sources, items = sources() })),
        assert(lib.NewFormPage({ id = "screen", title = L["On screen"], group = L["Setup"], help = HELP.screen, items = ns.OnScreen.Items() })),
        appearance(lib),
        assert(lib.NewFormPage({ id = "advanced", title = L["Advanced"], group = L["Addon"], help = HELP.advanced, items = {
            { heading = L["Kept on this computer"] },
            live(function() return L["%d of %d notices. Those older than %d days are removed."]:format(S.Summary().total, S.cap, S.keep / 86400) end),
            { actions = { { title = L["Delete history for this character"], run = O.AskClear } } },
        } })),
        assert(lib.NewTabbedPage({ id = "about", title = L["About"], group = L["Addon"], help = HELP.about, tabs = {
            { id = "summary", title = L["About"], render = function(body, width)
                width = math.min(width, 600) -- as wide as the rows of a form page
                about = about or assert(lib.NewAbout(body, width, ns.LibThatThatPins, {
                    heading = L["MissedThat · Version %s"]:format(tostring(C_AddOns.GetAddOnMetadata(name, "Version"))),
                    purpose = L["Shows the notices from your addons that you missed."],
                    gettingStarted = L["Getting started"], guide = L["Click the minimap button, or type /mst, to open the history."],
                    libraries = L["Libraries"], library = L["Library"], status = L["Status"], libraryHelp = L["Compare the included versions with the ones loaded for this session."],
                    embedded = L["Embedded"], active = L["Active"], missing = L["Missing"], older = L["Older"], newer = L["Newer"], matching = L["Matching"] }))
                about.Refresh(width)
                return about.height
            end },
            assert(lib.NewFormPage({ id = "cli", title = L["CLI"], items = {
                { heading = L["Commands"] },
                { description = L["Enter commands in chat. Replace text in angle brackets with your own value."] },
                { create = function(parent) return assert(lib.NewCommandList(parent, O.COMMANDS)) end },
            } })),
        } })),
    }
end

-- Home and Advanced report the current state.
function O.Refresh()
    if O.window and O.window.frame:IsShown() and (O.window.id == "home" or O.window.id == "advanced") then O.window.Refresh() end
end

local function build()
    if O.window then return true end
    local lib, why = ns.LTTProvider(20, "NewSettingsWindow", "NewFormPage", "NewTabbedPage", "NewAbout", "NewCommandList", "NewConfirmation")
    if not lib then ns.Say(L["The window cannot open: %s"]:format(tostring(why))); return end
    local all = pages(lib)
    O.ids = {}
    for i, page in ipairs(all) do O.ids[i] = page.id end
    O.window = assert(lib.NewSettingsWindow(O.Dress({ app = name, title = L["MissedThat"], addonTitle = L["Addon"], native = true,
        closeStyle = lib.NewGlyph and "glyph" or nil, icon = ns.ICON, formLayout = { headings = "rule", actions = "flow", maxWidth = 600 }, pages = all })))
    return true
end

-- tab: "notices" opens that tab of the page Appearance.
function O.Open(page, tab)
    if not build() then return end
    page = strlower(strtrim(page or ""))
    O.window.Open(O.window.HasPage(page) and page or "home")
    if tab then O.tab = tab; O.window.Refresh() end
    ns.Report("settings", O.window.id)
end

-- What the player typed after "/mst settings".
function O.Command(page)
    if not build() then return end
    if page ~= "" and not O.window.HasPage(strlower(page)) then return ns.Say(L["Unknown page. Pages: %s"]:format(table.concat(O.ids, ", "))) end
    O.Open(page)
end

-- The entry in the game's own settings. It cannot be added in combat.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(self)
    themes() -- other addons can need the shared theme that we saved
    if InCombatLockdown() then return end
    local lib = ns.LTTProvider(20, "NewSettingsLauncher")
    O.launcher = lib and lib.NewSettingsLauncher({ Open = O.Open, HasPage = function(id) return id == "home" end },
        { app = name, title = L["MissedThat"], action = L["Open settings"] })
    if O.launcher or not lib then self:UnregisterAllEvents() end
end)
