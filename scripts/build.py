#!/usr/bin/env python3
# Bundle every src/ module into one executor-ready dist/Hero2k8.lua.
# Each module is wrapped in an IIFE and stored in genv.__HERO_<NAME>;
# main.lua resolves them through those globals (with a require() fallback for dev).
import pathlib

ORDER = [
    "core", "ui", "teleport", "combat", "farm", "player",
    "fruits", "shop", "events", "extras", "info", "visuals", "dashboard",
]
src = pathlib.Path("src")

parts = [
    "-- Hero • 2k8 — built file. Edit src/ then run: python scripts/build.py",
    "-- Load with your executor's loadstring/readfile; press RightShift to toggle the menu.",
    "local genv = (getgenv and getgenv()) or _G",
]
for name in ORDER:
    code = (src / f"{name}.lua").read_text(encoding="utf-8").rstrip()
    parts.append(f"genv.__HERO_{name.upper()} = (function()\n{code}\nend)()")
parts.append((src / "main.lua").read_text(encoding="utf-8").rstrip())

dist = pathlib.Path("dist")
dist.mkdir(exist_ok=True)
out = dist / "Hero2k8.lua"
out.write_text("\n\n".join(parts) + "\n", encoding="utf-8")
print(f"wrote {out} ({out.stat().st_size} bytes)")
