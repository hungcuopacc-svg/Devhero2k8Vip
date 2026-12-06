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
