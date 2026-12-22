#!/usr/bin/env python3
"""Prepare real PNG sprites/backgrounds from the reference images (PIL only).

Outputs:
  assets/ui/logo_gravion.png        transparent GRAVION wordmark + compass star
  assets/ui/menu_bg_w1..w5.png      1280x720 clean reference menu backgrounds,
                                    retinted per world without dirty clouds
  assets/characters/robot_07.png    transparent cutout of robot 07 (standing ref)

Run: python3 tools/prepare_reference_assets.py
"""
import os
from collections import deque

from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
REFS = os.path.join(ROOT, "refs")
UI_DIR = os.path.join(ROOT, "assets", "ui")
CHAR_DIR = os.path.join(ROOT, "assets", "characters")
MENU_REF = os.path.join(REFS, "IMG_20261222_193638.png")   # menu art
ROBOT_REF = os.path.join(REFS, "IMG_20261222_193555.png")  # robot 07 art

BG_W, BG_H = 1280, 720


def clamp(v, lo=0.0, hi=255.0):
    return max(lo, min(hi, v))


def smoothstep(t):
    t = clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# 1. Logo: crop the clean wordmark from the menu reference and key out navy.
# ---------------------------------------------------------------------------
def build_logo():
    menu = Image.open(MENU_REF).convert("RGB")
    box = (28, 4, 392, 67)
    crop = menu.crop(box)
    rgba = Image.new("RGBA", crop.size)
    src = crop.load()
    dst = rgba.load()
    for y in range(crop.height):
        for x in range(crop.width):
            r, g, b = src[x, y]
            if x < 82:
                # compass star sits on the dark navy panel: use luminance key
                luma = 0.299 * r + 0.587 * g + 0.114 * b
                a = smoothstep((luma - 42.0) / 64.0)
            else:
                # wordmark: white/near-white strokes; key out blue sky by
                # requiring every channel to be bright (min channel).
                mn = min(r, g, b)
                a = smoothstep((mn - 86.0) / 72.0)
            if a > 0.0:
                dst[x, y] = (int(clamp(r + 26.0 * a)), int(clamp(g + 26.0 * a)),
                             int(clamp(b + 22.0 * a)), int(clamp(a * 255.0)))
            else:
                dst[x, y] = (0, 0, 0, 0)
    os.makedirs(UI_DIR, exist_ok=True)
    out = os.path.join(UI_DIR, "logo_gravion.png")
    rgba.save(out)
    print("logo:", out, rgba.size)


# ---------------------------------------------------------------------------
# 2. Clean menu background reproduced from the reference composition.
# ---------------------------------------------------------------------------
def clean_reference_menu(menu):
    """Remove the baked logo, separator, button list and footer from the reference.

    * The whole baked UI panel (x < 300) is rebuilt as a smooth vertical navy
      gradient (from the clean left edge columns) with a soft blend into the
      scene, so no baked text/icons remain.
    * The wordmark sticks out over the sky to x~392: that strip (y < 92) is
      rebuilt by vertically interpolating between the clean top row and the
      clean row just below the logo for every column, keeping the sky's natural
      horizontal gradient.
    * The arch, ruins, robot and platform to the right are untouched.
    """
    px = menu.load()
    w, h = menu.size
    out = menu.copy()
    po = out.load()

    left = []
    for y in range(h):
        acc = [0.0, 0.0, 0.0]
        for x in range(0, 5):
            r, g, b = px[x, y]
            acc[0] += r
            acc[1] += g
            acc[2] += b
        left.append((acc[0] / 5.0, acc[1] / 5.0, acc[2] / 5.0))

    # clean sky column colors across the baked logo strip (rows 0..91)
    sky = {}
    for x in range(300, 442):
        c0 = px[x, 0]
        c1 = px[x, 91]
        col = []
        for y in range(0, 92):
            t = y / 91.0
            col.append((c0[0] * (1 - t) + c1[0] * t,
                        c0[1] * (1 - t) + c1[1] * t,
                        c0[2] * (1 - t) + c1[2] * t))
        sky[x] = col

    for y in range(h):
        lr, lg, lb = left[y]
        for x in range(0, 312):
            k = min(1.0, x / 280.0)
            r = lr + 5.0 * k
            g = lg + 7.0 * k
            b = lb + 14.0 * k
            if x >= 280:
                t = smoothstep((x - 280) / 30.0)
                if y >= 90:
                    tr, tg, tb = px[x, y]
                else:
                    tr, tg, tb = sky[max(300, min(x, 441))][y]
                r = r * (1.0 - t) + tr * t
                g = g * (1.0 - t) + tg * t
                b = b * (1.0 - t) + tb * t
            po[x, y] = (int(clamp(r)), int(clamp(g)), int(clamp(b)))

    for y in range(0, 92):
        for x in range(300, 442):
            sr, sg, sb = sky[x][y]
            if x >= 400:
                t = smoothstep((x - 400) / 42.0)
                orr, og, ob = px[x, y]
                sr = sr * (1.0 - t) + orr * t
                sg = sg * (1.0 - t) + og * t
                sb = sb * (1.0 - t) + ob * t
            po[x, y] = (int(clamp(sr)), int(clamp(sg)), int(clamp(sb)))
    return out


