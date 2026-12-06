-- Hero • 2k8 — built file. Edit src/ then run: python scripts/build.py

-- Load with your executor's loadstring/readfile; press RightShift to toggle the menu.

local genv = (getgenv and getgenv()) or _G

genv.__HERO_CORE = (function()
-- Hero • 2k8 — Core
-- Config, session stats, in-memory logs and the lifecycle that unloads everything cleanly.
local Core = {}
Core.BRAND = "Hero • 2k8"
Core.VERSION = "2.0.0"
Core.config = {}
Core.logs = {}
Core._conns = {}
Core._threads = {}
Core._cleanups = {}
Core.modules = {}
Core.stats = {
    startedAt = os.clock(),
    kills = 0,
    chests = 0,
    rolls = 0,
    farms = 0,
    levelStart = nil,
    beliStart = nil,
}

local LOG_CAP = 2400
local LOG_FILE = "Hero2k8_log.txt"
local CONFIG_FILE = "Hero2k8_config.json"
local LAST_FILE = "Hero2k8_last.txt"
local spawn = (task and task.spawn) or function(f, ...) return coroutine.wrap(f)(...) end
local cancel = task and task.cancel

Core.config = {
    prefix = "[HERO]",
    verbose = true,
    logToFile = false,
}

function Core.configure(overrides)
    for k, v in pairs(overrides or {}) do Core.config[k] = v end
    return Core.config
end

function Core.log(level, ...)
    local n = select("#", ...)
    local parts = table.create and table.create(n) or {}
    for i = 1, n do parts[i] = tostring((select(i, ...))) end
    local msg = table.concat(parts, " ")
    local now = os.clock()
    Core.logs[#Core.logs + 1] = { t = now, level = level, msg = msg }
    if #Core.logs > LOG_CAP then table.remove(Core.logs, 1) end
    if Core.config.verbose then print(("%s %s: %s"):format(Core.config.prefix, level, msg)) end
    if Core.config.logToFile and writefile and appendfile then
        pcall(appendfile, LOG_FILE, ("%.2f %s %s\n"):format(now, level, msg))
    end
    return msg
end
function Core.info(...) return Core.log("INFO", ...) end
function Core.warn(...) return Core.log("WARN", ...) end
function Core.error(...) return Core.log("ERROR", ...) end
function Core.dumpLogs()
    local out = {}
    for i, e in ipairs(Core.logs) do out[i] = ("%.2f  %-5s  %s"):format(e.t, e.level, e.msg) end
    return table.concat(out, "\n")
end
function Core.recentLogs(count)
    local out = {}
    local from = math.max(1, #Core.logs - (count or 4) + 1)
    for i = from, #Core.logs do
        local e = Core.logs[i]
        out[#out + 1] = ("%s  %s"):format(e.level, e.msg)
    end
    return out
end

function Core.track(conn)
    Core._conns[#Core._conns + 1] = conn
    return conn
end
function Core.spawn(fn, ...)
    local th = spawn(fn, ...)
    Core._threads[#Core._threads + 1] = th
    return th
end
function Core.onCleanup(fn)
    Core._cleanups[#Core._cleanups + 1] = fn
end
function Core.register(name, mod)
    Core.modules[name] = mod
    return mod
end

function Core.bump(key, amount)
    Core.stats[key] = (Core.stats[key] or 0) + (amount or 1)
    return Core.stats[key]
end
function Core.uptime()
    local s = math.floor(os.clock() - Core.stats.startedAt)
    return ("%02d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60)
end

local HttpService = game:GetService("HttpService")

function Core.gatherConfig()
    local t = {}
    local ui = Core.modules.ui
    if ui and ui._controls then
        for key, c in pairs(ui._controls) do
            local ok, v = pcall(c.get)
            if ok and v ~= nil then t[key] = v end
        end
        if ui._themeName then t["__theme"] = ui._themeName end
    end
    return t
end
function Core.applyConfig(data)
    local ui = Core.modules.ui
    if not (ui and ui._controls) then return end
    if data and data.__theme and ui.setTheme then pcall(ui.setTheme, data.__theme) end
    for key, v in pairs(data or {}) do
        local c = ui._controls[key]
        if c then pcall(c.set, v) end
    end
end
function Core.saveConfig(file)
    if not writefile then return false, "no writefile" end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false, "encode failed" end
    local wok = pcall(writefile, file or CONFIG_FILE, s)
    return wok
end
function Core.loadConfig(file)
    file = file or CONFIG_FILE
    if not (isfile and readfile) then return false, "no readfile" end
    local ok = pcall(isfile, file)
    if not (ok and isfile(file)) then return false, "no file" end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(file)) end)
    if rok and type(data) == "table" then Core.applyConfig(data); return true end
    return false, "decode failed"
end

local function cfgFile(name) return "Hero2k8_cfg_" .. tostring(name) .. ".json" end
function Core.listConfigs()
    local names = {}
    if not listfiles then return names end
    local ok, files = pcall(listfiles, "")
    if not ok or not files then ok, files = pcall(listfiles, ".") end
    if files then
        for _, f in ipairs(files) do
            local n = tostring(f):match("Hero2k8_cfg_(.+)%.json$")
            if n then names[#names + 1] = n end
        end
    end
    table.sort(names)
    return names
end
function Core.saveNamedConfig(name)
    if not writefile or not name or name == "" then return false end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false end
    local wok = pcall(writefile, cfgFile(name), s)
    if wok then pcall(writefile, LAST_FILE, name) end
    return wok
end
function Core.loadNamedConfig(name)
    if not name or name == "" or not (isfile and readfile) then return false end
    local f = cfgFile(name)
    if not (pcall(isfile, f) and isfile(f)) then return false end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(f)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        if writefile then pcall(writefile, LAST_FILE, name) end
        return true
    end
    return false
end
function Core.deleteNamedConfig(name)
    if not name or name == "" or not delfile then return false end
    local ok = pcall(delfile, cfgFile(name))
    return ok
end
function Core.loadLastConfig()
    if not (isfile and readfile) then return false end
    if not (pcall(isfile, LAST_FILE) and isfile(LAST_FILE)) then return false end
    local ok, name = pcall(readfile, LAST_FILE)
    if ok and name and name ~= "" then return Core.loadNamedConfig(name) end
    return false
end

function Core.unload()
    if Core._unloaded then return end
    Core._unloaded = true
    for _, m in pairs(Core.modules) do
        if type(m) == "table" and type(m.stop) == "function" then pcall(m.stop) end
    end
    for _, fn in ipairs(Core._cleanups) do pcall(fn) end
    for _, c in ipairs(Core._conns) do pcall(function() c:Disconnect() end) end
    for _, th in ipairs(Core._threads) do if cancel then pcall(cancel, th) end end
    Core._conns, Core._threads, Core._cleanups, Core.modules = {}, {}, {}, {}
    if Core.config.verbose then print(("%s INFO: unloaded"):format(Core.config.prefix)) end
end

function Core.selfTest()
    Core.configure({ verbose = false })
    assert(Core.config.verbose == false, "configure override")
    Core.info("hello", 42)
    assert(Core.logs[#Core.logs].msg == "hello 42", "log join")
    local closed = 0
    Core.track({ Disconnect = function() closed = closed + 1 end })
    Core.onCleanup(function() closed = closed + 1 end)
    local ran = false
    Core.register("t", { stop = function() ran = true end })
    Core.unload()
    assert(ran, "module.stop called")
    assert(closed == 2, "conn + cleanup fired")
    assert(next(Core.modules) == nil and #Core._conns == 0, "state cleared")
    Core.configure({ verbose = true })
    print("core.selfTest OK")
    return true
end

return Core
end)()

genv.__HERO_UI = (function()
-- Hero • 2k8 — UI
-- A modern glass-style window: animated gradient accents, live profile/FPS/ping,
-- searchable tabs, theme switching, toasts and mobile scaling.
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Stats = game:GetService("Stats")
local LP = Players.LocalPlayer

local UI = {}
UI.tabs = {}
UI._tabOrder = {}
UI._current = nil
UI._controls = {}
UI._tints = {}
UI._repaints = {}
UI._seaHooks = {}
UI._searchQ = ""
UI._currentSea = "Sea1"
UI._themeName = "Crimson"

UI.THEMES = {
    { name = "Crimson", accent = Color3.fromRGB(255, 72, 102), accent2 = Color3.fromRGB(255, 176, 74) },
    { name = "Violet",  accent = Color3.fromRGB(160, 112, 255), accent2 = Color3.fromRGB(86, 214, 255) },
    { name = "Cyber",   accent = Color3.fromRGB(0, 214, 255),  accent2 = Color3.fromRGB(64, 120, 255) },
    { name = "Emerald", accent = Color3.fromRGB(54, 226, 158), accent2 = Color3.fromRGB(196, 255, 96) },
}

local C = {
    bg      = Color3.fromRGB(10, 11, 17),
    bgTop   = Color3.fromRGB(18, 20, 30),
    side    = Color3.fromRGB(13, 15, 23),
    card    = Color3.fromRGB(21, 24, 35),
    cardTop = Color3.fromRGB(25, 28, 41),
    hover   = Color3.fromRGB(30, 34, 50),
    track   = Color3.fromRGB(39, 43, 61),
    line    = Color3.fromRGB(44, 49, 68),
    text    = Color3.fromRGB(240, 242, 248),
    dim     = Color3.fromRGB(139, 147, 169),
    green   = Color3.fromRGB(86, 220, 148),
    amber   = Color3.fromRGB(255, 190, 80),
    red     = Color3.fromRGB(255, 92, 104),
    black   = Color3.fromRGB(0, 0, 0),
}
local TOGGLE_KEY = Enum.KeyCode.RightShift

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, color, transparency, thickness)
    return new("UIStroke", {
        Color = color or C.line,
        Transparency = transparency == nil and 0.45 or transparency,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, o)
end
local function grad(o, a, b, rotation)
    return new("UIGradient", {
        Color = ColorSequence.new(a, b),
        Rotation = rotation or 0,
    }, o)
end
local function theme() 
    for _, t in ipairs(UI.THEMES) do if t.name == UI._themeName then return t end end
    return UI.THEMES[1]
end
UI.theme = theme

local function tint(obj, prop, kind)
    UI._tints[#UI._tints + 1] = { obj = obj, prop = prop, kind = kind }
    return obj
end
local function applyTint(e)
    local t = theme()
    if not e.obj or not e.obj.Parent then return end
    if e.kind == "accent" then e.obj[e.prop] = t.accent
    elseif e.kind == "accent2" then e.obj[e.prop] = t.accent2
    elseif e.kind == "gradient" then e.obj[e.prop] = ColorSequence.new(t.accent, t.accent2)
    end
end

local function seaMatches(tag, sea)
    if not tag then return true end
    return tag == sea or (tag:find(sea, 1, true) ~= nil)
end

local pageHeaderTitle, pageHeaderDesc, seaPill, themeNameLbl
local themeDots = {}

function UI.notify(text, duration, kind)
    if not UI.gui or not UI.gui.Parent then return end
    local holder = UI._toasts
    if not holder then
        holder = new("Frame", {
            Name = "Toasts", BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16),
            Size = UDim2.fromOffset(310, 320),
        }, UI.gui)
        local l = new("UIListLayout", {
            Padding = UDim.new(0, 8),
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
        }, holder)
        l.SortOrder = Enum.SortOrder.LayoutOrder
        UI._toasts = holder
    end
    local t = theme()
    local color = (kind == "success" and C.green) or (kind == "warn" and C.amber) or (kind == "error" and C.red) or t.accent
    local iconText = (kind == "success" and "+") or (kind == "warn" and "!") or (kind == "error" and "x") or "i"
    local toast = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 46),
    }, holder)
    corner(toast, 10)
    local st = stroke(toast, color, 0.55, 1)
    local bar = new("Frame", {
        BackgroundColor3 = color, BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(0, 6),
    }, toast)
    corner(bar, 2)
    local ico = new("TextLabel", {
        Text = iconText, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = color,
        BackgroundColor3 = C.cardTop, Size = UDim2.fromOffset(22, 22),
        Position = UDim2.fromOffset(12, 12),
    }, toast)
    corner(ico, 11)
    local lbl = new("TextLabel", {
        Text = tostring(text), Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
        BackgroundTransparency = 1, Size = UDim2.new(1, -54, 1, 0),
        Position = UDim2.fromOffset(42, 0), TextTruncate = Enum.TextTruncate.AtEnd,
    }, toast)

    toast.BackgroundTransparency = 1
    lbl.TextTransparency = 1
    ico.TextTransparency = 1
    st.Transparency = 1
    local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(toast, ti, { BackgroundTransparency = 0.02 }):Play()
    TweenService:Create(lbl, ti, { TextTransparency = 0 }):Play()
    TweenService:Create(ico, ti, { TextTransparency = 0 }):Play()
    TweenService:Create(st, ti, { Transparency = 0.55 }):Play()

    task.delay(duration or 3.2, function()
        if not toast or not toast.Parent then return end
        local out = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(toast, out, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(lbl, out, { TextTransparency = 1 }):Play()
        TweenService:Create(ico, out, { TextTransparency = 1 }):Play()
        TweenService:Create(st, out, { Transparency = 1 }):Play()
        task.delay(0.24, function() if toast then toast:Destroy() end end)
    end)
    return toast
end

function UI.setTheme(name)
    local found
    for _, t in ipairs(UI.THEMES) do if t.name == name then found = t; break end end
    if not found or found.name == UI._themeName then
        if found and themeNameLbl then themeNameLbl.Text = found.name end
        return
    end
    UI._themeName = found.name
    for _, e in ipairs(UI._tints) do pcall(applyTint, e) end
    if themeNameLbl then themeNameLbl.Text = found.name end
    for n, dot in pairs(themeDots) do
        local on = (n == found.name)
        local s = dot:FindFirstChildOfClass("UIStroke")
        if s then s.Color = on and C.text or C.line; s.Transparency = on and 0 or 0.4 end
    end
    for _, fn in ipairs(UI._repaints) do pcall(fn) end
    for _, name in ipairs(UI._tabOrder) do
        local tab = UI.tabs[name]
        if tab then tab.icon.TextColor3 = (name == UI._current) and C.text or found.accent end
    end
    if UI.gui then UI.notify("Accent theme: " .. found.name, 2, "success") end
end

function UI.build(Core)
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local gui = new("ScreenGui", {
        Name = "Hero2k8", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
    }, host)
    local fabGui
    UI.gui, UI.host, UI._core = gui, host, Core
    Core.onCleanup(function()
        if gui then pcall(function() gui:Destroy() end) end
        if fabGui then pcall(function() fabGui:Destroy() end) end
    end)

    local t = theme()
    local accent = t.accent

    -- Ambient glow orbs behind the window.
    local orb1 = new("Frame", {
        BackgroundColor3 = accent, BackgroundTransparency = 0.94, BorderSizePixel = 0,
        Size = UDim2.fromOffset(420, 420), Position = UDim2.fromScale(0.24, 0.18),
        AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 0,
    }, gui)
    corner(orb1, 210)
    tint(orb1, "BackgroundColor3", "accent")
    local orb2 = new("Frame", {
        BackgroundColor3 = t.accent2, BackgroundTransparency = 0.95, BorderSizePixel = 0,
        Size = UDim2.fromOffset(360, 360), Position = UDim2.fromScale(0.78, 0.82),
        AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 0,
    }, gui)
    corner(orb2, 180)
    tint(orb2, "BackgroundColor3", "accent2")

    local shadow = new("Frame", {
        Name = "Shadow", BackgroundColor3 = C.black, BackgroundTransparency = 0.45, BorderSizePixel = 0,
        Size = UDim2.fromOffset(760, 500), Position = UDim2.new(0.5, 0, 0.5, 10),
        AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1,
    }, gui)
    corner(shadow, 18)

    local root = new("Frame", {
        Name = "Root", Size = UDim2.fromOffset(760, 500),
        Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2,
    }, gui)
    corner(root, 16)
    stroke(root, C.line, 0.65, 1)
    grad(root, C.bgTop, C.bg, 90)
    UI._root = root

    local scale = new("UIScale", { Scale = 1 }, root)
    UI._scale = scale
    scale.Scale = 0.94
    TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    -- Header.
    local header = new("Frame", {
        Name = "Header", Size = UDim2.new(1, 0, 0, 64),
        BackgroundColor3 = C.bgTop, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 4,
    }, root)
    local headerLine = new("Frame", {
        BackgroundColor3 = accent, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -1), ZIndex = 5,
    }, header)
    local hl = grad(headerLine, t.accent, t.accent2, 0)
    tint(hl, "Color", "gradient")

    local logo = new("Frame", {
        BackgroundColor3 = accent, BorderSizePixel = 0,
        Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(16, 13), ZIndex = 5,
    }, header)
    corner(logo, 11)
    local lg = grad(logo, t.accent, t.accent2, 45)
    tint(lg, "Color", "gradient")
    new("TextLabel", {
        Text = "H", Font = Enum.Font.GothamBlack, TextSize = 20, TextColor3 = C.text,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6,
    }, logo)

    new("TextLabel", {
        Text = "HERO", Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(150, 20), Position = UDim2.fromOffset(64, 12), ZIndex = 5,
    }, header)
    local brandDot = new("TextLabel", {
        Text = "• 2K8", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = accent,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(80, 20), Position = UDim2.fromOffset(120, 12), ZIndex = 5,
    }, header)
    tint(brandDot, "TextColor3", "accent")
    new("TextLabel", {
        Text = "BLOX FRUITS SUITE  •  AUTOMATION REIMAGINED", Font = Enum.Font.Gotham, TextSize = 9,
        TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(330, 14), Position = UDim2.fromOffset(64, 33), ZIndex = 5,
    }, header)

    local function pill(text, x, w)
        local p = new("Frame", {
            BackgroundColor3 = C.card, BorderSizePixel = 0,
            Size = UDim2.fromOffset(w, 26), Position = UDim2.new(1, x, 0, 19), ZIndex = 5,
        }, header)
        corner(p, 13)
        stroke(p, C.line, 0.6, 1)
        local lbl = new("TextLabel", {
            Text = text, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim,
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6,
        }, p)
        return lbl
    end
    local fpsLbl = pill("60 FPS", -386, 62)
    local pingLbl = pill("-- MS", -318, 62)

    local profile = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0,
        Size = UDim2.fromOffset(164, 34), Position = UDim2.new(1, -244, 0, 15), ZIndex = 5,
    }, header)
    corner(profile, 10)
    stroke(profile, C.line, 0.65, 1)
    local avatar = new("ImageLabel", {
        BackgroundColor3 = C.cardTop, BackgroundTransparency = 0, BorderSizePixel = 0,
        Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(5, 5), ZIndex = 6,
        Image = "",
    }, profile)
    corner(avatar, 12)
    local avatarTxt = new("TextLabel", {
        Text = "H", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.text,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7,
    }, avatar)
    local nameLbl = new("TextLabel", {
        Text = LP and LP.DisplayName or "Hero", Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 0, 14), Position = UDim2.fromOffset(35, 4), ZIndex = 6,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, profile)
    local subLbl = new("TextLabel", {
        Text = "@" .. (LP and LP.Name or "player"), Font = Enum.Font.Gotham, TextSize = 9,
        TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 0, 12), Position = UDim2.fromOffset(35, 18), ZIndex = 6,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, profile)

    local function roundBtn(text, x, color)
        local b = new("TextButton", {
            Text = text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = color,
            BackgroundColor3 = C.card, BorderSizePixel = 0, AutoButtonColor = false,
            Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, x, 0, 19), ZIndex = 5,
        }, header)
        corner(b, 8)
        stroke(b, C.line, 0.6, 1)
        return b
    end
    local minBtn = roundBtn("-", -70, C.text)
    local closeBtn = roundBtn("X", -38, C.red)

    -- Sidebar.
    local side = new("Frame", {
        Name = "Side", Size = UDim2.new(0, 194, 1, -64), Position = UDim2.fromOffset(0, 64),
        BackgroundColor3 = C.side, BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 3,
    }, root)
    new("Frame", { BackgroundColor3 = C.line, BorderSizePixel = 0, Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0) }, side)

    local searchWrap = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0,
        Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 12), ZIndex = 4,
    }, side)
    corner(searchWrap, 9)
    stroke(searchWrap, C.line, 0.6, 1)
    local search = new("TextBox", {
        PlaceholderText = "Tìm tính năng...", Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), ZIndex = 5,
    }, searchWrap)
    local searchBar = new("Frame", {
        BackgroundColor3 = accent, BorderSizePixel = 0, Size = UDim2.new(0, 2, 0, 14),
        Position = UDim2.fromOffset(5, 10), ZIndex = 5,
    }, searchWrap)
    corner(searchBar, 1)
    tint(searchBar, "BackgroundColor3", "accent")

    local tabList = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        ScrollBarImageColor3 = C.line,
        Size = UDim2.new(1, 0, 1, -130), Position = UDim2.fromOffset(0, 56),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ZIndex = 3,
    }, side)
    local tabLayout = new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, tabList)
    new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }, tabList)
    UI._tabList = tabList
    UI._tabLayout = tabLayout

    local footer = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 74), Position = UDim2.new(0, 0, 1, -74), ZIndex = 4,
    }, side)
    new("Frame", { BackgroundColor3 = C.line, BorderSizePixel = 0, Size = UDim2.new(1, -24, 0, 1), Position = UDim2.fromOffset(12, 0) }, footer)
    new("TextLabel", {
        Text = "ACCENT", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(60, 12), Position = UDim2.fromOffset(14, 8),
    }, footer)
    themeNameLbl = new("TextLabel", {
        Text = UI._themeName, Font = Enum.Font.Gotham, TextSize = 9, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(80, 12), Position = UDim2.new(1, -94, 0, 8),
    }, footer)
    for i, th in ipairs(UI.THEMES) do
        local dot = new("TextButton", {
            Text = "", AutoButtonColor = false, BackgroundColor3 = th.accent, BorderSizePixel = 0,
            Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(14 + (i - 1) * 23, 26), ZIndex = 5,
        }, footer)
        corner(dot, 8)
        stroke(dot, th.name == UI._themeName and C.text or C.line, th.name == UI._themeName and 0 or 0.4, th.name == UI._themeName and 2 or 1)
        dot.MouseButton1Click:Connect(function() UI.setTheme(th.name) end)
        themeDots[th.name] = dot
    end
    new("TextLabel", {
        Text = "RightShift / tap H  •  toggle menu", Font = Enum.Font.Gotham, TextSize = 9, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -28, 0, 12), Position = UDim2.fromOffset(14, 48),
    }, footer)
    new("TextLabel", {
        Text = "v" .. (Core.VERSION or "2.0.0"), Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(50, 12), Position = UDim2.new(1, -64, 0, 48),
    }, footer)

    -- Content.
    local content = new("Frame", {
        Name = "Content", Size = UDim2.new(1, -194, 1, -64), Position = UDim2.fromOffset(194, 64),
        BackgroundTransparency = 1, ClipsDescendants = false, ZIndex = 3,
    }, root)
    UI._pages = content

    pageHeaderTitle = new("TextLabel", {
        Text = "Dashboard", Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(330, 24), Position = UDim2.fromOffset(20, 14), ZIndex = 4,
    }, content)
    pageHeaderDesc = new("TextLabel", {
        Text = "Your session at a glance", Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(400, 14), Position = UDim2.fromOffset(21, 37), ZIndex = 4,
    }, content)
    seaPill = new("TextLabel", {
        Text = "SEA 1", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = accent,
        BackgroundColor3 = C.card, Size = UDim2.fromOffset(64, 24),
        Position = UDim2.new(1, -84, 0, 20), ZIndex = 4,
    }, content)
    corner(seaPill, 12)
    stroke(seaPill, C.line, 0.6, 1)
    tint(seaPill, "TextColor3", "accent")
    local liveDot = new("Frame", {
        BackgroundColor3 = C.green, BorderSizePixel = 0, Size = UDim2.fromOffset(6, 6),
        Position = UDim2.fromOffset(9, 9), ZIndex = 5,
    }, seaPill)
    corner(liveDot, 3)

    local topFade = new("Frame", {
        BackgroundColor3 = C.bg, BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 52), ZIndex = 3,
    }, content)
    new("Frame", { BackgroundColor3 = C.line, BorderSizePixel = 0, Size = UDim2.new(1, -40, 0, 1), Position = UDim2.fromOffset(20, 0), BackgroundTransparency = 0.4 }, topFade)

    search:GetPropertyChangedSignal("Text"):Connect(function()
        UI._searchQ = search.Text:lower()
        UI.refreshTabs()
    end)

    -- Drag.
    local dragging, ds, sp = false, nil, nil
    Core.track(header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, ds, sp = true, i.Position, root.Position
        end
    end))
    Core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - ds
            local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
            local x = math.clamp(sp.X.Offset + d.X, -root.AbsoluteSize.X + 80, vp.X - 80)
            local y = math.clamp(sp.Y.Offset + d.Y, 0, vp.Y - 40)
            root.Position = UDim2.new(sp.X.Scale, x, sp.Y.Scale, y)
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))

    -- Floating menu button. Its own ScreenGui keeps it visible while the window is hidden.
    -- Tap to toggle the menu, drag it anywhere on screen.
    fabGui = new("ScreenGui", {
        Name = "Hero2k8_Floating", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1001,
    }, host)
    UI._fabGui = fabGui

    local fabHolder = new("Frame", {
        Name = "FabHolder", BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.fromOffset(72, 72), Position = UDim2.new(1, -52, 1, -132),
        AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1,
    }, fabGui)
    local fabGlow = new("Frame", {
        BackgroundColor3 = accent, BackgroundTransparency = 0.8, BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1), ZIndex = 1,
    }, fabHolder)
    corner(fabGlow, 36)
    tint(fabGlow, "BackgroundColor3", "accent")

    local fab = new("TextButton", {
        Name = "HeroButton", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
        Size = UDim2.fromOffset(56, 56), Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = accent, ZIndex = 2,
    }, fabHolder)
    corner(fab, 18)
    local fabGrad = grad(fab, t.accent, t.accent2, 45)
    tint(fabGrad, "Color", "gradient")
    stroke(fab, C.text, 0.6, 1.5)
    new("Frame", {
        BackgroundColor3 = C.text, BackgroundTransparency = 0.87, BorderSizePixel = 0,
        Size = UDim2.new(1, -12, 0, 20), Position = UDim2.fromOffset(6, 6), ZIndex = 3,
    }, fab)
    local fabLabel = new("TextLabel", {
        Text = "H", Font = Enum.Font.GothamBlack, TextSize = 23, TextColor3 = C.text,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4,
    }, fab)
    local fabDot = new("Frame", {
        BackgroundColor3 = C.green, BorderSizePixel = 0, Size = UDim2.fromOffset(11, 11),
        Position = UDim2.new(1, -6, 0, 6), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5,
    }, fab)
    corner(fabDot, 6)
    stroke(fabDot, C.bg, 0.15, 1.5)

    local function setMenuOpen(v)
        v = v and true or false
        gui.Enabled = v
        fabLabel.Text = v and "×" or "H"
        fabDot.BackgroundColor3 = v and C.amber or C.green
        TweenService:Create(fab, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(v and 52 or 56, v and 52 or 56),
        }):Play()
    end
    UI.setMenuOpen = setMenuOpen
    function UI.setFabVisible(v)
        if UI._fabGui then UI._fabGui.Enabled = v and true or false end
    end

    local fabDragging, fabMoved, fabStart, fabStartPos = false, false, nil, nil
    Core.track(fab.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            fabDragging, fabMoved = true, false
            fabStart, fabStartPos = i.Position, fabHolder.Position
        end
    end))
    Core.track(UIS.InputChanged:Connect(function(i)
        if fabDragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - fabStart
            if not fabMoved and d.Magnitude > 8 then fabMoved = true end
            if fabMoved then
                local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
                local bx = fabStartPos.X.Scale * vp.X + fabStartPos.X.Offset
                local by = fabStartPos.Y.Scale * vp.Y + fabStartPos.Y.Offset
                fabHolder.Position = UDim2.fromOffset(
                    math.clamp(bx + d.X, 36, vp.X - 36),
                    math.clamp(by + d.Y, 36, vp.Y - 36)
                )
            end
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if fabDragging and not fabMoved then setMenuOpen(not gui.Enabled) end
            fabDragging = false
        end
    end))

    if fab.MouseEnter then
        Core.track(fab.MouseEnter:Connect(function()
            TweenService:Create(fab, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(60, 60),
            }):Play()
        end))
    end
    if fab.MouseLeave then
        Core.track(fab.MouseLeave:Connect(function()
            local base = gui.Enabled and 52 or 56
            TweenService:Create(fab, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(base, base),
            }):Play()
        end))
    end

    local minimized = false
    Core.track(minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        if minimized then
            side.Visible, content.Visible = false, false
            TweenService:Create(root, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(760, 64) }):Play()
            shadow.Visible = false
            minBtn.Text = "+"
        else
            side.Visible, content.Visible = true, true
            shadow.Visible = true
            TweenService:Create(root, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(760, 500) }):Play()
            minBtn.Text = "-"
        end
    end))
    Core.track(closeBtn.MouseButton1Click:Connect(function() Core.unload() end))
    Core.track(UIS.InputBegan:Connect(function(i, gpe)
        if not gpe and i.KeyCode == TOGGLE_KEY then setMenuOpen(not gui.Enabled) end
    end))

    -- Live header / responsive scale.
    local frames, elapsed, lastVp = 0, 0, nil
    Core.track(RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed >= 0.5 then
            pcall(function()
                local fps = math.clamp(math.floor(frames / elapsed + 0.5), 1, 999)
                fpsLbl.Text = fps .. " FPS"
                fpsLbl.TextColor3 = fps >= 50 and C.green or (fps >= 30 and C.amber or C.red)
            end)
            pcall(function()
                local ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
                pingLbl.Text = string.format("%d MS", math.floor(ping))
                pingLbl.TextColor3 = ping < 80 and C.green or (ping < 160 and C.amber or C.red)
            end)
            pcall(function()
                local lv = LP and LP.Data and LP.Data.Level and LP.Data.Level.Value
                subLbl.Text = "@" .. (LP and LP.Name or "player") .. (lv and ("  •  Lv " .. tostring(lv)) or "")
            end)
            local cam = workspace.CurrentCamera
            local vp = cam and cam.ViewportSize
            if vp and vp ~= lastVp then
                lastVp = vp
                local s = math.clamp(math.min(vp.X / 860, vp.Y / 590), 0.58, 1.05)
                TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = s }):Play()
            end
            frames, elapsed = 0, 0
        end
    end))

    -- Avatar async.
    if LP then
        if task and task.spawn then
            task.spawn(function()
                pcall(function()
                    local content, ready = Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
                    if content then avatar.Image = content; avatarTxt.Text = "" end
                end)
            end)
        end
    end

    -- Slow ambient movement.
    Core.spawn(function()
        while gui.Parent do
            local ti = TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
            TweenService:Create(orb1, ti, { Position = UDim2.fromScale(0.30, 0.26) }):Play()
            TweenService:Create(orb2, ti, { Position = UDim2.fromScale(0.72, 0.74) }):Play()
            task.wait(7)
        end
    end)

    Core.info("Hero UI built — toggle:", TOGGLE_KEY.Name)
    return UI
