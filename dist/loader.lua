-- Hero • 2k8 Loader
-- Chạy (executor):
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/loader.lua"))()
local BASE = "https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/Hero2k8.lua"
-- Cache-buster: luôn lấy bản mới nhất sau khi bạn thay Hero2k8.lua trên GitHub.
local URL = BASE .. "?v=" .. tostring((os and os.time and os.time()) or 0)

local ok, err = pcall(function()
    local src = game:HttpGet(URL)
    if type(src) ~= "string" or #src == 0 then
        error("Không tải được Hero2k8.lua từ " .. BASE)
    end
    local fn = loadstring(src) or load(src)
    if not fn then error("loadstring Hero2k8.lua thất bại") end
    fn()
end)

if not ok then
    warn("[HERO] Loader error: " .. tostring(err))
end
