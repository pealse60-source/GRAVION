#!/usr/bin/env python3
"""GRAVION grid solver shared by generator, verifier and depth metrics.

Rules match the in-game CharacterBody2D model:
- The robot rests on a surface (solid cell behind it along gravity) or falls along gravity.
- Actions: swipe gravity to one of 4 directions; move left/right tangentially along the surface.
- Portals T/t teleport instantly; buttons B (pressure) and levers R activate channels.
- Doors D / platforms with a channel stay closed until that channel has enough
  activations (default requirement: 1). Missing "channels" data means legacy
  behaviour: every button opens every door and every channel -1 platform.
- Crate tiles are not part of the grid BFS (they are off-path physics props);
  breakable cells X are passable and get counted as mandatory interactions on
  the solution path; hazards ^ / L / V are impassable for safe planning.
"""
from collections import deque

COLS, ROWS = 32, 18
DIRS = {
    "down": (0, 1),
    "up": (0, -1),
    "left": (-1, 0),
    "right": (1, 0),
}
DIR_LIST = ["down", "up", "left", "right"]


def tangent_right(gname):
    dx, dy = DIRS[gname]
    # screen coords (y down): rotate gravity by -90 deg => (dy, -dx)
    return (dy, -dx)


def _cell_key(x, y):
    return "%d,%d" % (x, y)


def parse_level(level):
    """Return a parsed immutable view of the level for the solver/metrics."""
    grid = [list(row) for row in level["grid"]]
    portals = {}
    buttons = []
    button_index = {}
    doors = {}
    platforms = []
    core_cells = {}
    cores = []
    if isinstance(level.get("boss"), dict):
        cores = level["boss"].get("cores", [])
        core_cells = {(c["x"], c["y"]): i for i, c in enumerate(cores)}
    channels = level.get("channels") if isinstance(level.get("channels"), dict) else {}
    btn_ch = channels.get("buttons", {}) if isinstance(channels.get("buttons"), dict) else {}
    door_ch = channels.get("doors", {}) if isinstance(channels.get("doors"), dict) else {}
    req_raw = channels.get("requirements", {}) if isinstance(channels.get("requirements"), dict) else {}
    requirements = {}
    for k, v in req_raw.items():
        try:
            requirements[int(k)] = max(1, int(v))
        except (TypeError, ValueError):
            continue
    for y in range(ROWS):
        for x in range(COLS):
            ch = grid[y][x]
            if ch == "T":
                portals["T"] = (x, y)
            elif ch == "t":
                portals["t"] = (x, y)
            elif ch in ("B", "R"):
                cid = int(btn_ch.get(_cell_key(x, y), -1))
                button_index[(x, y)] = len(buttons)
                buttons.append({"x": x, "y": y, "channel": cid, "char": ch})
            elif ch == "D":
                doors[(x, y)] = int(door_ch.get(_cell_key(x, y), -1))
            elif ch == "X":
                pass
    for p in level.get("platforms", []):
        platforms.append({
            "x": int(p["x"]), "y": int(p["y"]),
            "to_x": int(p["to_x"]), "to_y": int(p["to_y"]),
            "channel": int(p.get("channel", -1)),
        })
    # default 1 activation for every channel that actually exists
    for b in buttons:
        requirements.setdefault(b["channel"], 1)
    for ch in set(list(doors.values()) + [p["channel"] for p in platforms] + [-1]):
        requirements.setdefault(ch, 1)
    # explicit requirement for -1 (legacy global bus) requires at least 1
    if -1 in requirements:
        requirements[-1] = max(1, requirements[-1])
    return {
        "grid": grid,
        "portals": portals,
        "buttons": buttons,
        "button_index": button_index,
        "doors": doors,
        "platforms": platforms,
        "requirements": requirements,
        "core_cells": core_cells,
        "cores": cores,
        "ncores": len(cores),
    }


def _active_channels(mask, parsed, cache):
    if mask in cache:
        return cache[mask]
    active = set()
    if mask == 0:
        cache[mask] = active
        return active
    counts = {}
    for i, b in enumerate(parsed["buttons"]):
        if mask & (1 << i):
            counts[b["channel"]] = counts.get(b["channel"], 0) + 1
    req = parsed["requirements"]
    for ch, n in counts.items():
        if n >= req.get(ch, 1):
            active.add(ch)
    cache[mask] = active
    return active


