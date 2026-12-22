#!/usr/bin/env python3
"""GRAVION grid solver shared by generator and verifier.

Rules match the in-game CharacterBody2D model:
- The robot rests on a surface (solid cell behind it along gravity) or falls along gravity.
- Actions: swipe gravity to one of 4 directions; move left/right tangentially along the surface.
- Portals T/t teleport instantly; buttons B permanently open doors D / activate platforms.
- Spikes ^ and closed doors/active platforms are impassable for planning.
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


def parse_level(level):
    grid = [list(row) for row in level["grid"]]
    portals = {}
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "T":
                portals["T"] = (x, y)
            elif grid[y][x] == "t":
                portals["t"] = (x, y)
    platforms = level.get("platforms", [])
    cores = level.get("boss", {}).get("cores", []) if level.get("boss") else []
    core_cells = {(c["x"], c["y"]): i for i, c in enumerate(cores)}
    return grid, portals, platforms, core_cells, len(cores)


def solve(level, max_states=80000, require_cores=None, max_swipes=None):
    """Return list of actions or None. Action format:
    'S:down|up|left|right' swipe, 'M:left|right' tangential move.
    """
    grid, portals, platforms, core_cells, ncores = parse_level(level)
    if require_cores is None:
        require_cores = bool(ncores)

    def solid_count(ch, doors):
        if ch in ("#", "^", "L", "V"):
            return True
        if ch == "D":
            return not doors
        return False

    # platforms: dict (x,y)-> (to_x,to_y) active when doors open
    # channel -1 means tied to global doors flag; platform occupies (x,y) when closed,
    # (to_x,to_y) when open.
    plat_closed = {}
    plat_open = {}
    for p in platforms:
        if p.get("channel", -1) == -1:
            plat_closed[(p["x"], p["y"])] = True
            plat_open[(p["to_x"], p["to_y"])] = True

    def blocked(x, y, doors):
        if x < 0 or y < 0 or x >= COLS or y >= ROWS:
            return True
        if doors:
            if (x, y) in plat_open:
                return True
        else:
            if (x, y) in plat_closed:
                return True
        if (x, y) in plat_closed and doors and (x, y) not in plat_open:
            # platform left start cell when open
            pass
        return solid_count(grid[y][x], doors)

    def teleport(x, y):
        ch = grid[y][x]
        if ch in ("T", "t") and len(portals) == 2:
            other = "t" if ch == "T" else "T"
            if other in portals:
                return portals[other]
        return (x, y)

    def press(cx, cy, doors, mask):
        ch = grid[cy][cx]
        if ch in ("B", "R"):
            doors = True
        if (cx, cy) in core_cells:
            mask |= 1 << core_cells[(cx, cy)]
        return doors, mask

    def supported(x, y, g, doors):
        dx, dy = DIRS[g]
        nx, ny = x + dx, y + dy
        return blocked(nx, ny, doors)

    def landing(x, y, g, doors, mask):
        dx, dy = DIRS[g]
        seen = set()
        # portal on entry
        x, y = teleport(x, y)
        doors, mask = press(x, y, doors, mask)
        while True:
            nx, ny = x + dx, y + dy
            if blocked(nx, ny, doors):
                break
            if (nx, ny) in seen:
                break
            seen.add((nx, ny))
            x, y = nx, ny
            x, y = teleport(x, y)
            doors, mask = press(x, y, doors, mask)
        return x, y, doors, mask

    # find start and exit
    start = None
    exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E":
                exit_cell = (x, y)
    if start is None or exit_cell is None:
        return None

    # Initial normalized state under DOWN gravity
    g0 = "down"
    sx, sy = start
    sx, sy, d0, m0 = landing(sx, sy, g0, False, 0)
    if ncores and require_cores:
        full_mask = (1 << ncores) - 1
    else:
        full_mask = 0

    def is_goal(x, y, mask):
        if (x, y) != exit_cell:
            return False
        if require_cores and ncores and mask != full_mask:
            return False
        return True

    # BFS
    start_state = (sx, sy, g0, d0, m0, 0)  # last is swipes used
    q = deque([start_state])
    parent = {start_state: None}
    act_of = {}
    goal_state = None
    states = 0
    if is_goal(sx, sy, m0):
        goal_state = start_state
    while q and goal_state is None and states < max_states:
        state = q.popleft()
        states += 1
        x, y, g, doors, mask, sw = state
        # swaps
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            if max_swipes is not None and sw + 1 > max_swipes:
                continue
            nx, ny, nd, nm = landing(x, y, g2, doors, mask)
            ns = (nx, ny, g2, nd, nm, sw + 1)
            if ns not in parent:
                parent[ns] = state
                act_of[ns] = "S:" + g2
                if is_goal(nx, ny, nm):
                    goal_state = ns
                    break
                q.append(ns)
        if goal_state is not None:
            break
        # tangential moves
        tx, ty = tangent_right(g)
        for sign, label in ((1, "right"), (-1, "left")):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, doors):
                continue
            nx, ny = teleport(nx, ny)
            nd, nm = press(nx, ny, doors, mask)
            if not supported(nx, ny, g, nd):
                nx, ny, nd, nm = landing(nx, ny, g, nd, nm)
            ns = (nx, ny, g, nd, nm, sw)
            if ns not in parent:
                parent[ns] = state
                act_of[ns] = "M:" + label
                if is_goal(nx, ny, nm):
                    goal_state = ns
                    break
                q.append(ns)
        if goal_state is not None:
            break

    if goal_state is None:
        return None
    actions = []
    s = goal_state
    while parent[s] is not None:
        actions.append(act_of[s])
        s = parent[s]
    actions.reverse()
    return actions


def reachable_cells(level):
    """All cells the robot can ever rest on (for collectible placement)."""
    grid, portals, platforms, core_cells, ncores = parse_level(level)
    grid_plain = [row[:] for row in grid]

    # use solve machinery via exploration: temporarily create fake exit everywhere?
    # Simpler: BFS over (x,y,g,doors) without goal.
    plat_closed = {(p["x"], p["y"]) for p in platforms if p.get("channel", -1) == -1}
    plat_open = {(p["to_x"], p["to_y"]) for p in platforms if p.get("channel", -1) == -1}

    def blocked(x, y, doors):
        if x < 0 or y < 0 or x >= COLS or y >= ROWS:
            return True
        ch = grid_plain[y][x]
        if ch in ("#", "^", "L", "V"):
            return True
        if ch == "D":
            return not doors
        if doors and (x, y) in plat_open:
            return True
        if not doors and (x, y) in plat_closed:
            return True
        return False

    def teleport(x, y):
        ch = grid_plain[y][x]
        if ch in ("T", "t") and len(portals) == 2:
            other = "t" if ch == "T" else "T"
            if other in portals:
                return portals[other]
        return (x, y)

    def press(x, y, doors):
        if grid_plain[y][x] in ("B", "R"):
            return True
        return doors

    def supported(x, y, g, doors):
        dx, dy = DIRS[g]
        return blocked(x + dx, y + dy, doors)

    def landing(x, y, g, doors):
        dx, dy = DIRS[g]
        x, y = teleport(x, y)
        doors = press(x, y, doors)
        for _ in range(500):
            nx, ny = x + dx, y + dy
            if blocked(nx, ny, doors):
                break
            x, y = teleport(nx, ny)
            doors = press(x, y, doors)
        return x, y, doors

    start = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid_plain[y][x] == "P":
                start = (x, y)
    if not start:
        return set()
    sx, sy, d0 = landing(start[0], start[1], "down", False)
    seen = {(sx, sy, "down", d0)}
    q = deque([(sx, sy, "down", d0)])
    cells = {(sx, sy)}
    while q:
        x, y, g, doors = q.popleft()
        cells.add((x, y))
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            nx, ny, nd = landing(x, y, g2, doors)
            st = (nx, ny, g2, nd)
            if st not in seen:
                seen.add(st)
                q.append(st)
        tx, ty = tangent_right(g)
        for sign in (1, -1):
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, doors):
                continue
            nx, ny = teleport(nx, ny)
            nd = press(nx, ny, doors)
            if not supported(nx, ny, g, nd):
                nx, ny, nd = landing(nx, ny, g, nd)
            st = (nx, ny, g, nd)
            if st not in seen:
                seen.add(st)
                q.append(st)
    return cells


if __name__ == "__main__":
    import json, sys
    with open(sys.argv[1]) as f:
        lvl = json.load(f)
    sol = solve(lvl)
    print("SOLVED" if sol else "UNSOLVABLE", len(sol) if sol else 0, sol)


def trace_positions(level, actions):
    """Replay actions and return set of occupied cells (for placement constraints)."""
    grid, portals, platforms, core_cells, ncores = parse_level(level)
    prot = [row[:] for row in grid]
    plat_closed = {(p["x"], p["y"]) for p in platforms if p.get("channel", -1) == -1}
    plat_open = {(p["to_x"], p["to_y"]) for p in platforms if p.get("channel", -1) == -1}

    def blocked(x, y, doors):
        if x < 0 or y < 0 or x >= COLS or y >= ROWS:
            return True
        ch = prot[y][x]
        if ch in ("#", "^", "L", "V"):
            return True
        if ch == "D":
            return not doors
        if doors and (x, y) in plat_open:
            return True
        if not doors and (x, y) in plat_closed:
            return True
        return False

    def teleport(x, y):
        ch = prot[y][x]
        if ch in ("T", "t") and len(portals) == 2:
            other = "t" if ch == "T" else "T"
            if other in portals:
                return portals[other]
        return (x, y)

    def press(x, y, doors):
        if prot[y][x] in ("B", "R"):
            return True
        return doors

    def fall(x, y, g, doors, visits):
        dx, dy = DIRS[g]
        x, y = teleport(x, y)
        visits.add((x, y))
        doors = press(x, y, doors)
        for _ in range(200):
            nx, ny = x + dx, y + dy
            if blocked(nx, ny, doors):
                break
            x, y = nx, ny
            x, y = teleport(x, y)
            visits.add((x, y))
            doors = press(x, y, doors)
        return x, y, doors

    start = None
    for y in range(ROWS):
        for x in range(COLS):
            if prot[y][x] == "P":
                start = (x, y)
    visits = set()
    x, y, doors = fall(start[0], start[1], "down", False, visits)
    g = "down"
    for act in actions:
        kind, val = act.split(":")
        if kind == "S":
            g = val
            x, y, doors = fall(x, y, g, doors, visits)
        else:
            tx, ty = tangent_right(g)
            sign = 1 if val == "right" else -1
            nx, ny = x + tx * sign, y + ty * sign
            if blocked(nx, ny, doors):
                continue
            nx, ny = teleport(nx, ny)
            visits.add((nx, ny))
            doors = press(nx, ny, doors)
            x, y, doors = fall(nx, ny, g, doors, visits)
    return visits
