#!/usr/bin/env python3
"""Static validation for GRAVION without Godot CLI.

Checks structure, JSON, level counts/shapes, resource references, audio assets,
autoloads, and basic GDScript bracket/indent hygiene.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ERRORS = []
WARNINGS = []


def err(msg):
    ERRORS.append(msg)


def warn(msg):
    WARNINGS.append(msg)


def load_json(rel):
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        err(f"missing {rel}")
        return None
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:
        err(f"invalid JSON {rel}: {e}")
        return None


def check_structure():
    required = [
        "project.godot", "scenes/main.tscn", "export_presets.cfg", "ARCHITECTURE.md",
        "PROJECT_STATUS.md", "TASK_LOG.md", "KNOWN_ISSUES.md",
        "scripts/main.gd", "scripts/autoload/game_state.gd", "scripts/autoload/audio_manager.gd",
        "scripts/gravity/gravity_controller.gd", "scripts/player/robot.gd",
        "scripts/gameplay/room.gd", "scripts/gameplay/level_manager.gd",
        "scripts/gameplay/objects.gd", "scripts/gameplay/boss.gd",
        "scripts/ui/ui_theme.gd", "scripts/ui/main_menu.gd", "scripts/ui/level_select.gd",
        "scripts/ui/hud.gd", "scripts/ui/settings.gd", "scripts/ui/archive.gd",
        "scripts/ui/overlays.gd", "scripts/ui/about.gd",
        "assets/icons/icon.svg", "levels/world_01.json", "levels/world_02.json",
        "levels/world_03.json", "levels/world_04.json", "levels/world_05.json",
        "levels/secrets.json", "levels/trials.json",
        "resources/worlds.json", "resources/collectibles.json", "resources/story.json",
    ]
    for rel in required:
        if not os.path.exists(os.path.join(ROOT, rel)):
            err(f"required file missing: {rel}")



def strip_gd(text):
    out = []
    i = 0
    n = len(text)
    state = "code"
    quote = ""
    while i < n:
        ch = text[i]
        if state == "comment":
            if ch == "\n":
                state = "code"
                out.append(ch)
            i += 1
            continue
        if state == "string":
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                state = "code"
            if ch == "\n":
                out.append(ch)
            i += 1
            continue
        if state == "triple":
            if text.startswith('"""', i):
                state = "code"
                i += 3
                continue
            if ch == "\n":
                out.append(ch)
            i += 1
            continue
        if ch == "#":
            state = "comment"
            i += 1
            continue
        if text.startswith('"""', i):
            state = "triple"
            i += 3
            continue
        if ch in ('"', "'"):
            state = "string"
            quote = ch
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_gdscript():
    gd_files = []
    for base, dirs, files in os.walk(os.path.join(ROOT, "scripts")):
        for fn in files:
            if fn.endswith(".gd"):
                gd_files.append(os.path.join(base, fn))
    class_names = {}
    autoload_ok = False
    for path in gd_files:
        rel = os.path.relpath(path, ROOT)
        with open(path, encoding="utf-8") as f:
            text = f.read()
        lines = text.splitlines()
        # strip comments/strings (including triple-quoted strings) for bracket balance
        cleaned = strip_gd(text)
        for op, cl, label in (("(", ")", "paren"), ("[", "]", "bracket"), ("{", "}", "brace")):
            if cleaned.count(op) != cleaned.count(cl):
                err(f"{rel}: unbalanced {label} ({cleaned.count(op)} vs {cleaned.count(cl)})")
        # indentation: tabs only (Godot convention), no leading spaces mixed with tabs
        for idx, ln in enumerate(lines, 1):
            if ln.startswith(" ") and ln.strip() != "":
                warn(f"{rel}:{idx}: leading spaces instead of tabs")
            if "\t " in ln[:len(ln) - len(ln.lstrip())]:
                warn(f"{rel}:{idx}: mixed leading tabs/spaces")
        # class_name uniqueness
        m = re.search(r"^\s*class_name\s+(\w+)", text, re.M)
        if m:
            cname = m.group(1)
            if cname in class_names:
                err(f"duplicate class_name {cname}: {class_names[cname]} and {rel}")
            class_names[cname] = rel
        # preload/load res paths
        for m2 in re.finditer(r"(?:preload|load)\(\"(res://[^\"]+)\"\)", text):
            p = m2.group(1)[6:]
            if not os.path.exists(os.path.join(ROOT, p)):
                err(f"{rel}: missing resource {m2.group(1)}")
        for m3 in re.finditer(r"\"(res://[^\"]+\.(?:json|wav|svg|tscn|gd))\"", text):
            p = m3.group(1)[6:]
            if not os.path.exists(os.path.join(ROOT, p)):
                # runtime JSON paths with % format handled separately
                if "%" not in p:
                    err(f"{rel}: missing referenced resource {m3.group(1)}")
        if rel == "scripts/autoload/game_state.gd":
            autoload_ok = True
    if not autoload_ok:
        err("GameState autoload script missing")
    with open(os.path.join(ROOT, "project.godot"), encoding="utf-8") as f:
        pg = f.read()
    for need in ["GameState=\"*res://scripts/autoload/game_state.gd\"", "Audio=\"*res://scripts/autoload/audio_manager.gd\""]:
        if need not in pg:
            err(f"project.godot missing autoload: {need}")
    if "res://scenes/main.tscn" not in pg:
        err("project.godot missing main scene")
    print(f"GDScript files checked: {len(gd_files)}, class_names: {len(class_names)}")


