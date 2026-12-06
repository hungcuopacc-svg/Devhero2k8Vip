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
