#!/usr/bin/env python3
"""Safe deterministic post-generation pass and depth gate.

The NIGHT_2 generator already places channelled buttons/levers, platforms,
portals and breakables on the solved route. This pass:
- rejects any level that does not solve optimally or falls outside its world's
  NIGHT_2 depth/mandatory bands (exit code 1);
- optionally turns a share of plain pressure buttons into visually distinct
  levers (identical trigger semantics) only when the solver replay and all depth
  metrics stay unchanged;
- verifies the recorded optimal solution replays exactly.

Run after generate_levels.py.
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import analyze_level, depth_issues, solution_valid, COLS, ROWS  # noqa: E402


def grid_list(lvl):
    return [list(r) for r in lvl["grid"]]


def grid_str(g):
    return ["".join(r) for r in g]


def safe_lever_pass(lvl, counter, world, require_cores):
    """Convert every 3rd B to R if it keeps the same optimal solution/metrics."""
    if "R" in "".join(lvl.get("grid", [])):
        return counter, False
    g = grid_list(lvl)
    candidates = [(x, y) for y in range(ROWS) for x in range(COLS) if g[y][x] == "B"]
    if not candidates:
        return counter, False
    chosen = None
    for (x, y) in candidates:
        counter += 1
        if counter % 3 == 0:
            chosen = (x, y)
            break
    if chosen is None:
        # still keep deterministic counter progression for later levels
        counter += 0
        return counter, False
    g[chosen[1]][chosen[0]] = "R"
    trial = dict(lvl)
    trial["grid"] = grid_str(g)
    m = analyze_level(trial, check_mandatory=True, require_cores=require_cores)
    if not m.get("solvable") or depth_issues(m, world):
        return counter, False
    ok, _ev = solution_valid(trial, lvl.get("solution", []), require_cores=require_cores)
    if not ok:
        return counter, False
    lvl["grid"] = trial["grid"]
    return counter, True


def main():
    errors = []
    total = 0
    converted = 0
    lever_counter = 0
    for path in sorted(glob.glob(os.path.join(ROOT, "levels", "*.json"))):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed_file = False
        for key in ("levels", "secrets", "trials"):
            for lvl in data.get(key, []):
                total += 1
                world = int(lvl.get("world", 1))
                is_boss = bool(lvl.get("boss")) or lvl.get("type") == "boss"
                require_cores = is_boss
                m = analyze_level(lvl, check_mandatory=True, require_cores=require_cores)
                if not m.get("solvable"):
                    errors.append(f"{lvl.get('id')}: unsolvable")
                    continue
                issues = depth_issues(m, world, is_boss=is_boss,
                                      is_secret=lvl.get("type") == "secret",
                                      is_trial=lvl.get("type") == "trial")
                recorded = lvl.get("solution", [])
                if not recorded:
                    issues.append("missing recorded solution")
                else:
                    ok, _ev = solution_valid(lvl, recorded, require_cores=require_cores)
                    if not ok:
                        issues.append("recorded solution replay failed")
                    if len(recorded) != m["actions"]:
                        issues.append(f"recorded length {len(recorded)} != optimal {m['actions']}")
                if issues:
                    errors.append(f"{lvl.get('id')}: {'; '.join(issues)}")
                    continue
                lever_counter, changed = safe_lever_pass(lvl, lever_counter, world, require_cores)
                if changed:
                    converted += 1
                    changed_file = True
        if changed_file:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False, indent=1)
    if errors:
        print(f"ENHANCE FAILED: {len(errors)} out-of-range/invalid level(s)")
        for e in errors[:40]:
            print("  ERROR:", e)
        sys.exit(1)
    print(f"enhanced: {total} levels checked, 0 rejected, {converted} lever conversions")


if __name__ == "__main__":
    main()