def check_levels():
    worlds = load_json("resources/worlds.json")
    if worlds:
        ws = worlds.get("worlds", [])
        if len(ws) != 5:
            err(f"worlds.json expected 5 worlds, got {len(ws)}")
        pal_keys = ["bg", "bg2", "wall", "wall_edge", "accent", "accent2", "glow", "hazard", "text", "panel"]
        for w in ws:
            for k in pal_keys:
                if k not in w.get("palette", {}):
                    err(f"world {w.get('id')} palette missing {k}")
    story = load_json("resources/story.json") or {}
    records = story.get("records", [])
    rec_ids = {r.get("id") for r in records}
    if len(records) < 40:
        err(f"story records too few: {len(records)}")
    cols = load_json("resources/collectibles.json") or {}
    cards = cols.get("collectibles", [])
    col_ids = {c.get("id") for c in cards}
    if len(cards) != 20:
        err(f"collectibles expected 20, got {len(cards)}")

    total_main = 0
    bosses = []
    secret_unlocks = []
    for w in range(1, 6):
        data = load_json(f"levels/world_{w:02d}.json")
        if not data:
            continue
        levels = data.get("levels", [])
        if len(levels) != 30:
            err(f"world_{w:02d}: expected 30 levels, got {len(levels)}")
        for lvl in levels:
            total_main += 1
            lid = lvl.get("id")
            if not isinstance(lid, int) or lid < 1 or lid > 150:
                err(f"world_{w:02d}: invalid level id {lid}")
            grid = lvl.get("grid", [])
            if len(grid) != 18 or any(len(r) != 32 for r in grid):
                err(f"level {lid}: grid must be 32x18")
            if not lvl.get("solution"):
                err(f"level {lid}: missing solution")
            allowed = set("#.PEDBX^LVTtRYHFlrudGSMNcKAWOemQJIv")
            bad_chars = sorted({ch for row in grid for ch in row if ch not in allowed})
            if bad_chars:
                err(f"level {lid}: unknown grid chars {bad_chars}")
            for ch in ["P", "E"]:
                if not any(ch in row for row in grid):
                    if ch == "P" and not lvl.get("player_start"):
                        err(f"level {lid}: no player start")
                    if ch == "E" and not lvl.get("exit"):
                        err(f"level {lid}: no exit")
            if lvl.get("type") == "boss":
                bosses.append(lid)
                b = lvl.get("boss", {})
                if len(b.get("cores", [])) < 3:
                    err(f"boss level {lid}: expected >=3 cores")
                if b.get("key") not in ("guardian", "magnet_colossus", "hunter", "portal_keeper", "distorter", "central_defender", "station_ai"):
                    err(f"boss level {lid}: unknown key {b.get('key')}")
            for c in lvl.get("collectibles", []):
                if c.get("def") not in col_ids:
                    err(f"level {lid}: unknown collectible def {c.get('def')}")
            sp = lvl.get("story_pickup")
            if isinstance(sp, dict) and sp.get("id") and sp["id"] not in rec_ids:
                err(f"level {lid}: unknown story pickup {sp['id']}")
            if lvl.get("secret_unlock"):
                secret_unlocks.append(lvl["secret_unlock"])
            for c in lvl.get("crates", []):
                if c.get("kind") not in ("normal", "heavy", "magnetic", "energy", "breakable"):
                    err(f"level {lid}: unknown crate kind {c.get('kind')}")
            for p in lvl.get("platforms", []):
                if "x" not in p or "to_x" not in p:
                    err(f"level {lid}: malformed platform")
                if p.get("kind", "platform") not in ("platform", "elevator", "temporary"):
                    err(f"level {lid}: unknown platform kind {p.get('kind')}")
            channels = lvl.get("channels")
            if isinstance(channels, dict):
                for bucket in ("buttons", "doors", "barriers", "bridges", "portals",
                               "requirements", "receivers", "turrets", "walls", "modes"):
                    if bucket in channels and not isinstance(channels[bucket], dict):
                        err(f"level {lid}: channels.{bucket} must be dict")
            elif (any(ch in "BRKDYH" for row in grid for ch in row)
                  or any(ch in "QJI" for row in grid for ch in row)
                  or lvl.get("magnet_channels")):
                err(f"level {lid}: channels map required for channel mechanics")
            for field in ("gravity_zones", "magnetic_fields", "laser_emitters",
                          "orb_emitters", "mirrors", "turrets", "magnet_channels"):
                val = lvl.get(field)
                if val is not None and not isinstance(val, dict):
                    err(f"level {lid}: {field} must be a dict")
            push_c = sum(row.count("c") for row in grid)
            if push_c > 1:
                err(f"level {lid}: at most one push crate c allowed")
            if push_c and not any("K" in row for row in grid):
                err(f"level {lid}: push crate c requires crate-only plate K")
            world = int(lvl.get("world", 0))
            if world >= 3:
                if push_c or any("K" in row for row in grid):
                    err(f"level {lid}: world {world} must not contain push crates c/K")
                if lvl.get("crates"):
                    err(f"level {lid}: world {world} must not contain loose crates")
            if any("O" in row for row in grid) and not isinstance(lvl.get("laser_emitters"), dict):
                err(f"level {lid}: laser emitters O require laser_emitters map")
            if any("e" in row for row in grid) and not isinstance(lvl.get("orb_emitters"), dict):
                err(f"level {lid}: orb emitters e require orb_emitters map")
            if any("m" in row for row in grid) and not isinstance(lvl.get("mirrors"), dict):
                err(f"level {lid}: mirrors m require mirrors map")
    if total_main != 150:
        err(f"main levels expected 150, got {total_main}")
    if sorted(bosses) != [20, 40, 60, 80, 100, 120, 150]:
        err(f"boss levels mismatch: {bosses}")
    sec = load_json("levels/secrets.json")
    if sec:
        secrets = sec.get("secrets", [])
        if len(secrets) != 15:
            err(f"secrets expected 15, got {len(secrets)}")
        for s in secrets:
            if not s.get("solution"):
                err(f"secret {s.get('id')}: no solution")
            if s.get("id") not in rec_ids:
                err(f"secret {s.get('id')}: missing story record")
    tri = load_json("levels/trials.json")
    if tri:
        trials = tri.get("trials", [])
        if len(trials) != 10:
            err(f"trials expected 10, got {len(trials)}")
        for t in trials:
            if not t.get("solution"):
                err(f"trial {t.get('id')}: no solution")
            tr = t.get("trial", {})
            if tr.get("kind") not in ("swipe_limit", "time_limit"):
                err(f"trial {t.get('id')}: invalid trial kind {tr.get('kind')}")
            if tr.get("kind") == "swipe_limit":
                sw = sum(1 for a in t.get("solution", []) if str(a).startswith("S:"))
                if sw > int(tr.get("value", 0)):
                    err(f"trial {t.get('id')}: solution uses {sw} swipes > limit {tr.get('value')}")
    print(f"Levels checked: {total_main} main, {len(bosses)} bosses, secrets/trials loaded.")


