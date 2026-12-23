#!/usr/bin/env python3
"""Verify every GRAVION level with the shared BFS gravity solver.

Checks:
- 32x18 grid, allowed cells, P/E consistency, explicit channel maps;
- optimal solution exists and the recorded solution replays exactly to the goal
  (and collects all boss cores) with optimal length;
- per-world NIGHT_2 depth bands: optimal action/swipe/key-action counts,
  footprint, mandatory mechanic families and mandatory subgoals;
- every placed button/door/platform/breakable/portal pair/barrier/bridge/
  fragile support/belt is actually required and used;
- reachability of exit, collectibles, story pickups, boss cores;
- trial swipe/time limits and valid mechanic placement.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import (analyze_level, depth_issues, solution_valid, reachable_cells,  # noqa: E402
                          solve, COLS, ROWS)

ALLOWED = set("#.PEDBX^LVTtRYHFlrudGSMNcKAW")
DIR_NAMES = {"down", "up", "left", "right"}
PLATFORM_KINDS = {"platform", "elevator", "temporary"}


def _cell(grid, x, y):
    if 0 <= x < COLS and 0 <= y < ROWS:
        return grid[y][x]
    return "#"


def _cell_key(x, y):
    return f"{x},{y}"


def _parse_key(key, issues, label):
    try:
        x, y = (int(v) for v in str(key).split(","))
        return (x, y)
    except Exception:
        issues.append(f"bad {label} key {key!r}")
        return None


def _check_map_cells(mapping, grid_cells, label, grid_ch, bucket, issues):
    mapped = set()
    for key in mapping:
        cell = _parse_key(key, issues, label)
        if cell is None:
            continue
        mapped.add(cell)
        if cell not in grid_cells:
            issues.append(f"channel {label} at {key} has no {grid_ch} cell")
    for cell in grid_cells:
        if cell not in mapped:
            issues.append(f"{label} at {cell[0]},{cell[1]} missing from channels.{bucket}")


def _check_channels(lvl, grid, issues):
    channels = lvl.get("channels")
    has_explicit = any(ch in "BRKDYH" for row in grid for ch in row)
    if channels is None:
        if has_explicit:
            issues.append("buttons/doors/barriers/bridges require an explicit channels map")
        return
    if not isinstance(channels, dict):
        issues.append("channels must be a dict")
        return
    btn_map = channels.get("buttons", {})
    door_map = channels.get("doors", {})
    barrier_map = channels.get("barriers", {})
    bridge_map = channels.get("bridges", {})
    portal_map = channels.get("portals", {})
    req_map = channels.get("requirements", {})
    if not all(isinstance(m, dict) for m in
               (btn_map, door_map, barrier_map, bridge_map, portal_map, req_map)):
        issues.append("channels buttons/doors/barriers/bridges/portals/requirements must be dicts")
        return
    grid_buttons = {(x, y) for y in range(ROWS) for x in range(COLS)
                    if grid[y][x] in "BRK"}
    grid_k = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "K"}
    grid_doors = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "D"}
    grid_barriers = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "Y"}
    grid_bridges = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "H"}
    grid_portals = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] in "Tt"}
    _check_map_cells(btn_map, grid_buttons, "button", "B/R/K", "buttons", issues)
    _check_map_cells(door_map, grid_doors, "door", "D", "doors", issues)
    _check_map_cells(barrier_map, grid_barriers, "barrier", "Y", "barriers", issues)
    _check_map_cells(bridge_map, grid_bridges, "bridge", "H", "bridges", issues)
    if portal_map:
        _check_map_cells(portal_map, grid_portals, "portal", "T/t", "portals", issues)
        p_ids = {}
        for key, val in portal_map.items():
            cell = _parse_key(key, issues, "portal")
            if cell is None:
                continue
            try:
                p_ids[cell] = int(val)
            except Exception:
                issues.append(f"bad portal channel id at {key}")
        if len(p_ids) == 2:
            vals = list(p_ids.values())
            if vals[0] != vals[1]:
                issues.append("gated portal pair must share one channel")
        elif len(p_ids) == 1 and len(grid_portals) == 2:
            issues.append("only one endpoint of a portal pair is gated")
    reqs = {}
    for k, v in req_map.items():
        try:
            cid = int(k)
            need = int(v)
        except Exception:
            issues.append(f"bad channel requirement {k!r}:{v!r}")
            continue
        if need < 1:
            issues.append(f"channel {cid} requirement must be >=1")
        reqs[cid] = need
    button_counts = {}
    for key, val in btn_map.items():
        try:
            cid = int(val)
        except Exception:
            issues.append(f"bad button channel id at {key}")
            continue
        button_counts[cid] = button_counts.get(cid, 0) + 1
        if cid not in reqs:
            issues.append(f"channel {cid} has no requirements entry")
    mappings = (
        ("door", door_map, "doors"),
        ("barrier", barrier_map, "barriers"),
        ("bridge", bridge_map, "bridges"),
        ("portal", portal_map, "portals"),
    )
    for label, mapping, bucket in mappings:
        for key, val in mapping.items():
            try:
                cid = int(val)
            except Exception:
                issues.append(f"bad {label} channel id at {key}")
                continue
            if cid not in button_counts:
                issues.append(f"{label} channel {cid} has no button/lever/plate")
            if cid not in reqs:
                issues.append(f"{label} channel {cid} has no requirements entry")
    for p in lvl.get("platforms", []):
        try:
            cid = int(p.get("channel", -1))
        except Exception:
            issues.append("bad platform channel")
            continue
        if cid not in button_counts:
            issues.append(f"platform channel {cid} has no button/lever/plate")
        if cid not in reqs:
            issues.append(f"platform channel {cid} has no requirements entry")
    for cid, need in reqs.items():
        if need > button_counts.get(cid, 0):
            issues.append(f"channel {cid} needs {need} activations but has {button_counts.get(cid, 0)} buttons/plates")


def check_one(lvl, require_cores=False):
    issues = []
    grid = lvl.get("grid", [])
    if len(grid) != ROWS or any(len(r) != COLS for r in grid):
        return ["invalid grid dimensions"]
    bad_chars = sorted({ch for row in grid for ch in row if ch not in ALLOWED})
    if bad_chars:
        issues.append(f"unknown grid chars {bad_chars}")
    p_cells = [(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "P"]
    e_cells = [(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "E"]
    if len(p_cells) != 1:
        issues.append(f"expected exactly one P, found {len(p_cells)}")
    if len(e_cells) != 1:
        issues.append(f"expected exactly one E, found {len(e_cells)}")
    ps = lvl.get("player_start", {})
    ex = lvl.get("exit", {})
    if p_cells and (ps.get("x"), ps.get("y")) != p_cells[0]:
        issues.append("player_start does not match P cell")
    if e_cells and (ex.get("x"), ex.get("y")) != e_cells[0]:
        issues.append("exit does not match E cell")
    if issues:
        return issues
    _check_channels(lvl, grid, issues)

    # structural placements
    push_crates = [(x, y) for y in range(ROWS) for x in range(COLS)
                   if grid[y][x] == "c"]
    k_cells = [(x, y) for y in range(ROWS) for x in range(COLS)
               if grid[y][x] == "K"]
    if len(push_crates) > 1:
        issues.append(f"expected at most one push crate c, found {len(push_crates)}")
    if push_crates and not k_cells:
        issues.append("push crate c requires at least one crate-only plate K")
    if k_cells and not push_crates:
        issues.append("crate-only plate K requires a push crate c")
    gz = lvl.get("gravity_zones", {})
    if not isinstance(gz, dict):
        issues.append("gravity_zones must be a dict")
        gz = {}
    gz_cells = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] == "G"}
    gz_mapped = set()
    for key, val in gz.items():
        cell = _parse_key(key, issues, "gravity zone")
        if cell is None:
            continue
        gz_mapped.add(cell)
        if cell not in gz_cells:
            issues.append(f"gravity_zones entry at {key} has no G cell")
        if str(val) not in DIR_NAMES:
            issues.append(f"bad gravity zone direction {val!r} at {key}")
    for cell in gz_cells:
        if cell not in gz_mapped:
            issues.append(f"G cell at {cell[0]},{cell[1]} missing from gravity_zones")
    mf = lvl.get("magnetic_fields", {})
    if not isinstance(mf, dict):
        issues.append("magnetic_fields must be a dict")
        mf = {}
    mf_cells = {(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] in "MN"}
    mf_mapped = set()
    for key, val in mf.items():
        cell = _parse_key(key, issues, "magnetic field")
        if cell is None:
            continue
        mf_mapped.add(cell)
        if cell not in mf_cells:
            issues.append(f"magnetic_fields entry at {key} has no M/N cell")
        if str(val) not in DIR_NAMES:
            issues.append(f"bad magnetic field direction {val!r} at {key}")
    for cell in mf_cells:
        if cell not in mf_mapped:
            issues.append(f"{grid[cell[1]][cell[0]]} cell at {cell[0]},{cell[1]} missing from magnetic_fields")
    for c in lvl.get("crates", []):
        x, y = int(c.get("x", -1)), int(c.get("y", -1))
        if not (0 <= x < COLS and 0 <= y < ROWS) or grid[y][x] == "#":
            issues.append(f"crate at {x},{y} is not on a floor cell")
        if c.get("kind") not in ("normal", "heavy", "magnetic", "energy", "breakable"):
            issues.append(f"unknown crate kind {c.get('kind')}")
    for p in lvl.get("platforms", []):
        for kx, ky in (("x", "y"), ("to_x", "to_y")):
            try:
                x, y = int(p[kx]), int(p[ky])
            except Exception:
                issues.append("malformed platform coordinates")
                continue
            if not (0 <= x < COLS and 0 <= y < ROWS) or grid[y][x] in "#^LVAW":
                issues.append(f"platform endpoint {x},{y} is blocked")
        if p.get("kind", "platform") not in PLATFORM_KINDS:
            issues.append(f"unknown platform kind {p.get('kind')!r}")
        if (int(p.get("x", -1)), int(p.get("y", -1))) == (int(p.get("to_x", -1)), int(p.get("to_y", -1))):
            issues.append("platform source equals target")
    for c in lvl.get("collectibles", []):
        x, y = int(c.get("x", -1)), int(c.get("y", -1))
        if not (0 <= x < COLS and 0 <= y < ROWS) or grid[y][x] in "#^LVAYHFDW":
            issues.append(f"collectible at {x},{y} is not on an open cell")
    sp = lvl.get("story_pickup")
    if isinstance(sp, dict) and "x" in sp and "y" in sp:
        x, y = int(sp["x"]), int(sp["y"])
        if not (0 <= x < COLS and 0 <= y < ROWS) or grid[y][x] in "#^LVAYHFDW":
            issues.append("story pickup is not on an open cell")

    is_boss = bool(lvl.get("boss")) or lvl.get("type") == "boss"
    if require_cores or is_boss:
        require_cores = True
    boss = lvl.get("boss", {})
    if is_boss:
        cores = boss.get("cores", [])
        if len(cores) < 3:
            issues.append("boss needs at least 3 cores")
        core_cells = set()
        for c in cores:
            try:
                x, y = int(c["x"]), int(c["y"])
            except Exception:
                issues.append("malformed boss core")
                continue
            if not (0 <= x < COLS and 0 <= y < ROWS) or grid[y][x] in "#^LVAYHFDW":
                issues.append(f"boss core at {x},{y} is not on an open cell")
            if (x, y) in core_cells:
                issues.append("duplicate boss core cell")
            core_cells.add((x, y))
        if boss.get("key") not in ("guardian", "magnet_colossus", "hunter", "portal_keeper",
                                   "distorter", "central_defender", "station_ai"):
            issues.append(f"unknown boss key {boss.get('key')}")

    world = int(lvl.get("world", 1))
    if world < 1 or world > 5:
        issues.append(f"invalid world {world}")
        world = 1

    metrics = analyze_level(lvl, check_mandatory=True, require_cores=require_cores)
    if not metrics.get("solvable"):
        issues.append("unsolvable")
        return issues
    if require_cores and metrics.get("total_cores", 0) and metrics.get("cores", 0) != metrics.get("total_cores", 0):
        issues.append("optimal solution does not collect all boss cores")

    recorded = lvl.get("solution", [])
    if not recorded:
        issues.append("no recorded solution")
    else:
        ok, _ev = solution_valid(lvl, recorded, require_cores=require_cores)
        if not ok:
            issues.append("recorded solution does not reach goal/cores")
        if len(recorded) != metrics["actions"]:
            issues.append(f"recorded solution length {len(recorded)} != optimal {metrics['actions']}")
        if recorded != metrics.get("solution"):
            # A different optimal sequence is acceptable if it replays validly and
            # has optimal length, but generator output should match the solver.
            ok2, _ = solution_valid(lvl, metrics["solution"], require_cores=require_cores)
            if not ok2:
                issues.append("solver optimal solution failed replay")

    issues.extend(depth_issues(metrics, world, is_boss=is_boss,
                               is_secret=lvl.get("type") == "secret",
                               is_trial=lvl.get("type") == "trial"))

    reach = reachable_cells(lvl)
    visited = metrics.get("visited", set())
    if e_cells and e_cells[0] not in reach:
        issues.append("exit not reachable")
    for c in lvl.get("crates", []):
        x, y = int(c.get("x", -1)), int(c.get("y", -1))
        if (x, y) not in reach:
            issues.append(f"crate unreachable at ({x},{y})")
        elif (x, y) in visited:
            issues.append(f"crate at ({x},{y}) sits on the optimal route")
        if 0 <= y < ROWS - 1 and not (0 <= x < COLS and grid[y + 1][x] == "#"):
            issues.append(f"crate at ({x},{y}) has no floor support")
    for c in lvl.get("collectibles", []):
        if (c["x"], c["y"]) not in reach:
            issues.append(f"collectible {c.get('uid')} unreachable at ({c['x']},{c['y']})")
        elif (c["x"], c["y"]) in visited:
            issues.append(f"collectible {c.get('uid')} sits on the optimal route")
    if isinstance(sp, dict) and "x" in sp and "y" in sp:
        if (sp["x"], sp["y"]) not in reach:
            issues.append("story pickup unreachable")
        elif (sp["x"], sp["y"]) in visited:
            issues.append("story pickup sits on the optimal route")
    if is_boss:
        for c in boss.get("cores", []):
            if (c["x"], c["y"]) not in reach:
                issues.append(f"boss core unreachable at ({c['x']},{c['y']})")

    tr = lvl.get("trial")
    if isinstance(tr, dict):
        kind = tr.get("kind")
        try:
            value = int(tr.get("value", 0))
        except Exception:
            value = 0
            issues.append("invalid trial value")
        if kind == "swipe_limit":
            if value < 1:
                issues.append("swipe_limit must be positive")
            if metrics["swipes"] > value:
                issues.append(f"optimal solution uses {metrics['swipes']} swipes > limit {value}")
            if solve(lvl, max_swipes=max(1, value), require_cores=require_cores) is None:
                issues.append(f"no solution within swipe limit {value}")
        elif kind == "time_limit":
            if value < 10:
                issues.append(f"time_limit too small: {value}")
        else:
            issues.append(f"invalid trial kind {kind}")
    return issues


def main():
    total = 0
    failed = 0
    expected_main = 0
    for w in range(1, 6):
        path = os.path.join(ROOT, "levels", f"world_{w:02d}.json")
        if not os.path.exists(path):
            print(f"MISSING {path}")
            failed += 1
            continue
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        levels = data.get("levels", [])
        if len(levels) != 30:
            print(f"FAIL world_{w:02d}: expected 30 levels, got {len(levels)}")
            failed += 1
        for lvl in levels:
            expected_main += 1
            total += 1
            issues = check_one(lvl)
            if issues:
                failed += 1
                print(f"FAIL level {lvl.get('id')}: {'; '.join(issues)}")
    if expected_main != 150:
        print(f"FAIL main level count {expected_main} != 150")
        failed += 1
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
