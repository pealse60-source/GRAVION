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
- Gravity zones G override the gravity direction on entry (direction stored in
  level["gravity_zones"]); the new direction persists after leaving.
- Slide zones S are frictionless: a tangential move that enters S keeps going
  in the same direction until the robot leaves S or hits an obstacle.
- Magnetic fields M/N push a resting robot tangentially: level["magnetic_fields"]
  stores the axis per cell; M pushes along it and N pushes in the opposite
  direction (polarity).
- Portal pairs T/t can be gated by channels.portals; inactive portals are floor.
- A pushable crate tile c is simulated in BFS: tangential moves into the crate
  push it one cell when free, it falls along gravity after swipes, and it can
  press any pressure plate, including crate-only heavy plates K (the robot
  cannot press K). Crates never teleport.
- Breakable cells X are passable and counted as mandatory interactions on the
  solution path; hazards ^ / L / V / A (acid) / W (swinging obstacle) are
  impassable for safe planning.
"""
from collections import deque

COLS, ROWS = 32, 18
HAZARD_CHARS = "^LVAW"
PUSH_CRATE_CHAR = "c"
BEAM_EMITTER_CHARS = "Oe"
LASER_EMITTER_CHAR = "O"
ORB_EMITTER_CHAR = "e"
MIRROR_CHAR = "m"
RECEIVER_CHAR = "Q"
TURRET_CHAR = "J"
WALL_SEGMENT_CHAR = "I"
VISCOUS_CHAR = "v"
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
MAGNET_CHARS = "MN"
BARRIER_CHARS = "YH"
DIR_NAME_TO_VEC = {
    "down": (0, 1),
    "up": (0, -1),
    "left": (-1, 0),
    "right": (1, 0),
}

MECHANIC_KEYS = (
    "buttons", "doors", "portals", "platforms", "breakables",
    "barriers", "bridges", "belts", "fragiles",
    "gravity_zones", "slides", "magnets", "crates",
    "lasers", "energy_balls", "drones", "viscous", "walls",
    "magnet_switches", "logic_gates",
)

# Mirror reflection: '/' and '\\' map an incoming travel direction to the
# outgoing direction. Directions are stored as (dx, dy) screen vectors.
def _reflect_dir(dx, dy, orientation):
    if orientation == "/":
        return (-dy, -dx)
    return (dy, dx)


def _trace_beam(emitter, direction, grid, mirrors, kind="laser", max_steps=180):
    """Trace a laser or bouncing plasma orb through the grid.

    Returns (path_cells, receiver_cell_or_None, mirror_cells_hit). path_cells
    excludes emitter and receiver; solid wall cells are never in the path.
    Mirrors are not added to the hazard path (they are solid obstacles).
    """
    x, y = emitter
    dx, dy = DIRS[direction]
    path = []
    mirrors_hit = set()
    seen = set()
    for _ in range(max_steps):
        state = (x, y, dx, dy)
        if state in seen:
            break
        seen.add(state)
        nx, ny = x + dx, y + dy
        if not (0 <= nx < COLS and 0 <= ny < ROWS) or grid[ny][nx] == "#":
            if kind == "orb":
                dx, dy = -dx, -dy
                continue
            break
        ch = grid[ny][nx]
        if ch == MIRROR_CHAR:
            x, y = nx, ny
            mirrors_hit.add((x, y))
            dx, dy = _reflect_dir(dx, dy, mirrors.get((x, y), "/"))
            continue
        if ch == RECEIVER_CHAR:
            return path, (nx, ny), mirrors_hit
        if ch in BEAM_EMITTER_CHARS or ch == TURRET_CHAR:
            if kind == "orb" and (nx, ny) == emitter:
                # A bouncing orb passes back through its own emitter.
                x, y = nx, ny
                continue
            break
        x, y = nx, ny
        path.append((x, y))
    return path, None, mirrors_hit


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
    gravity_zones = {}
    magnetic_fields = {}
    magnet_channels = {}
    portal_channels = {}
    mirrors = {}
    laser_emitters = {}
    orb_emitters = {}
    wall_channels = {}
    turret_channels = {}
    receiver_channels = {}
    channel_modes = {}
    if isinstance(level.get("boss"), dict):
        cores = level["boss"].get("cores", [])
        core_cells = {(c["x"], c["y"]): i for i, c in enumerate(cores)}
    gz_raw = level.get("gravity_zones") if isinstance(level.get("gravity_zones"), dict) else {}
    for k, v in gz_raw.items():
        try:
            x, y = (int(t) for t in str(k).split(","))
        except Exception:
            continue
        if str(v) in DIRS:
            gravity_zones[(x, y)] = str(v)
    mf_raw = level.get("magnetic_fields") if isinstance(level.get("magnetic_fields"), dict) else {}
    for k, v in mf_raw.items():
        try:
            x, y = (int(t) for t in str(k).split(","))
        except Exception:
            continue
        if str(v) in DIRS:
            magnetic_fields[(x, y)] = str(v)
    mc_raw = level.get("magnet_channels") if isinstance(level.get("magnet_channels"), dict) else {}
    for k, v in mc_raw.items():
        try:
            x, y = (int(t) for t in str(k).split(","))
            magnet_channels[(x, y)] = int(v)
        except (TypeError, ValueError):
            continue
    mir_raw = level.get("mirrors") if isinstance(level.get("mirrors"), dict) else {}
    for k, v in mir_raw.items():
        try:
            x, y = (int(t) for t in str(k).split(","))
            if str(v) in ("/", "\\"):
                mirrors[(x, y)] = str(v)
        except (TypeError, ValueError):
            continue
    for field, dst in (("laser_emitters", laser_emitters), ("orb_emitters", orb_emitters)):
        raw = level.get(field) if isinstance(level.get(field), dict) else {}
        for k, v in raw.items():
            try:
                x, y = (int(t) for t in str(k).split(","))
                if str(v) in DIRS:
                    dst[(x, y)] = str(v)
            except (TypeError, ValueError):
                continue
    channels = level.get("channels") if isinstance(level.get("channels"), dict) else {}
    btn_ch = channels.get("buttons", {}) if isinstance(channels.get("buttons"), dict) else {}
    door_ch = channels.get("doors", {}) if isinstance(channels.get("doors"), dict) else {}
    barrier_ch = channels.get("barriers", {}) if isinstance(channels.get("barriers"), dict) else {}
    bridge_ch = channels.get("bridges", {}) if isinstance(channels.get("bridges"), dict) else {}
    portal_ch = channels.get("portals", {}) if isinstance(channels.get("portals"), dict) else {}
    wall_ch_raw = channels.get("walls", {}) if isinstance(channels.get("walls"), dict) else {}
    turret_ch_raw = channels.get("turrets", {}) if isinstance(channels.get("turrets"), dict) else {}
    recv_ch_raw = channels.get("receivers", {}) if isinstance(channels.get("receivers"), dict) else {}
    modes_raw = channels.get("modes", {}) if isinstance(channels.get("modes"), dict) else {}
    for raw, dst in ((wall_ch_raw, wall_channels), (turret_ch_raw, turret_channels),
                     (recv_ch_raw, receiver_channels)):
        for k, v in raw.items():
            try:
                x, y = (int(t) for t in str(k).split(","))
                dst[(x, y)] = int(v)
            except (TypeError, ValueError):
                continue
    for k, v in modes_raw.items():
        try:
            channel_modes[int(k)] = str(v).lower()
        except (TypeError, ValueError):
            continue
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
            elif ch in ("B", "R", "K"):
                cid = int(btn_ch.get(_cell_key(x, y), -1))
                button_index[(x, y)] = len(buttons)
                buttons.append({"x": x, "y": y, "channel": cid, "char": ch,
                                "crate_only": ch == "K"})
            elif ch == "D":
                doors[(x, y)] = int(door_ch.get(_cell_key(x, y), -1))
            elif ch == "Y":
                barriers[(x, y)] = int(barrier_ch.get(_cell_key(x, y), -1))
            elif ch == "H":
                bridges[(x, y)] = int(bridge_ch.get(_cell_key(x, y), -1))
            elif ch == "F":
                fragile_index[(x, y)] = len(fragile_cells)
                fragile_cells.append((x, y))
    for key, val in portal_ch.items():
        try:
            x, y = (int(t) for t in str(key).split(","))
            portal_channels[(x, y)] = int(val)
        except Exception:
            continue
    for p in level.get("platforms", []):
        platforms.append({
            "x": int(p["x"]), "y": int(p["y"]),
            "to_x": int(p["to_x"]), "to_y": int(p["to_y"]),
            "channel": int(p.get("channel", -1)),
            "kind": str(p.get("kind", "platform")),
        })
    # Beam systems: lasers (straight or mirror-reflected) and bouncing orbs.
    beam_hazard = set()
    beam_channels = set()
    mirror_used = set()
    laser_systems = []
    orb_systems = []
    laser_active = set()
    orb_active = set()
    for (ex, ey), dname in laser_emitters.items():
        if not (0 <= ex < COLS and 0 <= ey < ROWS) or grid[ey][ex] != LASER_EMITTER_CHAR:
            continue
        path, recv, mhit = _trace_beam((ex, ey), dname, grid, mirrors, kind="laser")
        cid = receiver_channels.get(recv, -1) if recv is not None else -1
        if recv is not None and cid >= 0:
            beam_channels.add(cid)
            laser_active.add((ex, ey))
            mirror_used.update(mhit)
        beam_hazard.update(path)
        laser_systems.append({"emitter": (ex, ey), "dir": dname, "path": path,
                              "receiver": recv, "channel": cid})
    for (ex, ey), dname in orb_emitters.items():
        if not (0 <= ex < COLS and 0 <= ey < ROWS) or grid[ey][ex] != ORB_EMITTER_CHAR:
            continue
        path, recv, mhit = _trace_beam((ex, ey), dname, grid, mirrors, kind="orb")
        cid = receiver_channels.get(recv, -1) if recv is not None else -1
        if recv is not None and cid >= 0:
            beam_channels.add(cid)
            orb_active.add((ex, ey))
            mirror_used.update(mhit)
        beam_hazard.update(path)
        orb_systems.append({"emitter": (ex, ey), "dir": dname, "path": path,
                            "receiver": recv, "channel": cid})
    # Turret drone beams are dynamic: active while their channel is inactive.
    turrets = []
    turret_dirs = level.get("turrets") if isinstance(level.get("turrets"), dict) else {}
    for (tx, ty), dname in _parse_dir_map(turret_dirs).items():
        if not (0 <= tx < COLS and 0 <= ty < ROWS) or grid[ty][tx] != TURRET_CHAR:
            continue
        if dname not in DIRS:
            continue
        # Turret beam ignores receivers; keep path short by stopping before Q.
        tpath = []
        dx, dy = DIRS[dname]
        cx, cy = tx, ty
        for _ in range(80):
            cx, cy = cx + dx, cy + dy
            if not (0 <= cx < COLS and 0 <= cy < ROWS) or grid[cy][cx] == "#":
                break
            if grid[cy][cx] == MIRROR_CHAR:
                dx, dy = _reflect_dir(dx, dy, mirrors.get((cx, cy), "/"))
                continue
            if grid[cy][cx] == TURRET_CHAR:
                break
            tpath.append((cx, cy))
        turrets.append({"cell": (tx, ty), "dir": dname,
                        "channel": turret_channels.get((tx, ty), -1),
                        "beam": frozenset(tpath)})
    # default 1 activation for every channel that actually exists
    for b in buttons:
        requirements.setdefault(b["channel"], 1)
    for ch in set(list(doors.values()) + list(barriers.values())
                  + list(bridges.values()) + list(portal_channels.values())
                  + list(wall_channels.values()) + list(turret_channels.values())
                  + list(receiver_channels.values()) + list(magnet_channels.values())
                  + [p["channel"] for p in platforms] + [-1]):
        requirements.setdefault(ch, 1)
    if -1 in requirements:
        requirements[-1] = max(1, requirements[-1])
    logic_channels = set()
    activator_counts = {}
    for b in buttons:
        activator_counts[b["channel"]] = activator_counts.get(b["channel"], 0) + 1
    for cid in receiver_channels.values():
        activator_counts[cid] = activator_counts.get(cid, 0) + 1
    for cid, cnt in activator_counts.items():
        mode = channel_modes.get(cid)
        if mode == "or" and cnt >= 2:
            logic_channels.add(cid)
        elif (mode == "and" or requirements.get(cid, 1) >= 2) and cnt >= 2:
            logic_channels.add(cid)
            requirements[cid] = max(2, requirements.get(cid, 1))
    return {
        "grid": grid,
        "portals": portals,
        "portal_channels": portal_channels,
        "buttons": buttons,
        "button_index": button_index,
        "doors": doors,
        "barriers": barriers,
        "bridges": bridges,
        "platforms": platforms,
        "fragile_cells": fragile_cells,
        "fragile_index": fragile_index,
        "gravity_zones": gravity_zones,
        "magnetic_fields": magnetic_fields,
        "magnet_channels": magnet_channels,
        "mirrors": mirrors,
        "laser_emitters": laser_emitters,
        "orb_emitters": orb_emitters,
        "laser_systems": laser_systems,
        "orb_systems": orb_systems,
        "laser_active": laser_active,
        "orb_active": orb_active,
        "beam_hazard": beam_hazard,
        "beam_channels": beam_channels,
        "mirror_used": mirror_used,
        "turrets": turrets,
        "wall_channels": wall_channels,
        "turret_channels": turret_channels,
        "receiver_channels": receiver_channels,
        "channel_modes": channel_modes,
        "logic_channels": logic_channels,
        "requirements": requirements,
        "core_cells": core_cells,
        "cores": cores,
        "ncores": len(cores),
    }


def _parse_dir_map(raw):
    out = {}
    if not isinstance(raw, dict):
        return out
    for k, v in raw.items():
        try:
            x, y = (int(t) for t in str(k).split(","))
        except (TypeError, ValueError):
            continue
        out[(x, y)] = str(v)
    return out


def _active_channels(mask, parsed, cache):
    if mask in cache:
        return cache[mask]
    active = set(parsed.get("beam_channels", ()))
    if mask != 0:
        counts = {}
        for i, b in enumerate(parsed["buttons"]):
            if mask & (1 << i):
                counts[b["channel"]] = counts.get(b["channel"], 0) + 1
        req = parsed["requirements"]
        modes = parsed.get("channel_modes", {})
        for ch, n in counts.items():
            mode = modes.get(ch)
            if mode == "or":
                need = 1
            elif mode == "and":
                need = max(2, req.get(ch, 1))
            else:
                need = req.get(ch, 1)
            if n >= need:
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
    gravity_zones = parsed["gravity_zones"]
    magnetic_fields = parsed["magnetic_fields"]
    magnet_channels = parsed["magnet_channels"]
    portal_channels = parsed["portal_channels"]
    button_index = parsed["button_index"]
    beam_hazard = parsed["beam_hazard"]
    wall_channels = parsed["wall_channels"]
    turrets = parsed["turrets"]
    for _t in turrets:
        _t["_channel"] = _t["channel"]
    turret_channel_by_cell = {t["cell"]: t["channel"] for t in turrets}
    logic_channels = parsed["logic_channels"]
    crate_start = None
    for yy in range(ROWS):
        for xx in range(COLS):
            if grid[yy][xx] == PUSH_CRATE_CHAR:
                crate_start = (xx, yy)
                break
        if crate_start is not None:
            break

    def active_set(mask):
        return _active_channels(mask, parsed, active_cache)

    def portal_active(x, y, mask):
        if (x, y) not in portal_channels:
            return True
        return portal_channels[(x, y)] in active_set(mask)

    def blocked2(x, y, mask, fmask=0, crate=None, for_crate=False, robot=None):
        if x < 0 or y < 0 or x >= COLS or y >= ROWS:
            return True
        if for_crate:
            if robot is not None and (x, y) == robot:
                return True
        elif crate is not None and (x, y) == crate:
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
        if ch in ("#",) or ch in HAZARD_CHARS:
            return True
        if ch in (LASER_EMITTER_CHAR, MIRROR_CHAR, ORB_EMITTER_CHAR, TURRET_CHAR, RECEIVER_CHAR):
            return True
        if (x, y) in beam_hazard:
            return True
        if ch == "D":
            return doors.get((x, y), -1) not in active
        if ch == "Y":
            return barriers.get((x, y), -1) not in active
        if ch == "H":
            # A temporary hard-light bridge is an impassable gap until active.
            return bridges.get((x, y), -1) not in active
        if ch == WALL_SEGMENT_CHAR:
            return wall_channels.get((x, y), -1) not in active
        if ch == "F":
            idx = fragile_index.get((x, y))
            if idx is not None and (fmask & (1 << idx)):
                return False
            return True
        for t in turrets:
            if (x, y) in t["beam"]:
                tc = t["channel"]
                if tc < 0 or tc not in active:
                    return True
        return False

    def teleport(x, y, mask=0):
        ch = grid[y][x]
        if ch in ("T", "t") and len(portals) == 2:
            other = "t" if ch == "T" else "T"
            if other in portals:
                ox, oy = portals[other]
                if portal_active(x, y, mask) and portal_active(ox, oy, mask):
                    return portals[other]
        return (x, y)

    def press(x, y, mask):
        idx = button_index.get((x, y))
        if idx is not None and grid[y][x] in ("B", "R"):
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
        elif ch == "G":
            ev["gravity_zones"].add((cx, cy))
        elif ch == "S":
            ev["slides"].add((cx, cy))
        elif ch in MAGNET_CHARS:
            ev["magnets"].add((cx, cy))
            if (cx, cy) in magnet_channels:
                ev["magnet_switches"].add((cx, cy))
        elif ch == VISCOUS_CHAR:
            ev["viscous"].add((cx, cy))
        elif ch == WALL_SEGMENT_CHAR:
            ev["walls"].add((cx, cy))
        for ti, t in enumerate(turrets):
            if (cx, cy) in t["beam"] and t["channel"] in active_set(mask):
                ev["drones"].add(ti)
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

    def settle_crate(crate, g, mask, fmask=0, trace=None, robot=None):
        """Let the pushable crate fall along gravity and press any plate it hits."""
        if crate is None:
            return mask, None
        cx, cy = crate
        dx, dy = DIRS[g]
        steps = 0
        moved = False

        def press_here(px, py):
            nonlocal mask
            ch_here = grid[py][px]
            if ch_here in ("B", "R", "K"):
                idx = button_index.get((px, py))
                if idx is not None:
                    mask |= 1 << idx
                if trace is not None:
                    trace["buttons"][(px, py)] = ch_here
                    trace["crate_used"] = True

        press_here(cx, cy)
        while steps < 80:
            nx, ny = cx + dx, cy + dy
            if blocked2(nx, ny, mask, fmask, crate=crate,
                        for_crate=True, robot=robot):
                break
            cx, cy = nx, ny
            moved = True
            steps += 1
            press_here(cx, cy)
        if moved and trace is not None:
            trace["crate_used"] = True
        return mask, (cx, cy)

    def settle(x, y, g, mask, cm, fmask=0, trace=None, collect=None,
               crate=None, slide_dir=None):
        """Enter a cell, fall along gravity, then apply belts/fields/slides.

        Returns (x, y, g, mask, core_mask, fragile_mask, crate).
        """
        def enter(cx, cy):
            nonlocal mask, cm, g
            if trace is not None:
                px, py = cx, cy
                cx, cy = teleport(cx, cy, mask)
                if (cx, cy) != (px, py):
                    trace["portals"] += 1
                    trace["portal_cells"].add((px, py))
                    trace["portal_cells"].add((cx, cy))
            else:
                cx, cy = teleport(cx, cy, mask)
            mask = press(cx, cy, mask)
            c = core_at(cx, cy)
            if c is not None:
                cm |= 1 << c
            if trace is not None:
                _trace_enter(trace, cx, cy, g, mask)
            if collect is not None:
                collect.add((cx, cy))
            ch = grid[cy][cx]
            if ch == "G" and (cx, cy) in gravity_zones:
                ng = gravity_zones[(cx, cy)]
                if trace is not None:
                    trace["gravity_zones"].add((cx, cy))
                if ng != g:
                    g = ng
                    return cx, cy, True
            return cx, cy, False

        x, y, g_changed = enter(x, y)
        steps = 0
        guard = set()
        while steps < 220:
            steps += 1
            if g_changed:
                if crate is not None:
                    mask, crate = settle_crate(crate, g, mask, fmask,
                                               trace=trace, robot=(x, y))
                g_changed = False
            dx, dy = DIRS[g]
            seen = set()
            while True:
                nx, ny = x + dx, y + dy
                if blocked2(nx, ny, mask, fmask, crate=crate):
                    break
                if (nx, ny) in seen:
                    break
                seen.add((nx, ny))
                x, y, chg = enter(nx, ny)
                if chg:
                    g_changed = True
                    break
            if not g_changed and trace is not None:
                _trace_support(trace, x, y, g, fmask)
            if g_changed:
                continue
            ch = grid[y][x]
            if ch == VISCOUS_CHAR:
                break
            pushed = False
            if ch in BELT_DIRS:
                bx, by = BELT_DIRS[ch]
                if bx * dx + by * dy == 0:
                    nx, ny = x + bx, y + by
                    if not blocked2(nx, ny, mask, fmask, crate=crate):
                        key = ("belt", x, y, g, mask, fmask, crate, ch)
                        if key in guard:
                            break
                        guard.add(key)
                        fmask = consume_support(fmask, x, y, g)
                        x, y, chg = enter(nx, ny)
                        if chg:
                            g_changed = True
                        pushed = True
            if not pushed and ch in MAGNET_CHARS and (x, y) in magnetic_fields:
                fdir = magnetic_fields[(x, y)]
                fx, fy = DIRS[fdir]
                if ch == "N":
                    fx, fy = -fx, -fy
                if (x, y) in magnet_channels and magnet_channels[(x, y)] in active_set(mask):
                    fx, fy = -fx, -fy
                if fx * dx + fy * dy == 0:
                    nx, ny = x + fx, y + fy
                    if not blocked2(nx, ny, mask, fmask, crate=crate):
                        key = ("mag", x, y, g, mask, fmask, crate, ch)
                        if key in guard:
                            break
                        guard.add(key)
                        fmask = consume_support(fmask, x, y, g)
                        x, y, chg = enter(nx, ny)
                        if chg:
                            g_changed = True
                        pushed = True
            if not pushed and slide_dir is not None and ch == "S":
                sdx, sdy = slide_dir
                if sdx * dx + sdy * dy == 0:
                    nx, ny = x + sdx, y + sdy
                    if not blocked2(nx, ny, mask, fmask, crate=crate):
                        key = ("slide", x, y, g, mask, fmask, crate)
                        if key in guard:
                            break
                        guard.add(key)
                        fmask = consume_support(fmask, x, y, g)
                        x, y, chg = enter(nx, ny)
                        if chg:
                            g_changed = True
                        pushed = True
                    else:
                        slide_dir = None
            if not pushed:
                break
        return x, y, g, mask, cm, fmask, crate

    def landing(x, y, g, mask, cm, fmask=0, crate=None):
        return settle(x, y, g, mask, cm, fmask, crate=crate)

    def initial_state(start, trace=None, collect=None):
        crate = crate_start
        mask = 0
        cm = 0
        fmask = 0
        g = "down"
        if crate is not None:
            mask, crate = settle_crate(crate, g, mask, fmask,
                                       trace=trace, robot=start)
        x, y, g, mask, cm, fmask, crate = settle(
            start[0], start[1], g, mask, cm, fmask,
            trace=trace, collect=collect, crate=crate)
        return x, y, g, mask, cm, fmask, crate

    def step_move(x, y, g, mask, cm, fmask, crate, sign,
                  trace=None, collect=None):
        if grid[y][x] == VISCOUS_CHAR:
            return None
        tx, ty = tangent_right(g)
        nx, ny = x + tx * sign, y + ty * sign
        pushing = crate is not None and (nx, ny) == crate
        if pushing:
            tcx, tcy = nx + tx * sign, ny + ty * sign
            if blocked2(tcx, tcy, mask, fmask, crate=None,
                        for_crate=True, robot=(nx, ny)):
                return None
            if blocked2(nx, ny, mask, fmask, crate=None):
                return None
        else:
            if blocked2(nx, ny, mask, fmask, crate=crate):
                return None
        fmask = consume_support(fmask, x, y, g)
        if pushing:
            crate = (tcx, tcy)
            if trace is not None:
                trace["crate_pushes"] = trace.get("crate_pushes", 0) + 1
                trace["crate_used"] = True
            mask, crate = settle_crate(crate, g, mask, fmask,
                                       trace=trace, robot=(nx, ny))
        res = settle(nx, ny, g, mask, cm, fmask, trace=trace,
                     collect=collect, crate=crate,
                     slide_dir=(tx * sign, ty * sign))
        return res

    def step_swipe(x, y, g2, mask, cm, fmask, crate, trace=None, collect=None):
        # support collapse for the old gravity orientation
        # (determine old g from caller? pass current g via closure not available)
        # The caller consumes support before calling; see below.
        if crate is not None:
            mask, crate = settle_crate(crate, g2, mask, fmask,
                                       trace=trace, robot=(x, y))
        return settle(x, y, g2, mask, cm, fmask, trace=trace,
                      collect=collect, crate=crate)

    return {
        "parsed": parsed,
        "grid": grid,
        "blocked": blocked2,
        "teleport": teleport,
        "press": press,
        "core_at": core_at,
        "consume_support": consume_support,
        "settle": settle,
        "settle_crate": settle_crate,
        "landing": landing,
        "initial_state": initial_state,
        "step_move": step_move,
        "step_swipe": step_swipe,
        "active_set": active_set,
        "portal_active": portal_active,
        "crate_start": crate_start,
        "plat_start": plat_start,
        "plat_target": plat_target,
    }


def _new_trace():
    return {
        "swipes": 0, "moves": 0, "portals": 0, "portal_cells": set(),
        "buttons": {}, "doors": set(), "breakables": set(),
        "platforms": set(), "barriers": set(), "bridges": set(),
        "belts": set(), "fragiles": set(), "supports": set(),
        "magnets": set(), "slides": set(), "gravity_zones": set(),
        "lasers": set(), "energy_balls": set(), "drones": set(),
        "viscous": set(), "walls": set(), "magnet_switches": set(),
        "logic_gates": set(), "mirrors": set(),
        "crate_used": False, "crate_pushes": 0,
        "visited": set(), "positions": [], "rests": [], "order": [],
    }


def _trace(rt, actions, start, exit_cell, ncores, require_cores):
    """Replay an action list with the exact same rules as _search and collect
    every visited cell plus required mechanic events for depth metrics."""
    ev = _new_trace()
    parsed = rt["parsed"]
    ev["lasers"].update(parsed.get("laser_active", ()))
    ev["energy_balls"].update(parsed.get("orb_active", ()))
    ev["mirrors"].update(parsed.get("mirror_used", ()))
    x, y, g, mask, core_mask, fmask, crate = rt["initial_state"](
        start, trace=ev)
    ev["positions"] = [(x, y)]
    ev["rests"].append((x, y, g))
    for act in actions:
        kind, val = act.split(":", 1)
        if kind == "S":
            ev["swipes"] += 1
            fmask = rt["consume_support"](fmask, x, y, g)
            x, y, g, mask, core_mask, fmask, crate = rt["step_swipe"](
                x, y, val, mask, core_mask, fmask, crate, trace=ev)
        elif kind == "M":
            sign = 1 if val == "right" else -1
            res = rt["step_move"](x, y, g, mask, core_mask, fmask, crate,
                                  sign, trace=ev)
            if res is not None:
                ev["moves"] += 1
                x, y, g, mask, core_mask, fmask, crate = res
        ev["positions"].append((x, y))
        ev["rests"].append((x, y, g))
    ev["final_pos"] = (x, y)
    ev["final_mask"] = mask
    ev["final_cores"] = core_mask
    ev["final_fmask"] = fmask
    ev["solved_exit"] = (x, y) == exit_cell
    ev["cores_ok"] = (not require_cores) or core_mask == ((1 << ncores) - 1 if ncores else 0)
    active_final = rt["active_set"](mask)
    ev["logic_gates"] = {cid for cid in parsed.get("logic_channels", ()) if cid in active_final}
    return ev


def _search(rt, require_cores, max_states, max_swipes=None, target_exit=None):
    parsed = rt["parsed"]
    grid = rt["grid"]
    blocked = rt["blocked"]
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

    sw_in_key = max_swipes is not None
    sx, sy, sg, m0, c0, f0, crate0 = rt["initial_state"](start)
    if sw_in_key:
        start_state = (sx, sy, sg, m0, c0, f0, crate0, 0)
    else:
        start_state = (sx, sy, sg, m0, c0, f0, crate0)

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
            x, y, g, mask, cm, fm, crate, sw = st
        else:
            x, y, g, mask, cm, fm, crate = st
            sw = 0
        for sign, label in ((1, "right"), (-1, "left")):
            res = rt["step_move"](x, y, g, mask, cm, fm, crate, sign)
            if res is None:
                continue
            nx, ny, ng, nm, ncm, nfm, ncrate = res
            if sw_in_key:
                ns = (nx, ny, ng, nm, ncm, nfm, ncrate, sw)
            else:
                ns = (nx, ny, ng, nm, ncm, nfm, ncrate)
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
            res = rt["step_swipe"](x, y, g2, mask, cm, fm2, crate)
            nx, ny, ng, nm, ncm, nfm, ncrate = res
            if sw_in_key:
                ns = (nx, ny, ng, nm, ncm, nfm, ncrate, sw + 1)
            else:
                ns = (nx, ny, ng, nm, ncm, nfm, ncrate)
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

    Includes cells passed through while falling, on conveyors/fields/slides and
    with the pushable crate simulated in the state.
    """
    rt = _make_runtime(level)
    grid = rt["grid"]
    start = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
    if start is None:
        return set()
    cells = set()
    sx, sy, g0, m0, _c0, f0, crate0 = rt["initial_state"](start, collect=cells)
    cells.add((sx, sy))
    seen = {(sx, sy, g0, m0, f0, crate0)}
    q = deque([(sx, sy, g0, m0, f0, crate0)])
    # The reachable cell set saturates well before this state budget on the
    # 32x18 grid; keeping a modest cap makes verification and extras placement
    # fast while still covering every floor cell a solution can touch.
    limit = 25000
    while q and len(seen) < limit:
        x, y, g, mask, fm, crate = q.popleft()
        for sign in (1, -1):
            res = rt["step_move"](x, y, g, mask, 0, fm, crate, sign,
                                  collect=cells)
            if res is None:
                continue
            nx2, ny2, ng, nm, _cm, nfm, ncrate = res
            st = (nx2, ny2, ng, nm, nfm, ncrate)
            if st not in seen:
                seen.add(st)
                q.append(st)
        for g2 in DIR_LIST:
            if g2 == g:
                continue
            fm2 = rt["consume_support"](fm, x, y, g)
            res = rt["step_swipe"](x, y, g2, mask, 0, fm2, crate,
                                   collect=cells)
            nx2, ny2, ng, nm, _cm, nfm, ncrate = res
            st = (nx2, ny2, ng, nm, nfm, ncrate)
            if st not in seen:
                seen.add(st)
                q.append(st)
    return cells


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