def build_menu_backgrounds():
    menu = Image.open(MENU_REF).convert("RGB")
    clean = clean_reference_menu(menu)
    os.makedirs(UI_DIR, exist_ok=True)

    # 16:9 canvas: scale the full reference to 1280x488 and anchor it to the
    # bottom edge (platform sits on the bottom of the screen).
    sw, sh = BG_W, int(round(menu.height * (BG_W / float(menu.width))))  # 1280x488
    scaled = clean.resize((sw, sh), Image.LANCZOS)
    scaled = scaled.filter(ImageFilter.UnsharpMask(radius=1.1, percent=45, threshold=2))
    canvas = Image.new("RGB", (BG_W, BG_H))
    top = BG_H - sh  # 232
    canvas.paste(scaled, (0, top))

    spx = scaled.load()
    row0 = [spx[x, 0] for x in range(sw)]
    tmp = Image.new("RGB", (sw, 1))
    tmp.putdata(row0)
    tmpb = tmp.filter(ImageFilter.GaussianBlur(40.0))
    row0b = [tmpb.getpixel((x, 0)) for x in range(sw)]

    # Top extension: a clean sky continuation that ends exactly at the blurred
    # top row of the artwork, fading to deep reference navy upward.
    ext = Image.new("RGB", (sw, top))
    ep = ext.load()
    for y in range(top):
        k = y / float(top - 1)  # 0 upper edge .. 1 seam
        f = smoothstep(k)
        for x in range(sw):
            r0, g0, b0 = row0b[x]
            tr = r0 * 0.34 + 5.0
            tg = g0 * 0.38 + 8.0
            tb = b0 * 0.46 + 20.0
            ep[x, y] = (int(clamp(tr * (1.0 - f) + r0 * f)),
                        int(clamp(tg * (1.0 - f) + g0 * f)),
                        int(clamp(tb * (1.0 - f) + b0 * f)))
    canvas.paste(ext, (0, 0))

    # Soften only the very top of the artwork into that continuation so the
    # cut-off cloud tops do not form a hard horizontal line.
    fade = 46
    cp = canvas.load()
    for yy in range(fade):
        k = smoothstep(yy / float(fade))
        for x in range(sw):
            r1, g1, b1 = cp[x, top + yy]
            r0, g0, b0 = row0b[x]
            cp[x, top + yy] = (int(clamp(r0 * (1.0 - k) + r1 * k)),
                               int(clamp(g0 * (1.0 - k) + g1 * k)),
                               int(clamp(b0 * (1.0 - k) + b1 * k)))

    base = canvas
    base.save(os.path.join(UI_DIR, "menu_bg_w1.png"), optimize=True)
    print("menu bg:", os.path.join(UI_DIR, "menu_bg_w1.png"), base.size)

    # Worlds 2-5: clean retints of the same bright/cold reference composition.
    # Channel curves keep the sky luminous and clouds white; no muddy brown/grey.
    variants = {
        # id: (r_mul, r_add, g_mul, g_add, b_mul, b_add)
        2: (1.075, 4.0, 1.020, 0.0, 0.945, 0.0),   # clear warm dawn, still light
        3: (0.900, 0.0, 1.055, 3.0, 1.000, 0.0),   # mint/aqua lab
        4: (1.055, 0.0, 0.940, 0.0, 1.065, 3.0),   # lavender/violet
        5: (0.870, 0.0, 0.945, 0.0, 1.085, 6.0),   # cold periwinkle night
    }
    r, g, b = base.split()
    for wid, (rm, ra, gm, ga, bm, ba) in variants.items():
        lut_r = [int(clamp(v * rm + ra)) for v in range(256)]
        lut_g = [int(clamp(v * gm + ga)) for v in range(256)]
        lut_b = [int(clamp(v * bm + ba)) for v in range(256)]
        out = Image.merge("RGB", (r.point(lut_r), g.point(lut_g), b.point(lut_b)))
        path = os.path.join(UI_DIR, "menu_bg_w%d.png" % wid)
        out.save(path, optimize=True)
        print("menu bg:", path, out.size)


