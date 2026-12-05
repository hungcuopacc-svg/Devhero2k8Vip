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