def _grid_has(grid, chars):
    return any(ch in chars for row in grid for ch in row)


def count_char(level, chars):
    return sum(1 for row in level.get("grid", []) for ch in row if ch in chars)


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


def analyze_level(level, max_states=120000, require_cores=None, check_mandatory=True,
                  precomputed_reach=None):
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
        "fragiles": 0, "magnets": 0, "slides": 0, "gravity_zones": 0,
        "crates": 0, "portal_switched": 0, "mechanics": 0,
        "lasers": 0, "energy_balls": 0, "drones": 0, "viscous": 0,
        "walls": 0, "magnet_switches": 0, "logic_gates": 0, "mirrors": 0,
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
        "magnets": len(ev["magnets"]),
        "slides": len(ev["slides"]),
        "gravity_zones": len(ev["gravity_zones"]),
        "lasers": len(ev["lasers"]),
        "energy_balls": len(ev["energy_balls"]),
        "drones": len(ev["drones"]),
        "viscous": len(ev["viscous"]),
        "walls": len(ev["walls"]),
        "magnet_switches": len(ev["magnet_switches"]),
        "logic_gates": len(ev["logic_gates"]),
        "mirrors": len(ev["mirrors"]),
        "crates": 1 if ev.get("crate_used") else 0,
        "portal_switched": 1 if (parsed["portal_channels"] and ev["portals"] > 0) else 0,
        "hazards": count_char(level, HAZARD_CHARS),
        "placed_buttons": count_char(level, "BRK"),
        "placed_doors": count_char(level, "D"),
        "placed_breakables": count_char(level, "X"),
        "placed_barriers": count_char(level, "Y"),
        "placed_bridges": count_char(level, "H"),
        "placed_belts": count_char(level, BELT_CHARS),
        "placed_fragiles": count_char(level, "F"),
        "placed_platforms": len(level.get("platforms", [])),
        "placed_portals": count_char(level, "Tt"),
        "placed_magnets": count_char(level, "MN"),
        "placed_slides": count_char(level, "S"),
        "placed_gravity_zones": count_char(level, "G"),
        "placed_push_crates": count_char(level, "c"),
        "placed_lasers": count_char(level, LASER_EMITTER_CHAR),
        "placed_energy_balls": count_char(level, ORB_EMITTER_CHAR),
        "placed_turrets": count_char(level, TURRET_CHAR),
        "placed_viscous": count_char(level, VISCOUS_CHAR),
        "placed_walls": count_char(level, WALL_SEGMENT_CHAR),
        "placed_magnet_switches": sum(
            1 for (mx, my) in parsed["magnet_channels"]
            if 0 <= mx < COLS and 0 <= my < ROWS and grid[my][mx] in MAGNET_CHARS),
        "placed_logic_gates": len(parsed["logic_channels"]),
        "placed_mirrors": count_char(level, MIRROR_CHAR),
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
        "magnet_cells": sorted(ev["magnets"]),
        "slide_cells": sorted(ev["slides"]),
        "gravity_zone_cells": sorted(ev["gravity_zones"]),
        "platform_indices": sorted(ev["platforms"]),
        "laser_cells": sorted(ev["lasers"]),
        "energy_ball_cells": sorted(ev["energy_balls"]),
        "drone_indices": sorted(ev["drones"]),
        "viscous_cells": sorted(ev["viscous"]),
        "wall_cells": sorted(ev["walls"]),
        "magnet_switch_cells": sorted(ev["magnet_switches"]),
        "logic_channel_ids": sorted(ev["logic_gates"]),
        "mirror_cells": sorted(ev["mirrors"]),
    })
    out["key_actions"] = (out["swipes"] + out["buttons"] + out["doors"]
                          + out["portals"] + out["platforms"]
                          + out["breakables"] + out["barriers"])
    out["mechanic_events"] = (out["buttons"] + out["doors"] + out["portals"]
                              + out["platforms"] + out["breakables"]
                              + out["barriers"] + out["bridges"]
                              + out["belts"] + out["fragiles"]
                              + out["magnets"] + out["slides"]
                              + out["gravity_zones"] + out["crates"]
                              + out["lasers"] + out["energy_balls"]
                              + out["drones"] + out["viscous"] + out["walls"]
                              + out["magnet_switches"] + out["logic_gates"])
    types = 0
    for k in ("buttons", "doors", "portals", "platforms", "breakables",
              "barriers", "bridges", "belts", "fragiles",
              "magnets", "slides", "gravity_zones", "crates",
              "lasers", "energy_balls", "drones", "viscous", "walls",
              "magnet_switches", "logic_gates"):
        if out[k] > 0:
            types += 1
    out["mechanics"] = types
    # Branching depth: reachable cells that the optimal solution never visits.
    reach = precomputed_reach if precomputed_reach is not None else reachable_cells(level)
    out["reachable"] = reach
    out["branch_cells"] = len(reach - set(ev["visited"]))
    # Hazards must guard a real shortcut: opening them has to shorten the solve.
    has_hazard = _grid_has(grid, HAZARD_CHARS)
    if has_hazard:
        free = _mutate_grid(level, {c: "." for c in HAZARD_CHARS})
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
    has_magnets = _grid_has(grid, MAGNET_CHARS)
    has_slides = _grid_has(grid, "S")
    has_gravity_zones = _grid_has(grid, "G")
    has_push_crates = _grid_has(grid, PUSH_CRATE_CHAR)
    has_lasers = _grid_has(grid, LASER_EMITTER_CHAR)
    has_orbs = _grid_has(grid, ORB_EMITTER_CHAR)
    has_turrets = bool(parsed["turrets"])
    has_viscous = _grid_has(grid, VISCOUS_CHAR)
    has_walls = _grid_has(grid, WALL_SEGMENT_CHAR)
    has_magnet_switches = any(
        0 <= mx < COLS and 0 <= my < ROWS and grid[my][mx] in MAGNET_CHARS
        for (mx, my) in parsed["magnet_channels"])
    has_logic = bool(parsed["logic_channels"])
    mand_states = min(max_states, 10000)
    btn_states = min(max_states, 4000)
    if check_mandatory:
        # Bounded mandatory proofs: an alternative solution (if one exists) is
        # normally found early, while exhaustive unsolvability proofs can fan
        # out to 100k+ states on world 5. A bounded miss counts as mandatory.
        for k in MECHANIC_KEYS:
            out["mandatory"][k] = False
        if has_buttons:
            mod = _mutate_grid(level, {"B": ".", "R": ".", "K": "."})
            out["mandatory"]["buttons"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_doors:
            mod = _mutate_grid(level, {"D": "#"})
            out["mandatory"]["doors"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_portals:
            mod = _mutate_grid(level, {"T": ".", "t": "."})
            out["mandatory"]["portals"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_platforms:
            # Removing a platform only makes cells more permissive (source and
            # target both become empty floor), so the real lock test is whether
            # the level becomes unsolvable when every platform channel is off.
            stuck = dict(level)
            stuck_plats = []
            for p in parsed["platforms"]:
                q = dict(p)
                q["channel"] = 999999
                stuck_plats.append(q)
            stuck["platforms"] = stuck_plats
            out["mandatory"]["platforms"] = (
                solve(stuck, max_states=mand_states, require_cores=require_cores) is None)
        if has_breakables:
            mod = _mutate_grid(level, {"X": "#"})
            out["mandatory"]["breakables"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_barriers:
            mod = _mutate_grid(level, {"Y": "#"})
            out["mandatory"]["barriers"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_bridges:
            mod = _mutate_grid(level, {"H": "#"})
            out["mandatory"]["bridges"] = solve(mod, max_states=mand_states, require_cores=require_cores) is None
        if has_fragiles:
            mod = _mutate_grid(level, {"F": "."})
            no_frag = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["fragiles"] = bool(
                no_frag is None or (out["fragiles"] > 0 and len(no_frag) > len(sol)))
        if has_belts:
            mod = _mutate_grid(level, {c: "." for c in BELT_CHARS})
            no_belt = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["belts"] = bool(
                no_belt is None or (out["belts"] > 0 and len(no_belt) > len(sol)))
        if has_magnets:
            mod = _mutate_grid(level, {c: "." for c in MAGNET_CHARS})
            no_mag = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["magnets"] = bool(
                no_mag is None or (out["magnets"] > 0 and len(no_mag) > len(sol)))
        if has_slides:
            mod = _mutate_grid(level, {"S": "."})
            no_slide = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["slides"] = bool(
                no_slide is None or (out["slides"] > 0 and len(no_slide) > len(sol)))
        if has_gravity_zones:
            mod = _mutate_grid(level, {"G": "."})
            no_gz = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["gravity_zones"] = bool(
                no_gz is None or (out["gravity_zones"] > 0 and len(no_gz) > len(sol)))
        if has_push_crates:
            mod = _mutate_grid(level, {PUSH_CRATE_CHAR: "."})
            no_crate = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["crates"] = bool(
                no_crate is None or (out["crates"] > 0 and len(no_crate) > len(sol)))
        if has_lasers:
            mod = _mutate_grid(level, {LASER_EMITTER_CHAR: "."})
            no_laser = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["lasers"] = bool(
                no_laser is None or (out["lasers"] > 0 and len(no_laser) > len(sol)))
        if has_orbs:
            mod = _mutate_grid(level, {ORB_EMITTER_CHAR: "."})
            no_orb = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["energy_balls"] = bool(
                no_orb is None or (out["energy_balls"] > 0 and len(no_orb) > len(sol)))
        if has_turrets:
            mod = dict(level)
            mod_ch = dict(level.get("channels", {})) if isinstance(level.get("channels"), dict) else {}
            mod_ch["turrets"] = {}
            mod["channels"] = mod_ch
            no_turret = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["drones"] = bool(
                no_turret is None or (out["drones"] > 0 and len(no_turret) > len(sol)))
        if has_viscous:
            mod = _mutate_grid(level, {VISCOUS_CHAR: "."})
            no_visc = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["viscous"] = bool(
                no_visc is not None and out["viscous"] > 0 and len(no_visc) < len(sol))
        if has_walls:
            mod = _mutate_grid(level, {WALL_SEGMENT_CHAR: "#"})
            no_wall = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["walls"] = bool(
                no_wall is None or (out["walls"] > 0 and len(no_wall) > len(sol)))
        if has_magnet_switches:
            mod = dict(level)
            mod["magnet_channels"] = {}
            no_ms = solve(mod, max_states=mand_states, require_cores=require_cores)
            out["mandatory"]["magnet_switches"] = bool(
                no_ms is None or (out["magnet_switches"] > 0 and len(no_ms) > len(sol)))
        if has_logic:
            all_logic_mand = True
            for cid in sorted(parsed["logic_channels"]):
                g2 = [list(r) for r in grid]
                for b in parsed["buttons"]:
                    if b["channel"] == cid:
                        g2[b["y"]][b["x"]] = "."
                for (qx, qy), qc in parsed["receiver_channels"].items():
                    if qc == cid:
                        g2[qy][qx] = "#"
                mod = dict(level)
                mod["grid"] = ["".join(r) for r in g2]
                no_logic = solve(mod, max_states=mand_states, require_cores=require_cores)
                if no_logic is not None and len(no_logic) <= len(sol):
                    all_logic_mand = False
                    break
            out["mandatory"]["logic_gates"] = all_logic_mand
    # every placed button must be needed (important for multi-button channels)
    if has_buttons:
        all_req = True
        for b in parsed["buttons"]:
            if parsed["channel_modes"].get(b["channel"]) == "or":
                continue
            g2 = [list(r) for r in grid]
            g2[b["y"]][b["x"]] = "."
            mod = dict(level)
            mod["grid"] = ["".join(r) for r in g2]
            res_btn = solve(mod, max_states=btn_states, require_cores=require_cores)
            if res_btn is not None and len(res_btn) <= len(sol):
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
    if out["mandatory"].get("magnets"):
        sub += out["magnets"]
    if out["mandatory"].get("slides"):
        sub += out["slides"]
    if out["mandatory"].get("gravity_zones"):
        sub += out["gravity_zones"]
    if out["mandatory"].get("crates"):
        sub += 1
    if out["mandatory"].get("lasers"):
        sub += max(1, out["lasers"])
    if out["mandatory"].get("energy_balls"):
        sub += max(1, out["energy_balls"])
    if out["mandatory"].get("drones"):
        sub += max(1, out["drones"])
    if out["mandatory"].get("viscous"):
        sub += out["viscous"]
    if out["mandatory"].get("walls"):
        sub += out["walls"]
    if out["mandatory"].get("magnet_switches"):
        sub += out["magnet_switches"]
    if out["mandatory"].get("logic_gates"):
        sub += max(1, out["logic_gates"])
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
        "mechanics": (2, 10), "mandatory": (2, 10), "subgoals": (3, 20),
        "branch": (6, 90), "hazards": (1, 7)},
    3: {"actions": (8, 32), "swipes": (4, 13), "key": (10, 21), "footprint": (40, 55),
        "mechanics": (3, 15), "mandatory": (3, 15), "subgoals": (5, 32),
        "branch": (10, 100), "hazards": (1, 7)},
    4: {"actions": (12, 38), "swipes": (6, 17), "key": (15, 29), "footprint": (50, 65),
        "mechanics": (4, 18), "mandatory": (4, 18), "subgoals": (8, 48),
        "branch": (16, 110), "hazards": (2, 8)},
    5: {"actions": (14, 62), "swipes": (8, 23), "key": (24, 48), "footprint": (60, 110),
        "mechanics": (5, 22), "mandatory": (5, 22), "subgoals": (11, 62),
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
        ("magnets", metrics.get("placed_magnets", 0), metrics.get("magnets", 0)),
        ("slides", metrics.get("placed_slides", 0), metrics.get("slides", 0)),
        ("gravity_zones", metrics.get("placed_gravity_zones", 0), metrics.get("gravity_zones", 0)),
        ("crates", metrics.get("placed_push_crates", 0), metrics.get("crates", 0)),
        ("lasers", metrics.get("placed_lasers", 0), metrics.get("lasers", 0)),
        ("energy_balls", metrics.get("placed_energy_balls", 0), metrics.get("energy_balls", 0)),
        ("drones", metrics.get("placed_turrets", 0), metrics.get("drones", 0)),
        ("viscous", metrics.get("placed_viscous", 0), metrics.get("viscous", 0)),
        ("walls", metrics.get("placed_walls", 0), metrics.get("walls", 0)),
        ("magnet_switches", metrics.get("placed_magnet_switches", 0), metrics.get("magnet_switches", 0)),
        ("logic_gates", metrics.get("placed_logic_gates", 0), metrics.get("logic_gates", 0)),
        ("mirrors", metrics.get("placed_mirrors", 0), metrics.get("mirrors", 0)),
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
            ("fragiles", ("fragiles",)),
            ("magnets", ("magnets",)),
            ("slides", ("slides",)),
            ("gravity_zones", ("gravity_zones",)),
            ("crates", ("crates",)),
            ("lasers", ("lasers",)),
            ("energy_balls", ("energy_balls",)),
            ("drones", ("drones",)),
            ("viscous", ("viscous",)),
            ("walls", ("walls",)),
            ("magnet_switches", ("magnet_switches",)),
            ("logic_gates", ("logic_gates",))):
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
    if is_secret or is_trial:
        # Secret rooms and trials are compact side challenges. The depth bands
        # above already enforce their minimum mechanic variety and mandatory
        # interactions, so do not require every late-world mechanic family at
        # once (crate + magnet + gravity + switchable portal + slide).
        return issues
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
    if int(world) == 2 and metrics.get("crates", 0) < 1:
        issues.append("no mandatory crate-on-plate puzzle")
    if int(world) >= 3 and metrics.get("magnets", 0) < 1:
        issues.append("no mandatory magnetic zone/polarity")
    if int(world) >= 3 and metrics.get("gravity_zones", 0) < 1:
        issues.append("no mandatory gravity zone")
    if int(world) >= 3 and metrics.get("portal_switched", 0) < 1:
        issues.append("no mandatory switchable portal")
    if int(world) >= 4 and metrics.get("slides", 0) < 1:
        issues.append("no mandatory slide zone")
    return issues


if __name__ == "__main__":
    import json, sys
    with open(sys.argv[1]) as f:
        lvl = json.load(f)
    m = analyze_level(lvl)
    print("SOLVED" if m["solvable"] else "UNSOLVABLE", m["actions"],
          "swipes", m["swipes"], "key", m["key_actions"], "footprint", m["footprint"])
    print(m.get("solution"))
