-- Hero • 2k8 Loader
-- Cách chạy (executor):
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/loader.lua"))()
local URL = "https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/Hero2k8.lua"

local ok, err = pcall(function()
    local src = game:HttpGet(URL)
    if type(src) ~= "string" or #src == 0 then
        error("Không tải được Hero2k8.lua từ " .. URL)
    end
    local fn = loadstring(src) or load(src)
    if not fn then error("loadstring Hero2k8.lua thất bại") end
    fn()
end)

if not ok then
    warn("[HERO] Loader error: " .. tostring(err))
end