def _make_runtime(level):
    parsed = parse_level(level)
    grid = parsed["grid"]
    platforms = parsed["platforms"]
    portals = parsed["portals"]
    plat_start = {}
    plat_target = {}
    for i, p in enumerate(platforms):
        plat_start.setdefault((p["x"], p["y"]), []).append(i)
        plat_target.setdefault((p["to_x"], p["to_y"]), []).append(i)
    active_cache = {}
    doors = parsed["doors"]

    def active_set(mask):
        return _active_channels(mask, parsed, active_cache)

    def blocked2(x, y, mask):
        if x < 0 or y < 0 or x >= COLS or y >= ROWS:
            return True
        active = active_set(mask)
        if (x, y) in plat_start:
            free = False
            for i in plat_start[(x, y)]:
                if platforms[i]["channel"] in active:
                    free = True
                    break
            if not free:
                return True
        if (x, y) in plat_target:
            for i in plat_target[(x, y)]:
                if platforms[i]["channel"] in active:
                    return True
        ch = grid[y][x]
        if ch in ("#", "^", "L", "V"):
            return True
        if ch == "D":
            return doors.get((x, y), -1) not in active
        return False

    def teleport(x, y):
        ch = grid[y][x]
        if ch in ("T", "t") and len(portals) == 2:
            other = "t" if ch == "T" else "T"
            if other in portals:
                return portals[other]
        return (x, y)

    def press(x, y, mask):
        idx = parsed["button_index"].get((x, y))
        if idx is not None:
            mask |= 1 << idx
        return mask

    def core_at(x, y):
        return parsed["core_cells"].get((x, y))

    def landing(x, y, g, mask, core_mask=0):
        dx, dy = DIRS[g]
        x, y = teleport(x, y)
        mask = press(x, y, mask)
        c = core_at(x, y)
        if c is not None:
            core_mask |= 1 << c
        seen = set()
        while True:
            nx, ny = x + dx, y + dy
            if blocked2(nx, ny, mask):
                break
            if (nx, ny) in seen:
                break
            seen.add((nx, ny))
            x, y = nx, ny
            x, y = teleport(x, y)
            mask = press(x, y, mask)
            c = core_at(x, y)
            if c is not None:
                core_mask |= 1 << c
        return x, y, mask, core_mask

    return {
        "parsed": parsed,
        "grid": grid,
        "blocked": blocked2,
        "teleport": teleport,
        "press": press,
        "core_at": core_at,
        "landing": landing,
        "active_set": active_set,
        "plat_start": plat_start,
        "plat_target": plat_target,
    }




