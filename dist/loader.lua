-- Hero • 2k8 Loader
-- Đổi URL bên dưới thành raw/release URL của file Hero2k8.lua đã publish.
local URL = "https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/dist/Hero2k8.lua"

local ok, err = pcall(function()
    local src = game:HttpGet(URL)
    local fn = loadstring(src)
    if not fn then error("loadstring failed") end
    fn()
end)

if not ok then
    warn("[Hero • 2k8] Loader error: " .. tostring(err))
end
