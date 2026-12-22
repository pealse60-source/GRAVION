#!/usr/bin/env python3
"""Deterministic post-generation pass:
- ties moving platforms to a reachable button so they are real puzzle elements;
- turns a share of buttons into levers (identical trigger semantics, different visuals).
Run after generate_levels.py. Uses the shared BFS solver to keep every level solvable.
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import solve, reachable_cells, COLS, ROWS  # noqa: E402


def grid_list(lvl):
    return [list(r) for r in lvl["grid"]]


def grid_str(g):
    return ["".join(r) for r in g]


def attach_platforms(lvl):
    plats = lvl.get("platforms", [])
    if not plats:
        return False
    g = grid_list(lvl)
    if any(ch == "B" or ch == "R" for row in g for ch in row):
        return False
    reach = reachable_cells(lvl)
    reserved = set()
    for p in plats:
        reserved.add((p["x"], p["y"]))
        reserved.add((p["to_x"], p["to_y"]))
    ps = lvl.get("player_start", {})
    ex = lvl.get("exit", {})
    for d in (ps, ex):
        if "x" in d and "y" in d:
            reserved.add((d["x"], d["y"]))
    cands = sorted(
        (x, y) for (x, y) in reach
        if 0 < x < COLS - 1 and 0 < y < ROWS - 1
        and g[y][x] == "." and (x, y) not in reserved
    )
    lid = lvl.get("id", 1)
    # spread candidate order deterministically by level id
    if cands:
        off = int(lid) % len(cands) if isinstance(lid, int) else 0
        cands = cands[off:] + cands[:off]
    for (bx, by) in cands[:40]:
        g2 = [row[:] for row in g]
        g2[by][bx] = "B"
        trial = dict(lvl)
        trial["grid"] = grid_str(g2)
        sol = solve(trial)
        if sol is None or len(sol) > 110 or len(sol) < 3:
            continue
        lvl["grid"] = trial["grid"]
        lvl["solution"] = sol
        return True
    return False


def convert_levers(lvl, counter):
    """Turn every 3rd button cell into a lever (R). Solver treats R like B."""
    if "R" in "".join(lvl.get("grid", [])):
        return counter
    g = grid_list(lvl)
    changed = False
    for y in range(ROWS):
        for x in range(COLS):
            if g[y][x] == "B":
                counter += 1
                if counter % 3 == 0:
                    g[y][x] = "R"
                    changed = True
    if changed:
        lvl["grid"] = grid_str(g)
    return counter


def main():
    lever_counter = 0
    attached = 0
    converted = 0
    for path in sorted(glob.glob(os.path.join(ROOT, "levels", "*.json"))):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed_file = False
        for key in ("levels", "secrets", "trials"):
            for lvl in data.get(key, []):
                if attach_platforms(lvl):
                    attached += 1
                    changed_file = True
                before = "R" in "".join(lvl.get("grid", []))
                lever_counter = convert_levers(lvl, lever_counter)
                if not before and "R" in "".join(lvl.get("grid", [])):
                    converted += 1
                    changed_file = True
        if changed_file:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False, indent=1)
    print(f"enhanced: {attached} platform levels linked to buttons, {converted} levels with levers")


if __name__ == "__main__":
    main()