end

function UI.addTab(name, desc, sea, icon, displayName)
    local row = new("TextButton", {
        Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.side,
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 40),
        Visible = seaMatches(sea, UI._currentSea), ZIndex = 3,
    }, UI._tabList)
    corner(row, 9)

    local bar = new("Frame", {
        Name = "Bar", BackgroundColor3 = theme().accent, BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 0, 18), Position = UDim2.fromOffset(0, 11),
        BackgroundTransparency = 1, ZIndex = 5,
    }, row)
    corner(bar, 2)
    tint(bar, "BackgroundColor3", "accent")

    local iconBox = new("Frame", {
        Name = "IconBox", BackgroundColor3 = C.card, BorderSizePixel = 0,
        Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(11, 7), ZIndex = 4,
    }, row)
    corner(iconBox, 7)
    local ig = grad(iconBox, theme().accent, theme().accent2, 45)
    ig.Enabled = false
    tint(ig, "Color", "gradient")
    local iconLbl = new("TextLabel", {
        Name = "Icon", Text = icon or "•", Font = Enum.Font.GothamBold, TextSize = 9,
        TextColor3 = theme().accent, BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1), ZIndex = 5,
    }, iconBox)
    tint(iconLbl, "TextColor3", "accent")

    local nameLbl = new("TextLabel", {
        Name = "Name", Text = displayName or name, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -50, 1, 0), Position = UDim2.fromOffset(46, 0), ZIndex = 5,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local page = new("ScrollingFrame", {
        Name = name, Visible = false, BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, -52), Position = UDim2.fromOffset(0, 52),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.line, ZIndex = 3,
        ClipsDescendants = true,
    }, UI._pages)
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 18),
        PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18),
    }, page)

    row.MouseButton1Click:Connect(function() UI.select(name) end)
    row.MouseEnter:Connect(function()
        if UI._current ~= name then
            TweenService:Create(row, TweenInfo.new(0.14), { BackgroundTransparency = 0.55, BackgroundColor3 = C.hover }):Play()
        end
    end)
    row.MouseLeave:Connect(function()
        if UI._current ~= name then
            TweenService:Create(row, TweenInfo.new(0.14), { BackgroundTransparency = 1 }):Play()
        end
    end)

    UI.tabs[name] = { button = row, page = page, sea = sea, desc = desc or "", title = displayName or name, icon = iconLbl, iconBox = iconBox, iconGrad = ig, bar = bar, nameLbl = nameLbl }
    UI._tabOrder[#UI._tabOrder + 1] = name
    if not UI._current then UI.select(name) end
    return page
end

function UI.page(name) local t = UI.tabs[name]; return t and t.page end

function UI.refreshTabs()
    local firstVisible
    for _, name in ipairs(UI._tabOrder) do
        local t = UI.tabs[name]
        if t then
            local seaOk = seaMatches(t.sea, UI._currentSea)
            local hay = (name .. " " .. (t.title or "") .. " " .. (t.desc or "")):lower()
            local sOk = UI._searchQ == "" or hay:find(UI._searchQ, 1, true) ~= nil
            t.button.Visible = seaOk and sOk
            if seaOk and sOk and not firstVisible then firstVisible = name end
        end
    end
    local cur = UI.tabs[UI._current]
    if firstVisible and (not cur or not cur.button.Visible) then
        UI.select(firstVisible)
    elseif not firstVisible then
        for _, t in pairs(UI.tabs) do t.page.Visible = false end
        UI._current = nil
        if pageHeaderTitle then pageHeaderTitle.Text = "Không tìm thấy" end
        if pageHeaderDesc then pageHeaderDesc.Text = "Thử từ khóa khác." end
    end
end

function UI.onSea(fn)
    UI._seaHooks[#UI._seaHooks + 1] = fn
    pcall(fn, UI._currentSea)
end

function UI.setSea(sea)
    if not sea then return end
    if seaPill then seaPill.Text = "  SEA " .. tostring(sea):gsub("Sea", "") end
    if sea == UI._currentSea then return end
    UI._currentSea = sea
    UI.refreshTabs()
    for _, fn in ipairs(UI._seaHooks) do pcall(fn, sea) end
end

function UI.select(name)
    if not name or not UI.tabs[name] then return end
    for n, t in pairs(UI.tabs) do
        local on = (n == name)
        t.page.Visible = on
        if on then
            t.button.BackgroundColor3 = C.card
            t.button.BackgroundTransparency = 0
            t.bar.BackgroundTransparency = 0
            t.nameLbl.TextColor3 = C.text
            t.iconGrad.Enabled = true
            t.iconBox.BackgroundColor3 = C.card
            t.icon.TextColor3 = C.text
        else
            t.button.BackgroundTransparency = 1
            t.bar.BackgroundTransparency = 1
            t.nameLbl.TextColor3 = C.dim
            t.iconGrad.Enabled = false
            t.iconBox.BackgroundColor3 = C.card
            t.icon.TextColor3 = theme().accent
        end
    end
    UI._current = name
    local t = UI.tabs[name]
    if pageHeaderTitle then pageHeaderTitle.Text = t.title or name end
    if pageHeaderDesc then pageHeaderDesc.Text = t.desc or "" end
end

function UI.get(pageName, title)
    local c = UI._controls[pageName .. "/" .. title]
    if c then return c.get() end
end
function UI.set(pageName, title, value)
    local c = UI._controls[pageName .. "/" .. title]
    if c then
        -- Do not fire the control callback when the value is already correct.
        -- Without this, farm <-> UI sync recursed and spammed setFarm(false),
        -- which also cancelled an active manual teleport guard.
        if type(value) == "boolean" and c.get() == value then return true end
        c.set(value)
        return true
    end
    return false
end

local function rowBase(page, h, title, desc)
    local f = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, h or 54), ZIndex = 3,
    }, page)
    corner(f, 10)
    stroke(f, C.line, 0.6, 1)
    local bg = grad(f, C.cardTop, C.card, 90)
    new("TextLabel", {
        Name = "Title", Text = title or "", Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -170, 0, 17), Position = UDim2.fromOffset(14, desc and 9 or 18), ZIndex = 4,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, f)
    if desc then
        new("TextLabel", {
            Name = "Desc", Text = desc, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Size = UDim2.new(1, -170, 0, 14), Position = UDim2.fromOffset(14, 27), ZIndex = 4,
        }, f)
    end
    f.MouseEnter:Connect(function()
        TweenService:Create(f, TweenInfo.new(0.14), { BackgroundColor3 = C.hover }):Play()
    end)
    f.MouseLeave:Connect(function()
        TweenService:Create(f, TweenInfo.new(0.14), { BackgroundColor3 = C.card }):Play()
    end)
    return f
end

function UI.section(page, title)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), ZIndex = 3 }, page)
    new("Frame", {
        BackgroundColor3 = theme().accent, BorderSizePixel = 0,
        Size = UDim2.fromOffset(3, 10), Position = UDim2.fromOffset(2, 12), ZIndex = 4,
    }, f)
    corner(f:FindFirstChildWhichIsA("Frame"), 2)
    tint(f:FindFirstChildWhichIsA("Frame"), "BackgroundColor3", "accent")
    new("TextLabel", {
        Text = title, Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(13, 0), ZIndex = 4,
    }, f)
    return f
end

function UI.button(page, title, desc, cb)
    local f = rowBase(page, 54, title, desc)
    local arrow = new("Frame", {
        BackgroundColor3 = C.cardTop, BorderSizePixel = 0,
        Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -42, 0.5, -14), ZIndex = 4,
    }, f)
    corner(arrow, 8)
    local arrowLbl = new("TextLabel", {
        Text = ">", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C.dim,
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5,
    }, arrow)
    local hit = new("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 6,
    }, f)
    hit.MouseEnter:Connect(function()
        TweenService:Create(arrow, TweenInfo.new(0.14), { BackgroundColor3 = theme().accent }):Play()
        arrowLbl.TextColor3 = C.text
    end)
    hit.MouseLeave:Connect(function()
        TweenService:Create(arrow, TweenInfo.new(0.14), { BackgroundColor3 = C.cardTop }):Play()
        arrowLbl.TextColor3 = C.dim
    end)
    hit.MouseButton1Click:Connect(function()
        if cb then cb() end
    end)
    return hit
end

function UI.toggle(page, title, desc, default, cb)
    local f = rowBase(page, 56, title, desc)
    local state = default and true or false
    local api = {}
    local stateLbl = new("TextLabel", {
        Text = state and "ON" or "OFF", Font = Enum.Font.GothamBold, TextSize = 9,
        TextColor3 = state and theme().accent or C.dim, TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1, Size = UDim2.fromOffset(30, 20),
        Position = UDim2.new(1, -118, 0.5, -10), ZIndex = 4,
    }, f)
    local knob = new("Frame", {
        BackgroundColor3 = state and theme().accent or C.track, BorderSizePixel = 0,
        Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -66, 0.5, -12), ZIndex = 4,
    }, f)
    corner(knob, 12)
    local kStroke = stroke(knob, state and theme().accent2 or C.line, state and 0.4 or 0.7, 1)
    local dot = new("Frame", {
        BackgroundColor3 = state and C.text or C.dim, BorderSizePixel = 0,
        Size = UDim2.fromOffset(18, 18),
        Position = state and UDim2.new(1, -21, 0, 3) or UDim2.fromOffset(3, 3), ZIndex = 5,
    }, knob)
    corner(dot, 9)

    local function paint()
        local t = theme()
        TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = state and t.accent or C.track,
        }):Play()
        TweenService:Create(dot, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = state and UDim2.new(1, -21, 0, 3) or UDim2.fromOffset(3, 3),
            BackgroundColor3 = state and C.text or C.dim,
        }):Play()
        kStroke.Color = state and t.accent2 or C.line
        kStroke.Transparency = state and 0.4 or 0.7
        stateLbl.Text = state and "ON" or "OFF"
        stateLbl.TextColor3 = state and t.accent or C.dim
    end
    UI._repaints[#UI._repaints + 1] = paint
    function api.Set(v)
        state = v and true or false
        paint()
        if cb then cb(state) end
    end
    function api.Get() return state end
    local hit = new("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, -74, 1, 0), ZIndex = 6,
    }, f)
    hit.MouseButton1Click:Connect(function() api.Set(not state) end)
    local knobHit = new("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 6,
    }, knob)
    knobHit.MouseButton1Click:Connect(function() api.Set(not state) end)
    if state then paint() end
    UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    if state and cb then cb(true) end
    return api
end

function UI.slider(page, title, desc, min, max, default, cb)
    local f = rowBase(page, 66, title, desc)
    local value = math.clamp(default or min, min, max)
    local val = new("TextLabel", {
        Text = tostring(math.floor(value + 0.5)), Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = theme().accent, TextXAlignment = Enum.TextXAlignment.Center,
        BackgroundColor3 = C.cardTop, Size = UDim2.fromOffset(48, 22),
        Position = UDim2.new(1, -62, 0, 9), ZIndex = 4,
    }, f)
    corner(val, 7)
    tint(val, "TextColor3", "accent")
    local track = new("Frame", {
        BackgroundColor3 = C.track, BorderSizePixel = 0,
        Size = UDim2.new(1, -30, 0, 6), Position = UDim2.new(0, 15, 1, -17), ZIndex = 4,
    }, f)
    corner(track, 3)
    local fill = new("Frame", { BackgroundColor3 = theme().accent, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0), ZIndex = 5 }, track)
    corner(fill, 3)
    local fg = grad(fill, theme().accent, theme().accent2, 0)
    tint(fg, "Color", "gradient")
    local thumb = new("Frame", {
        BackgroundColor3 = C.text, BorderSizePixel = 0,
        Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0), ZIndex = 6,
    }, track)
    corner(thumb, 7)
    stroke(thumb, C.black, 0.5, 1)
    local api = {}
    local function paint()
        local a = (max > min) and (value - min) / (max - min) or 0
        fill.Size = UDim2.new(a, 0, 1, 0)
        thumb.Position = UDim2.new(a, 0, 0.5, 0)
        val.Text = tostring(value)
    end
    function api.Set(v)
        value = math.clamp(math.floor((tonumber(v) or min) + 0.5), min, max)
        paint()
        if cb then cb(value) end
    end
    function api.Get() return value end
    local dragging = false
    local function setFromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        api.Set(min + a * (max - min))
    end
    local hit = new("TextButton", {
        Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 20, 0, 24),
        Position = UDim2.new(0, -10, 1, -29), ZIndex = 7,
    }, f)
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; setFromX(i.Position.X)
        end
    end)
    UI._core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFromX(i.Position.X) end
    end))
    UI._core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))
    api.Set(value)
    UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    return api
end

function UI.dropdown(page, title, desc, options, cb)
    options = options or { "-" }
    local ROW, ITEM = 56, 28
    local listH = math.min(#options, 6) * ITEM
    local f = rowBase(page, ROW, title, desc)
    f.ClipsDescendants = false
    local current = options[1]
    local btn = new("TextButton", {
        Text = tostring(current) .. "  v", Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundColor3 = C.cardTop, BorderSizePixel = 0,
        AutoButtonColor = false, Size = UDim2.fromOffset(160, 28), Position = UDim2.new(1, -174, 0.5, -14), ZIndex = 6,
    }, f)
    corner(btn, 8)
    stroke(btn, C.line, 0.6, 1)
    local list = new("ScrollingFrame", {
        Visible = false, BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 8,
        Size = UDim2.new(1, -28, 0, listH + 8), Position = UDim2.new(0, 14, 0, ROW - 2),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.line,
    }, f)
    corner(list, 8)
    stroke(list, C.line, 0.5, 1)
    new("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, list)
    local api = { Get = function() return current end, frame = f }
    local optionRows = {}
    local function setOpen(v)
        list.Visible = v
        local targetH = v and (ROW + listH + 8) or ROW
        TweenService:Create(f, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, targetH) }):Play()
        if v then
            if UI._openDropdown and UI._openDropdown ~= setOpen then pcall(UI._openDropdown, false) end
            UI._openDropdown = setOpen
        elseif UI._openDropdown == setOpen then
            UI._openDropdown = nil
        end
    end
    local function repaint()
        for o, r in pairs(optionRows) do
            local on = (o == current)
            r.BackgroundColor3 = on and C.hover or C.card
            r.TextColor3 = on and theme().accent or C.text
        end
    end
    function api.Set(opt)
        current = opt
        btn.Text = tostring(opt) .. "  v"
        repaint()
        if cb then cb(opt) end
    end
    UI._repaints[#UI._repaints + 1] = repaint
    for _, opt in ipairs(options) do
        local o = new("TextButton", {
            Text = "  " .. tostring(opt), Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.text,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = C.card, BorderSizePixel = 0,
            AutoButtonColor = false, Size = UDim2.new(1, 0, 0, ITEM - 2), ZIndex = 9,
        }, list)
        corner(o, 6)
        optionRows[opt] = o
        o.MouseEnter:Connect(function() if current ~= opt then o.BackgroundColor3 = C.hover end end)
        o.MouseLeave:Connect(function() if current ~= opt then o.BackgroundColor3 = C.card end end)
        o.MouseButton1Click:Connect(function() api.Set(opt); setOpen(false) end)
    end
    btn.MouseButton1Click:Connect(function() setOpen(not list.Visible) end)
    UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    return api
end

function UI.stat(page, label)
    local f = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 40), ZIndex = 3,
    }, page)
    corner(f, 9)
    stroke(f, C.line, 0.65, 1)
    local dot = new("Frame", {
        BackgroundColor3 = theme().accent, BorderSizePixel = 0, Size = UDim2.fromOffset(5, 5),
        Position = UDim2.fromOffset(12, 18), ZIndex = 4,
    }, f)
    corner(dot, 3)
    tint(dot, "BackgroundColor3", "accent")
    new("TextLabel", {
        Text = label, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.45, -24, 1, 0), Position = UDim2.fromOffset(24, 0), ZIndex = 4,
    }, f)
    local v = new("TextLabel", {
        Text = "", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(0.55, -14, 1, 0), Position = UDim2.new(0.45, 0, 0, 0), ZIndex = 4,
    }, f)
    return v
end

function UI.statGrid(page, items)
    local out = {}
    for i = 1, #items, 2 do
        local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), ZIndex = 3 }, page)
        for j = 0, 1 do
            local item = items[i + j]
            if item then
                local cell = new("Frame", {
                    BackgroundColor3 = C.card, BorderSizePixel = 0,
                    Size = UDim2.new(0.5, j == 0 and -4 or -4, 1, 0),
                    Position = UDim2.new(j == 0 and 0 or 0.5, j == 0 and 0 or 4, 0, 0), ZIndex = 3,
                }, row)
                corner(cell, 10)
                stroke(cell, C.line, 0.65, 1)
                local bar = new("Frame", {
                    BackgroundColor3 = theme().accent, BorderSizePixel = 0,
                    Size = UDim2.new(0, 3, 0, 22), Position = UDim2.fromOffset(0, 12), ZIndex = 4,
                }, cell)
                corner(bar, 2)
                tint(bar, "BackgroundColor3", "accent")
                new("TextLabel", {
                    Text = (item.icon and (item.icon .. "  ") or "") .. item.label,
                    Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim,
                    TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
                    Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(14, 11), ZIndex = 4,
                }, cell)
                local val = new("TextLabel", {
                    Text = tostring(item.value or "-"), Font = Enum.Font.GothamBlack, TextSize = 18,
                    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(14, 29), ZIndex = 4,
                }, cell)
                out[item.key or item.label] = val
            end
        end
    end
    return out
end

function UI.hero(page, title, subtitle)
    local f = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 90), ZIndex = 3,
    }, page)
    corner(f, 12)
    stroke(f, C.line, 0.55, 1)
    local g = grad(f, C.cardTop, C.card, 100)
    local shine = new("Frame", {
        BackgroundColor3 = theme().accent, BackgroundTransparency = 0.86, BorderSizePixel = 0,
        Size = UDim2.fromOffset(200, 200), Position = UDim2.new(1, -100, 0, -60), ZIndex = 3,
    }, f)
    corner(shine, 100)
    tint(shine, "BackgroundColor3", "accent")
    local badge = new("TextLabel", {
        Text = "HERO • 2K8", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = C.text,
        BackgroundColor3 = theme().accent, Size = UDim2.fromOffset(76, 18),
        Position = UDim2.fromOffset(14, 12), ZIndex = 5,
    }, f)
    corner(badge, 9)
    tint(badge, "BackgroundColor3", "accent")
    new("TextLabel", {
        Text = title, Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(14, 36), ZIndex = 5,
    }, f)
    new("TextLabel", {
        Text = subtitle, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 0, 16), Position = UDim2.fromOffset(14, 62), ZIndex = 5,
    }, f)
    return f
end

function UI.textbox(page, placeholder, cb)
    local f = new("Frame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 48), ZIndex = 3,
    }, page)
    corner(f, 10)
    stroke(f, C.line, 0.6, 1)
    local box = new("TextBox", {
        PlaceholderText = placeholder or "", Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.cardTop, BorderSizePixel = 0, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -24, 0, 32), Position = UDim2.new(0, 12, 0.5, -16), ZIndex = 4,
    }, f)
    corner(box, 8)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10) }, box)
    box.FocusLost:Connect(function(enter) if cb then cb(box.Text, enter) end end)
    return box
end

