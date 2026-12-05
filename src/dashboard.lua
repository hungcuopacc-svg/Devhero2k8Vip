-- Hero • 2k8 — Dashboard
-- Live overview, one-click actions, session tracking and recent activity.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local LP = Players.LocalPlayer

local M = {}
M._fps = 60

local function comma(n)
    if type(n) ~= "number" then return tostring(n or "?") end
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
local function dataVal(name)
    local ok, v = pcall(function() return LP.Data[name].Value end)
    return ok and v or nil
end
local function currentFarmPage()
    local info = M._core and M._core.modules.info
    local sea = info and info.sea
    if sea == "Sea3" then return "Farm 3" end
    if sea == "Sea2" then return "Farm 2" end
    return "Farm"
end
local function quickToggle(page, title, label)
    local on = M._ui and M._ui.get(page, title)
    if on == nil then
        if M._ui then M._ui.notify(label .. " is not available in this sea", 3, "warn") end
        return
    end
    M._ui.set(page, title, not on)
    if M._ui then M._ui.notify(label .. (on and " OFF" or " ON"), 2.2, on and "info" or "success") end
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Dashboard")
    local playerName = LP and (LP.DisplayName or LP.Name) or "Hero"

    UI.hero(page, "Welcome back, " .. playerName, "Everything is live — quick actions update the real toggles.")
    local cards = UI.statGrid(page, {
        { key = "level", label = "LEVEL", icon = "LV", value = "..." },
        { key = "beli", label = "BELI", icon = "BL", value = "..." },
        { key = "frag", label = "FRAGMENTS", icon = "FR", value = "..." },
        { key = "sea", label = "CURRENT SEA", icon = "SE", value = "..." },
        { key = "fps", label = "FPS", icon = "FPS", value = "...", },
        { key = "ping", label = "PING", icon = "MS", value = "..." },
    })

    UI.section(page, "QUICK ACTIONS")
    UI.button(page, "Toggle auto farm", "Uses the Farm tab for your current sea", function()
        quickToggle(currentFarmPage(), "Auto level farm", "Auto level farm")
    end)
    UI.button(page, "Toggle kill aura", "Instantly enable or disable the PVP aura", function()
        quickToggle("PVP", "Kill aura", "Kill aura")
    end)
    UI.button(page, "Toggle fruit ESP", "Show every ground fruit with distance", function()
        quickToggle("Fruit", "Fruit ESP", "Fruit ESP")
    end)
    UI.button(page, "Toggle anti-AFK", "Keep the 20-minute idle kick away", function()
        quickToggle("Player", "Anti-AFK", "Anti-AFK")
    end)
    UI.button(page, "Quick save profile", "Save all settings as the 'quick' profile", function()
        if Core.saveNamedConfig("quick") then UI.notify("Saved profile: quick", 2.5, "success")
        else UI.notify("Save failed", 2.5, "error") end
    end)
    UI.button(page, "Rejoin / server hop", "Reconnect to a fresh server", function()
        local vis = Core.modules.visuals
        if vis then vis.serverHop() end
    end)

    UI.section(page, "SESSION")
    local session = UI.statGrid(page, {
        { key = "uptime", label = "UPTIME", icon = "UP", value = "00:00:00" },
        { key = "kills", label = "KILLS", icon = "KO", value = "0" },
        { key = "earned", label = "BELI EARNED", icon = "BL", value = "0" },
        { key = "gain", label = "LEVELS GAINED", icon = "LV", value = "+0" },
    })

    UI.section(page, "RECENT ACTIVITY")
    local out = UI.output(page, 150)
    UI.button(page, "Copy session summary", "Copy stats and the last actions to the clipboard", function()
        local summary = ("Hero • 2k8 | level %s | %s beli | %s frag | %s | uptime %s | kills %s"):format(
            tostring(dataVal("Level") or "?"), comma(dataVal("Beli") or 0), comma(dataVal("Fragments") or 0),
            tostring(dataVal("Sea") or (Core.modules.info and Core.modules.info.sea) or "?"),
            Core.uptime(), tostring(Core.stats.kills or 0))
        if setclipboard then pcall(setclipboard, summary); UI.notify("Session summary copied", 2.5, "success")
        else UI.notify(summary, 4) end
    end)

    -- FPS sampler.
    local frames, elapsed = 0, 0
    Core.track(RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed >= 0.5 then
            M._fps = math.clamp(math.floor(frames / elapsed + 0.5), 1, 999)
            frames, elapsed = 0, 0
        end
    end))

    local startLevel, startBeli
    Core.spawn(function()
        while UI.gui and UI.gui.Parent do
            local lv = dataVal("Level")
            local beli = dataVal("Beli") or 0
            if not startLevel and lv then startLevel = lv end
            if not startBeli and beli then startBeli = beli end
            if Core.stats.levelStart == nil then Core.stats.levelStart = lv end
            if Core.stats.beliStart == nil then Core.stats.beliStart = beli end
            local info = Core.modules.info
            cards.level.Text = tostring(lv or "?")
            cards.beli.Text = comma(beli)
            cards.frag.Text = comma(dataVal("Fragments") or 0)
            cards.sea.Text = tostring(info and info.sea or "Sea1")
            cards.fps.Text = tostring(M._fps)
            pcall(function()
                cards.ping.Text = tostring(math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())) .. "ms"
            end)
            session.uptime.Text = Core.uptime()
            session.kills.Text = tostring(Core.stats.kills or 0)
            session.earned.Text = comma(math.max(0, beli - (startBeli or beli)))
            session.gain.Text = "+" .. tostring(math.max(0, (lv or (startLevel or 0)) - (startLevel or lv or 0)))
            if out and out.Parent then out.Text = table.concat(Core.recentLogs(6), "\n") end
            task.wait(2)
        end
    end)

    Core.register("dashboard", M)
    return M
end

return M