def _trace(rt, actions, start, exit_cell, ncores, require_cores):
    """Replay an action list with the exact same rules as _search and collect
    every visited cell plus required mechanic events for depth metrics."""
    grid = rt["grid"]
    blocked = rt["blocked"]
    teleport = rt["teleport"]
    press = rt["press"]
    core_at = rt["core_at"]
    parsed = rt["parsed"]
    ev = {
        "swipes": 0, "moves": 0, "portals": 0, "portal_cells": set(),
        "buttons": {}, "doors": set(), "breakables": set(),
        "platforms": set(), "visited": set(), "positions": [], "order": [],
    }

    def record(cx, cy):
        ev["visited"].add((cx, cy))
        if not ev["order"] or ev["order"][-1] != (cx, cy):
            ev["order"].append((cx, cy))

    def note_cell(cx, cy, mask):
        ch = grid[cy][cx]
        if ch in ("B", "R"):
            ev["buttons"][(cx, cy)] = ch
        elif ch == "X":
            ev["breakables"].add((cx, cy))
        elif ch == "D":
            ev["doors"].add((cx, cy))
        if (cx, cy) in rt["plat_start"]:
            active = rt["active_set"](mask)
            for i, p in enumerate(parsed["platforms"]):
                if p["channel"] in active and (cx, cy) == (p["x"], p["y"]):
                    ev["platforms"].add(i)

    def enter(cx, cy, mask, core_mask, allow_teleport=True):
        """Enter a cell from a move/fall: teleport, press, note, collect core."""
        if allow_teleport:
            px, py = cx, cy
            cx, cy = teleport(cx, cy)
            if (cx, cy) != (px, py):
                ev["portals"] += 1
                ev["portal_cells"].add((px, py))
                ev["portal_cells"].add((cx, cy))
        mask = press(cx, cy, mask)
        c = core_at(cx, cy)
        if c is not None:
            core_mask |= 1 << c
        record(cx, cy)
        note_cell(cx, cy, mask)
        return cx, cy, mask, core_mask

    def fall(x, y, g, mask, core_mask):
        dx, dy = DIRS[g]
        seen = set()
        while True:
            nx, ny = x + dx, y + dy
            if blocked(nx, ny, mask):
                break
            if (nx, ny) in seen:
                break
            seen.add((nx, ny))
            x, y, mask, core_mask = enter(nx, ny, mask, core_mask)
        return x, y, mask, core_mask

    g = "down"
    x, y, mask, core_mask = enter(start[0], start[1], 0, 0, allow_teleport=True)
    x, y, mask, core_mask = fall(x, y, g, mask, core_mask)
    ev["positions"] = [(x, y)]
    for act in actions:
        kind, val = act.split(":", 1)
        if kind == "S":
            g = val
            ev["swipes"] += 1
            x, y, mask, core_mask = fall(x, y, g, mask, core_mask)
        elif kind == "M":
            tx, ty = tangent_right(g)
            sign = 1 if val == "right" else -1
            nx, ny = x + tx * sign, y + ty * sign
            if not blocked(nx, ny, mask):
                ev["moves"] += 1
                nx, ny, mask, core_mask = enter(nx, ny, mask, core_mask)
                dx, dy = DIRS[g]
                if not blocked(nx + dx, ny + dy, mask):
                    x, y, mask, core_mask = fall(nx, ny, g, mask, core_mask)
                else:
                    x, y = nx, ny
        ev["positions"].append((x, y))
    ev["final_pos"] = (x, y)
    ev["final_mask"] = mask
    ev["final_cores"] = core_mask
    ev["solved_exit"] = (x, y) == exit_cell
    ev["cores_ok"] = (not require_cores) or core_mask == ((1 << ncores) - 1 if ncores else 0)
    return ev


def _search(rt, require_cores, max_states, max_swipes=None, target_exit=None):
    parsed = rt["parsed"]
    grid = rt["grid"]
    blocked = rt["blocked"]
    teleport = rt["teleport"]
    press = rt["press"]
    core_at = rt["core_at"]
    landing = rt["landing"]
    start = None
    exit_cell = target_exit
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E" and exit_cell is None:
                exit_cell = (x, y)
    if start is None or exit_cell is None:
        return None, 0
    ncores = parsed["ncores"]
    if require_cores is None:
        require_cores = bool(ncores)

    # A state is (x, y, g, mask, core_mask[, swipes]). Swipes are only part of
    # the identity when a hard swipe limit is requested; otherwise independent
    # counters would duplicate every position and explode the search.
    sw_in_key = max_swipes is not None
    sx, sy, m0, c0 = landing(start[0], start[1], "down", 0, 0)
    if sw_in_key:
        start_state = (sx, sy, "down", m0, c0, 0)
    else:
        start_state = (sx, sy, "down", m0, c0)

    def is_goal(x, y, cm):
        if (x, y) != exit_cell:
            return False
        if require_cores and ncores and cm != (1 << ncores) - 1:
            return False
        return True

    goal_state = None
    parent = {start_state: None}
    act_of = {}
    if is_goal(sx, sy, c0):
        goal_state = start_state
    q = deque([start_state])
    states = 0
    while q and goal_state is None and states < max_states:
        st = q.popleft()
        states += 1
        if sw_in_key:
            x, y, g, mask, cm, sw = st
        else:
            x, y, g, mask, cm = st
            sw = 0
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            if sw_in_key and max_swipes is not None and sw + 1 > max_swipes:
                continue
            nx, ny, nm, ncm = landing(x, y, g2, mask, cm)
            if sw_in_key:
                ns = (nx, ny, g2, nm, ncm, sw + 1)
            else:
                ns = (nx, ny, g2, nm, ncm)
            if ns not in parent:
                parent[ns] = st
                act_of[ns] = "S:" + g2
                if is_goal(nx, ny, ncm):
                    goal_state = ns
                    break
                q.append(ns)
        if goal_state is not None:
            break
        tx, ty = tangent_right(g)
        for sign, label in ((1, "right"), (-1, "left")):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, mask):
                continue
            px, py = nx, ny
            nx, ny = teleport(nx, ny)
            nm = press(nx, ny, mask)
            ncm = cm
            if (nx, ny) != (px, py):
                # teleports cannot land on a core in base rules, but keep safe
                pass
            c = core_at(nx, ny)
            if c is not None:
                ncm |= 1 << c
            dx, dy = DIRS[g]
            if not blocked(nx + dx, ny + dy, nm):
                nx, ny, nm, ncm = landing(nx, ny, g, nm, ncm)
            if sw_in_key:
                ns = (nx, ny, g, nm, ncm, sw)
            else:
                ns = (nx, ny, g, nm, ncm)
            if ns not in parent:
                parent[ns] = st
                act_of[ns] = "M:" + label
                if is_goal(nx, ny, ncm):
                    goal_state = ns
                    break
                q.append(ns)
        if goal_state is not None:
            break
    if goal_state is None:
        return None, states
    actions = []
    s = goal_state
    while parent[s] is not None:
        actions.append(act_of[s])
        s = parent[s]
    actions.reverse()
    return actions, states


