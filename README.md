# Hero • 2k8

A premium rebuild of the open-source Blox Fruits script: a brand-new glass UI, live dashboard,
smarter farm/combat/ESP modules and a single drop-in build for your executor.

> Version **2.0.0** · Toggle menu with **RightShift** · Build prefix `[HERO]`

---

## Quick start / Hướng dẫn nhanh

1. Chạy `loader.lua` (hoặc load trực tiếp `Hero2k8.lua`) trong executor khi đang ở **Blox Fruits**.
2. Nhấn **RightShift** để mở/đóng menu.
3. Mở tab **Config**, nhập tên profile, nhấn **Save config**. Profile dùng gần nhất sẽ tự load
   ở lần chạy sau.

```lua
-- Cách 1: chạy loader từ repo public
loadstring(game:HttpGet("https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/loader.lua"))()

-- Cách 2: chạy trực tiếp file build đã mã hóa
loadstring(game:HttpGet("https://raw.githubusercontent.com/hungcuopacc-svg/Devhero2k8Vip/refs/heads/main/Hero2k8.lua"))()
```

---

## What's new in 2.0.0

### Interface
- **760×500 dark glass window** with an animated gradient header, glow orbs and a profile chip.
- **4 accent themes**: Crimson, Violet, Cyber, Emerald — recolours the entire UI live.
- **Searchable tab rail**, live clock, FPS/ping readout and sea badge.
- **Animated toggles, sliders, dropdowns and modern toast notifications.**
- **Mobile-friendly**: automatic `UIScale` on small viewports, drag by the header.
- **RightShift** keybind, smooth open/close animation.
- **Floating H button** — draggable, stays on screen when the menu is closed; tap to open/close
  (can be disabled in **Config → Appearance**).

### New modules
- **Dashboard** — level/beli/fragments/sea/FPS/ping cards, one-click quick actions, session
  uptime + kills + beli earned, recent activity feed and a copyable session summary.
- **Visuals** — Fullbright, No Fog, FPS boost, FPS cap, FOV lock, infinite jump, a draggable live
  HUD, rejoin / server hop / copy Job ID.

### Upgraded modules
- **Teleport** — visible CFrame flight for short and long trips plus **persistent waypoints** saved to
  `Hero2k8_waypoints.json`. Destinations are validated, dropped onto the real ground with a
  water-aware raycast, and a stale coordinate that points at open sea is rejected instead of
  putting you underwater. A manual island/waypoint teleport switches every farm mode off first,
  so the farm cannot drag you back.
- **Farm** — kill counter wired into session stats, farm attack interval, auto-skills shortcut.
  Turning any farm mode off immediately cancels its pending teleport/landing guard, clears the
  target and invalidates the old loop generation, so no late teleport can fire after OFF.
  Materials now include **Bone** (Reborn Skeleton / Living Zombie), Conjured Cocoa, Ectoplasm,
  Mystic Droplet and more, each mapped to its real source mob.
- **Combat** — PVP range/jitter controls, mob attack range, aimbot target (Players/Mobs),
  kill tracking and toast on bounty kills.
- **Player ESP** — distance + colour-coded health bar, configurable ESP range.
- **Fruits** — fruit spawn notifier, stock summary, richer ESP labels.
- **Info** — full pilot profile: account age, session kills/beli/levels, live loadout.

### Core
- Safer unload, session stats, named configs (`Hero2k8_*.json`), recent log buffer.
- Rebranded logging: `[HERO]` prefix, friendly toasts.

---

## Project structure

```
Hero-2k8/
├─ src/                 -- editable modules (one feature per file)
│  ├─ core.lua          -- config, logging, session stats, unload
│  ├─ ui.lua            -- premium interface toolkit
│  ├─ main.lua          -- entry point: tabs, module boot, Config/Logs pages
│  ├─ dashboard.lua     -- overview + quick actions
│  ├─ visuals.lua       -- fullbright/HUD/FOV/server utilities
│  ├─ teleport.lua      -- instant snap, islands, bosses, waypoints
│  ├─ combat.lua        -- aura, aimbot, bounty, skills
│  ├─ farm.lua          -- sea 1/2/3 auto-farm
│  ├─ player.lua        -- ESP, mobility, Haki
│  ├─ fruits.lua        -- fruit ESP/snipe/stock
│  ├─ shop.lua          -- sea 1/2/3 shops
│  ├─ events.lua        -- raids, sea events, Leviathan
│  ├─ extras.lua        -- race V4, awakening, special bosses
│  ├─ info.lua          -- account/sea/loadout panel
│  └─ recon.lua         -- dev-only remote dump (not bundled)
├─ scripts/build.py     -- bundles src/ → dist/Hero2k8.lua (bản plain)
├─ scripts/obfuscate.py -- build + mã hóa → dist/Hero2k8.lua
├─ dist/Hero2k8.lua     -- bản build đã mã hóa (file executor chạy)
├─ dist/loader.lua      -- loader tải Hero2k8.lua từ URL
└─ backup/              -- bản plain + bản obf dự phòng (private, không publish)
```

## Build

```bash
python scripts/build.py        # chỉ bundle (bản plain, để debug)
python scripts/obfuscate.py    # bundle + mã hóa (bản để phát hành)
```

The bundler wraps each module as `genv.__HERO_<NAME>` and appends `main.lua`, producing a single
self-contained `dist/Hero2k8.lua`. Modules fall back to `require(script.Parent.<name>)` when run
unbundled, so you can also drop the `src/` folder into a LocalScript for development.

`scripts/obfuscate.py` lấy bundle plain, mã hóa từng byte bằng key ngẫu nhiên, chia thành các đoạn
hex, rồi bọc trong một wrapper giải mã **một lượt `gsub`** (tuyến tính, không bị lag như bản nối
chuỗi cũ) kèm kiểm tra checksum. Bản plain được giữ trong `backup/` để đối chiếu.

## Publish (private repo → public repo)

`.github/workflows/main.yml` chạy `python scripts/obfuscate.py` rồi đẩy nội dung `dist/` sang repo
public. Vì vậy repo public **chỉ nhận bản đã mã hóa**, không bao giờ nhận `src/`.

```text
dist/                  # được đẩy sang repo public
├─ Hero2k8.lua         # bản build đã mã hóa (executor tải file này)
└─ loader.lua          # loader tải Hero2k8.lua từ URL

backup/                # chỉ nằm ở repo private
├─ Hero2k8_plain.lua   # bundle gốc (để debug/đối chiếu)
└─ Hero2k8.obf.lua     # bản sao của file đã mã hóa
```

Để không lộ source: chỉ public `Hero2k8.lua` + `loader.lua`, **không public** `src/`, `scripts/`,
`.github/`, `backup/`. Source gốc giữ trong repo private.

## Notes

- No Roblox client is available in this workspace; validation is done with `luac -p` plus a
  Roblox API mock that boots every module, control, tab and theme.
- Focused regression suite (instant snap, manual-teleport priority, water-aware ground snap,
  farm-off cancellation, UI sync, stale farm generation) passes **27/27**.
- The mock runs Lua 5.1, which cannot yield across `pcall`; `Extras/Auto Rip Indra` and
  `Extras/Auto Cake Prince` therefore report mock-only errors. Roblox Luau supports yielding
  inside `pcall`, so these are not runtime bugs in-game.
- Executor features (`setclipboard`, `writefile`, `gethui`, `hookmetamethod`, …) are used when
  present and degrade gracefully when absent.
- Use at your own risk. Respect Roblox's Terms of Service.
