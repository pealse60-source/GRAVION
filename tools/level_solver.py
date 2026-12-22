#!/usr/bin/env python3
"""GRAVION grid solver shared by generator, verifier and depth metrics.

Rules match the in-game CharacterBody2D model:
- The robot rests on a surface (solid cell behind it along gravity) or falls along gravity.
- Actions: swipe gravity to one of 4 directions; move left/right tangentially along the surface.
- Portals T/t teleport instantly; buttons B (pressure) and levers R activate channels.
- Doors D / platforms with a channel stay closed until that channel has enough
  activations (default requirement: 1). Missing "channels" data means legacy
  behaviour: every button opens every door and every channel -1 platform.
- Energy barriers Y are gated by channels.barriers and behave like laser doors:
  blocked until their channel reaches its requirement, then passable.
- Temporary bridges H are gated by channels.bridges. Inactive bridges are absent
  (blocked gap); once their channel activates they become passable hard-light deck
  cells like a door spanning a broken corridor.
- Fragile surfaces F are solid support cells that collapse permanently once the
  robot leaves them (state tracks collapsed cells).
- Conveyor/flow tiles l/r/u/d push a resting robot along their direction while
  that direction is tangential to the current gravity (auto-slide in BFS).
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
BELT_DIRS = {
    "l": (-1, 0),
    "r": (1, 0),
    "u": (0, -1),
    "d": (0, 1),
}
BELT_CHARS = "lrud"
BARRIER_CHARS = "YH"

MECHANIC_KEYS = (
    "buttons", "doors", "portals", "platforms", "breakables",
    "barriers", "bridges", "belts", "fragiles",
)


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
    barriers = {}
    bridges = {}
    platforms = []
    fragile_cells = []
    fragile_index = {}
    core_cells = {}
    cores = []
    if isinstance(level.get("boss"), dict):
        cores = level["boss"].get("cores", [])
        core_cells = {(c["x"], c["y"]): i for i, c in enumerate(cores)}
    channels = level.get("channels") if isinstance(level.get("channels"), dict) else {}
    btn_ch = channels.get("buttons", {}) if isinstance(channels.get("buttons"), dict) else {}
    door_ch = channels.get("doors", {}) if isinstance(channels.get("doors"), dict) else {}
    barrier_ch = channels.get("barriers", {}) if isinstance(channels.get("barriers"), dict) else {}
    bridge_ch = channels.get("bridges", {}) if isinstance(channels.get("bridges"), dict) else {}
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
            elif ch == "Y":
                barriers[(x, y)] = int(barrier_ch.get(_cell_key(x, y), -1))
            elif ch == "H":
                bridges[(x, y)] = int(bridge_ch.get(_cell_key(x, y), -1))
            elif ch == "F":
                fragile_index[(x, y)] = len(fragile_cells)
                fragile_cells.append((x, y))
    for p in level.get("platforms", []):
        platforms.append({
            "x": int(p["x"]), "y": int(p["y"]),
            "to_x": int(p["to_x"]), "to_y": int(p["to_y"]),
            "channel": int(p.get("channel", -1)),
        })
    # default 1 activation for every channel that actually exists
    for b in buttons:
        requirements.setdefault(b["channel"], 1)
    for ch in set(list(doors.values()) + list(barriers.values())
                  + list(bridges.values()) + [p["channel"] for p in platforms] + [-1]):
        requirements.setdefault(ch, 1)
    if -1 in requirements:
        requirements[-1] = max(1, requirements[-1])
    return {
        "grid": grid,
        "portals": portals,
        "buttons": buttons,
        "button_index": button_index,
        "doors": doors,
        "barriers": barriers,
        "bridges": bridges,
        "platforms": platforms,
        "fragile_cells": fragile_cells,
        "fragile_index": fragile_index,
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
    barriers = parsed["barriers"]
    bridges = parsed["bridges"]
    fragile_index = parsed["fragile_index"]

    def active_set(mask):
        return _active_channels(mask, parsed, active_cache)

    def blocked2(x, y, mask, fmask=0):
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
        if ch == "Y":
            return barriers.get((x, y), -1) not in active
        if ch == "H":
            # A temporary hard-light bridge is an impassable gap until active.
            return bridges.get((x, y), -1) not in active
        if ch == "F":
            idx = fragile_index.get((x, y))
            if idx is not None and (fmask & (1 << idx)):
                return False
            return True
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

    def consume_support(fmask, x, y, g):
        """Collapse a fragile support cell the robot is leaving."""
        dx, dy = DIRS[g]
        sx, sy = x + dx, y + dy
        if 0 <= sx < COLS and 0 <= sy < ROWS and grid[sy][sx] == "F":
            idx = fragile_index.get((sx, sy))
            if idx is not None:
                fmask |= 1 << idx
        return fmask

    def _trace_enter(ev, cx, cy, g, mask):
        ch = grid[cy][cx]
        ev["visited"].add((cx, cy))
        if not ev["order"] or ev["order"][-1] != (cx, cy):
            ev["order"].append((cx, cy))
        if ch in ("B", "R"):
            ev["buttons"][(cx, cy)] = ch
        elif ch == "X":
            ev["breakables"].add((cx, cy))
        elif ch == "D":
            ev["doors"].add((cx, cy))
        elif ch == "Y":
            ev["barriers"].add((cx, cy))
        elif ch == "H":
            ev["bridges"].add((cx, cy))
        elif ch in BELT_DIRS:
            ev["belts"].add((cx, cy))
        if (cx, cy) in plat_start:
            active = active_set(mask)
            for i, p in enumerate(platforms):
                if p["channel"] in active and (cx, cy) == (p["x"], p["y"]):
                    ev["platforms"].add(i)

    def _trace_support(ev, x, y, g, fmask):
        dx, dy = DIRS[g]
        sx, sy = x + dx, y + dy
        if not (0 <= sx < COLS and 0 <= sy < ROWS):
            return
        ev["supports"].add((x, y, sx, sy, g))
        ch = grid[sy][sx]
        if ch == "F":
            idx = fragile_index.get((sx, sy))
            if idx is not None and not (fmask & (1 << idx)):
                ev["fragiles"].add((sx, sy))

    def settle(x, y, g, mask, cm, fmask=0, trace=None, collect=None):
        """Enter a cell, fall along gravity, then auto-slide on belts until rest.

        Returns (x, y, mask, core_mask, fragile_mask).
        """
        def enter(cx, cy):
            nonlocal mask, cm
            if trace is not None:
                px, py = cx, cy
                cx, cy = teleport(cx, cy)
                if (cx, cy) != (px, py):
                    trace["portals"] += 1
                    trace["portal_cells"].add((px, py))
                    trace["portal_cells"].add((cx, cy))
            else:
                cx, cy = teleport(cx, cy)
            mask = press(cx, cy, mask)
            c = core_at(cx, cy)
            if c is not None:
                cm |= 1 << c
            if trace is not None:
                _trace_enter(trace, cx, cy, g, mask)
            if collect is not None:
                collect.add((cx, cy))
            return cx, cy

        x, y = enter(x, y)
        steps = 0
        guard = set()
        while steps < 160:
            steps += 1
            dx, dy = DIRS[g]
            seen = set()
            while True:
                nx, ny = x + dx, y + dy
                if blocked2(nx, ny, mask, fmask):
                    break
                if (nx, ny) in seen:
                    break
                seen.add((nx, ny))
                x, y = nx, ny
                x, y = enter(x, y)
            if trace is not None:
                _trace_support(trace, x, y, g, fmask)
            pushed = False
            ch = grid[y][x]
            if ch in BELT_DIRS:
                bx, by = BELT_DIRS[ch]
                if bx * dx + by * dy == 0:
                    nx, ny = x + bx, y + by
                    if not blocked2(nx, ny, mask, fmask):
                        key = (x, y, g, mask, fmask, ch)
                        if key in guard:
                            break
                        guard.add(key)
                        fmask = consume_support(fmask, x, y, g)
                        x, y = enter(nx, ny)
                        pushed = True
            if not pushed:
                break
        return x, y, mask, cm, fmask

    def landing(x, y, g, mask, cm, fmask=0):
        return settle(x, y, g, mask, cm, fmask)

    return {
        "parsed": parsed,
        "grid": grid,
        "blocked": blocked2,
        "teleport": teleport,
        "press": press,
        "core_at": core_at,
        "consume_support": consume_support,
        "settle": settle,
        "landing": landing,
        "active_set": active_set,
        "plat_start": plat_start,
        "plat_target": plat_target,
    }


def _trace(rt, actions, start, exit_cell, ncores, require_cores):
    """Replay an action list with the exact same rules as _search and collect
    every visited cell plus required mechanic events for depth metrics."""
    parsed = rt["parsed"]
    ev = {
        "swipes": 0, "moves": 0, "portals": 0, "portal_cells": set(),
        "buttons": {}, "doors": set(), "breakables": set(),
        "platforms": set(), "barriers": set(), "bridges": set(),
        "belts": set(), "fragiles": set(), "supports": set(),
        "visited": set(), "positions": [], "rests": [], "order": [],
    }
    g = "down"
    x, y, mask, core_mask, fmask = rt["settle"](
        start[0], start[1], g, 0, 0, 0, trace=ev)
    ev["positions"] = [(x, y)]
    ev["rests"].append((x, y, g))
    for act in actions:
        kind, val = act.split(":", 1)
        if kind == "S":
            fmask = rt["consume_support"](fmask, x, y, g)
            g = val
            ev["swipes"] += 1
            x, y, mask, core_mask, fmask = rt["settle"](
                x, y, g, mask, core_mask, fmask, trace=ev)
        elif kind == "M":
            tx, ty = tangent_right(g)
            sign = 1 if val == "right" else -1
            nx, ny = x + tx * sign, y + ty * sign
            if not rt["blocked"](nx, ny, mask, fmask):
                ev["moves"] += 1
                fmask = rt["consume_support"](fmask, x, y, g)
                x, y, mask, core_mask, fmask = rt["settle"](
                    nx, ny, g, mask, core_mask, fmask, trace=ev)
        ev["positions"].append((x, y))
        ev["rests"].append((x, y, g))
    ev["final_pos"] = (x, y)
    ev["final_mask"] = mask
    ev["final_cores"] = core_mask
    ev["final_fmask"] = fmask
    ev["solved_exit"] = (x, y) == exit_cell
    ev["cores_ok"] = (not require_cores) or core_mask == ((1 << ncores) - 1 if ncores else 0)
    return ev


def _search(rt, require_cores, max_states, max_swipes=None, target_exit=None):
    parsed = rt["parsed"]
    grid = rt["grid"]
    blocked = rt["blocked"]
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

    # A state is (x, y, g, mask, core_mask, fragile_mask[, swipes]). Swipes are
    # only part of the identity when a hard swipe limit is requested.
    sw_in_key = max_swipes is not None
    sx, sy, m0, c0, f0 = landing(start[0], start[1], "down", 0, 0, 0)
    if sw_in_key:
        start_state = (sx, sy, "down", m0, c0, f0, 0)
    else:
        start_state = (sx, sy, "down", m0, c0, f0)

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
            x, y, g, mask, cm, fm, sw = st
        else:
            x, y, g, mask, cm, fm = st
            sw = 0
        tx, ty = tangent_right(g)
        for sign, label in ((1, "right"), (-1, "left")):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, mask, fm):
                continue
            fm2 = rt["consume_support"](fm, x, y, g)
            nx, ny, nm, ncm, nfm = landing(nx, ny, g, mask, cm, fm2)
            if sw_in_key:
                ns = (nx, ny, g, nm, ncm, nfm, sw)
            else:
                ns = (nx, ny, g, nm, ncm, nfm)
            if ns not in parent:
                parent[ns] = st
                act_of[ns] = "M:" + label
                if is_goal(nx, ny, ncm):
                    goal_state = ns
                    break
                q.append(ns)
        if goal_state is not None:
            break
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            if sw_in_key and max_swipes is not None and sw + 1 > max_swipes:
                continue
            fm2 = rt["consume_support"](fm, x, y, g)
            nx, ny, nm, ncm, nfm = landing(x, y, g2, mask, cm, fm2)
            if sw_in_key:
                ns = (nx, ny, g2, nm, ncm, nfm, sw + 1)
            else:
                ns = (nx, ny, g2, nm, ncm, nfm)
            if ns not in parent:
                parent[ns] = st
                act_of[ns] = "S:" + g2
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

    Includes cells passed through while falling/landing and while auto-sliding
    on conveyor tiles.
    """
    rt = _make_runtime(level)
    grid = rt["grid"]
    blocked = rt["blocked"]
    settle = rt["settle"]
    start = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
    if start is None:
        return set()
    cells = set()
    sx, sy, m0, _c0, f0 = settle(start[0], start[1], "down", 0, 0, 0, collect=cells)
    cells.add((sx, sy))
    seen = {(sx, sy, "down", m0, f0)}
    q = deque([(sx, sy, "down", m0, f0)])
    limit = 120000
    while q and len(seen) < limit:
        x, y, g, mask, fm = q.popleft()
        tx, ty = tangent_right(g)
        for sign in (1, -1):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, mask, fm):
                continue
            fm2 = rt["consume_support"](fm, x, y, g)
            nx2, ny2, nm, _cm, nfm = settle(nx, ny, g, mask, 0, fm2, collect=cells)
            st = (nx2, ny2, g, nm, nfm)
            if st not in seen:
                seen.add(st)
                q.append(st)
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            fm2 = rt["consume_support"](fm, x, y, g)
            nx2, ny2, nm, _cm, nfm = settle(x, y, g2, mask, 0, fm2, collect=cells)
            st = (nx2, ny2, g2, nm, nfm)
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
      buttons, doors, portals, platforms, breakables, barriers, bridges,
      belts, fragiles, mechanics, mandatory, mandatory_groups, mandatory_subgoals.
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
        "breakables": 0, "barriers": 0, "bridges": 0, "belts": 0,
        "fragiles": 0, "mechanics": 0,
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
        "barriers": len(ev["barriers"]),
        "bridges": len(ev["bridges"]),
        "belts": len(ev["belts"]),
        "fragiles": len(ev["fragiles"]),
        "hazards": count_char(level, "^LV"),
        "placed_buttons": count_char(level, "BR"),
        "placed_doors": count_char(level, "D"),
        "placed_breakables": count_char(level, "X"),
        "placed_barriers": count_char(level, "Y"),
        "placed_bridges": count_char(level, "H"),
        "placed_belts": count_char(level, BELT_CHARS),
        "placed_fragiles": count_char(level, "F"),
        "placed_platforms": len(level.get("platforms", [])),
        "placed_portals": count_char(level, "Tt"),
        "cores": bin(ev["final_cores"]).count("1") if ncores else 0,
        "total_cores": ncores,
        "visited": ev["visited"],
        "route_order": ev["order"],
        "rests": ev["rests"],
        "supports": sorted(ev["supports"]),
        "button_cells": sorted(ev["buttons"].keys()),
        "door_cells": sorted(ev["doors"]),
        "breakable_cells": sorted(ev["breakables"]),
        "barrier_cells": sorted(ev["barriers"]),
        "bridge_cells": sorted(ev["bridges"]),
        "belt_cells": sorted(ev["belts"]),
        "fragile_cells": sorted(ev["fragiles"]),
        "platform_indices": sorted(ev["platforms"]),
    })
    out["key_actions"] = (out["swipes"] + out["buttons"] + out["doors"]
                          + out["portals"] + out["platforms"]
                          + out["breakables"] + out["barriers"])
    out["mechanic_events"] = (out["buttons"] + out["doors"] + out["portals"]
                              + out["platforms"] + out["breakables"]
                              + out["barriers"] + out["bridges"]
                              + out["belts"] + out["fragiles"])
    types = 0
    for k in ("buttons", "doors", "portals", "platforms", "breakables",
              "barriers", "bridges", "belts", "fragiles"):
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
    has_barriers = bool(parsed["barriers"])
    has_bridges = bool(parsed["bridges"])
    has_fragiles = bool(parsed["fragile_cells"])
    has_belts = _grid_has(grid, BELT_CHARS)
    if check_mandatory:
        for k in ("buttons", "doors", "portals", "platforms", "breakables",
                  "barriers", "bridges", "belts", "fragiles"):
            out["mandatory"][k] = False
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
        if has_barriers:
            mod = _mutate_grid(level, {"Y": "#"})
            out["mandatory"]["barriers"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
        if has_bridges:
            mod = _mutate_grid(level, {"H": "#"})
            out["mandatory"]["bridges"] = solve(mod, max_states=max_states, require_cores=require_cores) is None
        if has_fragiles:
            mod = _mutate_grid(level, {"F": "."})
            no_frag = solve(mod, max_states=max_states, require_cores=require_cores)
            out["mandatory"]["fragiles"] = bool(
                no_frag is None or (out["fragiles"] > 0 and len(no_frag) > len(sol)))
        if has_belts:
            mod = _mutate_grid(level, {c: "." for c in BELT_CHARS})
            no_belt = solve(mod, max_states=max_states, require_cores=require_cores)
            out["mandatory"]["belts"] = bool(
                no_belt is None or (out["belts"] > 0 and len(no_belt) > len(sol)))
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
    if out["mandatory"].get("barriers"):
        sub += out["barriers"]
    if out["mandatory"].get("bridges"):
        sub += out["bridges"]
    if out["mandatory"].get("belts"):
        sub += out["belts"]
    if out["mandatory"].get("fragiles"):
        sub += out["fragiles"]
    if ncores > 0:
        sub += ncores
    out["mandatory_subgoals"] = sub
    return out


# Depth targets per world. key_actions = swipes + mechanic events along the
# optimal solution; footprint = distinct tiles occupied by the solution.
# mechanics = distinct mandatory mechanic families; mandatory_subgoals = number
# of individual mandatory interactions (buttons/doors/platforms/portals/x/
# barriers/bridges/belts/fragiles).
DEPTH_SPEC = {
    1: {"actions": (3, 14), "swipes": (1, 5), "key": (2, 5), "footprint": (20, 30),
        "mechanics": (1, 3), "mandatory": (1, 3), "subgoals": (1, 5),
        "branch": (2, 40), "hazards": (0, 0)},
    2: {"actions": (5, 22), "swipes": (2, 9), "key": (5, 13), "footprint": (30, 45),
        "mechanics": (2, 6), "mandatory": (2, 6), "subgoals": (3, 14),
        "branch": (6, 90), "hazards": (1, 7)},
    3: {"actions": (8, 32), "swipes": (4, 13), "key": (10, 21), "footprint": (40, 55),
        "mechanics": (3, 8), "mandatory": (3, 8), "subgoals": (5, 22),
        "branch": (10, 100), "hazards": (1, 7)},
    4: {"actions": (12, 38), "swipes": (6, 17), "key": (15, 29), "footprint": (50, 65),
        "mechanics": (4, 9), "mandatory": (4, 9), "subgoals": (8, 30),
        "branch": (16, 110), "hazards": (2, 8)},
    5: {"actions": (14, 62), "swipes": (8, 23), "key": (24, 48), "footprint": (60, 110),
        "mechanics": (5, 10), "mandatory": (5, 10), "subgoals": (11, 40),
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
        ("barriers", metrics.get("placed_barriers", 0), metrics.get("barriers", 0)),
        ("bridges", metrics.get("placed_bridges", 0), metrics.get("bridges", 0)),
        ("belts", metrics.get("placed_belts", 0), metrics.get("belts", 0)),
        ("fragiles", metrics.get("placed_fragiles", 0), metrics.get("fragiles", 0)),
    )
    for name, placed, used in checks_placed:
        if placed != used:
            issues.append(f"unused {name} {used}/{placed}")
    if metrics.get("placed_portals", 0) not in (0, 2):
        issues.append("portals must come in pairs")
    if metrics.get("placed_portals", 0) == 2 and metrics.get("portals", 0) < 1:
        issues.append("portal pair unused")
    mandatory = metrics.get("mandatory", {})
    for family, keys in (
            ("buttons", ("buttons",)),
            ("doors", ("doors",)),
            ("breakables", ("breakables",)),
            ("platforms", ("platforms",)),
            ("barriers", ("barriers",)),
            ("bridges", ("bridges",)),
            ("belts", ("belts",)),
            ("fragiles", ("fragiles",))):
        count = sum(metrics.get(k, 0) for k in keys)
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
    if int(world) >= 2 and metrics.get("barriers", 0) < 1:
        issues.append("no mandatory energy barrier")
    if int(world) >= 2 and metrics.get("belts", 0) < 1:
        issues.append("no mandatory conveyor/flow belt")
    if int(world) >= 3 and metrics.get("portals", 0) < 1:
        issues.append("no mandatory portal pair")
    if int(world) >= 3 and metrics.get("bridges", 0) < 1:
        issues.append("no mandatory bridge")
    if int(world) >= 4 and metrics.get("breakables", 0) < 1:
        issues.append("no mandatory breakable")
    if int(world) >= 4 and metrics.get("fragiles", 0) < 1:
        issues.append("no mandatory fragile surface")
    return issues


if __name__ == "__main__":
    import json, sys
    with open(sys.argv[1]) as f:
        lvl = json.load(f)
    m = analyze_level(lvl)
    print("SOLVED" if m["solvable"] else "UNSOLVABLE", m["actions"],
          "swipes", m["swipes"], "key", m["key_actions"], "footprint", m["footprint"])
    print(m.get("solution"))
