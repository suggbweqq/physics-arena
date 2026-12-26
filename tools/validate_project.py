#!/usr/bin/env python3
"""Static validator for Physics Arena (checks res:// refs, textures, audio, scenes & basic GDScript sanity)."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []

def check_file(rel):
    full = os.path.join(ROOT, rel)
    if not os.path.isfile(full):
        errors.append(f"Missing file: {rel}")

# 1. Core config & assets
for p in [
    "project.godot",
    "export_presets.cfg",
    "assets/icons/icon_512.png",
    "assets/icons/icon_foreground.png",
    "assets/icons/icon_background.png",
    "assets/icons/splash_logo.png",
    "server/Dockerfile",
    "server/gateway.mjs",
    "server/start.sh",
    "server/render.yaml",
]:
    check_file(p)

# 2. Check all res:// references in .godot, .tscn, .gd, .cfg
res_pat = re.compile(r'res://([A-Za-z0-9_./-]+)')
for dirpath, dirnames, filenames in os.walk(ROOT):
    dirnames[:] = [d for d in dirnames if d not in (".git", ".godot", "build", "android")]
    for fn in filenames:
        if not fn.endswith((".godot", ".tscn", ".gd", ".cfg")):
            continue
        fp = os.path.join(dirpath, fn)
        rel_fp = os.path.relpath(fp, ROOT)
        with open(fp, "r", encoding="utf-8", errors="replace") as f:
            txt = f.read()
        for m in res_pat.finditer(txt):
            target = m.group(1)
            # Ignore dynamic format strings like tex_%s.png
            after = txt[m.end():m.end()+2]
            if "%" in target or "%" in after or target.endswith("/"):
                continue
            if not os.path.exists(os.path.join(ROOT, target)):
                errors.append(f"Broken res:// in {rel_fp}: res://{target}")
        if fn.endswith(".gd"):
            # Basic tab/brace sanity
            opens = txt.count("{")
            closes = txt.count("}")
            if opens != closes:
                errors.append(f"Unbalanced braces in {rel_fp}: {{={opens} }}={closes}")
            parens_o = txt.count("(")
            parens_c = txt.count(")")
            if parens_o != parens_c:
                errors.append(f"Unbalanced parens in {rel_fp}: (={parens_o} )={parens_c}")

if errors:
    print("VALIDATION FAILED:")
    for e in errors:
        print("  ERROR:", e)
    sys.exit(1)

print("VALIDATION PASSED: All res:// references, assets, scenes, and GDScript checks OK!")