function UI.output(page, height)
    local f = new("Frame", {
        Size = UDim2.new(1, 0, 0, height or 230), BackgroundColor3 = Color3.fromRGB(7, 8, 12),
        BorderSizePixel = 0, ZIndex = 3,
    }, page)
    corner(f, 10)
    stroke(f, C.line, 0.55, 1)
    local top = new("Frame", { BackgroundColor3 = C.card, Size = UDim2.new(1, 0, 0, 24), ZIndex = 4 }, f)
    corner(top, 10)
    new("Frame", { BackgroundColor3 = theme().accent, Size = UDim2.fromOffset(3, 12), Position = UDim2.fromOffset(10, 6), ZIndex = 5 }, top)
    tint(top:FindFirstChildWhichIsA("Frame"), "BackgroundColor3", "accent")
    new("TextLabel", {
        Text = "CONSOLE", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(90, 24), Position = UDim2.fromOffset(19, 0), ZIndex = 5,
    }, top)
    return new("TextLabel", {
        Text = "", Font = Enum.Font.Code, TextSize = 10, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 1, -34), Position = UDim2.fromOffset(10, 30), ZIndex = 4,
    }, f)
end

function UI.stop()
    if UI.gui then pcall(function() UI.gui:Destroy() end) end
    if UI._fabGui then pcall(function() UI._fabGui:Destroy() end) end
    UI.gui, UI._fabGui = nil, nil
    UI.tabs, UI._tabOrder, UI._current, UI._controls, UI._tints, UI._repaints = {}, {}, nil, {}, {}, {}
end

return UI
end)()

