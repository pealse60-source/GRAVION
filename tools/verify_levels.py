#!/usr/bin/env python3
"""Verify every GRAVION level is playable with the shared BFS gravity solver."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import solve, reachable_cells, COLS, ROWS  # noqa: E402


def check_one(lvl, require_cores=False):
    issues = []
    grid = lvl.get("grid", [])
    if len(grid) != ROWS or any(len(r) != COLS for r in grid):
        return ["invalid grid dimensions"]
    is_boss = bool(lvl.get("boss"))
    if require_cores or is_boss:
        require_cores = True
    sol = solve(lvl, require_cores=require_cores)
    if sol is None:
        issues.append("unsolvable")
        return issues
    recorded = lvl.get("solution", [])
    if not recorded:
        issues.append("no recorded solution")
    else:
        if solve(lvl, require_cores=require_cores, max_swipes=None) is None:
            issues.append("recorded solution context unsolvable")
    reach = reachable_cells(lvl)
    # collectibles must be on cells reachable at some gravity orientation
    for c in lvl.get("collectibles", []):
        if (c["x"], c["y"]) not in reach:
            issues.append(f"collectible {c.get('uid')} unreachable at ({c['x']},{c['y']})")
    # exit reachable
    ex = lvl.get("exit", {})
    if ex and (ex.get("x"), ex.get("y")) not in reach:
        issues.append("exit not reachable")
    sp = lvl.get("story_pickup")
    if isinstance(sp, dict) and "x" in sp and "y" in sp:
        if (sp["x"], sp["y"]) not in reach:
            issues.append("story pickup unreachable")
    return issues


def main():
    total = 0
    failed = 0
    for w in range(1, 6):
        path = os.path.join(ROOT, "levels", f"world_{w:02d}.json")
        if not os.path.exists(path):
            print(f"MISSING {path}")
            failed += 1
            continue
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        for lvl in data.get("levels", []):
            total += 1
            issues = check_one(lvl)
            if issues:
                failed += 1
                print(f"FAIL level {lvl.get('id')}: {'; '.join(issues)}")
    for fname, key in (("secrets.json", "secrets"), ("trials.json", "trials")):
        path = os.path.join(ROOT, "levels", fname)
        if not os.path.exists(path):
            print(f"MISSING {path}")
            failed += 1
            continue
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        for lvl in data.get(key, []):
            total += 1
            issues = check_one(lvl)
            if issues:
                failed += 1
                print(f"FAIL {lvl.get('id')}: {'; '.join(issues)}")
    print(f"VERIFY: {total} levels checked, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