def solve(level, max_states=80000, require_cores=None, max_swipes=None):
    """Return optimal action list or None. Action format:
    'S:down|up|left|right' swipe, 'M:left|right' tangential move.
    """
    rt = _make_runtime(level)
    actions, _states = _search(rt, require_cores, max_states, max_swipes=max_swipes)
    return actions


def reachable_cells(level):
    """All cells the robot can ever occupy (for collectible/subgoal placement).

    Includes cells passed through while falling/landing, not only resting cells,
    because collectibles/cores are picked up on contact along the fall path.
    """
    rt = _make_runtime(level)
    grid = rt["grid"]
    blocked = rt["blocked"]
    teleport = rt["teleport"]
    press = rt["press"]
    landing = rt["landing"]
    start = None
    exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E":
                exit_cell = (x, y)
    if start is None:
        return set()

    def fall_path(x, y, g, mask):
        dx, dy = DIRS[g]
        path = set()
        seen = set()
        while True:
            nx, ny = x + dx, y + dy
            if blocked(nx, ny, mask) or (nx, ny) in seen:
                break
            seen.add((nx, ny))
            x, y = nx, ny
            x, y = teleport(x, y)
            mask = press(x, y, mask)
            path.add((x, y))
        return x, y, mask, path

    sx, sy, m0, _c0 = landing(start[0], start[1], "down", 0, 0)
    cells = {(sx, sy)}
    # Include the starting descent path.
    _, _, _, sp = fall_path(start[0], start[1], "down", 0)
    cells |= sp
    seen = {(sx, sy, "down", m0)}
    q = deque([(sx, sy, "down", m0)])
    limit = 120000
    while q and len(seen) < limit:
        x, y, g, mask = q.popleft()
        cells.add((x, y))
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            nx, ny, nm, path = fall_path(x, y, g2, mask)
            cells |= path
            st = (nx, ny, g2, nm)
            if st not in seen:
                seen.add(st)
                q.append(st)
        tx, ty = tangent_right(g)
        for sign in (1, -1):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, mask):
                continue
            nx, ny = teleport(nx, ny)
            nm = press(nx, ny, mask)
            cells.add((nx, ny))
            dx, dy = DIRS[g]
            if not blocked(nx + dx, ny + dy, nm):
                nx2, ny2, nm2, path = fall_path(nx, ny, g, nm)
                cells |= path
                nx, ny, nm = nx2, ny2, nm2
            st = (nx, ny, g, nm)
            if st not in seen:
                seen.add(st)
                q.append(st)
    return cells

def _grid_has(grid, chars):
    return any(ch in chars for row in grid for ch in row)


def count_char(level, chars):
    return sum(1 for row in level.get("grid", []) for ch in row if ch in chars)


def trace_positions(level, actions):
    """Replay actions and return the set of cells occupied along the route."""
    rt = _make_runtime(level)
    grid = rt["grid"]
    start = None
    exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E":
                exit_cell = (x, y)
    if start is None:
        return set()
    ev = _trace(rt, actions, start, exit_cell, rt["parsed"]["ncores"], False)
    return ev["visited"]