def check_audio():
    with open(os.path.join(ROOT, "scripts/autoload/audio_manager.gd"), encoding="utf-8") as f:
        src = f.read()
    audio_dir = os.path.join(ROOT, "assets/audio")
    wavs = {fn[:-4] for fn in os.listdir(audio_dir) if fn.endswith(".wav")}
    music_start = src.index("const MUSIC_MAP")
    sfx_start = src.index("const SFX_FILES")
    music_block = src[music_start:sfx_start]
    sfx_end = src.index("]", sfx_start)
    sfx_block = src[sfx_start:sfx_end]
    required = set(re.findall(r'"(music_[a-z_]+)"', music_block))
    required |= set(re.findall(r'"(sfx_[a-z_]+)"', sfx_block))
    missing = required - wavs
    if missing:
        err(f"missing audio files: {sorted(missing)}")
    # Validate every required WAV header and sample range (no clipping/silence).
    import math
    import struct
    import wave
    for name in sorted(required & wavs):
        path = os.path.join(audio_dir, name + ".wav")
        try:
            with wave.open(path, "rb") as w:
                ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
                raw = w.readframes(n)
            if ch != 1 or sw != 2 or sr != 22050 or n <= 0:
                err(f"audio {name}.wav: bad format {ch}ch/{sw * 8}bit/{sr}Hz/{n}f")
                continue
            vals = struct.unpack("<%dh" % (len(raw) // 2), raw)
            peak = max(abs(v) for v in vals) / 32767.0
            rms = math.sqrt(sum(v * v for v in vals) / len(vals)) / 32767.0
            if peak >= 0.999:
                err(f"audio {name}.wav: clipping peak {peak:.3f}")
            if rms < 0.01:
                err(f"audio {name}.wav: near-silent rms {rms:.4f}")
        except Exception as e:
            err(f"audio {name}.wav: invalid WAV ({e})")
    print(f"Audio files: {len(wavs)} (validated {len(required & wavs)})")


def main():
    check_structure()
    check_gdscript()
    check_levels()
    check_audio()
    for w in WARNINGS[:20]:
        print("WARN:", w)
    if len(WARNINGS) > 20:
        print(f"... and {len(WARNINGS) - 20} more warnings")
    if ERRORS:
        print(f"FAILED with {len(ERRORS)} error(s):")
        for e in ERRORS:
            print("  ERROR:", e)
        sys.exit(1)
    print("VALIDATION OK")


if __name__ == "__main__":
    main()
