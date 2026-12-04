# Hero • 2k8

A premium rebuild of the open-source Blox Fruits script: a brand-new glass UI, live dashboard,
smarter farm/combat/ESP modules and a single drop-in build for your executor.

> Version **2.0.0** · Toggle menu with **RightShift** · Build prefix `[HERO]`

---

## Quick start / Hướng dẫn nhanh

1. Copy the built file `dist/Hero2k8.lua` (or load it from a raw URL).
2. Paste it into your executor and execute while in **Blox Fruits**.
3. Press **RightShift** to open/close the menu.
4. Open the **Config** tab, pick a profile name, press **Save config**. The last used profile
   auto-loads on the next run.

```lua
-- Example loader (executor with loadstring + readfile)
local src = readfile("Hero2k8.lua")
local fn = loadstring(src)
if fn then fn() end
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

### New modules
- **Dashboard** — level/beli/fragments/sea/FPS/ping cards, one-click quick actions, session
  uptime + kills + beli earned, recent activity feed and a copyable session summary.
- **Visuals** — Fullbright, No Fog, FPS boost, FPS cap, FOV lock, infinite jump, a draggable live
  HUD, rejoin / server hop / copy Job ID.

### Upgraded modules
- **Teleport** — fly-speed slider (80–500) and **persistent waypoints** saved to
  `Hero2k8_waypoints.json`.
- **Farm** — kill counter wired into session stats, farm attack interval, auto-skills shortcut.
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
│  ├─ teleport.lua      -- fly, islands, bosses, waypoints
│  ├─ combat.lua        -- aura, aimbot, bounty, skills
│  ├─ farm.lua          -- sea 1/2/3 auto-farm
│  ├─ player.lua        -- ESP, mobility, Haki
│  ├─ fruits.lua        -- fruit ESP/snipe/stock
│  ├─ shop.lua          -- sea 1/2/3 shops
│  ├─ events.lua        -- raids, sea events, Leviathan
│  ├─ extras.lua        -- race V4, awakening, special bosses
│  ├─ info.lua          -- account/sea/loadout panel
│  └─ recon.lua         -- dev-only remote dump (not bundled)
├─ scripts/build.py     -- bundles src/ → dist/Hero2k8.lua
└─ dist/Hero2k8.lua     -- the file you execute
```

## Build

```bash
python scripts/build.py
```

The bundler wraps each module as `genv.__HERO_<NAME>` and appends `main.lua`, producing a single
self-contained `dist/Hero2k8.lua`. Modules fall back to `require(script.Parent.<name>)` when run
unbundled, so you can also drop the `src/` folder into a LocalScript for development.

## Notes

- No Roblox client is available in this workspace; validation is done with `luac -p` plus a
  Roblox API mock that boots every module, control, tab and theme.
- Executor features (`setclipboard`, `writefile`, `gethui`, `hookmetamethod`, …) are used when
  present and degrade gracefully when absent.
- Use at your own risk. Respect Roblox's Terms of Service.
