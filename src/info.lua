-- Info: status tab (executor, sea, player, logs).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M.VERSION = "2.0.0"
M._start = os.clock()
M.sea = "Sea1"

local function dataVal(name)
    local ok, v = pcall(function() return LP.Data[name].Value end)
    return ok and v or nil
end

local function equipped(tip)
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and t.ToolTip == tip then return t.Name end
            end
        end
    end
    return "-"
end

local function comma(n)
    if type(n) ~= "number" then return tostring(n) end
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local function uptime()
    local s = math.floor(os.clock() - M._start)
    return ("%02d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60)
end

local function executorName()
    local ok, name, ver = pcall(function() return identifyexecutor() end)
    if ok and name then return (ver and ver ~= "") and (tostring(name) .. " " .. tostring(ver)) or tostring(name) end
    local ok2, n2 = pcall(function() return getexecutorname() end)
    if ok2 and n2 then return tostring(n2) end
    return "Unknown"
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Info")
    local v = {}

    UI.hero(page, "Pilot profile", "Everything the suite knows about this character, live.")
    UI.section(page, "SUITE")
    v.brand = UI.stat(page, "Suite")
    v.sea = UI.stat(page, "Sea")
    v.version = UI.stat(page, "Version")
    v.executor = UI.stat(page, "Executor")
    v.uptime = UI.stat(page, "Session uptime")

    UI.section(page, "CHARACTER")
    v.display = UI.stat(page, "Display name")
    v.level = UI.stat(page, "Level")
    v.beli = UI.stat(page, "Beli")
    v.frag = UI.stat(page, "Fragments")
    v.race = UI.stat(page, "Race")
    v.account = UI.stat(page, "Account age")

    UI.section(page, "SESSION")
    v.kills = UI.stat(page, "Kills tracked")
    v.earned = UI.stat(page, "Beli earned")
    v.gain = UI.stat(page, "Levels gained")

    UI.section(page, "LOADOUT")
    v.fruit = UI.stat(page, "Fruit")
    v.sword = UI.stat(page, "Sword")
    v.gun = UI.stat(page, "Gun")
    v.melee = UI.stat(page, "Melee")

    v.brand.Text = Core.BRAND or "Hero • 2k8"
    v.version.Text = M.VERSION
    v.executor.Text = executorName()
    v.display.Text = LP.DisplayName or LP.Name

    local startLevel, startBeli
    Core.spawn(function()
        while true do
            local ok, sea = pcall(function() return require(RS.Util.Realm).getCurrentSeaAsync() end)
            if ok and sea then M.sea = sea; UI.setSea(sea) end
            local lv = dataVal("Level")
            local beli = dataVal("Beli") or 0
            if not startLevel and lv then startLevel = lv end
            if not startBeli and beli then startBeli = beli end
            if Core.stats.levelStart == nil then Core.stats.levelStart = lv end
            if Core.stats.beliStart == nil then Core.stats.beliStart = beli end

            v.sea.Text = M.sea
            v.uptime.Text = uptime()
            v.display.Text = LP.DisplayName or LP.Name
            v.level.Text = tostring(lv or "?")
            v.beli.Text = comma(beli)
            v.frag.Text = comma(dataVal("Fragments") or 0)
            v.race.Text = tostring(dataVal("Race") or "?")
            v.account.Text = tostring(LP.AccountAge) .. " days"
            v.kills.Text = tostring(Core.stats.kills or 0)
            v.earned.Text = comma(math.max(0, beli - (startBeli or beli)))
            v.gain.Text = "+" .. tostring(math.max(0, (lv or (startLevel or 0)) - (startLevel or lv or 0)))
            v.fruit.Text = tostring(dataVal("DevilFruit") or "None")
            v.sword.Text = equipped("Sword")
            v.gun.Text = equipped("Gun")
            v.melee.Text = equipped("Melee")
            task.wait(2)
        end
    end)

    Core.register("info", M)
    return M
end

return M