genv.__HERO_TELEPORT = (function()
-- Teleport: CFrame fly (no TweenService), including long-distance trips,
-- island/boss lists per sea, waypoints, auto sea travel.
-- The fly never skims the water: it arcs high above the sea and the farm
-- is switched off first so it cannot drag the player back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local M = {}
M._tween = nil
M.config = { speed = 220 }
M.waypoints = {}
M.WP_FILE = "Hero2k8_waypoints.json"

local function saveWaypoints()
    if not writefile then return end
    local data = {}
    for i, w in ipairs(M.waypoints) do
        data[i] = { name = w.name, x = w.pos.X, y = w.pos.Y, z = w.pos.Z }
    end
    pcall(function() writefile(M.WP_FILE, HttpService:JSONEncode(data)) end)
end

function M.loadWaypoints()
    M.waypoints = {}
    if not (isfile and readfile) then return end
    if not (pcall(isfile, M.WP_FILE) and isfile(M.WP_FILE)) then return end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(M.WP_FILE)) end)
    if ok and type(data) == "table" then
        for _, w in ipairs(data) do
            local pos = w.x and Vector3.new(w.x, w.y, w.z)
            if pos then M.waypoints[#M.waypoints + 1] = { name = tostring(w.name or "Waypoint"), pos = pos } end
        end
    end
end

M.islands = {
    { name = "Middle Town",        pos = Vector3.new(-688, 15, 1585) },
    { name = "Pirate Starter",     pos = Vector3.new(889, 17, 1434) },
    { name = "Marine Starter",     pos = Vector3.new(-2728, 25, 2056) },
    { name = "Jungle",             pos = Vector3.new(-1614, 37, 146) },
    { name = "Buggy Island",       pos = Vector3.new(-1173, 45, 3837) },
    { name = "Desert Island",      pos = Vector3.new(999.9, 7.6, 4490.3) },
    { name = "Snow Island",        pos = Vector3.new(1298, 87, -1344) },
    { name = "Marineford",         pos = Vector3.new(-4810, 21, 4359) },
    { name = "Sky Islands",        pos = Vector3.new(-4814, 718, -2551) },
    { name = "Sky Island 2",       pos = Vector3.new(-4652, 873, -1754) },
    { name = "Mob Island (Saber)", pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Impel Down",         pos = Vector3.new(4870, 6, 736) },
    { name = "Colosseum",          pos = Vector3.new(-1535, 7, -3014) },
    { name = "Volcano",            pos = Vector3.new(-5290, 9, 8349) },
    { name = "Underwater Island",  pos = Vector3.new(61164, 5, 1820) },
    { name = "Upper Sky Islands",  pos = Vector3.new(-7895, 5547, -380) },
    { name = "Fountain City",      pos = Vector3.new(5430.4, 78.0, 3953.6) },
}
M.islands2 = {
    { name = "Kingdom of Rose",  pos = Vector3.new(-195.1, 155.3, 279.9) },
    { name = "Café",             pos = Vector3.new(-382, 73, 290) },
    { name = "Mansion",          pos = Vector3.new(-317, 331, 597) },
    { name = "Colosseum",        pos = Vector3.new(-1836.4, 72.8, 1360.2) },
    { name = "Swan's Room",      pos = Vector3.new(2285, 15, 905) },
    { name = "Factory",          pos = Vector3.new(431.0, 238.4, -433.2) },
    { name = "Green Zone",       pos = Vector3.new(-2258, 73, -2696) },
    { name = "Dark Arena",       pos = Vector3.new(3494, 13, -3259) },
    { name = "Graveyard Island", pos = Vector3.new(-5552, 194, -776) },
    { name = "Snow Mountain",    pos = Vector3.new(752, 408, -5277) },
    { name = "Hot and Cold",     pos = Vector3.new(-5897, 18, -5096) },
    { name = "Cursed Ship",      pos = Vector3.new(919, 125, 32869) },
    { name = "Ice Castle",       pos = Vector3.new(5505, 40, -6178) },
    { name = "Forgotten Island", pos = Vector3.new(-3050, 240, -10178) },
    { name = "Usopp Island",     pos = Vector3.new(4816, 8, 2863) },
}
M.bosses2 = {
    { name = "Diamond", pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", pos = Vector3.new(-26952.3, 21.5, 329.4) },
}
M.islands3 = {
    { name = "Port Town",              pos = Vector3.new(-334, 7, 5300) },
    { name = "Dragon Dojo",            pos = Vector3.new(5704.4, 1168.1, 937.0) },
    { name = "Castle on the Sea",      pos = Vector3.new(-5073, 315, -3153) },
    { name = "Floating Turtle",        pos = Vector3.new(-12528, 332, -8658) },
    { name = "Friendly Arena",         pos = Vector3.new(5012.8, 72.8, -1570.6) },
    { name = "Great Tree",             pos = Vector3.new(2681, 1682, -7190) },
    { name = "Haunted Castle",         pos = Vector3.new(-9517, 142, 5528) },
    { name = "Hydra Island",           pos = Vector3.new(5756, 610, -282) },
    { name = "Beautiful Pirate Domain",pos = Vector3.new(5366.6, 71.2, -225.9) },
    { name = "Mansion",                pos = Vector3.new(-12471, 374, -7551) },
    { name = "North Pole",             pos = Vector3.new(-1141.1, 57.8, -14480.7) },
    { name = "Sea of Treats",          pos = Vector3.new(-1505.3, 57.8, -10724.1) },
    { name = "Secret Temple",          pos = Vector3.new(5226.2, 63.5, 858.8) },
    { name = "Tiki Outpost",           pos = Vector3.new(-16224, 9, 439) },
    { name = "Heavenly Dimension",     pos = Vector3.new(-22709.6, 5259.0, 3886.6) },
    { name = "Hell Dimension",         pos = Vector3.new(-22737.6, 5120.0, 2234.6) },
}
M.bosses3 = {
    { name = "Kilo Admiral", pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
}
M.bosses = {
    { name = "Chef", pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", pos = Vector3.new(1212.4, 20.4, -1429.6) },
}

function M.hrp() local ch = LP and LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end
function M.cancel()
    M._gen = (M._gen or 0) + 1
    if M._flyConn then
        pcall(function() M._flyConn:Disconnect() end)
        M._flyConn = nil
    end
    M._flying = false
    M._manualFly = false
    M._manualUntil = nil
    M._destination = nil
    local h = M.hrp()
    if h then
        pcall(function() h.AssemblyLinearVelocity = Vector3.zero end)
        pcall(function() h.AssemblyAngularVelocity = Vector3.zero end)
    end
end
function M.clearManual()
    M._manualFly = false
    M._manualUntil = nil
end

local function finite(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function warnT(...)
    local now = os.clock()
    if M._warnAt and now - M._warnAt < 3 then return end
    M._warnAt = now
    if M._core then M._core.warn(...) end
end

-- Accepts a Vector3 (or CFrame / BasePart) and returns a safe Vector3, or nil.
local function toVector3(pos)
    if pos == nil then return nil end
    -- CFrame / BasePart: prefer the Position property.
    local pok, p = pcall(function() return pos.Position end)
    if pok and p ~= nil and p ~= pos and finite(p.X) and finite(p.Y) and finite(p.Z) then
        return Vector3.new(p.X, p.Y, p.Z)
    end
    -- Plain Vector3 (also works if an executor exposes it as a table).
    local ok, x, y, z = pcall(function() return pos.X, pos.Y, pos.Z end)
    if ok and finite(x) and finite(y) and finite(z) then
        return Vector3.new(x, y, z)
    end
    return nil
end

-- Snap the whole character (not just the root) and kill the velocity so the
-- Humanoid does not slide/fall back into the sea after the teleport.
local function setCFrame(hrp, dest)
    if not hrp then return false end
    local ch = LP.Character
    local ok = pcall(function()
        if ch and ch.PivotTo then
            ch:PivotTo(CFrame.new(dest.X, dest.Y, dest.Z))
        else
            hrp.CFrame = CFrame.new(dest.X, dest.Y, dest.Z)
        end
    end)
    if not ok then
        pcall(function() hrp.CFrame = CFrame.new(dest.X, dest.Y, dest.Z) end)
    end
    pcall(function() hrp.AssemblyLinearVelocity = Vector3.zero end)
    pcall(function() hrp.AssemblyAngularVelocity = Vector3.zero end)
    pcall(function() hrp.Velocity = Vector3.zero end)
    return true
end

-- Some island Y values in old scripts are below the island (negative Y), which
-- made the character land in the sea. Raycast down to the real ground instead.
-- A ray over open water hits Terrain water first; that is rejected and nearby
-- dry land is searched, so a stale X/Z never drops the player underwater.
function M.groundSnap(dest)
    if not dest then return dest end
    local ok, result = pcall(function()
        if not (workspace and workspace.Raycast and RaycastParams) then return dest end
        local params = RaycastParams.new()
        if Enum and Enum.RaycastFilterType then
            pcall(function() params.FilterType = Enum.RaycastFilterType.Exclude end)
        end
        local ch = LP.Character
        if ch then pcall(function() params.FilterDescendantsInstances = { ch } end) end

        local function cast(x, z)
            local hit = workspace:Raycast(Vector3.new(x, 9000, z), Vector3.new(0, -18000, 0), params)
            if not (hit and hit.Position and finite(hit.Position.Y)) then return nil end
            local wet = false
            if Enum and Enum.Material and Enum.Material.Water then
                pcall(function() wet = hit.Material == Enum.Material.Water end)
            end
            if wet then return nil end
            return hit
        end

        local hit = cast(dest.X, dest.Z)
        if hit then return Vector3.new(dest.X, hit.Position.Y + 6, dest.Z) end

        -- Center is water/void. Spiral outward for dry ground. Far-out Sea 1
        -- underwater island is allowed to sit below sea level.
        local deepSea = dest.X > 50000
        for _, r in ipairs({ 80, 160, 260, 400, 600 }) do
            for i = 0, 7 do
                local a = i * math.pi / 4
                local h = cast(dest.X + math.cos(a) * r, dest.Z + math.sin(a) * r)
                if h and (deepSea or h.Position.Y > 0) then
                    return Vector3.new(h.Position.X, h.Position.Y + 6, h.Position.Z)
                end
            end
        end
        return nil   -- no dry ground: abort instead of falling into the sea
    end)
    if not ok then return dest end   -- Raycast API unavailable: keep old behaviour
    return result
end

-- Manual travel must win over auto-farm: switch every farm toggle off first.
-- Farm setters now cancel their own movement and sync the UI toggles.
function M.stopFarmForTeleport()
    local core = M._core
    if not core then return end
    local farm = core.modules.farm
    if not farm then return end
    if farm.setFarm then farm.setFarm(false) end
    if farm.setNearestFarm then farm.setNearestFarm(false) end
    if farm.setBossFarm then farm.setBossFarm(false) end
end

-- Fly to a destination. No TweenService: the CFrame is stepped on Heartbeat,
-- so it works even on executors that block CFrame tweens.
-- manual  = stop the farm so it cannot drag the player back; ignores hoverRange.
-- landing = raycast down to the real ground (island/boss buttons only).
-- range   = hover distance used by the farm (short hops inside it are skipped).
function M.go(pos, manual, landing, range)
    local dest = toVector3(pos)
    if not dest then
        warnT("teleport: invalid destination", tostring(pos))
        return
    end
    -- Keep background farm/follow loops from pulling the character away just
    -- after a manual landing. A new manual button press still works normally.
    if not manual and M._manualUntil and os.clock() < M._manualUntil then return end
    if landing then
        dest = M.groundSnap(dest)
        if not dest then
            warnT("teleport: no ground near that destination")
            return
        end
    end
    local hrp = M.hrp()
    if not hrp then
        warnT("teleport: no character")
        return
    end
    if manual then M.stopFarmForTeleport() end
    local start = hrp.Position
    local dist = (start - dest).Magnitude
    if not finite(dist) then
        warnT("teleport: bad distance")
        return
    end
    -- Short hops should not fight the player's own movement (Melee/fruit styles
    -- cancel walkspeed), so only skip the fly for long quest/spot jumps.
    if not manual and dist <= (tonumber(range) or 0) and dist > 120 then return end
    if M._flying then
        -- Manual travel owns the character. Ignore background movement while it
        -- runs, but allow a new manual button press to change destinations.
        if M._manualFly and not manual then return end
        if M._destination and (M._destination - dest).Magnitude < 35 then return dest end
        M.cancel()
    end

    M._gen = (M._gen or 0) + 1
    local gen = M._gen
    M._flying = true
    M._manualFly = manual and true or false
    M._destination = dest
    local t0 = os.clock()

    -- Every distance flies at a consistent, visible speed. The path is lifted
    -- above the sea with a sine arc instead of being snapped to the endpoint.
    local speed = math.max(tonumber(M.config.speed) or 220, 1)
    local duration = math.clamp(dist / speed, 0.12, 90)
    if manual then M._manualUntil = os.clock() + duration + 10 end
    local lift = math.clamp(dist * 0.35, 40, 400)
    local flightRoot = hrp

    M._flyConn = RunService.Heartbeat:Connect(function()
        if M._gen ~= gen or not M._flyConn then return end
        local h = M.hrp()
        if not h then M.cancel(); return end
        if h.Anchored then pcall(function() h.Anchored = false end) end
        if h ~= flightRoot then
            -- Rebase after a respawn so the new character does not inherit a
            -- path that starts at the previous character's position.
            flightRoot = h
            start = h.Position
            t0 = os.clock()
            duration = math.clamp((start - dest).Magnitude / speed, 0.12, 90)
            lift = math.clamp((start - dest).Magnitude * 0.35, 40, 400)
        end
        local a = (os.clock() - t0) / duration
        if a >= 1 then
            setCFrame(h, dest)
            M.cancel()
            if manual then M._manualUntil = os.clock() + 10 end
            return
        end
        a = math.clamp(a, 0, 1)
        local y = start.Y + (dest.Y - start.Y) * a + math.sin(a * math.pi) * lift
        pcall(function()
            h.CFrame = CFrame.new(
                start.X + (dest.X - start.X) * a,
                y,
                start.Z + (dest.Z - start.Z) * a
            )
            h.AssemblyLinearVelocity = Vector3.zero
        end)
    end)
    if M._core then M._core.info(manual and "fly ->" or "move ->", dest) end
    return dest
end
function M.isBusy()
    return M._flying == true
end
function M.isManualFly()
    return M._flying == true and M._manualFly == true
end
function M.isManual()
    -- Keep farm/follow loops paused during the flight and briefly after landing.
    return (M._manualFly == true and M._flying == true)
        or (M._manualUntil ~= nil and os.clock() < M._manualUntil)
end

M.secondSea = { captain = Vector3.new(-1130.2, 9.2, 1714.9), level = 700 }

local function commF()
    local r = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end
local function playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 0
end

function M.setAutoSecondSea(on)
    M._seaOn = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        local function finish(msg)
            if msg and M._ui then M._ui.notify(msg) end
            M._seaOn = false
            if M._seaToggle and M._seaToggle.Get() then M._seaToggle.Set(false) end
        end
        local lv = playerLevel()
        if lv < M.secondSea.level then
            finish(("Cần cấp %d để sang Biển 2 (hiện tại: %d)"):format(M.secondSea.level, lv))
            return
        end
        M.go(M.secondSea.captain + Vector3.new(0, 4, 0))
        for _ = 1, 80 do
            if not M._seaOn then return end
            local h = M.hrp()
            if h and (h.Position - M.secondSea.captain).Magnitude < 25 then break end
            task.wait(0.25)
        end
        local c = commF()
        if c then
            local ok, res = pcall(function() return c:InvokeServer("TravelDressrosa") end)
            if M._core then M._core.info("Auto Second Sea", "TravelDressrosa", "ok=" .. tostring(ok), tostring(res)) end
            finish("Đang chuyển sang Biển 2...")
        else
            finish("Không tìm thấy remote sang Biển 2")
        end
    end)
end

M.thirdSea = { level = 1500 }
function M.setAutoThirdSea(on)
    M._sea3On = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        local function finish(msg)
            if msg and M._ui then M._ui.notify(msg) end
            M._sea3On = false
            if M._sea3Toggle and M._sea3Toggle.Get() then M._sea3Toggle.Set(false) end
        end
        local lv = playerLevel()
        if lv < M.thirdSea.level then
            finish(("Cần cấp %d để sang Biển 3 (hiện tại: %d)"):format(M.thirdSea.level, lv))
            return
        end
        local c = commF()
        if c then
            local ok, res = pcall(function() return c:InvokeServer("TravelZou") end)
            if M._core then M._core.info("Auto Third Sea", "TravelZou", "ok=" .. tostring(ok), tostring(res)) end
            finish("Đang chuyển sang Biển 3...")
        else
            finish("Không tìm thấy remote sang Biển 3")
        end
    end)
end

function M.stop() M.cancel(); M.clearManual(); M._seaOn, M._sea3On = false, false end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local page = UI.page("Teleport")

    UI.button(page, "Sao chép tọa độ hiện tại", "Chép X, Y, Z vào clipboard", function()
        local hrp = M.hrp()
        if not hrp then return end
        local p = hrp.Position
        local txt = ("%.1f, %.1f, %.1f"):format(p.X, p.Y, p.Z)
        if setclipboard then pcall(setclipboard, txt) end
        UI.notify("Đã chép: " .. txt, 2, "success")
    end)
    UI.slider(page, "Tốc độ bay", "Tốc độ bay thủ công và khi farm", 80, 500, M.config.speed, function(v)
        M.config.speed = v
    end)

    local groups = {}
    local function goList(sea, section, label, hint, list)
        local g = groups[sea]; if not g then g = {}; groups[sea] = g end
        g[#g + 1] = UI.section(page, section == "ISLANDS" and "ĐẢO" or section == "BOSSES" and "TRÙM" or section)
        local names = {}
        for _, e in ipairs(list) do names[#names + 1] = e.name end
        local vnLabel = label == "Island" and "Đảo" or label == "Boss" and "Trùm"
            or label == "Island 2" and "Đảo 2" or label == "Boss 2" and "Trùm 2"
            or label == "Island 3" and "Đảo 3" or "Trùm 3"
        local dd = UI.dropdown(page, vnLabel, "Chọn điểm đến", names, function(_) end)
        g[#g + 1] = dd.frame
        local btn = UI.button(page, "Bay đến " .. vnLabel:lower(), "Bay đến điểm đã chọn; tự tắt farm", function()
            for _, e in ipairs(list) do if e.name == dd.Get() then M.go(e.pos + Vector3.new(0, 5, 0), true, true); break end end
        end)
        g[#g + 1] = btn.Parent
    end

    goList("Sea1", "ISLANDS", "Island", "", M.islands)
    goList("Sea1", "BOSSES", "Boss", "", M.bosses)
    goList("Sea2", "ISLANDS", "Island 2", "", M.islands2)
    goList("Sea2", "BOSSES", "Boss 2", "", M.bosses2)
    goList("Sea3", "ISLANDS", "Island 3", "", M.islands3)
    goList("Sea3", "BOSSES", "Boss 3", "", M.bosses3)

    UI.onSea(function(sea)
        for s, g in pairs(groups) do
            for _, fr in ipairs(g) do fr.Visible = (s == sea) end
        end
    end)

    UI.section(page, "ĐIỂM ĐÁNH DẤU")
    M.loadWaypoints()
    local wpBtns = {}
    local function addBtn(w)
        local b = UI.button(page, "Bay đến: " .. w.name, "Điểm đánh dấu đã lưu", function() M.go(w.pos, true, true) end)
        wpBtns[#wpBtns + 1] = b.Parent
    end
    for _, w in ipairs(M.waypoints) do addBtn(w) end
    if #M.waypoints > 0 then UI.section(page, ("%d điểm đã lưu"):format(#M.waypoints)) end
    local nameBox = UI.textbox(page, "Tên điểm đánh dấu mới...")
    UI.button(page, "Lưu vị trí hiện tại", "Lưu vị trí này thành điểm đánh dấu", function()
        local hrp = M.hrp()
        if not hrp then return end
        local n = nameBox.Text
        if n == "" then UI.notify("Hãy nhập tên điểm đánh dấu", 3, "warn"); return end
        M.waypoints[#M.waypoints + 1] = { name = n, pos = hrp.Position }
        saveWaypoints()
        addBtn(M.waypoints[#M.waypoints])
        UI.notify("Đã lưu điểm: " .. n, 2, "success")
    end)

    M._seaToggle = UI.toggle(page, "Tự sang Biển 2", "Yêu cầu cấp 700", false, function(s) M.setAutoSecondSea(s) end)
    M._sea3Toggle = UI.toggle(page, "Tự sang Biển 3", "Yêu cầu cấp 1500", false, function(s) M.setAutoThirdSea(s) end)

    Core.register("teleport", M)
end

return M
end)()

genv.__HERO_COMBAT = (function()
-- Combat: auto-attack, kill aura, aimbot, bounty hunt.
-- Hits = RegisterAttack + RegisterHit, both need a server-validated hitId (see installCapture).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    range = 120, delay = 0.15,
    targetPlayers = true, playerRange = 60,
    fast = false,
    auraRange = 60, losCheck = true,
    aimSmooth = 0.15,
    clickInterval = 0.25,
    keys = { Z = true, X = true, C = false, V = false, F = false },
    followDist = 6, attack1v1 = false,
    spectate = false, aim = false, aimTarget = "Players",
    jitter = true,
}
M.lastHitId = nil
M._combo, M._hooked = 0, false
M._mobAuto, M._playerAuto, M._aura, M._autoClick, M._follow = false, false, false, false, false
M._wasSpectate = false

M.bounty = {
    noFriends = true, noCup = true,
    safePct = 20,
    invisKen = false,
    chatKill = false, chatMsg = "gg",
    maxTime = 20,
    team = "Both",
    method = "Nearest",
}
M._bountyOn, M._noStunOn = false, false
M._bountySkip = {}

local function net()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    if not n then return end
    return n:FindFirstChild("RE/RegisterAttack"), n:FindFirstChild("RE/RegisterHit")
end
local function effDelay()
    local requested = tonumber(M.config.delay) or 0.15
    -- Going below the server's normal swing cadence produces rejected hits,
    -- which is slower in practice than a steady fast interval.
    return math.max(M.config.fast and 0.12 or requested, 0.12)
end
M.attackDelay = effDelay

function M.hrp() local ch = LP and LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

local function isFishingRod(t)
    if not t then return false end
    local tip = t.ToolTip
    return (tip and (tostring(tip):find("Fishing") or tostring(tip):find("Rod"))) or t.Name:find("Rod") ~= nil
end
-- A fishing rod hijacks the RegisterAttack hook, so hits never land: unequip it before attacking.
local function ensureNotRod()
    local ch = LP.Character
    local eq = ch and ch:FindFirstChildOfClass("Tool")
    if eq and isFishingRod(eq) then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:UnequipTools() end) end
    end
end

local function losClear(fromPos, part, ignore)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = { LP.Character, ignore }
    return workspace:Raycast(fromPos, part.Position - fromPos, p) == nil
end

-- Steal a valid hitId from the game's own RegisterHit call. A forged id is rejected on fresh
-- accounts, so we hook __namecall and read the real one the client sends.
function M.installCapture()
    if M._hooked then return end
    if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then
        if M._core then M._core.warn("no hook API: hitId capture unavailable") end
        return
    end
    local _, RegisterHit = net()
    M._capturing = true
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        if M._capturing and not checkcaller() and getnamecallmethod() == "FireServer" and self == RegisterHit then
            local a = table.pack(...)
            if a[4] ~= nil then M.lastHitId = a[4]
            elseif a.n == 1 and type(a[1]) == "string" then M.lastHitId = a[1] end
        end
        return old(self, ...)
    end))
    M._hooked = true
end

local function isRaidChip(t) return t.Name:find("Microchip") ~= nil end
local function reequipWeapon()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local tool = ch:FindFirstChildOfClass("Tool")
    if tool and (isFishingRod(tool) or isRaidChip(tool)) then tool = nil end
    if not tool then
        local bp = LP:FindFirstChild("Backpack")
        if bp then for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not isFishingRod(t) and not isRaidChip(t) then tool = t; break end
        end end
    end
    if tool then
        pcall(function() hum:UnequipTools() end)
        task.wait(0.15)
        pcall(function() hum:EquipTool(tool) end)
    end
end
function M.setupHitId()
    -- A hit token is only valid for the current client attack/session; never
    -- carry one over from a previous farm run or character.
    M.lastHitId = nil
    M.installCapture()
    task.spawn(function()
        ensureNotRod()
        reequipWeapon()
        task.wait(0.5)
        if M.lastHitId then
            if M._core then M._core.info("hitId captured", tostring(M.lastHitId)) end
            return
        end
        local _, RegisterHit = net()
        if RegisterHit then
            -- Never invent a hit token: the server rejects fabricated IDs.
            -- attackOnce/attackMany use the game's standard packet shape when
            -- no real token was captured from a legitimate client attack.
            if M._core then M._core.warn("no real hitId captured; using standard hit packet") end
        end
    end)
end

function M.nearest(range)
    local hrp, folder = M.hrp(), workspace:FindFirstChild("Enemies")
    if not hrp or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        local hum = e:FindFirstChildOfClass("Humanoid")
        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if hum and hum.Health > 0 and part then
            local d = (part.Position - hrp.Position).Magnitude
            if d <= range and (not bestD or d < bestD) then best, bestD = e, d end
        end
    end
    return best
end

function M.nearestAny(range)
    local h = M.hrp(); if not h then return end
    local best, bestD
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Humanoid") and d.Health > 0 then
            local model = d.Parent
            if model and model ~= LP.Character and not Players:GetPlayerFromCharacter(model) then
                local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                if part then
                    local dd = (part.Position - h.Position).Magnitude
                    if dd <= (range or 1e9) and (not bestD or dd < bestD) then best, bestD = model, dd end
                end
            end
        end
    end
    return best
end

function M.nearestPlayer(range)
    local h = M.hrp()
    if not h then return end
    local best, bestD
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if ph and hum and hum.Health > 0 then
            local d = (ph.Position - h.Position).Magnitude
            if (not range or d <= range) and (not bestD or d < bestD) then best, bestD = ch, d end
        end
    end
    return best
end

function M.attackOnce(enemy)
    ensureNotRod()
    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit and enemy) then return end
    local part = enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart
        or enemy:FindFirstChildWhichIsA("BasePart")
    if not part then return end
    M._combo = (M._combo % 4) + 1
    RegisterAttack:FireServer(0.4, M._combo)
    if M.lastHitId ~= nil then
        RegisterHit:FireServer(part, {}, nil, M.lastHitId)
    else
        -- Current game clients use the standard two-argument hit packet. Do
        -- not send a fabricated/stale fourth argument when capture is absent.
        RegisterHit:FireServer(part, {})
    end
end

function M.attackMany(list)
    ensureNotRod()
    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit) or #list == 0 then return end
    -- RegisterHit expects one primary root and an array of {model, root}
    -- pairs for the rest. The game also caps targets per swing: 2 normally,
    -- or 11 when the character has the Buddha hitbox marker. Oversized hit
    -- batches are rejected, which made Bring look successful but deal no damage.
    local character = LP.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    local maxHits = (hrp and hrp:FindFirstChild("Buddha")) and 11 or 2
    local primary, extraHits, hitCount = nil, {}, 0
    for _, enemy in ipairs(list) do
        local hum = enemy and enemy:FindFirstChildOfClass("Humanoid")
        local part = enemy and (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart)
        if hitCount < maxHits and hum and hum.Health > 0 and part and part.Parent then
            if not primary then
                primary = part
            else
                extraHits[#extraHits + 1] = { enemy, part }
            end
            hitCount = hitCount + 1
        end
    end
    if not primary then return end
    M._combo = (M._combo % 4) + 1
    RegisterAttack:FireServer(0.4, M._combo)
    if M.lastHitId ~= nil then
        RegisterHit:FireServer(primary, extraHits, nil, M.lastHitId)
    else
        RegisterHit:FireServer(primary, extraHits)
    end
end

function M.playersInRange(range)
    local h, list = M.hrp(), {}
    if not h then return list end
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if ph and hum and hum.Health > 0 and (ph.Position - h.Position).Magnitude <= range then
            list[#list + 1] = ch
        end
    end
    return list
end
function M.attackPlayersInRange(range)
    for _, ch in ipairs(M.playersInRange(range)) do M.attackOnce(ch) end
end

function M.setMobAuto(on)
    M._mobAuto = on and true or false
    if M._mobAuto and M._core then
        M._core.spawn(function()
            while M._mobAuto do
                M.attackOnce(M.nearest(M.config.range))
                task.wait(effDelay())
            end
        end)
    end
end

function M.setPlayerAuto(on)
    M._playerAuto = on and true or false
    if M._playerAuto and M._core then
        M._core.spawn(function()
            while M._playerAuto do
                M.attackPlayersInRange(M.config.playerRange)
                task.wait(effDelay())
            end
        end)
    end
end

function M.setAura(on)
    M._aura = on and true or false
    if M._aura and M._core then
        M._core.spawn(function()
            while M._aura do
                local h, folder = M.hrp(), workspace:FindFirstChild("Enemies")
                if h and folder then
                    local list = {}
                    for _, e in ipairs(folder:GetChildren()) do
                        local hum = e:FindFirstChildOfClass("Humanoid")
                        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                        if hum and hum.Health > 0 and part and (part.Position - h.Position).Magnitude <= M.config.auraRange then
                            if not M.config.losCheck or losClear(h.Position, part, e) then list[#list + 1] = e end
                        end
                    end
                    M.attackMany(list)
                end
                if M.config.targetPlayers then M.attackPlayersInRange(M.config.auraRange) end
                task.wait(effDelay())
            end
        end)
    end
end

function M.pressKey(name)
    local kc = Enum.KeyCode[name]
    if not kc then return end
    pcall(function()
        VIM:SendKeyEvent(true, kc, false, game)
        task.wait(0.03)
        VIM:SendKeyEvent(false, kc, false, game)
    end)
end
function M.setAutoClick(on)
    M._autoClick = on and true or false
    if M._autoClick and M._core then
        M._core.spawn(function()
            while M._autoClick do
                for k, enabled in pairs(M.config.keys) do
                    if not M._autoClick then break end
                    if enabled then
                        M.pressKey(k)
                        -- A tiny human-like pause between keys looks less robotic than a pure burst.
                        if M.config.jitter then task.wait(0.02 + math.random() * 0.05) end
                    end
                end
                local waitFor = M.config.clickInterval
                if M.config.jitter then waitFor = waitFor * (0.82 + math.random() * 0.36) end
                task.wait(waitFor)
            end
        end)
    end
end

function M.setFollow(on)
    M._follow = on and true or false
    if M._follow and M._core then
        M._core.spawn(function()
            while M._follow do
                local tp = M._core.modules.teleport
                local ch = M.nearestPlayer()
                local ph = ch and ch:FindFirstChild("HumanoidRootPart")
                if tp and ph then tp.go(ph.Position + ph.CFrame.LookVector * -M.config.followDist) end
                if M.config.attack1v1 and ch then M.attackOnce(ch) end
                task.wait(0.3)
            end
        end)
    end
end

local function myHealthPct()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if hum and hum.MaxHealth > 0 then return hum.Health / hum.MaxHealth * 100 end
    return 100
end
local function holdingCup(ch)
    for _, t in ipairs(ch:GetChildren()) do if t:IsA("Tool") and t.Name == "Cup" then return true end end
    return false
end
local function bountyValid(p)
    if p == LP then return false end
    local ch = p.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local ph = ch and ch:FindFirstChild("HumanoidRootPart")
    if not (hum and ph and hum.Health > 0) then return false end
    if M.bounty.noFriends then
        local ok, f = pcall(function() return LP:IsFriendsWith(p.UserId) end)
        if ok and f then return false end
    end
    if M.bounty.noCup and holdingCup(ch) then return false end
    if M.bounty.team ~= "Both" and p.Team and p.Team.Name:lower():find(M.bounty.team:lower()) == nil then return false end
    local sk = M._bountySkip[p.UserId]
    if sk and sk > os.clock() then return false end
    return true
end
local function pickBounty()
    local h = M.hrp(); if not h then return end
    local best, bestScore
    for _, p in ipairs(Players:GetPlayers()) do
        if bountyValid(p) then
            local ch = p.Character
            local ph, hum = ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid")
            local score = (M.bounty.method == "Lowest HP") and hum.Health or (ph.Position - h.Position).Magnitude
            if not bestScore or score < bestScore then best, bestScore = p, score end
        end
    end
    return best
end
function M.chat(msg)
    pcall(function()
        local TCS = game:GetService("TextChatService")
        if TCS.ChatVersion == Enum.ChatVersion.TextChatService then
            TCS.TextChannels.RBXGeneral:SendAsync(msg)
        else
            RS.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(msg, "All")
        end
    end)
end
function M.setNoStun(on)
    M._noStunOn = on and true or false
    if M._noStunOn and M._core then
        M._core.spawn(function()
            while M._noStunOn do
                local ch = LP.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                if ch and hum then
                    if hum.PlatformStand then hum.PlatformStand = false end
                    for _, a in ipairs({ "Stun", "Stunned" }) do
                        if ch:GetAttribute(a) then ch:SetAttribute(a, false) end
                    end
                end
                task.wait(0.1)
            end
        end)
    end
end
function M.setBounty(on)
    M._bountyOn = on and true or false
    if not (M._bountyOn and M._core) then return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._bountyOn do
            if myHealthPct() < M.bounty.safePct then
                local h = M.hrp()
                if tp and h then tp.go(h.Position + Vector3.new(0, 220, 0)) end
                if M._ui then M._ui.notify("Safe zone: low HP, retreating") end
                task.wait(1.2)
            else
                local target = pickBounty()
                if not target then task.wait(0.5) else
                    local start = os.clock()
                    while M._bountyOn and (os.clock() - start) < M.bounty.maxTime do
                        if myHealthPct() < M.bounty.safePct then break end
                        local ch = target.Character
                        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
                        if not (ch and hum and ph and hum.Health > 0) then
                            if M._core then
                                M._core.bump("kills")
                                M._core.info("bounty target eliminated:", target.Name)
                            end
                            if M._ui then M._ui.notify("Bounty target down: " .. target.Name, 2.5, "success") end
                            if M.bounty.chatKill then M.chat(M.bounty.chatMsg) end
                            break
                        end
                        local off = M.config.followDist
                        local dest = ph.Position + ph.CFrame.LookVector * -off + Vector3.new(0, M.bounty.invisKen and 4 or 0, 0)
                        if tp then tp.go(dest) end
                        M.attackOnce(ch)
                        task.wait(effDelay())
                    end
                    if os.clock() - start >= M.bounty.maxTime then M._bountySkip[target.UserId] = os.clock() + 8 end
                end
            end
        end
    end)
end

function M.stop()
    M._mobAuto, M._playerAuto, M._aura, M._autoClick, M._follow, M._capturing = false, false, false, false, false, false
    M._bountyOn, M._noStunOn = false, false
    M.config.aim, M.config.spectate = false, false
    local cam = workspace.CurrentCamera
    local myHum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
    if cam and myHum then cam.CameraSubject = myHum end
end

function M.init(Core, UI)
    M._core = Core
    M.installCapture()

    Core.track(RunService.RenderStepped:Connect(function()
        local cam = workspace.CurrentCamera
        if not cam then return end
        if M.config.aim then
            local target
            if M.config.aimTarget == "Mobs" then target = M.nearest(1e9) else target = M.nearestPlayer() end
            local ph = target and target:FindFirstChild("HumanoidRootPart")
            if ph then
                cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, ph.Position), M.config.aimSmooth)
            end
        end
        if M.config.spectate then
            local ch = M.nearestPlayer()
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then cam.CameraSubject = hum; M._wasSpectate = true end
        elseif M._wasSpectate then
            local myHum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
            if myHum then cam.CameraSubject = myHum end
            M._wasSpectate = false
        end
    end))

    local page = UI.page("PVP")
    UI.toggle(page, "Tự đánh người chơi", "Tự đánh người chơi ở gần", false, function(s) M.setPlayerAuto(s) end)
    UI.slider(page, "Tầm người chơi", "Khoảng cách tìm mục tiêu", 10, 200, M.config.playerRange, function(v) M.config.playerRange = v end)
    UI.slider(page, "Tầm đánh quái", "Khoảng cách tìm quái cho tự đánh", 10, 400, M.config.range, function(v) M.config.range = v end)
    UI.toggle(page, "Đánh nhanh", "Giảm nhịp đánh nhưng giữ khoảng nghỉ để hit được tính", M.config.fast, function(s)
        M.config.fast = s
        for _, farmPage in ipairs({ "Farm", "Farm 2", "Farm 3" }) do
            UI.set(farmPage, "Đánh nhanh khi farm", s)
        end
    end)
    UI.toggle(page, "Đánh người chơi khi farm", "Cho phép đánh người chơi ở gần khi đang farm", M.config.targetPlayers, function(s) M.config.targetPlayers = s end)

    UI.section(page, "ĐÁNH XUNG QUANH")
    UI.toggle(page, "Tự đánh quanh người", "Đánh mục tiêu trong phạm vi (quái + người chơi)", false, function(s) M.setAura(s) end)
    UI.slider(page, "Tầm đánh quanh người", "Bán kính đánh", 10, 200, M.config.auraRange, function(v) M.config.auraRange = v end)
    UI.toggle(page, "Kiểm tra tầm nhìn", "Chỉ đánh mục tiêu nhìn thấy", M.config.losCheck, function(s) M.config.losCheck = s end)

    UI.section(page, "NGẮM MỤC TIÊU")
    UI.toggle(page, "Tự ngắm", "Khóa camera vào mục tiêu gần nhất", false, function(s) M.config.aim = s end)
    UI.dropdown(page, "Loại mục tiêu", "Chọn mục tiêu để ngắm", { "Players", "Mobs" }, function(s) M.config.aimTarget = s end)
    UI.slider(page, "Độ mượt", "Giá trị thấp sẽ mượt hơn", 3, 100, math.floor(M.config.aimSmooth * 100), function(v) M.config.aimSmooth = v / 100 end)

    UI.section(page, "TỰ DÙNG CHIÊU")
    UI.toggle(page, "Tự dùng chiêu", "Tự bấm các phím chiêu đã chọn", false, function(s) M.setAutoClick(s) end)
    UI.toggle(page, "Nhịp bấm ngẫu nhiên", "Thêm độ trễ nhỏ giữa các lần bấm", M.config.jitter, function(s) M.config.jitter = s end)
    for _, k in ipairs({ "Z", "X", "C", "V", "F" }) do
        UI.toggle(page, "Phím " .. k, "Thêm phím " .. k .. " vào vòng dùng chiêu", M.config.keys[k], function(s) M.config.keys[k] = s end)
    end
    UI.slider(page, "Nhịp dùng chiêu (ms)", "Độ trễ giữa các vòng bấm phím", 100, 1000, math.floor(M.config.clickInterval * 1000), function(v) M.config.clickInterval = v / 1000 end)

    UI.section(page, "NGƯỜI CHƠI")
    UI.toggle(page, "Theo người gần nhất", "Bay đến người chơi gần nhất", false, function(s) M.setFollow(s) end)
    UI.toggle(page, "Đánh mục tiêu theo", "Đánh người chơi đang theo", false, function(s) M.config.attack1v1 = s end)
    UI.toggle(page, "Quan sát người gần nhất", "Chuyển camera sang người chơi gần nhất", false, function(s) M.config.spectate = s end)
    UI.button(page, "Xem mã hit đã bắt", "Mã hit từ lần đánh M1 thật gần nhất", function()
        UI.notify(M.lastHitId and ("Mã hit: " .. tostring(M.lastHitId)) or "Chưa có mã hit — hãy đánh M1 một lần")
    end)

    UI.section(page, "SĂN TIỀN THƯỞNG")
    UI.toggle(page, "Tự săn tiền thưởng", "Tìm mục tiêu, bay tới và tấn công", false, function(s) M.setBounty(s) end)
    UI.dropdown(page, "Đội mục tiêu", "Chọn phe để săn", { "Both", "Pirates", "Marines" }, function(s) M.bounty.team = s end)
    UI.dropdown(page, "Cách chọn mục tiêu", "Chọn cách ưu tiên mục tiêu", { "Nearest", "Lowest HP" }, function(s) M.bounty.method = s end)
    UI.toggle(page, "Bỏ qua bạn bè", "Không tấn công bạn bè Roblox", M.bounty.noFriends, function(s) M.bounty.noFriends = s end)
    UI.toggle(page, "Bỏ qua người cầm Cup", "Tôn trọng người chơi đang cầm Cup", M.bounty.noCup, function(s) M.bounty.noCup = s end)
    UI.toggle(page, "Chống choáng", "Cố gắng khôi phục điều khiển khi bị choáng", false, function(s) M.setNoStun(s) end)
    UI.toggle(page, "Đánh từ điểm mù Ken", "Cố gắng tiếp cận từ phía sau hoặc trên cao", M.bounty.invisKen, function(s) M.bounty.invisKen = s end)
    UI.toggle(page, "Nhắn sau khi hạ", "Gửi tin nhắn khi mục tiêu bị hạ", M.bounty.chatKill, function(s) M.bounty.chatKill = s end)
    UI.textbox(page, "Tin nhắn sau khi hạ (mặc định: gg)", function(t) M.bounty.chatMsg = (t ~= "" and t) or "gg" end)
    UI.slider(page, "Ngưỡng máu an toàn (%)", "Rút lui khi máu thấp hơn mức này", 0, 100, M.bounty.safePct, function(v) M.bounty.safePct = v end)
    UI.slider(page, "Thời gian tối đa mỗi mục tiêu (giây)", "Đổi mục tiêu sau khoảng thời gian này", 5, 60, M.bounty.maxTime, function(v) M.bounty.maxTime = v end)

    Core.register("combat", M)
    return M
end

return M
end)()

genv.__HERO_FARM = (function()
-- Farm: level auto-farm. Flies to the quest mob's spawn (not just the nearest enemy) and
-- attacks through Combat. Mob/quest lists are per-sea (currentList picks by the detected sea).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    questInterval = 5, attackInterval = 0.2, heightOffset = 12,
    hoverRange = 250,
    bring = false,
    equip = false, equipType = "Melee",
    stat = "Melee", statAmount = 1,
}
M._mobName = nil
M._anchor, M._collecting = nil, false
M._bringRadiusAt = 0
M._bringTargets = nil
M._fruitSkip = setmetatable({}, { __mode = "k" })
M._fruitTries = setmetatable({}, { __mode = "k" })
M._decollided = setmetatable({}, { __mode = "k" })
M.stats = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }

M.sea1 = {
    { id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit",              label = "Bandit (Lv 1)" },
    { id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey",              label = "Monkey (Lv 10)" },
    { id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla",             label = "Gorilla (Lv 15)" },
    { id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate",              label = "Pirate (Lv 30)" },
    { id = "BuggyQuest1",   tier = 2, level = 40,  mob = "Brute",               label = "Brute (Lv 40)" },
    { id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit",       label = "Desert Bandit (Lv 60)" },
    { id = "DesertQuest",   tier = 2, level = 75,  mob = "Desert Officer",      label = "Desert Officer (Lv 75)" },
    { id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit",         label = "Snow Bandit (Lv 90)" },
    { id = "SnowQuest",     tier = 2, level = 100, mob = "Snowman",             label = "Snowman (Lv 100)" },
    { id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer", label = "Chief Petty Officer (Lv 120)" },
    { id = "MarineQuest2",  tier = 2, level = 130, mob = "Vice Admiral",        label = "Vice Admiral (Lv 130)" },
    { id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit",          label = "Sky Bandit (Lv 150)" },
    { id = "SkyQuest",      tier = 2, level = 175, mob = "Dark Master",         label = "Dark Master (Lv 175)" },
    { id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner",            label = "Prisoner (Lv 190)" },
    { id = "PrisonerQuest", tier = 2, level = 210, mob = "Dangerous Prisoner",  label = "Dangerous Prisoner (Lv 210)" },
    { id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior",        label = "Toga Warrior (Lv 250)" },
    { id = "ColosseumQuest",tier = 2, level = 275, mob = "Gladiator",           label = "Gladiator (Lv 275)" },
    { id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier",    label = "Military Soldier (Lv 300)" },
    { id = "MagmaQuest",    tier = 2, level = 325, mob = "Military Spy",        label = "Military Spy (Lv 325)" },
    { id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior",     label = "Fishman Warrior (Lv 375)" },
    { id = "FishmanQuest",  tier = 2, level = 400, mob = "Fishman Commando",    label = "Fishman Commando (Lv 400)" },
    { id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard",         label = "God's Guard (Lv 450)" },
    { id = "SkyExp1Quest",  tier = 2, level = 475, mob = "Shanda",             label = "Shanda (Lv 475)" },
    { id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad",        label = "Royal Squad (Lv 525)" },
    { id = "SkyExp2Quest",  tier = 2, level = 550, mob = "Royal Soldier",      label = "Royal Soldier (Lv 550)" },
    { id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate",      label = "Galley Pirate (Lv 625)" },
    { id = "FountainQuest", tier = 2, level = 650, mob = "Galley Captain",     label = "Galley Captain (Lv 650)" },
}
M.sea2 = {
    { id = "Area1Quest",       tier = 1, level = 700,  mob = "Raider",             label = "Raider (Lv 700)" },
    { id = "Area1Quest",       tier = 2, level = 725,  mob = "Mercenary",          label = "Mercenary (Lv 725)" },
    { id = "Area2Quest",       tier = 1, level = 775,  mob = "Swan Pirate",        label = "Swan Pirate (Lv 775)" },
    { id = "Area2Quest",       tier = 2, level = 800,  mob = "Factory Staff",      label = "Factory Staff (Lv 800)" },
    { id = "MarineQuest3",     tier = 1, level = 875,  mob = "Marine Lieutenant",  label = "Marine Lieutenant (Lv 875)" },
    { id = "MarineQuest3",     tier = 2, level = 900,  mob = "Marine Captain",     label = "Marine Captain (Lv 900)" },
    { id = "ZombieQuest",      tier = 1, level = 950,  mob = "Zombie",             label = "Zombie (Lv 950)" },
    { id = "ZombieQuest",      tier = 2, level = 975,  mob = "Vampire",            label = "Vampire (Lv 975)" },
    { id = "SnowMountainQuest",tier = 1, level = 1000, mob = "Snow Trooper",       label = "Snow Trooper (Lv 1000)" },
    { id = "SnowMountainQuest",tier = 2, level = 1050, mob = "Winter Warrior",     label = "Winter Warrior (Lv 1050)" },
    { id = "IceSideQuest",     tier = 1, level = 1100, mob = "Lab Subordinate",    label = "Lab Subordinate (Lv 1100)" },
    { id = "IceSideQuest",     tier = 2, level = 1125, mob = "Horned Warrior",     label = "Horned Warrior (Lv 1125)" },
    { id = "FireSideQuest",    tier = 1, level = 1175, mob = "Magma Ninja",        label = "Magma Ninja (Lv 1175)" },
    { id = "FireSideQuest",    tier = 2, level = 1200, mob = "Lava Pirate",        label = "Lava Pirate (Lv 1200)" },
    { id = "ShipQuest1",       tier = 1, level = 1250, mob = "Ship Deckhand",      label = "Ship Deckhand (Lv 1250)" },
    { id = "ShipQuest1",       tier = 2, level = 1275, mob = "Ship Engineer",      label = "Ship Engineer (Lv 1275)" },
    { id = "ShipQuest2",       tier = 1, level = 1300, mob = "Ship Steward",       label = "Ship Steward (Lv 1300)" },
    { id = "ShipQuest2",       tier = 2, level = 1325, mob = "Ship Officer",       label = "Ship Officer (Lv 1325)" },
    { id = "FrostQuest",       tier = 1, level = 1350, mob = "Arctic Warrior",     label = "Arctic Warrior (Lv 1350)" },
    { id = "FrostQuest",       tier = 2, level = 1375, mob = "Snow Lurker",        label = "Snow Lurker (Lv 1375)" },
    { id = "ForgottenQuest",   tier = 1, level = 1425, mob = "Sea Soldier",        label = "Sea Soldier (Lv 1425)" },
    { id = "ForgottenQuest",   tier = 2, level = 1450, mob = "Water Fighter",      label = "Water Fighter (Lv 1450)" },
    { id = "BartiloQuest",     tier = 1, level = 775,  mob = "Swan Pirate",        kills = 50, label = "Bartilo Quest (50 Swan Pirates)" },
}
M.sea3 = {
    { id = "PiratePortQuest",    tier = 1, level = 1500, mob = "Pirate Millionaire",    label = "Pirate Millionaire (Lv 1500)" },
    { id = "PiratePortQuest",    tier = 2, level = 1525, mob = "Pistol Billionaire",    label = "Pistol Billionaire (Lv 1525)" },
    { id = "DragonCrewQuest",    tier = 1, level = 1575, mob = "Dragon Crew Warrior",   label = "Dragon Crew Warrior (Lv 1575)" },
    { id = "VenomCrewQuest",     tier = 4, level = 1700, mob = "Marine Commodore",      label = "Marine Commodore (Lv 1700)" },
    { id = "VenomCrewQuest",     tier = 5, level = 1725, mob = "Marine Rear Admiral",   label = "Marine Rear Admiral (Lv 1725)" },
    { id = "VenomCrewQuest",     tier = 7, level = 1775, mob = "Fishman Raider",        label = "Fishman Raider (Lv 1775)" },
    { id = "VenomCrewQuest",     tier = 8, level = 1800, mob = "Fishman Captain",       label = "Fishman Captain (Lv 1800)" },
    { id = "VenomCrewQuest",     tier = 9, level = 1825, mob = "Forest Pirate",         label = "Forest Pirate (Lv 1825)" },
    { id = "VenomCrewQuest",     tier = 10, level = 1850, mob = "Mythological Pirate",  label = "Mythological Pirate (Lv 1850)" },
    { id = "VenomCrewQuest",     tier = 12, level = 1900, mob = "Jungle Pirate",        label = "Jungle Pirate (Lv 1900)" },
    { id = "VenomCrewQuest",     tier = 13, level = 1925, mob = "Musketeer Pirate",     label = "Musketeer Pirate (Lv 1925)" },
    { id = "HauntedQuest1",      tier = 1, level = 1975, mob = "Reborn Skeleton",       label = "Reborn Skeleton (Lv 1975)" },
    { id = "HauntedQuest1",      tier = 2, level = 2000, mob = "Living Zombie",         label = "Living Zombie (Lv 2000)" },
    { id = "HauntedQuest2",      tier = 2, level = 2050, mob = "Posessed Mummy",        label = "Posessed Mummy (Lv 2050)" },
    { id = "NutsIslandQuest",    tier = 1, level = 2075, mob = "Peanut Scout",          label = "Peanut Scout (Lv 2075)" },
    { id = "NutsIslandQuest",    tier = 2, level = 2100, mob = "Peanut President",      label = "Peanut President (Lv 2100)" },
    { id = "IceCreamIslandQuest",tier = 1, level = 2125, mob = "Ice Cream Chef",        label = "Ice Cream Chef (Lv 2125)" },
    { id = "IceCreamIslandQuest",tier = 2, level = 2150, mob = "Ice Cream Commander",   label = "Ice Cream Commander (Lv 2150)" },
    { id = "CakeQuest2",         tier = 1, level = 2250, mob = "Baking Staff",          label = "Baking Staff (Lv 2250)" },
    { id = "CakeQuest2",         tier = 2, level = 2275, mob = "Head Baker",            label = "Head Baker (Lv 2275)" },
    { id = "ChocQuest1",         tier = 1, level = 2300, mob = "Cocoa Warrior",         label = "Cocoa Warrior (Lv 2300)" },
    { id = "ChocQuest1",         tier = 2, level = 2325, mob = "Chocolate Bar Battler", label = "Chocolate Bar Battler (Lv 2325)" },
    { id = "ChocQuest2",         tier = 1, level = 2350, mob = "Sweet Thief",           label = "Sweet Thief (Lv 2350)" },
    { id = "ChocQuest2",         tier = 2, level = 2375, mob = "Candy Rebel",           label = "Candy Rebel (Lv 2375)" },
    { id = "CandyQuest1",        tier = 1, level = 2400, mob = "Candy Pirate",          label = "Candy Pirate (Lv 2400)" },
    { id = "CandyQuest1",        tier = 2, level = 2425, mob = "Snow Demon",            label = "Snow Demon (Lv 2425)" },
    { id = "TikiQuest1",         tier = 1, level = 2450, mob = "Isle Outlaw",           label = "Isle Outlaw (Lv 2450)" },
    { id = "TikiQuest1",         tier = 2, level = 2475, mob = "Island Boy",            label = "Island Boy (Lv 2475)" },
    { id = "TikiQuest2",         tier = 1, level = 2500, mob = "Sun-kissed Warrior",    label = "Sun-kissed Warrior (Lv 2500)" },
    { id = "TikiQuest2",         tier = 2, level = 2525, mob = "Isle Champion",         label = "Isle Champion (Lv 2525)" },
    { id = "TikiQuest3",         tier = 1, level = 2550, mob = "Serpent Hunter",        label = "Serpent Hunter (Lv 2550)" },
    { id = "TikiQuest3",         tier = 2, level = 2575, mob = "Skull Slayer",          label = "Skull Slayer (Lv 2575)" },
    { id = "SubmergedQuest1",    tier = 1, level = 2600, mob = "Reef Bandit",           label = "Reef Bandit (Lv 2600)" },
    { id = "SubmergedQuest1",    tier = 2, level = 2625, mob = "Coral Pirate",          label = "Coral Pirate (Lv 2625)" },
    { id = "SubmergedQuest2",    tier = 1, level = 2650, mob = "Sea Chanter",           label = "Sea Chanter (Lv 2650)" },
    { id = "SubmergedQuest2",    tier = 2, level = 2675, mob = "Ocean Prophet",         label = "Ocean Prophet (Lv 2675)" },
    { id = "SubmergedQuest3",    tier = 2, level = 2700, mob = "Grand Devotee",         label = "Grand Devotee (Lv 2700)" },
}
M.spawns = {
    ["Bandit"] = Vector3.new(1046, 27, 1561),
    ["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
    ["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
    ["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
    ["Brute"] = Vector3.new(-1085.9, 28.1, 4342.7),
    ["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
    ["Desert Officer"] = Vector3.new(1523.8, 15.3, 4095.4),
    ["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
    ["Snowman"] = Vector3.new(1121.5, 98.2, -1669.0),
    ["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Sky Bandit"] = Vector3.new(-4840, 716, -2620),
    ["Dark Master"] = Vector3.new(-4840, 716, -2620),
    ["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
    ["Dangerous Prisoner"] = Vector3.new(5058.3, 9.1, 900.9),
    ["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
    ["Gladiator"] = Vector3.new(-1161.9, 11.6, -3097.2),
    ["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
    ["Military Spy"] = Vector3.new(-5952.5, 76.9, 8742.4),
    ["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
    ["Fishman Commando"] = Vector3.new(61808.1, 24.6, 1328.6),
    ["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
    ["Shanda"] = Vector3.new(-6040.2, 5468.0, 1734.2),
    ["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
    ["Royal Soldier"] = Vector3.new(-7138.5, 5541.1, 1050.8),
    ["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
    ["Galley Captain"] = Vector3.new(5409.5, 77.7, 4687.0),
    ["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
    ["Mercenary"] = Vector3.new(-1135.9, 72.9, 1248.3),
    ["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
    ["Factory Staff"] = Vector3.new(386.1, 72.8, 91.8),
    ["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
    ["Marine Captain"] = Vector3.new(-2103.9, 73.0, -3259.3),
    ["Vice Admiral"] = Vector3.new(-5035, 29, 4326),
    ["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
    ["Vampire"] = Vector3.new(-6132.4, 9.0, -1466.2),
    ["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
    ["Winter Warrior"] = Vector3.new(1226.3, 428.8, -5216.0),
    ["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
    ["Horned Warrior"] = Vector3.new(-6540.0, 29.2, -5718.0),
    ["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
    ["Lava Pirate"] = Vector3.new(-5111.3, 32.2, -5115.9),
    ["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
    ["Ship Engineer"] = Vector3.new(834.8, 43.7, 32720.9),
    ["Ship Steward"] = Vector3.new(801.4, 125.8, 33505.2),
    ["Ship Officer"] = Vector3.new(694.5, 179.9, 33112.6),
    ["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
    ["Snow Lurker"] = Vector3.new(5524.2, 27.6, -6583.8),
    ["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
    ["Water Fighter"] = Vector3.new(-3331.7, 239.1, -10553.4),
    ["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
    ["Pistol Billionaire"] = Vector3.new(-54.8, 83.8, 5947.8),
    ["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
    ["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
    ["Marine Rear Admiral"] = Vector3.new(3920.1, 146.2, -7175.2),
    ["Fishman Raider"] = Vector3.new(-10223.1, 332.6, -8482.5),
    ["Fishman Captain"] = Vector3.new(-10736.7, 331.8, -8807.6),
    ["Forest Pirate"] = Vector3.new(-13105.5, 332.2, -7705.8),
    ["Mythological Pirate"] = Vector3.new(-13221.0, 519.1, -6689.0),
    ["Jungle Pirate"] = Vector3.new(-12321.3, 331.4, -10669.3),
    ["Musketeer Pirate"] = Vector3.new(-13556.1, 391.4, -9735.9),
    ["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
    ["Living Zombie"] = Vector3.new(-10170.9, 141.2, 6159.6),
    ["Posessed Mummy"] = Vector3.new(-9399.6, 12.2, 6118.8),
    ["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
    ["Peanut President"] = Vector3.new(-1993.4, 37.2, -10682.9),
    ["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
    ["Ice Cream Commander"] = Vector3.new(-366.8, 64.7, -11094.4),
    ["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
    ["Head Baker"] = Vector3.new(-2389.2, 51.0, -13018.3),
    ["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
    ["Chocolate Bar Battler"] = Vector3.new(598.8, 25.6, -12395.1),
    ["Sweet Thief"] = Vector3.new(-77.6, 25.6, -12765.6),
    ["Candy Rebel"] = Vector3.new(166.8, 25.6, -13035.3),
    ["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
    ["Snow Demon"] = Vector3.new(-936.2, 14.0, -14552.5),
    ["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
    ["Island Boy"] = Vector3.new(-16736.2, 22.2, -131.7),
    ["Sun-kissed Warrior"] = Vector3.new(-16413.5, 56.7, 1054.4),
    ["Isle Champion"] = Vector3.new(-16735.7, 23.3, 1110.6),
    ["Serpent Hunter"] = Vector3.new(-16536.0, 106.9, 1347.1),
    ["Skull Slayer"] = Vector3.new(-16829.4, 193.2, 1753.4),
    ["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
    ["Coral Pirate"] = Vector3.new(10703.7, -2087.3, 9255.4),
    ["Sea Chanter"] = Vector3.new(10680.1, -2056.7, 9933.9),
    ["Ocean Prophet"] = Vector3.new(11129.8, -2007.8, 10051.5),
    ["Grand Devotee"] = Vector3.new(9559.2, -1994.4, 9798.7),
}
M.kills = {
    Bandit = 5, Monkey = 6, Gorilla = 8, Pirate = 8, Brute = 8,
    ["Desert Bandit"] = 8, ["Desert Officer"] = 6, ["Snow Bandit"] = 7, Snowman = 8,
    ["Chief Petty Officer"] = 8, ["Vice Admiral"] = 1, ["Sky Bandit"] = 7, ["Dark Master"] = 8,
    Prisoner = 8, ["Dangerous Prisoner"] = 8, ["Toga Warrior"] = 7, Gladiator = 8,
    ["Military Soldier"] = 7, ["Military Spy"] = 8, ["Fishman Warrior"] = 8, ["Fishman Commando"] = 7,
    Shanda = 9, ["Royal Squad"] = 8, ["Royal Soldier"] = 8, ["Galley Pirate"] = 8, ["Galley Captain"] = 9,
    Raider = 8, Mercenary = 8, ["Swan Pirate"] = 8, ["Factory Staff"] = 8,
    ["Marine Lieutenant"] = 8, ["Marine Captain"] = 9, Zombie = 8, Vampire = 8,
    ["Snow Trooper"] = 8, ["Winter Warrior"] = 9, ["Lab Subordinate"] = 8, ["Horned Warrior"] = 9,
    ["Magma Ninja"] = 8, ["Lava Pirate"] = 8, ["Ship Deckhand"] = 8, ["Ship Engineer"] = 8,
    ["Ship Steward"] = 8, ["Ship Officer"] = 8, ["Arctic Warrior"] = 8, ["Snow Lurker"] = 8,
    ["Sea Soldier"] = 8, ["Water Fighter"] = 8,
    ["Pirate Millionaire"] = 8, ["Pistol Billionaire"] = 8, ["Dragon Crew Warrior"] = 8,
    ["Marine Commodore"] = 8, ["Marine Rear Admiral"] = 8, ["Fishman Raider"] = 8, ["Fishman Captain"] = 8,
    ["Forest Pirate"] = 8, ["Mythological Pirate"] = 8, ["Jungle Pirate"] = 8, ["Musketeer Pirate"] = 8,
    ["Reborn Skeleton"] = 8, ["Living Zombie"] = 8, ["Posessed Mummy"] = 8, ["Peanut Scout"] = 8,
    ["Peanut President"] = 8, ["Ice Cream Chef"] = 8, ["Ice Cream Commander"] = 8, ["Baking Staff"] = 8,
    ["Head Baker"] = 8, ["Cocoa Warrior"] = 8, ["Chocolate Bar Battler"] = 8, ["Sweet Thief"] = 8,
    ["Candy Rebel"] = 8, ["Candy Pirate"] = 8, ["Snow Demon"] = 8, ["Isle Outlaw"] = 8, ["Island Boy"] = 8,
    ["Sun-kissed Warrior"] = 8, ["Isle Champion"] = 8, ["Serpent Hunter"] = 8, ["Skull Slayer"] = 8,
    ["Reef Bandit"] = 8, ["Coral Pirate"] = 8, ["Sea Chanter"] = 8, ["Ocean Prophet"] = 8, ["Grand Devotee"] = 8,
}

M.bosses = {
    { name = "Chef", level = 55, pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", level = 110, pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", level = 120, pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", level = 200, pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", level = 230, pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", level = 350, pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", level = 425, pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", level = 500, pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", level = 675, pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", level = 700, pos = Vector3.new(1212.4, 20.4, -1429.6) },
}
M.bosses2 = {
    { name = "Diamond", level = 750, pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", level = 850, pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", level = 1150, pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", level = 1400, pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", level = 1500, pos = Vector3.new(-26952.3, 21.5, 329.4) },
}
M.bosses3 = {
    { name = "Kilo Admiral", level = 1750, pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", level = 1875, pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", level = 2000, pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", level = 2175, pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", level = 2200, pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
}
M.sea3materials = {
    { mat = "Fish Tail",       mob = "Fishman Raider" },
    { mat = "Dragon Scale",    mob = "Dragon Crew Warrior" },
    { mat = "Gunpowder",       mob = "Pirate Millionaire" },
    { mat = "Conjured Cocoa",  mob = "Cocoa Warrior" },
    { mat = "Conjured Cocoa",  mob = "Chocolate Bar Battler" },
    { mat = "Bone",            mob = "Reborn Skeleton" },
    { mat = "Bone",            mob = "Living Zombie" },
}
M.sea2materials = {
    { mat = "Scrap Metal",    mob = "Factory Staff" },
    { mat = "Vampire Fang",   mob = "Vampire" },
    { mat = "Magma Ore",      mob = "Magma Ninja" },
    { mat = "Ectoplasm",      mob = "Ship Deckhand" },
    { mat = "Mystic Droplet", mob = "Water Fighter" },
}
M.selectedBoss = nil
M.selected = nil
M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._warn = false, false, false, false, 0
M._curKey, M._target = nil, nil
M._killCount, M._killReq, M._prevAlive = 0, 8, nil

local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

function M.playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 1
end

function M.currentList()
    local info = M._core and M._core.modules.info
    local sea = info and info.sea
    if sea == "Sea3" then return M.sea3 end
    if sea == "Sea2" then return M.sea2 end
    return M.sea1
end

function M.bestForLevel()
    local list = M.currentList()
    local lv, best = M.playerLevel(), list[1]
    for _, q in ipairs(list) do if q.level <= lv then best = q else break end end
    return best
end

function M.aliveMobs(name)
    local folder, list = workspace:FindFirstChild("Enemies"), {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if e.Name:lower() == name:lower() then
                local hum = e:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then list[#list + 1] = e end
            end
        end
    end
    return list
end

function M.nearestMob(name)
    local h, folder = hrp(), workspace:FindFirstChild("Enemies")
    if not h or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if e.Name:lower() == name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local d = (part.Position - h.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

function M.warnEnemies(want)
    if os.clock() - M._warn < 4 then return end
    M._warn = os.clock()
    local folder, seen, list = workspace:FindFirstChild("Enemies"), {}, {}
    if folder then for _, e in ipairs(folder:GetChildren()) do if not seen[e.Name] then seen[e.Name] = true; list[#list + 1] = e.Name end end end
    if M._core then M._core.warn("no '" .. want .. "' nearby; enemies:", table.concat(list, ", ")) end
end

local function isKind(t, kind)
    if kind == "Fruit" then
        local o = t:GetAttribute("OriginalName")
        return (o and tostring(o):find("-") ~= nil) or t.ToolTip == "Blox Fruit"
    end
    return t.ToolTip == kind
end
function M.equipWeapon(kind)
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (ch and hum) then return end
    local eq = ch:FindFirstChildOfClass("Tool")
    if eq and isKind(eq, kind) then return end
    for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and isKind(t, kind) then hum:EquipTool(t); return end
            end
        end
    end
end

function M.startQuest()
    local c = commF()
    if not c then return end
    local q = M.selected or M.bestForLevel()
    pcall(function() return c:InvokeServer("StartQuest", q.id, q.tier) end)
    if M._core then M._core.info("StartQuest", q.id, q.tier, q.label) end
end

function M.addPoint(stat, amount)
    local c = commF()
    if not c then return end
    stat, amount = stat or M.config.stat, amount or M.config.statAmount
    pcall(function() return c:InvokeServer("AddPoint", stat, amount) end)
    if M._core then M._core.info("AddPoint", stat, amount) end
end

local function loop(flag, fn, interval)
    if not M._core then return end
    M._core.spawn(function() while M[flag] do fn(); task.wait(interval) end end)
end

local function farmDelay(combat)
    local requested = math.max(tonumber(M.config.attackInterval) or 0.2, 0.12)
    if combat and combat.config and combat.config.fast and combat.attackDelay then
        return math.min(requested, combat.attackDelay())
    end
    return requested
end

local function restoreBroughtMob(model)
    local saved = model and M._decollided[model]
    if type(saved) == "table" then
        for part, canCollide in pairs(saved) do
            if part then pcall(function() if part.Parent then part.CanCollide = canCollide end end) end
        end
    end
    if model then M._decollided[model] = nil end
end

local function restoreBroughtMobs()
    for model in pairs(M._decollided) do restoreBroughtMob(model) end
end

-- Turning a farm mode off (or switching to another one) must also kill the
-- current teleport/guard. Before this, the char kept flying to the last farm
-- target after the toggle was switched off.
local function cancelAutoMovement()
    restoreBroughtMobs()
    local tp = M._core and M._core.modules and M._core.modules.teleport
    if tp then
        if tp.cancel then tp.cancel() end
        if tp.clearManual then tp.clearManual() end
    end
    M._target, M._anchor, M._collecting, M._bringTargets = nil, nil, false, nil
    M._stuckTicks = 0
    local h = hrp()
    if h then pcall(function() h.AssemblyLinearVelocity = Vector3.zero end) end
end

-- Keep the visible toggles in sync with the real farm flags. Without this the
-- UI could still show "ON" while the loop had already been stopped.
local function syncFarmToggles()
    local ui = M._ui
    if not (ui and ui.set) or M._syncing then return end
    M._syncing = true
    local ok, err = pcall(function()
        for _, page in ipairs({ "Farm", "Farm 2", "Farm 3" }) do
            if not M._farmOn then
                ui.set(page, "Tự farm theo cấp", false)
                ui.set(page, "Tự chọn đảo theo cấp", false)
                ui.set(page, "Farm nguyên liệu", false)
            end
            local combat = M._core.modules and M._core.modules.combat
            if combat then ui.set(page, "Đánh nhanh khi farm", combat.config.fast) end
            if not M._nearestOn then ui.set(page, "Farm quái gần", false) end
            if not M._bossOn then
                ui.set(page, "Farm trùm", false)
                ui.set(page, "Tự farm Saber", false)
            end
        end
    end)
    M._syncing = false
    if not ok and M._core then M._core.warn("farm toggle sync:", tostring(err)) end
end

function M.setStatAuto(on) M._statAuto = on; if on then loop("_statAuto", function() M.addPoint() end, 1) end end

function M._farmStep(combat, teleport, gen)
    local function active() return M._farmOn and (gen == nil or M._farmGen == gen) end
    if not active() then return end
    -- A manual teleport (island / waypoint) wins for a few seconds: do not drag the player back.
    if teleport and teleport.isManual and teleport.isManual() then task.wait(0.25); return end
    local q = M.selected or M.bestForLevel()
    if not q then task.wait(0.5); return end
    M._mobName = q.mob
    local key = q.id .. "#" .. q.tier

    local fr = M._core.modules.fruits
    local ffruit, fpart = nil, nil
    if fr and fr._collect then ffruit, fpart = fr.nearestGroundFruit(M._fruitSkip) end
    if ffruit and fpart and teleport then
        M._collecting = true
        if not (teleport.isBusy and teleport.isBusy()) then
            teleport.go(fpart.Position, false, false, 0)
        end
        M._fruitTries[ffruit] = (M._fruitTries[ffruit] or 0) + 1
        if M._fruitTries[ffruit] > 5 then M._fruitSkip[ffruit] = true end
        -- Give the fruit time to fly in before the next farm tick.
        task.wait(0.35)
        return
    end
    M._collecting = false

    local list = M.aliveMobs(q.mob)
    M._bringTargets = list
    local activeModels = {}
    for _, enemy in ipairs(list) do activeModels[enemy] = true end
    for enemy in pairs(M._decollided) do
        if not activeModels[enemy] then restoreBroughtMob(enemy) end
    end
    local curr = {}
    for _, e in ipairs(list) do curr[e] = true end
    if M._prevAlive then
        for e in pairs(M._prevAlive) do
            if not curr[e] then
                M._killCount = M._killCount + 1
                if M._core then M._core.bump("kills") end
            end
        end
    end
    M._prevAlive = curr
    if key ~= M._curKey then
        restoreBroughtMobs()
        M._curKey, M._target, M._anchor = key, nil, nil
        M._killCount, M._killReq, M._prevAlive = 0, (q.kills or M.kills[q.mob] or 8), nil
        M.startQuest()
        if not active() then return end
    elseif M._killCount >= M._killReq then
        M._killCount = 0
        M.startQuest()
        if not active() then return end
    end

    local target = M.nearestMob(q.mob)
    if target and teleport and combat then
        if target ~= M._target then M._target = target end
        local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
        local h = hrp()
        if M.config.bring then
            if not M._anchor and part and h then
                if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                    if not (teleport.isBusy and teleport.isBusy()) then
                        teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0), false, false, M.config.hoverRange)
                    end
                else
                    M._anchor = part.Position
                    if teleport then teleport.cancel() end
                end
            end
        elseif part and h then
            local dist = (part.Position - h.Position).Magnitude
            if dist > M.config.hoverRange then
                if not (teleport.isBusy and teleport.isBusy()) then
                    teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0), false, false, M.config.hoverRange)
                end
                -- Let an in-progress flight finish. Reissuing go() here would
                -- cancel and restart long trips on every farm tick.
                task.wait(0.2)
            else
                M._stuckTicks = 0
            end
        end
        local attackReady = M.config.bring and M._anchor ~= nil
            or (part and h and (part.Position - h.Position).Magnitude <= M.config.hoverRange)
        if attackReady then
            if M.config.equip then M.equipWeapon(M.config.equipType) end
            if M.config.bring then
                local brought = {}
                for _, e in ipairs(list) do
                    local hum = e:FindFirstChildOfClass("Humanoid")
                    local root = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                    if hum and hum.Health > 0 and root
                        and (root.Position - M._anchor).Magnitude <= 80 then
                        brought[#brought + 1] = e
                    end
                end
                -- Rotate the hit batch so normal melee's two-target server
                -- limit does not permanently starve mobs later in the list.
                if #brought > 1 then
                    M._bringAttackCursor = ((M._bringAttackCursor or 0) % #brought) + 1
                    local startAt = M._bringAttackCursor
                    local rotated = {}
                    for i = 0, #brought - 1 do
                        rotated[#rotated + 1] = brought[((startAt + i - 1) % #brought) + 1]
                    end
                    brought = rotated
                else
                    M._bringAttackCursor = 0
                end
                -- One registered swing hits the supported batch; rotation
                -- gives every mob a turn within the server's target cap.
                if #brought > 0 then
                    if combat.attackMany then
                        combat.attackMany(brought)
                    else
                        for _, e in ipairs(brought) do combat.attackOnce(e) end
                    end
                end
            else
                combat.attackOnce(target)
            end
            if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
        end
        task.wait(farmDelay(combat))
    elseif M.config.bring and M._anchor then
        task.wait(1)
    else
        local sp, h = M.spawns[q.mob], hrp()
        if sp and teleport and h then
            local dist = (h.Position - sp).Magnitude
            if dist > 150 then
                if not (teleport.isBusy and teleport.isBusy()) then
                    teleport.go(sp + Vector3.new(0, M.config.heightOffset, 0), false, true, 0)
                end
                task.wait(0.2)
            else
                task.wait(1.2)
            end
        else
            M.warnEnemies(q.mob)
            task.wait(farmDelay(combat))
        end
    end
end

-- _farmGen versions the loop: a restart bumps the gen so any stale loop exits on its next check.
function M._runFarmLoop()
    local gen = M._farmGen
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then combat.setupHitId() end   -- re-equip weapon -> register a valid hitId
        while M._farmOn and M._farmGen == gen do
            M._lastTick = os.clock()
            local ok, err = pcall(M._farmStep, combat, teleport, gen)
            if not ok and M._core then M._core.warn("farm step:", tostring(err)); task.wait(0.3) end
        end
    end)
end

function M.startWatchdog()
    if M._watchdogOn then return end
    M._watchdogOn = true
    M._core.spawn(function()
        while M._farmOn do
            if M._lastTick and (os.clock() - M._lastTick) > 4 then
                if M._core then M._core.warn("farm watchdog: restarting loop") end
                M._farmGen = (M._farmGen or 0) + 1
                M._lastTick = os.clock()
                M._runFarmLoop()
            end
            task.wait(2)
        end
        M._watchdogOn = false
    end)
end

function M.setFarm(on)
    on = on and true or false
    -- Idempotent: repeated UI sync must not cancel an active teleport guard.
    if (M._farmOn and true or false) == on then syncFarmToggles(); return end
    M._farmOn = on
    M._farmGen = (M._farmGen or 0) + 1
    if on then
        M._nearestOn, M._bossOn = false, false
        M._nearestGen = (M._nearestGen or 0) + 1
        M._bossGen = (M._bossGen or 0) + 1
    end
    cancelAutoMovement()
    if not M._core then syncFarmToggles(); return end
    M._curKey, M._target, M._collecting, M._anchor = nil, nil, false, nil
    M._stuckTicks = 0
    M._killCount, M._killReq, M._prevAlive = 0, 8, nil
    M._fruitSkip = setmetatable({}, { __mode = "k" })
    M._fruitTries = setmetatable({}, { __mode = "k" })
    M._decollided = setmetatable({}, { __mode = "k" })
    syncFarmToggles()
    if on and not M.selected and M._ui then M._ui.notify("Auto quest: " .. M.bestForLevel().label) end
    if on then
        M._lastTick = os.clock()
        M._runFarmLoop()
        M.startWatchdog()
    end
    M._core.info("level farm", on and "ON" or "OFF")
end

function M.setNearestFarm(on)
    on = on and true or false
    if (M._nearestOn and true or false) == on then syncFarmToggles(); return end
    local wasOn = M._nearestOn
    M._nearestOn = on
    M._nearestGen = (M._nearestGen or 0) + 1
    if on then
        M._farmOn, M._bossOn = false, false
        M._farmGen = (M._farmGen or 0) + 1
        M._bossGen = (M._bossGen or 0) + 1
    end
    cancelAutoMovement()
    if not M._core then syncFarmToggles(); return end
    syncFarmToggles()
    if on then
        M._mobName, M._anchor, M._target = nil, nil, nil
        M._stuckTicks = 0
        local gen = M._nearestGen
        M._core.spawn(function()
            local combat, teleport = M._core.modules.combat, M._core.modules.teleport
            if combat and combat.setupHitId then combat.setupHitId() end
            while M._nearestOn and M._nearestGen == gen do
                if teleport and teleport.isManual and teleport.isManual() then
                    task.wait(0.3)
                else
                    local target = combat and combat.nearest(1e9)
                    if target and teleport and combat then
                        M._target = target
                        local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                        local h = hrp()
                        if part and h and (part.Position - h.Position).Magnitude > M.config.hoverRange then
                            if not (teleport.isBusy and teleport.isBusy()) then
                                teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0), false, false, M.config.hoverRange)
                            end
                        end
                        local inRange = part and h and (part.Position - h.Position).Magnitude <= M.config.hoverRange
                        if inRange then
                            if M.config.equip then M.equipWeapon(M.config.equipType) end
                            combat.attackOnce(target)
                            if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
                        end
                    else
                        M._target = nil
                    end
                    task.wait(farmDelay(combat))
                end
            end
        end)
    end
    if on or wasOn then M._core.info("nearest farm", on and "ON" or "OFF") end
end

function M.setBossFarm(on)
    on = on and true or false
    if (M._bossOn and true or false) == on then syncFarmToggles(); return end
    local wasOn = M._bossOn
    M._bossOn = on
    M._bossGen = (M._bossGen or 0) + 1
    if on then
        M._farmOn, M._nearestOn = false, false
        M._farmGen = (M._farmGen or 0) + 1
        M._nearestGen = (M._nearestGen or 0) + 1
    end
    cancelAutoMovement()
    if not M._core then syncFarmToggles(); return end
    syncFarmToggles()
    if on then
        M._target = nil
        M._stuckTicks = 0
        local gen = M._bossGen
        M._core.spawn(function()
            local combat, teleport = M._core.modules.combat, M._core.modules.teleport
            if combat and combat.setupHitId then combat.setupHitId() end
            while M._bossOn and M._bossGen == gen do
                if teleport and teleport.isManual and teleport.isManual() then
                    task.wait(0.3)
                else
                    local b = M.selectedBoss
                    if not b then task.wait(1) else
                        local target = M.nearestMob(b.name)
                        if target then
                            M._target = target
                            local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                            local h = hrp()
                            if part and h and teleport and (part.Position - h.Position).Magnitude > M.config.hoverRange then
                                if not (teleport.isBusy and teleport.isBusy()) then
                                    teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0), false, false, M.config.hoverRange)
                                end
                            end
                            local inRange = part and h and (part.Position - h.Position).Magnitude <= M.config.hoverRange
                            if inRange and M.config.equip then M.equipWeapon(M.config.equipType) end
                            if inRange and combat then
                                combat.attackOnce(target)
                                if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
                            end
                            task.wait(farmDelay(combat))
                        else
                            M._target = nil
                            if teleport and b.pos and not (teleport.isBusy and teleport.isBusy()) then
                                teleport.go(b.pos, false, true)
                            end
                            task.wait(2)
                        end
                    end
                end
            end
        end)
    end
    if on or wasOn then
        M._core.info("boss farm", on and ("ON " .. (M.selectedBoss and M.selectedBoss.name or "")) or "OFF")
    end
end

local function entryByMob(list, mob)
    for _, q in ipairs(list) do if q.mob == mob then return q end end
end

function M.setMaterialFarm(on)
    if on then
        local list = M.currentList()
        local src = M._matMob or (list[1] and list[1].mob)
        local q = src and entryByMob(list, src)
        if not q then if M._ui then M._ui.notify("Pick a material first") end return end
        M.selected, M._curKey = q, nil
        if M._ui then M._ui.notify("Material farm: " .. src) end
    end
    M.setFarm(on)
end

function M.setAutoNextIsland(on)
    if on then M.selected, M._curKey = nil, nil end
    M.setFarm(on)
end

function M.stop()
    M._statAuto, M._farmOn, M._bossOn, M._nearestOn = false, false, false, false
    M._farmGen = (M._farmGen or 0) + 1
    M._nearestGen = (M._nearestGen or 0) + 1
    M._bossGen = (M._bossGen or 0) + 1
    cancelAutoMovement()
    syncFarmToggles()
    local h = hrp()
    if h and h.Anchored then h.Anchored = false end
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    Core.track(RunService.RenderStepped:Connect(function()
        local ok, err = pcall(function()
        if not (M._farmOn or M._bossOn or M._nearestOn) then return end
        local h = hrp()
        if not h then return end
        pcall(function()
            if h.Anchored then h.Anchored = false end
            h.AssemblyLinearVelocity = Vector3.zero
        end)
        if M._collecting then return end

        -- Never let the farm's per-frame position correction fight an active
        -- flight. That race used to cancel or overwrite the teleport motion.
        local tp = M._core and M._core.modules.teleport
        if tp and tp.isManual and tp.isManual() then return end
        if tp and tp.isBusy and tp.isBusy() then return end

        if M.config.bring and M._anchor then
            if sethiddenproperty and os.clock() - (M._bringRadiusAt or 0) >= 1 then
                M._bringRadiusAt = os.clock()
                pcall(sethiddenproperty, LP, "SimulationRadius", 112412400000)
                pcall(sethiddenproperty, LP, "MaxSimulationRadius", 112412400000)
            end
            pcall(function()
                h.CFrame = CFrame.new(M._anchor + Vector3.new(0, M.config.heightOffset, 0))
                h.AssemblyLinearVelocity = Vector3.zero
            end)
            -- Move the current quest mob set together every render frame. The
            -- earlier throttled workspace scan made each enemy appear to arrive
            -- in a separate wave and repeatedly re-scanned unrelated models.
            for _, e in ipairs(M._bringTargets or {}) do
                local ok, err = pcall(function()
                    if not (e.Parent and type(M._mobName) == "string" and e.Name:lower() == M._mobName:lower()) then
                        restoreBroughtMob(e)
                        return
                    end
                    local hum = e:FindFirstChildOfClass("Humanoid")
                    local ep = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                    if not (hum and hum.Health > 0 and ep) or (ep.Position - M._anchor).Magnitude > 1800 then
                        restoreBroughtMob(e)
                        return
                    end
                    if not M._decollided[e] then
                        local saved = {}
                        for _, bp in ipairs(e:GetDescendants()) do
                            if bp:IsA("BasePart") then
                                saved[bp] = bp.CanCollide
                                pcall(function() bp.CanCollide = false end)
                            end
                        end
                        M._decollided[e] = saved
                    end
                    ep.CFrame = CFrame.new(M._anchor)
                    ep.AssemblyLinearVelocity = Vector3.zero
                end)
                if not ok and M._core then
                    local now = os.clock()
                    if not M._bringWarnAt or now - M._bringWarnAt >= 5 then
                        M._bringWarnAt = now
                        M._core.warn("bring mob skipped one invalid enemy:", tostring(err))
                    end
                    restoreBroughtMob(e)
                end
            end
        else
            local t = M._target
            local part = t and (t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart)
            local hum = t and t:FindFirstChildOfClass("Humanoid")
            if not (part and hum and hum.Health > 0) then
                M._target, part = nil, nil          -- drop dead / despawned targets
            end
            if part and (part.Position - h.Position).Magnitude < M.config.hoverRange then
                h.CFrame = CFrame.new(part.Position + Vector3.new(0, M.config.heightOffset, 0))
                h.AssemblyLinearVelocity = Vector3.zero
            end
        end
        end)
        if not ok and M._core then
            local now = os.clock()
            if not M._renderWarnAt or now - M._renderWarnAt >= 5 then
                M._renderWarnAt = now
                M._core.warn("farm frame update recovered from:", tostring(err))
            end
        end
    end))

    local combat = Core.modules.combat

    local function buildFarm(page, mobs, bosses, saber, materials)
        UI.toggle(page, "Tự farm theo cấp", "Nhận nhiệm vụ, tìm quái phù hợp và tự đánh", false, function(s) M.setFarm(s) end)
        UI.toggle(page, "Farm quái gần", "Farm quái gần nhất, không cần nhiệm vụ", false, function(s) M.setNearestFarm(s) end)
        UI.toggle(page, "Tự chọn đảo theo cấp", "Tự farm loại quái phù hợp với cấp hiện tại", false, function(s) M.setAutoNextIsland(s) end)
        local labels = { "Tự động (theo cấp)" }
        for _, q in ipairs(mobs) do labels[#labels + 1] = q.label end
        UI.dropdown(page, "Nhiệm vụ", "Chọn quái mục tiêu; tự động sẽ dựa theo cấp", labels, function(sel)
            if sel == "Tự động (theo cấp)" then M.selected = nil
            else for _, q in ipairs(mobs) do if q.label == sel then M.selected = q; break end end end
            M._curKey = nil
        end)
        UI.slider(page, "Độ cao trên quái", "Khoảng cách đứng phía trên quái", 0, 40, M.config.heightOffset, function(v) M.config.heightOffset = v end)
        UI.toggle(page, "Gom quái", "Gom các quái nhiệm vụ ở gần vào một điểm", false, function(s)
            M.config.bring = s
            M._anchor, M._bringTargets = nil, nil
            if not s then restoreBroughtMobs() end
        end)
        UI.toggle(page, "Đánh nhanh khi farm", "Dùng nhịp đánh nhanh ổn định khi farm", combat and combat.config.fast or false, function(s)
            if combat then
                combat.config.fast = s
                if M._ui and M._ui.set then M._ui.set("PVP", "Đánh nhanh", s) end
                for _, farmPage in ipairs({ "Farm", "Farm 2", "Farm 3" }) do
                    if farmPage ~= page.Name then M._ui.set(farmPage, "Đánh nhanh khi farm", s) end
                end
            end
        end)

        UI.toggle(page, "Tự đánh quái", "Tự đánh quái gần nhất", false, function(s)
            if combat then combat.setMobAuto(s) end
        end)
        UI.slider(page, "Tầm phát hiện quái", "Khoảng cách tìm quái để đánh", 1, 400, combat and combat.config.range or 120, function(v)
            if combat then combat.config.range = v end
        end)
        UI.slider(page, "Nhịp đánh (ms)", "Khoảng nghỉ giữa các lượt đánh", 120, 500,
            math.floor(M.config.attackInterval * 1000), function(v)
                M.config.attackInterval = v / 1000
                if combat then combat.config.delay = v / 1000 end
            end)
        UI.button(page, "Bật/tắt tự dùng chiêu", "Đổi trạng thái tự dùng chiêu", function()
            local on = UI.get("PVP", "Tự dùng chiêu")
            UI.set("PVP", "Tự dùng chiêu", not on)
            UI.notify("Tự dùng chiêu " .. (on and "TẮT" or "BẬT"), 2, on and "info" or "success")
        end)

        UI.dropdown(page, "Loại vũ khí", "Chọn loại vũ khí dùng khi farm", { "Melee", "Sword", "Gun", "Fruit" }, function(s) M.config.equipType = s end)
        UI.toggle(page, "Tự trang bị", "Tự trang bị loại vũ khí đã chọn", false, function(s) M.config.equip = s end)

        UI.section(page, "TRÙM")
        local bl = {}
        for _, b in ipairs(bosses) do bl[#bl + 1] = ("%s (Lv %d)"):format(b.name, b.level) end
        UI.dropdown(page, "Chọn trùm", "Chọn trùm để farm khi hồi sinh", bl, function(sel)
            for _, b in ipairs(bosses) do if ("%s (Lv %d)"):format(b.name, b.level) == sel then M.selectedBoss = b; break end end
        end)
        UI.toggle(page, "Farm trùm", "Tự đến và đánh trùm khi hồi sinh", false, function(s) M.setBossFarm(s) end)
        if saber then
            UI.toggle(page, "Tự farm Saber", "Tự đánh Saber Expert để mở khóa Saber", false, function(s)
                if s then for _, b in ipairs(bosses) do if b.name == "Saber Expert" then M.selectedBoss = b; break end end end
                M.setBossFarm(s)
            end)
        end

        if materials then
            UI.section(page, "NGUYÊN LIỆU")
            local mlabels = {}
            for _, m in ipairs(materials) do mlabels[#mlabels + 1] = m.mat .. "  (" .. m.mob .. ")" end
            UI.dropdown(page, "Chọn nguyên liệu", "Chọn quái rơi nguyên liệu cần farm", mlabels, function(sel)
                for _, m in ipairs(materials) do if (m.mat .. "  (" .. m.mob .. ")") == sel then M._matMob = m.mob; break end end
            end)
            UI.toggle(page, "Farm nguyên liệu", "Farm quái rơi nguyên liệu đã chọn", false, function(s) M.setMaterialFarm(s) end)
        end

        UI.section(page, "CHỈ SỐ")
        UI.dropdown(page, "Chỉ số", "Chọn chỉ số muốn cộng", M.stats, function(s) M.config.stat = s end)
        UI.slider(page, "Số điểm mỗi lần", "Điểm cộng trong mỗi lượt", 1, 100, M.config.statAmount, function(v) M.config.statAmount = v end)
        UI.toggle(page, "Tự cộng điểm", "Liên tục cộng điểm còn trống", false, function(s) M.setStatAuto(s) end)
    end

    buildFarm(UI.page("Farm"), M.sea1, M.bosses, true, nil)
    buildFarm(UI.page("Farm 2"), M.sea2, M.bosses2, false, M.sea2materials)
    buildFarm(UI.page("Farm 3"), M.sea3, M.bosses3, false, M.sea3materials)

    Core.register("farm", M)
    return M
end

return M
end)()

genv.__HERO_PLAYER = (function()
-- Player: ESP, mobility (NoClip / Walk on Water / Speed / Jump), Haki keep-on, Anti-AFK.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M._esp = {}
M._espOn = false
M.config = {
    noclip = false, walkWater = false, speedOn = false, walkSpeed = 50, jumpOn = false, jumpPower = 120,
    ken = false, buso = false,
    antiAfk = true,
    espRange = 1500, espHealth = true,
}
M._platform, M._hakiRunning = nil, false

local function hrp(ch) return ch and ch:FindFirstChild("HumanoidRootPart") end
local function myHrp() return LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") end
local function myHum() return LP.Character and LP.Character:FindFirstChildOfClass("Humanoid") end

local function makeEsp(ch)
    local hl = Instance.new("Highlight")
    hl.FillColor = Color3.fromRGB(255, 80, 100)
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = 0.6
    hl.Adornee = ch; hl.Parent = ch
    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.fromOffset(150, 42); bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = ch:FindFirstChild("HumanoidRootPart") or ch; bb.Parent = ch
    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1; lbl.Size = UDim2.new(1, 0, 0, 22)
    lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11; lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.TextStrokeTransparency = 0.35; lbl.Parent = bb
    local barBg = Instance.new("Frame")
    barBg.BackgroundColor3 = Color3.fromRGB(20, 20, 24); barBg.BorderSizePixel = 0
    barBg.Size = UDim2.fromOffset(110, 4); barBg.Position = UDim2.new(0.5, -55, 0, 27)
    barBg.Parent = bb
    local bar = Instance.new("Frame")
    bar.BackgroundColor3 = Color3.fromRGB(80, 220, 130); bar.BorderSizePixel = 0
    bar.Size = UDim2.fromScale(1, 1); bar.Parent = barBg
    return { hl = hl, bb = bb, lbl = lbl, bar = bar, barBg = barBg, char = ch }
end

function M.others()
    local t = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then t[#t + 1] = p end
    end
    return t
end

function M.setESP(on)
    M._espOn = on
    if not on then
        for _, e in pairs(M._esp) do pcall(function() e.hl:Destroy(); e.bb:Destroy() end) end
        M._esp = {}
    end
end

local function remotes() return RS:FindFirstChild("Remotes") end
function M.hakiLoop()
    if M._hakiRunning or not M._core then return end
    M._hakiRunning = true
    M._core.spawn(function()
        while M.config.ken or M.config.buso do
            local ch = LP.Character
            local r = remotes()
            if ch and r then
                local kenOn = LP:GetAttribute("KenActive") or ch:GetAttribute("KenActive")
                local busoOn = ch:GetAttribute("BusoEnabled") or LP:GetAttribute("BusoEnabled")
                if M.config.ken and not kenOn then
                    local ce = r:FindFirstChild("CommE")
                    if ce then pcall(function() ce:FireServer("Ken", true) end) end
                end
                if M.config.buso and not busoOn then
                    local cf = r:FindFirstChild("CommF_")
                    if cf then pcall(function() cf:InvokeServer("Buso") end) end
                end
            end
            task.wait(0.5)
        end
        M._hakiRunning = false
    end)
end
function M.setKen(on)
    M.config.ken = on
    if on then M.hakiLoop()
    else
        local r = remotes(); local ce = r and r:FindFirstChild("CommE")
        if ce and LP:GetAttribute("KenActive") then pcall(function() ce:FireServer("Ken", false) end) end
    end
end
function M.setBuso(on)
    M.config.buso = on
    if on then M.hakiLoop()
    else
        local ch = LP.Character; local r = remotes(); local cf = r and r:FindFirstChild("CommF_")
        if ch and cf and ch:GetAttribute("BusoEnabled") then pcall(function() cf:InvokeServer("Buso") end) end
    end
end

function M.setAntiAfk(on) M.config.antiAfk = on and true or false end

function M.stop()
    M.setESP(false)
    M.config.ken, M.config.buso = false, false
    if M._platform then M._platform:Destroy(); M._platform = nil end
    local h = myHum()
    if h then h.WalkSpeed = 16 end
end

function M.init(Core, UI)
    M._core = Core

    local VirtualUser = game:GetService("VirtualUser")
    Core.track(LP.Idled:Connect(function()
        if not M.config.antiAfk then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))

    local page = UI.page("Player")

    UI.toggle(page, "Player ESP", "Highlight players and show distance", true, function(s) M.setESP(s) end)
    UI.slider(page, "ESP range", "Hide nametags beyond this distance", 100, 5000, M.config.espRange, function(v) M.config.espRange = v end)
    UI.toggle(page, "Show health bar", "Draw a health bar under each nametag", M.config.espHealth, function(s) M.config.espHealth = s end)

    UI.section(page, "MOBILITY")
    UI.toggle(page, "NoClip", "Walk through walls", false, function(s) M.config.noclip = s end)
    UI.toggle(page, "Walk on Water", "Invisible platform over water", true, function(s) M.config.walkWater = s end)
    UI.toggle(page, "Speed boost", "Faster walk speed", false, function(s) M.config.speedOn = s end)
    UI.slider(page, "Walk speed", "Speed value", 16, 300, M.config.walkSpeed, function(v) M.config.walkSpeed = v end)
    UI.toggle(page, "Super jump", "Higher jump", false, function(s) M.config.jumpOn = s end)
    UI.slider(page, "Jump power", "Jump value", 50, 500, M.config.jumpPower, function(v) M.config.jumpPower = v end)

    UI.section(page, "HAKI")
    UI.toggle(page, "Auto Ken", "Keep Observation Haki on (must be unlocked)", true, function(s) M.setKen(s) end)
    UI.toggle(page, "Auto Buso", "Keep Armament Haki on (must be unlocked)", true, function(s) M.setBuso(s) end)

    UI.section(page, "UTILITY")
    UI.toggle(page, "Anti-AFK", "Prevent the 20-min idle kick (on by default)", true, function(s) M.setAntiAfk(s) end)

    Core.track(RunService.Heartbeat:Connect(function()
        if not M._espOn then return end
        local mh = myHrp()
        for _, p in ipairs(M.others()) do
            local ch = p.Character
            if ch then
                local e = M._esp[p]
                if e and e.char ~= ch then pcall(function() e.hl:Destroy(); e.bb:Destroy() end); e, M._esp[p] = nil, nil end
                if not e then e = makeEsp(ch); M._esp[p] = e end
                local h = hrp(ch)
                local hum = ch:FindFirstChildOfClass("Humanoid")
                local d = (h and mh) and math.floor((h.Position - mh.Position).Magnitude) or 0
                e.bb.Enabled = d <= (M.config.espRange or 1500)
                e.lbl.Text = (p.DisplayName or p.Name) .. "  •  " .. d .. "m"
                e.barBg.Visible = M.config.espHealth
                if hum and hum.MaxHealth > 0 then
                    local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                    e.bar.Size = UDim2.fromScale(ratio, 1)
                    e.bar.BackgroundColor3 = Color3.fromRGB(80 + 175 * (1 - ratio), 70 + 150 * ratio, 90)
                end
            end
        end
    end))

    Core.track(RunService.Stepped:Connect(function()
        if not M.config.noclip then return end
        local ch = LP.Character
        if ch then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
        end
    end))

    -- RenderStepped runs after the game's own controller, so our values win the frame.
    Core.track(RunService.RenderStepped:Connect(function()
        local h = myHum()
        if h then
            if M.config.speedOn then h.WalkSpeed = M.config.walkSpeed end
            if M.config.jumpOn then h.UseJumpPower = true; h.JumpPower = M.config.jumpPower end
        end
    end))

    Core.track(RunService.Heartbeat:Connect(function()
        local hp = myHrp()
        local h = myHum()
        -- Pause the platform while farming: Sea 3 submerged islands are underwater, and the
        -- platform would shove the character back up to the surface, away from the mobs.
        local farm = M._core and M._core.modules.farm
        local farming = farm and (farm._farmOn or farm._bossOn or farm._nearestOn)
        if M.config.walkWater and not farming and hp and h then
            local swimming = (h:GetState() == Enum.HumanoidStateType.Swimming)
            if swimming and not M._platform then
                M._platform = Instance.new("Part")
                M._platform.Size = Vector3.new(30, 1, 30); M._platform.Anchored = true
                M._platform.CanCollide = true; M._platform.Transparency = 1; M._platform.Parent = workspace
                M._waterY = hp.Position.Y - 1
            end
            if M._platform then
                M._platform.Position = Vector3.new(hp.Position.X, M._waterY, hp.Position.Z)
                if hp.Position.Y < M._waterY + 1 then
                    hp.CFrame = CFrame.new(hp.Position.X, M._waterY + 3, hp.Position.Z)
                end
            end
        elseif M._platform then
            M._platform:Destroy(); M._platform = nil
        end
    end))

    Core.register("player", M)
    return M
end

return M
end)()

genv.__HERO_FRUITS = (function()
-- Fruits: devil-fruit finder/teleport + gacha rolls.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M.config = { chestCooldown = 3.5, randomCooldown = 90, storePoll = 3, storeHandPoll = 2 }
function M._setStatus(_) end
M.FRUITS = {
    "Barrier", "Blade", "Blizzard", "Bomb", "Buddha", "Chop", "Control", "Creation", "Dark",
    "Diamond", "Door", "Dough", "Dragon", "Eagle", "Falcon", "Flame", "Gas", "Ghost", "Gravity",
    "Ice", "Kilo", "Kitsune", "Leopard", "Light", "Lightning", "Love", "Magma", "Mammoth",
    "Mochi", "Pain", "Paw", "Phoenix", "Portal", "Quake", "Revive", "Rocket", "Rubber", "Rumble",
    "Sand", "Shadow", "Smoke", "Sound", "Spider", "Spike", "Spin", "Spirit", "Spring", "String",
    "T-Rex", "Venom", "Yeti",
}
M.selectedFruit = nil
M._fruitEsp, M._collect, M._snipe, M._store, M._random = false, false, false, false, false
M._chestOn, M._chestEspOn, M._chestEsp, M._collected, M._fruitEspMap = false, false, {}, {}, {}

local fireprompt = fireproximityprompt or function() end

local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end
local function teleport() return M._core and M._core.modules.teleport end
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end

function M.getStock()
    local c = commF()
    if not c then return {} end
    local ok, map = pcall(function() return c:InvokeServer("GetFruits", false) end)
    return (ok and type(map) == "table") and map or {}
end

function M.fruitNames()
    local names = table.clone(M.FRUITS)
    table.sort(names)
    return names
end

function M.buy(name)
    local c = commF()
    if not (c and name) then return end
    local ok, res = pcall(function() return c:InvokeServer("PurchaseRawFruit", name, false) end)
    if M._core then M._core.info("PurchaseRawFruit", name, "ok=" .. tostring(ok), "res=" .. tostring(res)) end
    return res
end

function M.setSnipe(on)
    M._snipe = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._snipe do
            if M.selectedFruit then
                for _, v in pairs(M.getStock()) do
                    if type(v) == "table" and v.OnSale and v.ColorName == M.selectedFruit then
                        M.buy(v.ColorName)
                        if M._ui then M._ui.notify("Sniped: " .. v.ColorName) end
                    end
                end
            end
            task.wait(M.config.storePoll)
        end
    end)
end

function M.storeHeld()
    local c = commF()
    if not c then return end
    local pools = {}
    if LP.Character then pools[#pools + 1] = LP.Character end
    local bp = LP:FindFirstChild("Backpack")
    if bp then pools[#pools + 1] = bp end
    for _, pool in ipairs(pools) do
        for _, t in ipairs(pool:GetChildren()) do
            if t:IsA("Tool") then
                local orig = t:GetAttribute("OriginalName")
                if orig and tostring(orig):find("-") then
                    pcall(function() c:InvokeServer("StoreFruit", orig, t) end)
                    if M._core then M._core.info("StoreFruit", orig) end
                end
            end
        end
    end
end

function M.setStore(on)
    M._store = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._store do M.storeHeld(); task.wait(M.config.storeHandPoll) end
    end)
end

local function dealerName()
    local info = M._core and M._core.modules.info
    return (info and info.sea == "Sea2") and "AdvancedFruitDealer" or "FruitDealer"
end

function M.openDealer()
    local ok, err = pcall(function()
        require(RS.Controllers.UI.FruitShop):Open(dealerName())
    end)
    if not ok and M._core then M._core.warn("openDealer failed:", tostring(err)) end
    if not ok and M._ui then M._ui.notify("Dealer menu unavailable") end
end

function M.awakenAll()
    local c = commF()
    if not c then return end
    local bought = 0
    for _ = 1, 30 do
        local ok, v = pcall(function() return c:InvokeServer("Awakener", "Awaken") end)
        if ok and v == 1 then bought = bought + 1 else break end
        task.wait(0.25)
    end
    if M._ui then M._ui.notify(bought > 0 and ("Awakened " .. bought .. " ability(ies)") or "Nothing to awaken (need fragments / equipped fruit)") end
    if M._core then M._core.info("Awaken all", "count=" .. bought) end
end

function M.openAwakening()
    local c = commF()
    if c then pcall(function() c:InvokeServer("AwakeningChanger", "Check") end) end
    local ok = pcall(function() require(RS.Controllers.UI.Awakening):Open() end)
    if M._ui then M._ui.notify(ok and "Awakening menu opened" or "Awaken needs a raid (see logs)") end
    if M._core then M._core.info("Awakening", "open ok=" .. tostring(ok)) end
end

local function gachaRF()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/GachaNetworkRF")
end

function M.rollGacha()
    local rf = gachaRF()
    if not rf then if M._core then M._core.warn("GachaNetworkRF not found") end return end
    local p = table.pack(pcall(function() return rf:InvokeServer({ Context = "Purchase", BoxName = "ZiolesGacha" }) end))
    if M._core then
        local parts = {}
        for i = 2, p.n do parts[#parts + 1] = tostring(p[i]) end
        M._core.info("Gacha result:", table.concat(parts, " | "))
    end
    return p
end

function M.setRandom(on)
    M._random = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._random do
            local ok, p = pcall(M.rollGacha)
            if M._ui then M._ui.notify("Fruit gacha roll") end
            local cd = M.config.randomCooldown
            if ok and p then
                for i = 2, p.n do
                    if type(p[i]) == "number" and p[i] > 3 then cd = math.clamp(math.floor(p[i]), 30, 300); break end
                end
            end
            while M._random and cd > 0 do
                M._setStatus(("Gacha: next roll in %ds"):format(cd))
                task.wait(1); cd = cd - 1
            end
        end
        M._setStatus("Gacha: off")
    end)
end

local function fruitPart(f)
    return f:FindFirstChild("Handle") or f:FindFirstChildWhichIsA("BasePart")
end
function M.groundFruits()
    local t = {}
    for _, c in ipairs(workspace:GetChildren()) do
        if c:IsA("Tool") and (c:GetAttribute("OriginalName") or c.Name:find("-")) and fruitPart(c) then
            t[#t + 1] = c
        end
    end
    return t
end

function M.setFruitESP(on)
    M._fruitEsp = on
    if not on then
        for _, e in pairs(M._fruitEspMap) do pcall(function() e.hl:Destroy(); e.bb:Destroy() end) end
        M._fruitEspMap = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        while M._fruitEsp do
            local live, h = {}, hrp()
            for _, f in ipairs(M.groundFruits()) do
                local part = fruitPart(f)
                if part then
                    live[f] = true
                    local e = M._fruitEspMap[f]
                    if not e then
                        local hl = Instance.new("Highlight")
                        hl.FillColor = Color3.fromRGB(120, 220, 255)
                        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                        hl.Adornee = part; hl.Parent = part
                        local bb = Instance.new("BillboardGui")
                        bb.Size = UDim2.fromOffset(150, 20); bb.StudsOffset = Vector3.new(0, 2.5, 0)
                        bb.AlwaysOnTop = true; bb.Adornee = part; bb.Parent = part
                        local lbl = Instance.new("TextLabel")
                        lbl.BackgroundTransparency = 1; lbl.Size = UDim2.fromScale(1, 1)
                        lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 13
                        lbl.TextColor3 = Color3.fromRGB(120, 220, 255); lbl.TextStrokeTransparency = 0.4
                        lbl.Parent = bb
                        e = { hl = hl, bb = bb, lbl = lbl, part = part }
                        M._fruitEspMap[f] = e
                    end
                    local d = h and math.floor((part.Position - h.Position).Magnitude) or 0
                    e.lbl.Text = ("%s  %dm"):format(f.Name, d)
                end
            end
            for f, e in pairs(M._fruitEspMap) do
                if not live[f] then pcall(function() e.hl:Destroy(); e.bb:Destroy() end); M._fruitEspMap[f] = nil end
            end
            task.wait(0.5)
        end
    end)
end

function M.setFruitNotify(on)
    M._fruitNotifyOn = on and true or false
    M._knownFruits = {}
    if not (M._fruitNotifyOn and M._core) then return end
    M._core.spawn(function()
        while M._fruitNotifyOn do
            local live = {}
            for _, f in ipairs(M.groundFruits()) do
                live[f] = true
                if not M._knownFruits[f] then
                    M._knownFruits[f] = true
                    local label = tostring(f:GetAttribute("OriginalName") or f.Name)
                    if M._ui then M._ui.notify("Fruit spawned: " .. label, 4, "success") end
                    if M._core then M._core.info("fruit notifier:", label) end
                end
            end
            for f in pairs(M._knownFruits) do
                if not live[f] then M._knownFruits[f] = nil end
            end
            task.wait(1.5)
        end
    end)
end

function M.stockSummary()
    local stock = M.getStock()
    local onSale, names = 0, {}
    for _, v in pairs(stock) do
        if type(v) == "table" and v.OnSale then
            onSale = onSale + 1
            names[#names + 1] = tostring(v.ColorName or "?")
        end
    end
    local msg = onSale > 0 and (("%d on sale: %s"):format(onSale, table.concat(names, ", "))) or "Stock: nothing on sale"
    if M._ui then M._ui.notify(msg, 4, onSale > 0 and "success" or "warn") end
    if M._core then M._core.info("fruit stock:", msg) end
end

function M.nearestGroundFruit(skip)
    local h = hrp()
    local best, bestPart, bestD
    for _, f in ipairs(M.groundFruits()) do
        local p = fruitPart(f)
        if p and not (skip and skip[f]) then
            local d = h and (p.Position - h.Position).Magnitude or 0
            if not bestD or d < bestD then best, bestPart, bestD = f, p, d end
        end
    end
    return best, bestPart
end

function M.collectNearestOnce()
    local tp = teleport()
    local f, part = M.nearestGroundFruit()
    if tp and part then
        tp.go(part.Position)
        if M._core then M._core.info("fruit collect", f.Name) end
        return true
    end
    return false
end

function M.setCollect(on)
    M._collect = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._collect do
            local farm = M._core.modules.farm
            if farm and farm._farmOn then
                task.wait(0.5)
            elseif M.collectNearestOnce() then
                task.wait(0.5)
            else
                task.wait(0.8)
            end
        end
    end)
end

function M.chests()
    local t = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and (d.Name:match("^Chest%d*$") or d.Name == "SilverChest") then
            local ok, piv = pcall(function() return d:GetPivot().Position end)
            if ok then t[#t + 1] = { model = d, pos = piv } end
        end
    end
    return t
end

function M.setChestFarm(on)
    M._chestOn, M._collected = on, {}
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._chestOn do
            local tp, h = teleport(), hrp()
            if not (tp and h) then task.wait(1) else
                local pending = {}
                for _, ch in ipairs(M.chests()) do if not M._collected[ch.model] then pending[#pending + 1] = ch end end
                if #pending == 0 then
                    if M._ui then M._ui.notify("No chest to collect") end
                    M._collected = {}; task.wait(3)
                else
                    table.sort(pending, function(a, b) return (a.pos - h.Position).Magnitude < (b.pos - h.Position).Magnitude end)
                    local ch = pending[1]
                    local dist = (ch.pos - h.Position).Magnitude
                    tp.go(ch.pos + Vector3.new(0, 3, 0))
                    task.wait(math.clamp(dist / 100, 0.2, 8) + 0.3)
                    M._collected[ch.model] = true
                    if M._core then M._core.info("chest ->", ch.model.Name) end
                    task.wait(M.config.chestCooldown)
                end
            end
        end
    end)
end

function M.setChestESP(on)
    M._chestEspOn = on
    if not on then
        for _, hl in pairs(M._chestEsp) do pcall(function() hl:Destroy() end) end
        M._chestEsp = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        local first = true
        while M._chestEspOn do
            local list = M.chests()
            if first and M._ui then M._ui.notify(#list .. " chest(s) found"); first = false end
            for _, ch in ipairs(list) do
                if not M._chestEsp[ch.model] then
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(255, 210, 60)
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.Adornee = ch.model; hl.Parent = ch.model
                    M._chestEsp[ch.model] = hl
                end
            end
            task.wait(2)
        end
    end)
end

function M.stop()
    M._fruitEsp, M._collect, M._snipe, M._store, M._random, M._chestOn = false, false, false, false, false, false
    M._fruitNotifyOn, M._knownFruits = false, {}
    M.setFruitESP(false); M.setChestESP(false)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local fp = UI.page("Fruit")
    UI.toggle(fp, "Fruit ESP", "Highlight fruits on the ground", false, function(s) M.setFruitESP(s) end)
    UI.toggle(fp, "Fruit notifier", "Toast + log whenever a new fruit spawns nearby", false, function(s) M.setFruitNotify(s) end)
    UI.toggle(fp, "Grab Fruit", "Pick up the nearest ground fruit", false, function(s) M.setCollect(s) end)
    UI.toggle(fp, "Fruit Store", "Auto-store fruits in your bar", false, function(s) M.setStore(s) end)
    UI.button(fp, "Store held fruits now", "Move every fruit in your bag into storage", function() M.storeHeld(); UI.notify("Fruit storage requested", 2, "success") end)

    UI.section(fp, "DEALER")
    local names = M.fruitNames()
    if #names == 0 then names = { "(open dealer / retry)" } end
    UI.dropdown(fp, "Fruit", "Fruit to snipe in the store", names, function(sel) M.selectedFruit = sel end)
    UI.toggle(fp, "Fruit snipe", "Buy the selected fruit when on sale", false, function(s) M.setSnipe(s) end)
    UI.toggle(fp, "Auto Random Fruit", "Roll the fruit gacha (Zioles) on cooldown", false, function(s) M.setRandom(s) end)
    UI.button(fp, "Fruit stock", "Open the in-game dealer menu (sea-aware)", function() M.openDealer() end)
    UI.button(fp, "Check stock summary", "Log every fruit currently on sale", function() M.stockSummary() end)
    UI.button(fp, "Awaken all abilities", "Buy every awakening for your held fruit (uses fragments)", function() M.awakenAll() end)
    UI.button(fp, "Awaken menu", "Open the awakening menu (full awaken needs a raid)", function() M.openAwakening() end)
    local gStat = UI.section(fp, "Gacha: off")
    local gLbl = gStat and gStat:FindFirstChildWhichIsA("TextLabel")
    function M._setStatus(t) if gLbl then gLbl.Text = t end end

    local mp = UI.page("Farm")
    UI.section(mp, "CHESTS")
    UI.toggle(mp, "Chest ESP", "Highlight chests on the map", false, function(s) M.setChestESP(s) end)
    UI.toggle(mp, "Auto collect chests", "Teleport chest to chest (nearest first)", false, function(s) M.setChestFarm(s) end)

    Core.register("fruits", M)
    return M
end

return M
end)()

genv.__HERO_SHOP = (function()
-- Shop: per-sea dealers, auto-buy legendary swords (Rengoku/Oroshi/Shizu).
local RS = game:GetService("ReplicatedStorage")

local M = {}
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end

function M.buy(action, arg)
    local c = commF()
    if not c then return end
    local ok, res = pcall(function()
        if arg ~= nil then return c:InvokeServer(action, arg) else return c:InvokeServer(action) end
    end)
    if M._core then M._core.info("Shop", action, tostring(arg), "ok=" .. tostring(ok), "res=" .. tostring(res)) end
    if M._ui then
        M._ui.notify(ok and ("Buy " .. tostring(arg or action) .. " (res " .. tostring(res) .. ")") or "Shop error")
    end
end

M.swords = {
    "Katana", "Cutlass", "Iron Mace", "Dual Katana", "Bisento", "Pipe",
    "Dual-Headed Blade", "Soul Cane", "Dark Dagger", "Twin Hooks", "Longsword",
}
M.guns = { "Slingshot", "Refined Slingshot", "Flintlock", "Musket", "Cannon" }
M.styles = {
    { "Black Leg", "BuyBlackLeg" }, { "Electro", "BuyElectro" },
    { "Fishman Karate", "BuyFishmanKarate" }, { "Superhuman", "BuySuperhuman" },
}
M.haki = { "Buso", "Ken", "Geppo", "Soru" }
M.items = { "Black Cape", "Swordsman Hat", "Tomoe Ring" }

M.sea2 = {
    swords = { "Triple Katana" },
    guns = { "Dual Flintlock", "Refined Slingshot" },
    styles = {
        { "Death Step", "BuyDeathStep" }, { "Sharkman Karate", "BuySharkmanKarate" },
        { "Electric Claw", "BuyElectricClaw" }, { "Superhuman", "BuySuperhuman" },
    },
    haki = {},
    items = { "Swan Glasses", "Ghoul Mask", "Musketeer Hat", "Zebra Cap", "Warrior Helmet", "Marine Cap", "Black Spikey Coat" },
}

M.legendary = { "Shark Saw", "Saddi", "Pole (1st Form)" }
M._legendaryWant = "Any"

M.sea3 = {
    swords = {},
    guns = {},
    styles = {
        { "Dragon Talon", "BuyDragonTalon" }, { "Godhuman", "BuyGodhuman" }, { "Sanguine Art", "BuySanguineArt" },
    },
    haki = {},
    items = { "Ghoul Mask", "Pale Scarf", "Dark Coat", "Holy Crown", "Warrior Helmet" },
}

function M.legendaryOnSale()
    local c = commF()
    if not c then return nil end
    local ok, name = pcall(function() return c:InvokeServer("LegendarySwordDealer", "1") end)
    return ok and name or nil
end
function M.buyLegendary()
    local c = commF()
    if not c then return end
    return select(2, pcall(function() return c:InvokeServer("LegendarySwordDealer", "2") end))
end

function M.setAutoLegendary(on)
    M._legendaryOn = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._legendaryOn do
            local name = M.legendaryOnSale()
            if name and (M._legendaryWant == "Any" or name == M._legendaryWant) then
                local res = M.buyLegendary()
                if M._core then M._core.info("LegendarySword", name, "res=" .. tostring(res)) end
                if res == 1 then
                    if M._ui then M._ui.notify("Bought legendary: " .. name) end
                elseif res == 2 then
                    if M._ui then M._ui.notify("Already own: " .. name) end
                    M._legendaryOn = false
                    if M._legendaryToggle then M._legendaryToggle.Set(false) end
                end
            end
            task.wait(4)
        end
    end)
end

M.iceCastle = Vector3.new(6062.3, 155.3, -6880.9)
M._rengokuOn = false

local function rengokuDetection()
    local chest = workspace:FindFirstChild("RengokuChest", true)
    if not chest then
        local ice = workspace:FindFirstChild("IceCastle", true) or workspace:FindFirstChild("Ice Castle", true)
        chest = ice and ice:FindFirstChild("RengokuChest", true)
    end
    if not chest then return nil end
    local det = chest:FindFirstChild("Detection", true)
    local part = det or (chest:IsA("BasePart") and chest) or chest:FindFirstChildWhichIsA("BasePart")
    return part
end

function M.setRengoku(on)
    M._rengokuOn = on and true or false
    if not (M._rengokuOn and M._core) then return end
    local c = commF()
    if not c then if M._ui then M._ui.notify("Remote missing") end return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._rengokuOn do
            local part = rengokuDetection()
            if part then
                if tp then tp.go(part.Position + Vector3.new(0, 2, 0)) end
                task.wait(0.8)
                local ok, res = pcall(function() return c:InvokeServer("OpenRengoku") end)
                if M._core then M._core.info("OpenRengoku", "ok=" .. tostring(ok), tostring(res)) end
                if ok and res then
                    if M._ui then M._ui.notify("Rengoku chest opened") end
                    M._rengokuOn = false
                    if M._rengokuToggle then M._rengokuToggle.Set(false) end
                    return
                end
            else
                if tp then tp.go(M.iceCastle + Vector3.new(0, 40, 0)) end
                if M._ui then M._ui.notify("Locating Rengoku chest...") end
            end
            task.wait(1.5)
        end
    end)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local function buildShop(page, d)
        if #d.swords > 0 then
            UI.section(page, "SWORDS")
            for _, s in ipairs(d.swords) do UI.button(page, s, "Buy this sword", function() M.buy("BuyItem", s) end) end
        end
        if #d.guns > 0 then
            UI.section(page, "GUNS")
            for _, g in ipairs(d.guns) do UI.button(page, g, "Buy this gun", function() M.buy("BuyItem", g) end) end
        end
        if #d.styles > 0 then
            UI.section(page, "FIGHTING STYLES")
            for _, st in ipairs(d.styles) do UI.button(page, st[1], "Buy this style", function() M.buy(st[2], true) end) end
        end
        if #d.haki > 0 then
            UI.section(page, "HAKI & MOVEMENT")
            for _, h in ipairs(d.haki) do UI.button(page, h, "Buy " .. h, function() M.buy("BuyHaki", h) end) end
        end
        if #d.items > 0 then
            UI.section(page, "ACCESSORIES")
            for _, it in ipairs(d.items) do UI.button(page, it, "Buy this item", function() M.buy("BuyItem", it) end) end
        end
    end

    local function buildLegendary(page)
        UI.section(page, "LEGENDARY SWORD (random dealer)")
        local want = { "Any" }
        for _, s in ipairs(M.legendary) do want[#want + 1] = s end
        UI.dropdown(page, "Legendary target", "Which sword to buy (Any = whatever is on sale)", want, function(sel) M._legendaryWant = sel end)
        UI.button(page, "Buy now (if present)", "Buy the sword on sale right now", function()
            local name = M.legendaryOnSale()
            if not name then UI.notify("Legendary dealer not available"); return end
            if M._legendaryWant ~= "Any" and name ~= M._legendaryWant then UI.notify("On sale: " .. name .. " (not your target)"); return end
            local res = M.buyLegendary()
            UI.notify(res == 1 and ("Bought: " .. name) or res == 0 and "Not enough money" or res == 2 and "Already owned" or "Gone")
        end)
        M._legendaryToggle = UI.toggle(page, "Auto Buy Legendary Sword", "Poll the random dealer and buy when it appears", false, function(s) M.setAutoLegendary(s) end)
    end

    buildShop(UI.page("Shop"), { swords = M.swords, guns = M.guns, styles = M.styles, haki = M.haki, items = M.items })

    local shop2 = UI.page("Shop 2")
    if shop2 then
        buildShop(shop2, M.sea2)
        buildLegendary(shop2)
        UI.section(shop2, "SPECIAL SWORDS")
        M._rengokuToggle = UI.toggle(shop2, "Auto Rengoku", "Go to the Ice Castle chest and open it (auto-off when done)", false, function(s) M.setRengoku(s) end)
    end

    local shop3 = UI.page("Shop 3")
    if shop3 then
        buildShop(shop3, M.sea3)
        buildLegendary(shop3)
    end

    Core.register("shop", M)
    return M
end

return M
end)()

genv.__HERO_EVENTS = (function()
-- Events: raid automation + sea events (Sea 2 / Sea 3).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TPS = game:GetService("TeleportService")
local LP = Players.LocalPlayer

local M = {}
M.config = { element = "Flame" }
M._raidOn, M._inRaid, M._clearing = false, false, false
M.raidLoc = {
    Sea2 = { tube = Vector3.new(-6546.1, 310.5, -4767.7), button = Vector3.new(-6530.7, 304.8, -4798.4) },
    Sea3 = { tube = Vector3.new(-5010.1, 315.0, -2816.5), button = Vector3.new(-5010.1, 315.0, -2816.5) },
}
function M.currentRaidLoc()
    local info = M._core and M._core.modules.info
    return M.raidLoc[(info and info.sea) or "Sea2"] or M.raidLoc.Sea2
end
M.elements = {
    "Flame", "Ice", "Quake", "Dark", "Light", "Sand", "Magma", "Rumble", "Buddha", "Paw",
    "Gravity", "Dough", "Shadow", "Venom", "Control", "Spirit", "Bomb", "Spike", "Blizzard", "Phoenix",
}

function M._status(_) end
local fireprompt = fireproximityprompt or function() end
local fireclick = fireclickdetector or function() end
local firetouch = firetouchinterest or function() end
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function spiritTree() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("SpiritTree") end
local function raidsEvent() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("Raids") end
local function hintRF()
    local mods = RS:FindFirstChild("Modules"); local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/RequestNextRaidHint")
end
local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

function M.raidHint()
    local rf = hintRF(); if not rf then return end
    local ok, res = pcall(function() return rf:InvokeServer() end)
    return ok and type(res) == "table" and res or nil
end
local function isChip(t)
    return t:IsA("Tool") and (t.Name:find("Microchip") or tostring(t:GetAttribute("OriginalName") or ""):find("Microchip"))
end
local function chipTool()
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then for _, t in ipairs(pool:GetChildren()) do if isChip(t) then return t end end end
    end
end
local function chipEquipped()
    local ch = LP.Character
    if ch then for _, t in ipairs(ch:GetChildren()) do if isChip(t) then return true end end end
    return false
end
local function equipChip()
    if chipEquipped() then return true end
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local chip = chipTool()
    if not (hum and chip) then return false end
    for _ = 1, 4 do
        pcall(function() hum:EquipTool(chip) end)
        if not chipEquipped() then pcall(function() chip.Parent = ch end) end
        task.wait(0.15)
        if chipEquipped() then return true end
    end
    return chipEquipped()
end
local function firePromptsNear(pos, radius)
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local part = d.Parent
            local pp = part and part:IsA("BasePart") and part.Position
            if pp and (pp - pos).Magnitude <= (radius or 30) then pcall(fireprompt, d); n = n + 1 end
        end
    end
    return n
end
local function triggerAround(pos, radius)
    radius = radius or 30
    local h = hrp()
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        local ok = false
        if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("TouchTransmitter") then
            local part = d:FindFirstAncestorWhichIsA("BasePart") or (d.Parent and d.Parent:IsA("BasePart") and d.Parent)
            if part and (part.Position - pos).Magnitude <= radius then ok = true
                if d:IsA("ProximityPrompt") then pcall(fireprompt, d)
                elseif d:IsA("ClickDetector") then pcall(fireclick, d)
                elseif d:IsA("TouchTransmitter") and h then
                    pcall(firetouch, part, h, 0); task.wait(0.05); pcall(firetouch, part, h, 1)
                end
                n = n + 1
            end
        end
    end
    return n
end
function M.raidCheck()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Check") end)
    if M._core then M._core.info("RaidsNpc Check", "ok=" .. tostring(ok), tostring(v)) end
    return ok and v
end
function M.buyChip()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Select", M.config.element) end)
    if M._core then M._core.info("RaidsNpc Select", M.config.element, "ok=" .. tostring(ok), tostring(v)) end
    return v
end

local function setClearing(on)
    if M._clearing == on then return end
    M._clearing = on
    local combat = M._core and M._core.modules.combat
    local farm = M._core and M._core.modules.farm
    if combat then combat.setAura(on) end
    if farm then farm.setNearestFarm(on) end
end

function M.setAutoRaid(on)
    M._raidOn = on and true or false
    if not M._raidOn then
        M._raidClearInit = false
        local combat = M._core and M._core.modules.combat
        if combat then combat.setAura(false) end
        setClearing(false); return
    end
    if not M._core then return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._raidOn do
            if M._inRaid then
                setClearing(false)
                local combat = M._core.modules.combat
                if not M._raidClearInit then
                    M._raidClearInit = true
                    if combat and combat.setupHitId then combat.setupHitId() end
                    if combat then combat.setAura(true) end
                end
                local target = combat and combat.nearestAny(1e9)
                if target and combat then
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and (part.Position - h.Position).Magnitude > 60 and tp then
                        tp.go(part.Position + Vector3.new(0, 12, 0))
                    end
                    combat.attackOnce(target)
                    M._status("Raid: clearing")
                else
                    M._status("Raid: waiting for next wave")
                end
                task.wait(0.35)
            else
                setClearing(false)
                if not chipTool() then M.buyChip(); task.wait(0.8) end
                local eq = equipChip()
                if not eq then
                    M._status("Raid: no Microchip — buy/hold one")
                    if M._core then M._core.warn("auto raid: chip not equipped (found=" .. tostring(chipTool() ~= nil) .. ")") end
                    task.wait(1.5)
                else
                    local loc = M.currentRaidLoc()
                    if tp then tp.go(loc.tube + Vector3.new(0, 3, 0)) end
                    task.wait(1.6)
                    equipChip()
                    local n = triggerAround(loc.button, 60)
                    M._status(("Raid: pressing button... chip=%s fired=%d"):format(tostring(chipEquipped()), n))
                    if M._core then M._core.info("auto raid", "tube button", "chip=" .. tostring(chipEquipped()), "n=" .. n) end
                    task.wait(2.5)
                end
            end
        end
    end)
    if M._core then M._core.info("auto raid", "ON " .. M.config.element) end
end

function M.teleportEvent()
    local st = spiritTree()
    if not st then if M._ui then M._ui.notify("Event remote missing") end return end
    local ok = pcall(function() return st:InvokeServer("TeleportToEvent") end)
    if M._ui then M._ui.notify(ok and "Teleporting to event..." or "No active event") end
end
function M.eliteHunter()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter") end)
    if M._core then M._core.info("EliteHunter", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and "Elite Hunter claimed" or "Elite Hunter error") end
end
function M.eliteProgress()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter", "Progress") end)
    if M._ui then M._ui.notify(ok and ("Elite progress: " .. tostring(v)) or "Elite Hunter error") end
end
function M.leviathanGate()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("OpenLeviathanGate") end)
    if M._core then M._core.info("OpenLeviathanGate", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and v and "Leviathan gate opened" or "Leviathan unavailable") end
end
function M.serverHop()
    if M._ui then M._ui.notify("Server hopping...") end
    pcall(function() TPS:Teleport(game.PlaceId, LP) end)
end
function M.pullLevers()
    local h = hrp(); if not h then return end
    local n = firePromptsNear(h.Position, 60)
    if M._ui then M._ui.notify(n .. " prompt(s) fired nearby") end
end

function M.stop()
    M._raidOn, M._raidClearInit = false, false
    local combat = M._core and M._core.modules.combat
    if combat then combat.setAura(false) end
    setClearing(false)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local ev = raidsEvent()
    if ev then
        Core.track(ev.OnClientEvent:Connect(function(kind)
            if kind == "StartTimer" then M._inRaid = true; M._raidClearInit = false; Core.info("raid started")
            elseif kind == "Finished" then
                M._inRaid, M._raidClearInit = false, false
                local combat = M._core and M._core.modules.combat
                if combat then combat.setAura(false) end
                setClearing(false); Core.info("raid finished")
            end
        end))
    end

    local page = UI.page("Raids/Events")
    if not page then return M end

    UI.section(page, "AUTO RAID")
    UI.dropdown(page, "Raid element", "Microchip element (your fruit to awaken)", M.elements, function(s) M.config.element = s end)
    UI.toggle(page, "Auto Raid", "Buy chip, start the raid, then clear all waves", false, function(s) M.setAutoRaid(s) end)
    UI.button(page, "Check raid status", "Query the raid NPC", function() local v = M.raidCheck(); if M._ui then M._ui.notify("Raid check: " .. tostring(v)) end end)
    local statFrame = UI.section(page, "Raid: idle")
    M._statusLbl = statFrame and statFrame:FindFirstChildWhichIsA("TextLabel")
    function M._status(t) if M._statusLbl then M._statusLbl.Text = t end end

    UI.section(page, "SEA EVENTS")
    UI.button(page, "Teleport to event", "Go to the active sea event", function() M.teleportEvent() end)
    UI.button(page, "Pull nearby levers / prompts", "Fire ProximityPrompts within 60 studs", function() M.pullLevers() end)
    UI.button(page, "Server hop", "Rejoin the game (find another server)", function() M.serverHop() end)

    UI.section(page, "ELITE HUNTER")
    UI.button(page, "Claim Elite Hunter", "Trigger the elite hunter reward/quest", function() M.eliteHunter() end)
    UI.button(page, "Elite progress", "Show elite hunter progress", function() M.eliteProgress() end)

    UI.section(page, "LEVIATHAN")
    UI.button(page, "Open Leviathan gate", "Open the leviathan gate (if active)", function() M.leviathanGate() end)

    Core.register("events", M)
    return M
end

return M
end)()

genv.__HERO_EXTRAS = (function()
-- Extras: Sea 3 misc (Race V4, Cake Prince, Rip Indra).
local RS = game:GetService("ReplicatedStorage")

local M = {}
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function call(action, ...)
    local c = commF(); if not c then return end
    local args = table.pack(...)
    local ok, res = pcall(function() return c:InvokeServer(action, table.unpack(args, 1, args.n)) end)
    if M._core then M._core.info("Extras", action, "ok=" .. tostring(ok), tostring(res)) end
    return ok, res
end

local function farmBoss(name)
    local farm = M._core and M._core.modules.farm
    if not farm then return false end
    for _, list in ipairs({ farm.bosses3 or {}, farm.bosses2 or {}, farm.bosses or {} }) do
        for _, b in ipairs(list) do
            if b.name == name then farm.selectedBoss = b; farm.setBossFarm(true); return true end
        end
    end
    return false
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Extras")
    if not page then return M end

    UI.section(page, "RACE V4")
    UI.button(page, "Check V4 progress", "Show your Race V4 progress", function()
        local ok, v = call("RaceV4Progress", "Check")
        UI.notify(ok and ("V4 progress: " .. tostring(v)) or "Race remote error")
    end)
    UI.button(page, "V4 trial teleport", "Teleport to your Race V4 trial", function() call("RaceV4Progress", "Teleport") end)
    UI.button(page, "Upgrade / Awaken race", "Buy the next race upgrade (V2/V3)", function()
        call("UpgradeRace", "Buy", 2); UI.notify("Race upgrade requested")
    end)
    UI.button(page, "Reroll race", "Reroll your race (needs a reroll item)", function()
        call("RerollRace"); UI.notify("Race reroll requested")
    end)

    UI.section(page, "SPECIAL BOSSES")
    UI.button(page, "Spawn Cake Prince", "Summon the Cake Prince boss", function()
        local ok = call("CakePrinceSpawner", true)
        UI.notify(ok and "Cake Prince summoned" or "Cake Prince error")
    end)
    UI.toggle(page, "Auto Cake Prince", "Summon Cake Prince then farm it", false, function(s)
        if s then call("CakePrinceSpawner", true); task.wait(0.5); if not farmBoss("Cake Prince") then UI.notify("Cake Prince not in boss list") end
        else local farm = Core.modules.farm; if farm then farm.setBossFarm(false) end end
    end)
    UI.button(page, "Talk to Indra", "Trigger rip_indra (raid boss)", function()
        call("IndraTalk"); UI.notify("Indra triggered")
    end)
    UI.toggle(page, "Auto Rip Indra", "Talk to Indra then farm rip_indra", false, function(s)
        if s then call("IndraTalk"); task.wait(0.5); if not farmBoss("rip_indra") then UI.notify("rip_indra not in boss list") end
        else local farm = Core.modules.farm; if farm then farm.setBossFarm(false) end end
    end)

    Core.register("extras", M)
    return M
end

return M
end)()

genv.__HERO_INFO = (function()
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
end)()

genv.__HERO_VISUALS = (function()
-- Hero • 2k8 — Visuals & utility
-- Client-side comfort features (fullbright, fog, FPS boost, FOV), a live HUD and server utilities.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local Stats = game:GetService("Stats")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    fullbright = false,
    nofog = false,
    boost = false,
    infJump = false,
    fovOn = false,
    fov = 70,
    hud = false,
}

local function notify(text, kind)
    if M._ui then M._ui.notify(text, 3, kind) end
end
local function camera() return workspace.CurrentCamera end
local function character() return LP and LP.Character end
local function humanoid()
    local ch = character()
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

local function saveLight()
    if M._lightSaved then return end
    M._lightSaved = {
        Brightness = Lighting.Brightness,
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        ClockTime = Lighting.ClockTime,
        ExposureCompensation = Lighting.ExposureCompensation,
    }
end

local function saveFog()
    if M._fogSaved then return end
    M._fogSaved = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor }
end

local function saveAtmosphere(atmosphere)
    if not atmosphere or M._atmosphereSaved[atmosphere] then return end
    M._atmosphereSaved[atmosphere] = {
        Density = atmosphere.Density, Haze = atmosphere.Haze, Glare = atmosphere.Glare,
    }
end

local function applyLighting()
    if M.config.fullbright then
        pcall(function()
            Lighting.Brightness = 3
            Lighting.Ambient = Color3.fromRGB(150, 150, 160)
            Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
            Lighting.ClockTime = 14
            Lighting.ExposureCompensation = 0.2
        end)
    end
    if M.config.nofog then
        pcall(function() Lighting.FogStart = 0; Lighting.FogEnd = 1e7 end)
        for _, obj in ipairs(Lighting:GetDescendants()) do
            if obj:IsA("Atmosphere") then
                pcall(function()
                    saveAtmosphere(obj)
                    obj.Density = 0
                    obj.Haze = 0
                    obj.Glare = 0
                end)
            end
        end
    end
end

local function ensureLightingLoop()
    if (M.config.fullbright or M.config.nofog) and not M._lightingConn then
        M._lightingConn = RunService.Heartbeat:Connect(function()
            applyLighting()
        end)
    elseif not M.config.fullbright and not M.config.nofog and M._lightingConn then
        M._lightingConn:Disconnect()
        M._lightingConn = nil
    end
end

function M.setFullbright(on)
    M.config.fullbright = on and true or false
    if on then
        saveLight()
        applyLighting()
    elseif M._lightSaved then
        local s = M._lightSaved
        Lighting.Brightness = s.Brightness
        Lighting.Ambient = s.Ambient
        Lighting.OutdoorAmbient = s.OutdoorAmbient
        Lighting.ClockTime = s.ClockTime
        Lighting.ExposureCompensation = s.ExposureCompensation
        M._lightSaved = nil
    end
    ensureLightingLoop()
    if M._core then M._core.info("fullbright", on and "ON" or "OFF") end
end

function M.setNoFog(on)
    M.config.nofog = on and true or false
    if on then
        saveFog()
        M._atmosphereSaved = M._atmosphereSaved or setmetatable({}, { __mode = "k" })
        applyLighting()
    else
        if M._fogSaved then
            Lighting.FogEnd = M._fogSaved.FogEnd
            Lighting.FogStart = M._fogSaved.FogStart
            Lighting.FogColor = M._fogSaved.FogColor
        end
        for atmosphere, saved in pairs(M._atmosphereSaved or {}) do
            if atmosphere and atmosphere.Parent then
                pcall(function()
                    atmosphere.Density = saved.Density
                    atmosphere.Haze = saved.Haze
                    atmosphere.Glare = saved.Glare
                end)
            end
        end
        M._atmosphereSaved = nil
        M._fogSaved = nil
    end
    ensureLightingLoop()
end

function M.setFpsBoost(on)
    M.config.boost = on and true or false
    local ok = pcall(function()
        local settings = game:GetService("UserGameSettings")
        if on then
            if M._qualitySaved == nil then M._qualitySaved = settings.SavedQualityLevel end
            if M._shadowSaved == nil then M._shadowSaved = Lighting.GlobalShadows end
            pcall(function() settings.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1 end)
            Lighting.GlobalShadows = false
        else
            if M._qualitySaved ~= nil then
                pcall(function() settings.SavedQualityLevel = M._qualitySaved end)
                M._qualitySaved = nil
            end
            if M._shadowSaved ~= nil then
                Lighting.GlobalShadows = M._shadowSaved
                M._shadowSaved = nil
            end
        end
    end)
    if not ok then notify("FPS boost unavailable on this executor", "warn") end
end

function M.setInfiniteJump(on)
    M.config.infJump = on and true or false
end

function M.setFovLock(on)
    M.config.fovOn = on and true or false
    local cam = camera()
    if not on and cam and M._fovSaved then
        cam.FieldOfView = M._fovSaved
        M._fovSaved = nil
    end
end

function M.setFov(value)
    M.config.fov = value
    local cam = camera()
    if cam then
        if M._fovSaved == nil then M._fovSaved = cam.FieldOfView end
        cam.FieldOfView = value
    end
end

function M.setFpsCap(value)
    if setfpscap then
        local ok = pcall(setfpscap, value)
        if ok then notify(value == 0 and "FPS cap removed" or ("FPS cap set to " .. value), "success") end
    else
        notify("setfpscap is not supported by this executor", "warn")
    end
end

function M.copyJobId()
    local text = tostring(game.JobId) .. "  |  " .. tostring(game.PlaceId)
    if setclipboard then
        pcall(setclipboard, text)
        notify("Job ID copied", "success")
    else
        notify(text, "warn")
    end
    if M._core then M._core.info("job:", text) end
end

function M.rejoin()
    notify("Rejoining the same server...", "info")
    local ok = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    end)
    if not ok then notify("Rejoin failed (try server hop)", "error") end
end

function M.serverHop()
    notify("Finding a new server...", "info")
    local ok = pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    if not ok then notify("Server hop failed", "error") end
end

-- Live HUD.
local function hudColor()
    return {
        bg = Color3.fromRGB(13, 15, 23),
        card = Color3.fromRGB(21, 24, 35),
        line = Color3.fromRGB(44, 49, 68),
        text = Color3.fromRGB(240, 242, 248),
        dim = Color3.fromRGB(139, 147, 169),
        green = Color3.fromRGB(86, 220, 148),
        amber = Color3.fromRGB(255, 190, 80),
        red = Color3.fromRGB(255, 92, 104),
    }
end

function M.buildHud()
    if M._hudGui then return end
    local c = hudColor()
    local host = M._ui and M._ui.host or (gethui and gethui()) or game:GetService("CoreGui")
    local accent = M._ui and M._ui.theme().accent or Color3.fromRGB(255, 72, 102)
    local accent2 = M._ui and M._ui.theme().accent2 or Color3.fromRGB(255, 176, 74)
    local gui = Instance.new("ScreenGui")
    gui.Name = "Hero2k8HUD"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 998
    gui.Parent = host
    M._hudGui = gui

    local hud = Instance.new("Frame")
    hud.Name = "HUD"
    hud.BackgroundColor3 = c.bg
    hud.BackgroundTransparency = 0.08
    hud.BorderSizePixel = 0
    hud.Size = UDim2.fromOffset(348, 58)
    hud.Position = UDim2.fromOffset(16, 16)
    hud.Parent = gui
    local uc = Instance.new("UICorner"); uc.CornerRadius = UDim.new(0, 14); uc.Parent = hud
    local us = Instance.new("UIStroke"); us.Color = c.line; us.Transparency = 0.35; us.Parent = hud

    local logo = Instance.new("Frame")
    logo.BackgroundColor3 = accent
    logo.BorderSizePixel = 0
    logo.Size = UDim2.fromOffset(30, 30)
    logo.Position = UDim2.fromOffset(12, 14)
    logo.Parent = hud
    local lc = Instance.new("UICorner"); lc.CornerRadius = UDim.new(0, 9); lc.Parent = logo
    local lg = Instance.new("UIGradient")
    lg.Color = ColorSequence.new(accent, accent2)
    lg.Rotation = 45
    lg.Parent = logo
    local lt = Instance.new("TextLabel")
    lt.Text = "H"
    lt.Font = Enum.Font.GothamBlack
    lt.TextSize = 16
    lt.TextColor3 = c.text
    lt.BackgroundTransparency = 1
    lt.Size = UDim2.fromScale(1, 1)
    lt.Parent = logo

    local title = Instance.new("TextLabel")
    title.Text = "HERO  •  2K8"
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 12
    title.TextColor3 = c.text
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.BackgroundTransparency = 1
    title.Size = UDim2.fromOffset(150, 16)
    title.Position = UDim2.fromOffset(50, 11)
    title.Parent = hud

    local sub = Instance.new("TextLabel")
    sub.Text = "BLOX FRUITS SUITE"
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 8
    sub.TextColor3 = c.dim
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.BackgroundTransparency = 1
    sub.Size = UDim2.fromOffset(160, 12)
    sub.Position = UDim2.fromOffset(50, 28)
    sub.Parent = hud

    local function stat(x, label)
        local name = Instance.new("TextLabel")
        name.Text = label
        name.Font = Enum.Font.GothamBold
        name.TextSize = 7
        name.TextColor3 = c.dim
        name.TextXAlignment = Enum.TextXAlignment.Right
        name.BackgroundTransparency = 1
        name.Size = UDim2.fromOffset(52, 10)
        name.Position = UDim2.new(1, x, 0, 10)
        name.Parent = hud
        local value = Instance.new("TextLabel")
        value.Text = "--"
        value.Font = Enum.Font.GothamBold
        value.TextSize = 10
        value.TextColor3 = c.text
        value.TextXAlignment = Enum.TextXAlignment.Right
        value.BackgroundTransparency = 1
        value.Size = UDim2.fromOffset(52, 14)
        value.Position = UDim2.new(1, x, 0, 21)
        value.Parent = hud
        return value
    end
    local fpsV = stat(-186, "FPS")
    local pingV = stat(-126, "PING")
    local seaV = stat(-66, "SEA")

    local status = Instance.new("TextLabel")
    status.Text = "Ready"
    status.Font = Enum.Font.Gotham
    status.TextSize = 8
    status.TextColor3 = accent
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.BackgroundTransparency = 1
    status.Size = UDim2.fromOffset(200, 12)
    status.Position = UDim2.fromOffset(50, 40)
    status.Parent = hud

    local lastVp
    local conn
    local frames, elapsed = 0, 0
    conn = RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed >= 0.5 then
            local fps = math.clamp(math.floor(frames / elapsed + 0.5), 1, 999)
            fpsV.Text = tostring(fps)
            fpsV.TextColor3 = fps >= 50 and c.green or (fps >= 30 and c.amber or c.red)
            pcall(function()
                local ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
                pingV.Text = tostring(ping)
                pingV.TextColor3 = ping < 80 and c.green or (ping < 160 and c.amber or c.red)
            end)
            local info = M._core and M._core.modules.info
            local sea = info and info.sea or "Sea1"
            seaV.Text = tostring(sea):gsub("Sea", "")
            local farm = M._core and M._core.modules.farm
            local combat = M._core and M._core.modules.combat
            local busy = farm and (farm._farmOn or farm._bossOn or farm._nearestOn)
            local aura = combat and combat._aura
            status.Text = busy and "AUTO FARM ACTIVE" or (aura and "KILL AURA ACTIVE") or "Ready"
            status.TextColor3 = busy and c.green or (aura and c.red) or accent
            frames, elapsed = 0, 0
        end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize
        if vp and vp ~= lastVp then
            lastVp = vp
            local s = math.clamp(math.min(vp.X / 860, vp.Y / 590), 0.58, 1.05)
            local hs = hud:FindFirstChildOfClass("UIScale")
            if not hs then
                hs = Instance.new("UIScale")
                hs.Parent = hud
            end
            hs.Scale = s
        end
    end)
    M._hudConn = conn

    -- Dragging.
    local dragging, start, startPos
    hud.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, start, startPos = true, i.Position, hud.Position
        end
    end)
    local moveConn = UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            hud.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    local endConn = UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    M._hudCleanup = function()
        if conn then pcall(function() conn:Disconnect() end) end
        pcall(function() moveConn:Disconnect() end)
        pcall(function() endConn:Disconnect() end)
    end
end

function M.setHud(on)
    M.config.hud = on and true or false
    if on then
        M.buildHud()
    else
        if M._hudCleanup then M._hudCleanup(); M._hudCleanup = nil end
        if M._hudGui then pcall(function() M._hudGui:Destroy() end); M._hudGui = nil end
        M._hudConn = nil
    end
end

function M.stop()
    M.setFullbright(false)
    M.setNoFog(false)
    M.setFpsBoost(false)
    M.setFovLock(false)
    M.config.infJump = false
    M.setHud(false)
    if M._fovSaved and camera() then camera().FieldOfView = M._fovSaved end
    M._fovSaved = nil
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Visuals")

    UI.hero(page, "Hiển thị & tiện ích", "Tùy chỉnh ánh sáng, camera và tiện ích.")

    UI.section(page, "THẾ GIỚI")
    UI.toggle(page, "Độ sáng tối đa", "Giữ ánh sáng rõ khi game thay đổi môi trường", false, function(s) M.setFullbright(s) end)
    UI.toggle(page, "Xóa sương", "Tắt sương khoảng cách và hiệu ứng Atmosphere", false, function(s) M.setNoFog(s) end)
    UI.toggle(page, "FPS boost", "Lowest graphics quality + no global shadows", false, function(s) M.setFpsBoost(s) end)
    UI.slider(page, "FPS cap (0 = max)", "Calls setfpscap when the executor supports it", 0, 360, 0, function(v)
        if M._ready then M.setFpsCap(v) end
    end)

    UI.section(page, "CAMERA & MOVEMENT")
    UI.toggle(page, "FOV lock", "Keep the camera at your custom field of view", false, function(s) M.setFovLock(s) end)
    UI.slider(page, "Field of view", "Camera FOV (70 is default)", 50, 120, M.config.fov, function(v)
        if M._ready then M.setFov(v) end
    end)
    UI.toggle(page, "Infinite jump", "Jump again in mid-air", false, function(s) M.setInfiniteJump(s) end)

    UI.section(page, "HERO HUD")
    UI.toggle(page, "Live HUD", "Draggable FPS / ping / sea / farm status overlay", false, function(s) M.setHud(s) end)

    UI.section(page, "SERVER")
    UI.button(page, "Rejoin same server", "Teleport back into this Job ID", function() M.rejoin() end)
    UI.button(page, "Server hop", "Join a different public server", function() M.serverHop() end)
    UI.button(page, "Copy Job ID", "Copy Place ID + Job ID to the clipboard", function() M.copyJobId() end)

    Core.track(UIS.JumpRequest:Connect(function()
        if not M.config.infJump then return end
        local hum = humanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end))

    Core.track(RunService.Heartbeat:Connect(function()
        if not M.config.fovOn then return end
        local cam = camera()
        if cam and cam.FieldOfView ~= M.config.fov then cam.FieldOfView = M.config.fov end
    end))

    Core.onCleanup(function()
        if M._hudCleanup then pcall(M._hudCleanup) end
        if M._hudGui then pcall(function() M._hudGui:Destroy() end) end
    end)

    M._ready = true
    Core.register("visuals", M)
    return M
end

return M
end)()

genv.__HERO_DASHBOARD = (function()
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
end)()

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