# ---------------------------------------------------------------------------
# 3. Robot 07 cutout from the standing reference (dark blue background).
# ---------------------------------------------------------------------------
def build_robot_cutout():
    im = Image.open(ROBOT_REF).convert("RGB")
    w, h = im.size
    px = im.load()

    def is_bg(r, g, b, y):
        # navy/blue backdrop and its blue glow rings/floor reflections.
        # Protect pale/white armour and the lavender cape (r>=96 or g>=175).
        if r >= 96 or g >= 175:
            return False
        # protect the dark glass visor inside the helmet
        if ((x - 382) / 56.0) ** 2 + ((y - 120) / 40.0) ** 2 <= 1.0:
            return False
        # very dark navy corners at the top of the artwork
        if y < 250 and (x < 150 or x > 650) and r < 25 and g < 32 and b < 65:
            return True
        if r + g + b > 600:
            return False
        return (b - g >= 9) and (b - r >= 15) and (b >= 32)

    bg = bytearray(w * h)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y], y) and not bg[y * w + x]:
                bg[y * w + x] = 1
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg(*px[x, y], y) and not bg[y * w + x]:
                bg[y * w + x] = 1
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not bg[i] and is_bg(*px[nx, ny], ny):
                    bg[i] = 1
                    dq.append((nx, ny))

    rgba = Image.new("RGBA", (w, h))
    dp = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if bg[y * w + x]:
                dp[x, y] = (0, 0, 0, 0)
            else:
                dp[x, y] = (r, g, b, 255)

    # Drop stray leftover background rings/frame lines (components touching the
    # image border) and tiny specks; keep every robot piece.
    alpha = bytearray(1 if rgba.getpixel((x, y))[3] else 0 for y in range(h) for x in range(w))
    seen = bytearray(w * h)
    keep = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if not alpha[i] or seen[i]:
                continue
            comp = []
            q = deque([(x, y)])
            seen[i] = 1
            minx = maxx = x
            miny = maxy = y
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cx < minx:
                    minx = cx
                if cx > maxx:
                    maxx = cx
                if cy < miny:
                    miny = cy
                if cy > maxy:
                    maxy = cy
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if alpha[j] and not seen[j]:
                            seen[j] = 1
                            q.append((nx, ny))
            cw = maxx - minx + 1
            ch = maxy - miny + 1
            density = len(comp) / float(max(1, cw * ch))
            # Robot pieces are solid; stray ring/glow lines are long and sparse.
            # Ignore the floor reflection below the boots.
            if (len(comp) >= 150 and density >= 0.05 and cw >= 5 and ch >= 5
                    and maxy <= 860):
                # drop leftover flat navy corner patches (robot parts average
                # much brighter because white/grey armour dominates).
                sr = sg = sb = 0
                for cx, cy in comp:
                    pr, pg, pb = px[cx, cy]
                    sr += pr
                    sg += pg
                    sb += pb
                ar = sr / float(len(comp))
                ag = sg / float(len(comp))
                ab = sb / float(len(comp))
                if not (ar < 20.0 and ag < 26.0 and ab < 62.0):
                    for cx, cy in comp:
                        keep[cy * w + cx] = 1
    dp2 = rgba.load()
    for y in range(h):
        for x in range(w):
            if not keep[y * w + x]:
                dp2[x, y] = (0, 0, 0, 0)
    # Crop to the robot bbox with a small transparent margin.
    bbox = rgba.getbbox()
    pad = 10
    l, t, rr, bb = bbox
    l = max(0, l - pad)
    t = max(0, t - pad)
    rr = min(w, rr + pad)
    bb = min(h, bb + pad)
    rgba = rgba.crop((l, t, rr, bb))
    os.makedirs(CHAR_DIR, exist_ok=True)
    out_path = os.path.join(CHAR_DIR, "robot_07.png")
    rgba.save(out_path, optimize=True)
    print("robot cutout:", out_path, rgba.size)

    # Preview on warm magenta to inspect cutout quality (temp only).
    prev = Image.new("RGBA", rgba.size, (255, 0, 255, 255))
    prev.alpha_composite(rgba)
    prev.convert("RGB").resize((rgba.width // 2, rgba.height // 2), Image.LANCZOS).save(
        "/data/data/com.termux/files/usr/tmp/opencode/grav6/robot_cut_preview.png"
    )


def main():
    build_logo()
    build_menu_backgrounds()
    build_robot_cutout()


if __name__ == "__main__":
    main()