def _mutate_grid(level, replacements, clear_platforms=False):
    grid = [list(r) for r in level["grid"]]
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] in replacements:
                grid[y][x] = replacements[grid[y][x]]
    out = dict(level)
    out["grid"] = ["".join(r) for r in grid]
    if clear_platforms:
        out["platforms"] = []
    return out


def solution_valid(level, actions, require_cores=None):
    """Replay a recorded action list and check goal/core requirements."""
    rt = _make_runtime(level)
    grid = rt["grid"]
    start = None
    exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E":
                exit_cell = (x, y)
    if start is None or exit_cell is None:
        return False, None
    ncores = rt["parsed"]["ncores"]
    if require_cores is None:
        require_cores = bool(ncores)
    ev = _trace(rt, actions, start, exit_cell, ncores, require_cores)
    return bool(ev["solved_exit"] and ev["cores_ok"]), ev


def analyze_level(level, max_states=120000, require_cores=None, check_mandatory=True):
    """Solve a level and compute depth metrics + mandatory subgoal groups.

    Returned dict fields:
      solvable, actions, moves, swipes, key_actions, footprint,
      buttons, doors, portals, platforms, breakables, mechanics,
      mandatory (dict of booleans), mandatory_groups, mandatory_subgoals.
    """
    rt = _make_runtime(level)
    grid = rt["grid"]
    parsed = rt["parsed"]
    ncores = parsed["ncores"]
    if require_cores is None:
        require_cores = bool(ncores)
    sol, states = _search(rt, require_cores, max_states)
    out = {
        "solvable": sol is not None, "actions": 0, "moves": 0, "swipes": 0,
        "key_actions": 0, "footprint": 0, "states": states,
        "buttons": 0, "doors": 0, "portals": 0, "platforms": 0,
        "breakables": 0, "mechanics": 0,
        "branch_cells": 0, "hazard_shortcut": True,
        "mandatory": {}, "mandatory_groups": 0, "mandatory_subgoals": 0,
        "solution": sol,
    }
    if sol is None:
        return out
    start = (0, 0)
    exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E" and exit_cell is None:
                exit_cell = (x, y)
    ev = _trace(rt, sol, start, exit_cell, ncores, require_cores)
    out.update({
        "actions": len(sol),
        "moves": ev["moves"],
        "swipes": ev["swipes"],
        "footprint": len(ev["visited"]),
        "buttons": len(ev["buttons"]),
        "doors": len(ev["doors"]),
        "portals": ev["portals"],
        "portal_cells": sorted(ev["portal_cells"]),
        "platforms": len(ev["platforms"]),
        "breakables": len(ev["breakables"]),
        "hazards": count_char(level, "^LV"),
        "placed_buttons": count_char(level, "BR"),
        "placed_doors": count_char(level, "D"),
        "placed_breakables": count_char(level, "X"),
        "placed_platforms": len(level.get("platforms", [])),
        "placed_portals": count_char(level, "Tt"),
        "cores": bin(ev["final_cores"]).count("1") if ncores else 0,
        "total_cores": ncores,
        "visited": ev["visited"],
        "route_order": ev["order"],
        "button_cells": sorted(ev["buttons"].keys()),
        "door_cells": sorted(ev["doors"]),
        "breakable_cells": sorted(ev["breakables"]),
        "platform_indices": sorted(ev["platforms"]),
    })
    out["key_actions"] = out["swipes"] + out["buttons"] + out["doors"] + out["portals"] + out["platforms"] + out["breakables"]
    out["mechanic_events"] = out["buttons"] + out["doors"] + out["portals"] + out["platforms"] + out["breakables"]
    types = 0
    for k in ("buttons", "doors", "portals", "platforms", "breakables"):
        if out[k] > 0:
            types += 1
    out["mechanics"] = types
    # Branching depth: reachable cells that the optimal solution never visits.
    reach = reachable_cells(level)
    out["reachable"] = reach
    out["branch_cells"] = len(reach - set(ev["visited"]))
    # Hazards must guard a real shortcut: opening them has to shorten the solve.
    has_hazard = _grid_has(grid, "^LV")
    if has_hazard:
        free = _mutate_grid(level, {"^": ".", "L": ".", "V": "."})
        free_sol = solve(free, max_states=max_states, require_cores=require_cores)
        out["hazard_shortcut"] = bool(free_sol is not None and len(free_sol) < len(sol))
        out["hazard_free_actions"] = len(free_sol) if free_sol is not None else -1
    else:
        out["hazard_free_actions"] = out["actions"]
    # mandatory-feature checks by disabling each mechanic family
    has_buttons = bool(parsed["buttons"])
    has_doors = bool(parsed["doors"])
    has_portals = len(parsed["portals"]) == 2
    has_platforms = bool(parsed["platforms"])
    has_breakables = _grid_has(grid, "X")
    if check_mandatory:
        out["mandatory"]["buttons"] = False
        out["mandatory"]["doors"] = False
        out["mandatory"]["portals"] = False
        out["mandatory"]["platforms"] = False
        out["mandatory"]["breakables"] = False
        if has_buttons:
            mod = _mutate_grid(level, {"B": ".", "R": "."})
            out["mandatory"]["buttons"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
        if has_doors:
            mod = _mutate_grid(level, {"D": "#"})
            out["mandatory"]["doors"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
        if has_portals:
            mod = _mutate_grid(level, {"T": ".", "t": "."})
            out["mandatory"]["portals"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
        if has_platforms:
            mod = dict(level)
            mod["platforms"] = []
            unsolv_no_plats = solve(mod, max_states=max_states, require_cores=require_cores) is None
            stuck = dict(level)
            stuck_plats = []
            for p in parsed["platforms"]:
                q = dict(p)
                q["channel"] = 999999
                stuck_plats.append(q)
            stuck["platforms"] = stuck_plats
            unsolv_inactive = solve(stuck, max_states=max_states, require_cores=require_cores) is None
            out["mandatory"]["platforms"] = unsolv_no_plats or unsolv_inactive
        if has_breakables:
            mod = _mutate_grid(level, {"X": "#"})
            out["mandatory"]["breakables"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
    # every placed button must be needed (important for multi-button channels)
    if has_buttons:
        all_req = True
        for b in parsed["buttons"]:
            g2 = [list(r) for r in grid]
            g2[b["y"]][b["x"]] = "."
            mod = dict(level)
            mod["grid"] = ["".join(r) for r in g2]
            if solve(mod, max_states=max_states, require_cores=require_cores) is not None:
                all_req = False
                break
        out["mandatory"]["each_button"] = all_req
    out["mandatory_groups"] = sum(
        1 for k, v in out["mandatory"].items() if v and k != "each_button")
    sub = 0
    if out["mandatory"].get("buttons"):
        sub += out["buttons"]
    if out["mandatory"].get("doors"):
        sub += out["doors"]
    if out["mandatory"].get("portals"):
        sub += 1
    if out["mandatory"].get("platforms"):
        sub += max(1, out["platforms"])
    if out["mandatory"].get("breakables"):
        sub += out["breakables"]
    if ncores > 0:
        sub += ncores
    out["mandatory_subgoals"] = sub
    return out


# Depth targets per world. key_actions = swipes + mechanic events along the
# optimal solution; footprint = distinct tiles occupied by the solution.
# mechanics = distinct mandatory mechanic families; mandatory_subgoals = number
# of individual mandatory interactions (buttons/doors/platforms/portals/x).
DEPTH_SPEC = {
    1: {"actions": (3, 14), "swipes": (1, 5), "key": (2, 5), "footprint": (20, 30),
        "mechanics": (1, 3), "mandatory": (1, 3), "subgoals": (1, 5),
        "branch": (2, 40), "hazards": (0, 0)},
    2: {"actions": (5, 20), "swipes": (2, 8), "key": (5, 10), "footprint": (30, 45),
        "mechanics": (2, 3), "mandatory": (2, 3), "subgoals": (3, 10),
        "branch": (6, 90), "hazards": (1, 7)},
    3: {"actions": (8, 28), "swipes": (4, 12), "key": (10, 16), "footprint": (40, 55),
        "mechanics": (3, 4), "mandatory": (3, 4), "subgoals": (5, 16),
        "branch": (10, 100), "hazards": (1, 7)},
    4: {"actions": (12, 34), "swipes": (6, 16), "key": (15, 24), "footprint": (50, 65),
        "mechanics": (4, 5), "mandatory": (4, 5), "subgoals": (8, 22),
        "branch": (16, 110), "hazards": (2, 8)},
    5: {"actions": (14, 58), "swipes": (8, 22), "key": (24, 42), "footprint": (60, 110),
        "mechanics": (5, 5), "mandatory": (5, 5), "subgoals": (11, 36),
        "branch": (24, 130), "hazards": (2, 9)},
}


def depth_issues(metrics, world, is_boss=False, is_secret=False, is_trial=False):
    """Check depth metrics against the world target. Bosses use the same depth
    bands as their world (cores are validated separately by the caller)."""
    spec = DEPTH_SPEC.get(int(world), DEPTH_SPEC[1])
    issues = []
    if not metrics.get("solvable"):
        return ["unsolvable"]
    checks = (
        ("actions", metrics.get("actions", 0), spec["actions"]),
        ("swipes", metrics.get("swipes", 0), spec["swipes"]),
        ("key", metrics.get("key_actions", 0), spec["key"]),
        ("footprint", metrics.get("footprint", 0), spec["footprint"]),
        ("mechanics", metrics.get("mechanics", 0), spec["mechanics"]),
        ("mandatory", metrics.get("mandatory_groups", 0), spec["mandatory"]),
        ("subgoals", metrics.get("mandatory_subgoals", 0), spec["subgoals"]),
        ("branch", metrics.get("branch_cells", 0), spec["branch"]),
        ("hazards", metrics.get("hazards", 0), spec["hazards"]),
    )
    for name, val, (lo, hi) in checks:
        if val < lo or val > hi:
            issues.append(f"{name} {val} outside {lo}-{hi}")
    # Every placed mechanic must be used by the optimal solution and mandatory.
    checks_placed = (
        ("buttons", metrics.get("placed_buttons", 0), metrics.get("buttons", 0)),
        ("doors", metrics.get("placed_doors", 0), metrics.get("doors", 0)),
        ("breakables", metrics.get("placed_breakables", 0), metrics.get("breakables", 0)),
        ("platforms", metrics.get("placed_platforms", 0), metrics.get("platforms", 0)),
    )
    for name, placed, used in checks_placed:
        if placed != used:
            issues.append(f"unused {name} {used}/{placed}")
    if metrics.get("placed_portals", 0) not in (0, 2):
        issues.append("portals must come in pairs")
    if metrics.get("placed_portals", 0) == 2 and metrics.get("portals", 0) < 1:
        issues.append("portal pair unused")
    mandatory = metrics.get("mandatory", {})
    for family, count in (("buttons", metrics.get("buttons", 0)), ("doors", metrics.get("doors", 0)),
                          ("breakables", metrics.get("breakables", 0)), ("platforms", metrics.get("platforms", 0))):
        if count > 0 and not mandatory.get(family):
            issues.append(f"{family} not mandatory")
    if metrics.get("buttons", 0) > 0 and not mandatory.get("each_button"):
        issues.append("not every button required")
    if metrics.get("portals", 0) > 0 and not mandatory.get("portals"):
        issues.append("portals not mandatory")
    # World mechanic expectations and hazard presence.
    if metrics.get("hazards", 0) > 0 and not metrics.get("hazard_shortcut", False):
        issues.append("hazards do not guard a meaningful shortcut")
    if int(world) >= 2 and metrics.get("hazards", 0) < 1:
        issues.append("no hazard zones")
    if int(world) >= 2 and metrics.get("platforms", 0) < 1:
        issues.append("no mandatory platform")
    if int(world) >= 2 and (metrics.get("buttons", 0) < 1 or metrics.get("doors", 0) < 1):
        issues.append("no mandatory button-door lock")
    if int(world) >= 3 and metrics.get("portals", 0) < 1:
        issues.append("no mandatory portal pair")
    if int(world) >= 4 and metrics.get("breakables", 0) < 1:
        issues.append("no mandatory breakable")
    return issues


if __name__ == "__main__":
    import json, sys
    with open(sys.argv[1]) as f:
        lvl = json.load(f)
    m = analyze_level(lvl)
    print("SOLVED" if m["solvable"] else "UNSOLVABLE", m["actions"],
          "swipes", m["swipes"], "key", m["key_actions"], "footprint", m["footprint"])
    print(m.get("solution"))
