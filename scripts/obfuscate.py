#!/usr/bin/env python3
# Build the bundle, then wrap it in a fast, obfuscated loader.
#
# The wrapper stores the bundle as hex chunks encrypted with a repeating byte key.
# At run time it decodes + decrypts in one linear gsub pass (no O(n^2) concatenation),
# verifies a checksum, and executes the original chunk with loadstring/load.
#
# Output:
#   dist/Hero2k8.lua        <- obfuscated file to ship / load via URL
#   backup/Hero2k8_plain.lua <- plain bundle (private, never publish)
#   backup/Hero2k8.obf.lua   <- copy of the obfuscated file (private backup)
import os
import random
import string
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIST = os.path.join(ROOT, "dist")
BACKUP = os.path.join(ROOT, "backup")
PLAIN = os.path.join(DIST, "Hero2k8.lua")
OBF = os.path.join(BACKUP, "Hero2k8.obf.lua")
PLAIN_BACKUP = os.path.join(BACKUP, "Hero2k8_plain.lua")


def rand_name(n=8):
    first = random.choice(string.ascii_letters)
    rest = "".join(random.choice(string.ascii_letters + string.digits) for _ in range(n - 1))
    return first + rest


def main():
    # 1. Build the plain bundle.
    subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "build.py")],
                   cwd=ROOT, check=True)
    plain = open(PLAIN, "rb").read()

    # 2. Encrypt every byte with a random 16-byte repeating key.
    key = bytes(random.randint(0, 255) for _ in range(16))
    encrypted = bytes((b + key[i % len(key)]) % 256 for i, b in enumerate(plain))
    hexed = encrypted.hex()

    chunk_size = 180
    chunks = [hexed[i:i + chunk_size] for i in range(0, len(hexed), chunk_size)]
    checksum = sum(plain) % 256

    t_chunks = rand_name(6)
    t_hex = rand_name(7)
    t_key = rand_name(7)
    junk = rand_name(5)
    rn = rand_name(3)

    lines = []
    lines.append("-- Hero • 2k8 | protected build v2")
    lines.append("local " + junk + " = 0")
    lines.append("for _ = 1, 7 do")
    lines.append("    " + junk + " = (" + junk + " * 31 + string.byte(\"" + rn + "\", 1)) % 1000003")
    lines.append("end")
    lines.append("return (function()")
    lines.append("    local " + t_chunks + " = {")
    lines.append("    " + ",\n    ".join('"' + c + '"' for c in chunks))
    lines.append("    }")
    lines.append("    local " + t_hex + " = table.concat(" + t_chunks + ", \"\")")
    lines.append("    local " + t_key + " = { " + ",".join(str(x) for x in key) + " }")
    lines.append("    local n, sum = 0, 0")
    lines.append("    local src = (" + t_hex + ":gsub(\"..\", function(h)")
    lines.append("        n = n + 1")
    lines.append("        local c = (tonumber(h, 16) - " + t_key + "[((n - 1) % #" + t_key + ") + 1]) % 256")
    lines.append("        sum = (sum + c) % 256")
    lines.append("        return string.char(c)")
    lines.append("    end))")
    lines.append("    if sum ~= " + str(checksum) + " then error(\"Hero2k8 checksum mismatch\") end")
    lines.append("    local ok, res = pcall((loadstring or load), src)")
    lines.append("    if not ok then error(\"Hero2k8 load error: \" .. tostring(res)) end")
    lines.append("    return res()")
    lines.append("end)()")

    out = ("\n".join(lines) + "\n").encode("utf-8")

    os.makedirs(BACKUP, exist_ok=True)
    with open(PLAIN, "wb") as fh:
        fh.write(out)
    with open(OBF, "wb") as fh:
        fh.write(out)
    with open(PLAIN_BACKUP, "wb") as fh:
        fh.write(plain)

    print("obfuscated: %s (%d bytes)" % (PLAIN, len(out)))
    print("chunks: %d | checksum: %d | plain: %d bytes" % (len(chunks), checksum, len(plain)))


if __name__ == "__main__":
    main()
