-- Hero • 2k8 — entry point
-- Builds the UI, registers every module, restores the last config, then hands control back.
local genv = (getgenv and getgenv()) or _G

-- Unload a previous run of this suite (or the old BF build).
if genv.BF and type(genv.BF.unload) == "function" then pcall(genv.BF.unload) end

local Core = genv.__HERO_CORE or require(script.Parent.core)
genv.BF = Core
Core.configure({ verbose = true })
Core.info("core loaded —", Core.BRAND, "v" .. Core.VERSION)

local UI = genv.__HERO_UI or require(script.Parent.ui)
Core.register("ui", UI)
UI.build(Core)

local TABS = {
    { "Dashboard",    "Live overview, quick actions and session stats", nil,          "DB" },
    { "Farm",         "Sea 1: farm cấp, trùm và nguyên liệu",           "Sea1",        "F1", "Cày cấp" },
    { "Farm 2",       "Sea 2: farm cấp, trùm và nguyên liệu",           "Sea2",        "F2", "Cày cấp 2" },
    { "Farm 3",       "Sea 3: farm cấp, trùm và nguyên liệu",           "Sea3",        "F3", "Cày cấp 3" },
    { "PVP",          "Chiến đấu, tự ngắm và săn tiền thưởng",          nil,           "PV", "Chiến đấu" },
    { "Visuals",      "Fullbright, FPS boost, FOV, HUD and utilities", nil,           "VI" },
    { "Teleport",     "Bay đến đảo, trùm và điểm đã lưu",              nil,           "TP", "Dịch chuyển" },
    { "Sea",          "Second and third sea travel",                   "Sea1,Sea2",   "SE" },
    { "Fruit",        "Fruit ESP, snipe, gacha and chest routes",      nil,           "FR" },
    { "Shop",         "Buy Sea 1 items",                               "Sea1",        "S1" },
    { "Shop 2",       "Buy Sea 2 items",                               "Sea2",        "S2" },
    { "Shop 3",       "Buy Sea 3 items",                               "Sea3",        "S3" },
    { "Raids/Events", "Raids, sea events and Leviathan",               "Sea2,Sea3",   "EV" },
    { "Extras",       "Race V4, awakening and special bosses",         "Sea3",        "EX" },
    { "Player",       "Player ESP, mobility and Haki",                 nil,           "PL" },
    { "Config",       "Save, load and theme your setup",               nil,           "CF" },
    { "Logs",         "Live actions and diagnostics",                  nil,           "LG" },
    { "Info",         "Account, sea and loadout",                      nil,           "IN" },
}
for _, t in ipairs(TABS) do UI.addTab(t[1], t[2], t[3], t[4]) end

local Teleport = genv.__HERO_TELEPORT or require(script.Parent.teleport)
Teleport.init(Core, UI)
local Combat = genv.__HERO_COMBAT or require(script.Parent.combat)
Combat.init(Core, UI)
local Farm = genv.__HERO_FARM or require(script.Parent.farm)
Farm.init(Core, UI)
local Player = genv.__HERO_PLAYER or require(script.Parent.player)
Player.init(Core, UI)
local Fruits = genv.__HERO_FRUITS or require(script.Parent.fruits)
Fruits.init(Core, UI)
local Shop = genv.__HERO_SHOP or require(script.Parent.shop)
Shop.init(Core, UI)
local Events = genv.__HERO_EVENTS or require(script.Parent.events)
Events.init(Core, UI)
local Extras = genv.__HERO_EXTRAS or require(script.Parent.extras)
Extras.init(Core, UI)
local Info = genv.__HERO_INFO or require(script.Parent.info)
Info.init(Core, UI)
local Visuals = genv.__HERO_VISUALS or require(script.Parent.visuals)
Visuals.init(Core, UI)
local Dashboard = genv.__HERO_DASHBOARD or require(script.Parent.dashboard)
Dashboard.init(Core, UI)

-- Config tab.
do
    local page = UI.page("Config")
    local nameBox = UI.textbox(page, "Config name (e.g. main / farm / pvp)...")
    UI.button(page, "Save config", "Store every toggle and slider under this name", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or "default"
        if Core.saveNamedConfig(n) then
            UI.notify("Saved config: " .. n, 3, "success")
        else
            UI.notify("Save failed (executor has no writefile?)", 4, "error")
        end
    end)

    UI.section(page, "SAVED CONFIGS")
    local saved = Core.listConfigs()
    if #saved == 0 then saved = { "(none yet)" } end
    local dd = UI.dropdown(page, "Saved profiles", "New names appear after re-opening the menu", saved, function(_) end)
    UI.button(page, "Load selected config", "Apply the profile in the dropdown", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or dd.Get()
        if Core.loadNamedConfig(n) then
            UI.notify("Loaded: " .. n, 3, "success")
        else
            UI.notify("Not found: " .. tostring(n), 3, "warn")
        end
    end)
    UI.button(page, "Delete selected config", "Remove the profile from disk", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or dd.Get()
        if Core.deleteNamedConfig(n) then
            UI.notify("Deleted: " .. n, 3, "success")
        else
            UI.notify("Could not delete: " .. tostring(n), 3, "warn")
        end
    end)

    UI.section(page, "APPEARANCE")
    UI.dropdown(page, "Accent theme", "Recolour the whole interface instantly",
        { "Crimson", "Violet", "Cyber", "Emerald" }, function(s) UI.setTheme(s) end)
    UI.toggle(page, "Floating menu button", "Show the draggable H button on screen", true,
        function(s) if UI.setFabVisible then UI.setFabVisible(s) end end)

    UI.section(page, "SYSTEM")
    UI.toggle(page, "Verbose console", "Print every action to the executor console", true,
        function(s) Core.config.verbose = s end)
    UI.toggle(page, "Log to file", "Append every line to Hero2k8_log.txt", false,
        function(s) Core.config.logToFile = s end)
    UI.button(page, "Unload Hero • 2k8", "Stop every feature and close the interface", function() Core.unload() end)
    UI.section(page, "The last used profile auto-loads when the script starts.")
end

-- Logs tab.
do
    local page = UI.page("Logs")
    local out
    UI.button(page, "Refresh", "Reload the log buffer", function() if out then out.Text = Core.dumpLogs() end end)
    UI.button(page, "Clear", "Empty the in-memory buffer", function() Core.logs = {}; if out then out.Text = "" end end)
    UI.button(page, "Copy to clipboard", "Copy all logs (executors with setclipboard)", function()
        if setclipboard then
            pcall(setclipboard, Core.dumpLogs())
            UI.notify("Logs copied", 2, "success")
        else
            UI.notify("setclipboard is not supported here", 3, "warn")
        end
    end)
    UI.toggle(page, "Auto refresh", "Update the console every second", true, function() end)
    out = UI.output(page, 260)
    out.Text = Core.dumpLogs()
    Core.spawn(function()
        while UI.gui and UI.gui.Parent do
            task.wait(1)
            if out and out.Parent and UI.get("Logs", "Auto refresh") then
                out.Text = Core.dumpLogs()
            end
        end
    end)
end

if Core.loadLastConfig() then Core.info("last config restored") end
Core.info("all modules loaded —", Core.BRAND)
UI.notify("Hero • 2k8 loaded — press RightShift or tap the H button", 4, "success")

return Core
