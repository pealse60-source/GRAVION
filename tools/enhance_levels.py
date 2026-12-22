#!/usr/bin/env python3
"""Safe deterministic post-generation pass and depth gate.

The NIGHT_2 generator already places channelled buttons/levers, platforms,
portals, breakables, energy barriers, hard-light bridges, fragile supports and
conveyor/flow belts on the solved route. This pass:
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
from level_solver import (analyze_level, depth_issues, solution_valid, reachable_cells,  # noqa: E402
                          COLS, ROWS)


def grid_list(lvl):
    return [list(r) for r in lvl["grid"]]


def grid_str(g):
    return ["".join(r) for r in g]


def safe_lever_pass(lvl, counter, world, require_cores):
    """Turn one plain pressure button into a lever (identical trigger semantics)
    when the solver replay and all depth metrics stay unchanged.

    Levels that already contain a lever are left untouched, so the pass is
    idempotent: a second run converts 0 levels.
    """
    if "R" in "".join(lvl.get("grid", [])):
        return counter, False
    g = grid_list(lvl)
    candidates = [(x, y) for y in range(ROWS) for x in range(COLS) if g[y][x] == "B"]
    if not candidates:
        return counter, False
    for (x, y) in candidates:
        counter += 1
        g2 = [row[:] for row in g]
        g2[y][x] = "R"
        trial = dict(lvl)
        trial["grid"] = grid_str(g2)
        m = analyze_level(trial, check_mandatory=True, require_cores=require_cores)
        if not m.get("solvable") or depth_issues(m, world):
            continue
        ok, _ev = solution_valid(trial, lvl.get("solution", []), require_cores=require_cores)
        if not ok:
            continue
        lvl["grid"] = trial["grid"]
        return counter, True
    return counter, False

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
                if not issues:
                    reach = reachable_cells(lvl)
                    visited = m.get("visited", set())
                    grid = lvl.get("grid", [])
                    for c in lvl.get("crates", []):
                        x, y = int(c.get("x", -1)), int(c.get("y", -1))
                        if (x, y) not in reach or (x, y) in visited or \
                                not (0 <= y < ROWS - 1 and 0 <= x < COLS and grid[y + 1][x] == "#"):
                            issues.append(f"crate {x},{y} must be a supported off-route cell")
                    for c in lvl.get("collectibles", []):
                        pos = (int(c.get("x", -1)), int(c.get("y", -1)))
                        if pos not in reach or pos in visited:
                            issues.append(f"collectible {c.get('uid')} must be off-route and reachable")
                    sp = lvl.get("story_pickup")
                    if isinstance(sp, dict) and "x" in sp and "y" in sp:
                        pos = (int(sp["x"]), int(sp["y"]))
                        if pos not in reach or pos in visited:
                            issues.append("story pickup must be off-route and reachable")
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
