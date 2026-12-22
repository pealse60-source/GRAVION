#!/usr/bin/env python3
"""Prepare real PNG sprites/backgrounds from the reference images (PIL only).

Outputs:
  assets/ui/logo_gravion.png       transparent GRAVION wordmark + compass star
  assets/ui/menu_bg_w1..w5.png     1280x720 clean reference menu backgrounds
                                   (W1 original sky/arch/ruins; W2 dark steel with
                                   orange/yellow accents; W3 cold teal lab light;
                                   W4 dark purple with acid-green/crimson; W5 deep
                                   blue/purple with white glow) WITHOUT the robot
  assets/ui/menu_robot_body.png    animated robot layers cut from the menu art
  assets/ui/menu_robot_cape.png    (transparent crops of the reference sitting
  assets/ui/menu_robot_head.png     robot with cape: body, cape and head)
  assets/ui/menu_robot_head_blink.png  closed-eyelid blink frame derived from the head
  assets/characters/robot_07.png   transparent cutout of standing robot 07
                                   (kept for the archive / reference previews;
                                   gameplay uses the procedural robot instead)

Run: python3 tools/prepare_reference_assets.py
"""
import os
from collections import deque

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
REFS = os.path.join(ROOT, "refs")
UI_DIR = os.path.join(ROOT, "assets", "ui")
CHAR_DIR = os.path.join(ROOT, "assets", "characters")
MENU_REF = os.path.join(REFS, "IMG_20261222_193638.png")   # menu art
ROBOT_REF = os.path.join(REFS, "IMG_20261222_193555.png")  # robot 07 art

BG_W, BG_H = 1280, 720

# Sitting robot layers on the 1280x720 menu canvas (traced from the reference art).
ROBOT_CROP = (700, 230, 1280, 700)  # 580x470 tight layer canvas
ROBOT_HEAD_POLY = [
    (925, 401), (922, 372), (924, 342), (936, 318), (956, 300), (980, 284),
    (984, 250), (1000, 244), (1026, 270), (1044, 272), (1078, 252), (1084, 268),
    (1064, 300), (1073, 322), (1077, 348), (1074, 368), (1062, 392),
    (1040, 408), (1010, 412), (978, 406),
]
ROBOT_CAPE_POLY = [
    (956, 420), (988, 392), (1030, 380), (1060, 382), (1084, 400), (1096, 428),
    (1112, 460), (1142, 500), (1176, 542), (1212, 576), (1246, 604), (1280, 618),
    (1280, 685), (1118, 685), (1104, 662), (1088, 624), (1074, 586), (1062, 546),
    (1056, 510), (1044, 484), (1022, 470), (994, 474), (966, 460), (952, 438),
]
ROBOT_BODY_POLY = [
    (726, 692), (738, 672), (750, 648), (776, 622), (792, 592), (804, 562),
    (810, 532), (824, 502), (846, 480), (872, 464), (898, 448), (920, 432),
    (942, 430), (964, 446), (978, 470), (990, 500), (1002, 524), (1018, 500),
    (1030, 474), (1048, 478), (1062, 506), (1076, 536), (1088, 562), (1096, 590),
    (1106, 622), (1118, 652), (1124, 676), (1124, 692), (1080, 692), (1040, 692),
    (900, 692), (860, 694), (810, 692), (762, 696),
]

# Radial accent lights layered over the gradient-mapped menu scenes.
WORLD_GLOWS = {
    2: [  # industrial: dark steel/smoke, orange-yellow furnace light
        (1040, 120, 360, (255, 150, 44), 0.34),
        (1180, 470, 300, (255, 198, 70), 0.24),
        (610, 640, 260, (255, 112, 34), 0.16),
    ],
    3: [  # scientific: dark blue-green, cold turquoise-white light
        (1040, 130, 370, (92, 245, 224), 0.30),
        (600, 420, 320, (58, 214, 180), 0.20),
        (1200, 620, 240, (226, 255, 248), 0.16),
    ],
    4: [  # infected: dark purple, acid green + crimson/magenta
        (700, 430, 340, (166, 255, 64), 0.26),
        (1130, 170, 310, (255, 46, 112), 0.30),
        (360, 560, 260, (146, 58, 255), 0.20),
    ],
    5: [  # core: deep blue/purple, white-blue glow
        (1040, 120, 380, (216, 210, 255), 0.34),
        (620, 400, 340, (108, 82, 255), 0.26),
        (190, 560, 280, (40, 74, 220), 0.22),
    ],
}

# Luminance gradient maps (luma stop -> RGB) for the dark world recolours.
WORLD_RAMPS = {
    2: [
        (0.00, (7, 9, 13)), (0.20, (16, 20, 27)), (0.42, (34, 40, 49)),
        (0.62, (72, 79, 89)), (0.80, (140, 146, 155)), (0.93, (210, 214, 218)),
        (1.00, (255, 244, 222)),
    ],
    3: [
        (0.00, (3, 14, 18)), (0.20, (7, 29, 34)), (0.42, (15, 60, 63)),
        (0.62, (40, 118, 112)), (0.80, (112, 204, 190)), (0.93, (196, 246, 234)),
        (1.00, (242, 255, 252)),
    ],
    4: [
        (0.00, (8, 3, 16)), (0.20, (25, 10, 42)), (0.42, (58, 23, 86)),
        (0.62, (106, 50, 138)), (0.80, (170, 122, 204)), (0.93, (224, 198, 244)),
        (1.00, (250, 240, 255)),
    ],
    5: [
        (0.00, (4, 5, 24)), (0.20, (11, 13, 58)), (0.42, (28, 38, 120)),
        (0.62, (78, 74, 194)), (0.80, (168, 178, 250)), (0.93, (224, 230, 255)),
        (1.00, (255, 255, 255)),
    ],
}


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
    """Remove the baked logo, separator, button list and footer from the reference."""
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


def build_menu_canvas():
    """Scale the cleaned reference onto 1280x720 with a smooth sky extension."""
    menu = Image.open(MENU_REF).convert("RGB")
    clean = clean_reference_menu(menu)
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

    ext = Image.new("RGB", (sw, top))
    ep = ext.load()
    for y in range(top):
        k = y / float(top - 1)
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
    return canvas


# ---------------------------------------------------------------------------
# 3. Split the sitting robot into body / cape / head layers and remove it
#    from the background (so the menu can animate breathing, head turn and
#    cape flutter without double edges).
# ---------------------------------------------------------------------------
def poly_mask(size, poly):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def inpaint_region(img, mask):
    """Fill the masked area from surrounding pixels (nearest BFS + soft blur)."""
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    mm = mask.load()
    filled = bytearray(w * h)
    dq = deque()
    for y in range(h):
        for x in range(w):
            if mm[x, y] == 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and mm[nx, ny] == 0:
                    dst[x, y] = src[nx, ny]
                    filled[y * w + x] = 1
                    dq.append((x, y))
                    break
    while dq:
        x, y = dq.popleft()
        r, g, b = dst[x, y]
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and mm[nx, ny] != 0 and not filled[ny * w + nx]:
                filled[ny * w + nx] = 1
                dst[nx, ny] = (r, g, b)
                dq.append((nx, ny))
    soft = mask.filter(ImageFilter.GaussianBlur(3.0))
    blurred = out.filter(ImageFilter.GaussianBlur(12.0))
    return Image.composite(blurred, out, soft)


def clean_robot_silhouette(canvas, clean_bg, silhouette):
    """Refine the rough polygon silhouette against the inpainted background.

    Sky/cloud fringe pixels inside the polygons match the clean background
    closely; robot pixels (armour, dark outline, cape) differ strongly. A
    border-connected flood over low-difference pixels removes only the fringe
    that touches the outside, so white armour inside dark contours is kept.
    """
    w, h = canvas.size
    cp = canvas.load()
    bp = clean_bg.load()
    exp = silhouette.filter(ImageFilter.MaxFilter(9))
    ep = exp.load()
    low = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            if ep[x, y] == 0:
                continue
            r1, g1, b1 = cp[x, y]
            r2, g2, b2 = bp[x, y]
            d = abs(r1 - r2) + abs(g1 - g2) + abs(b1 - b2)
            sky_blue = b1 > 108 and b1 > r1 * 1.22 and b1 > g1 * 1.03
            if d < 60 or sky_blue:
                low[y * w + x] = 1
    removed = bytearray(w * h)
    dq = deque()
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if ep[x, y] == 0 or not low[i] or removed[i]:
                continue
            if ((x > 0 and ep[x - 1, y] == 0) or (x < w - 1 and ep[x + 1, y] == 0)
                    or (y > 0 and ep[x, y - 1] == 0) or (y < h - 1 and ep[x, y + 1] == 0)):
                removed[i] = 1
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                j = ny * w + nx
                if low[j] and not removed[j]:
                    removed[j] = 1
                    dq.append((nx, ny))
    out = Image.new("L", (w, h), 0)
    op = out.load()
    for y in range(h):
        for x in range(w):
            if ep[x, y] > 0 and not removed[y * w + x]:
                op[x, y] = 255
    # intersect with the original union of traced polygons
    sm = silhouette.load()
    for y in range(h):
        for x in range(w):
            if sm[x, y] == 0:
                op[x, y] = 0
    return out.filter(ImageFilter.GaussianBlur(0.7))


def make_head_blink(head_layer):
    """Build the closed-eyelid frame from the cropped head layer.

    The two glowing visor eyes are painted out with a smooth diffusion fill
    sampled from the surrounding dark visor, then thin glowing eyelid slits are
    drawn in the matching perspective. Keeping it as a pre-baked layer lets the
    menu swap textures for the blink without any crude flat patch over the art.
    """
    out = head_layer.copy()
    w, h = out.size
    px = out.load()

    def region_big(x, y):
        return 258 <= x <= 292 and 112 <= y <= 156

    def region_small(x, y):
        return 243 <= x <= 262 and 137 <= y <= 163

    mask = set()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 180:
                continue
            bright = b > 68 or (r + g + b) > 100
            if bright and (region_big(x, y) or region_small(x, y)):
                mask.add((x, y))
    # grow the mask a few pixels so the soft eye glow halo is fully removed
    for _ in range(3):
        add = set()
        for x, y in mask:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 180:
                        add.add((nx, ny))
        mask |= add
    if not mask:
        return out
    vals = {}
    for x, y in mask:
        acc = [0.0, 0.0, 0.0]
        n = 0
        for dx in range(-6, 7):
            for dy in range(-6, 7):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in mask:
                    r, g, b, a = px[nx, ny]
                    if a >= 180 and b < 66 and r < 25:
                        acc[0] += r
                        acc[1] += g
                        acc[2] += b
                        n += 1
        vals[(x, y)] = [acc[0] / n, acc[1] / n, acc[2] / n] if n else [2.0, 9.0, 38.0]
    # Laplace diffusion inside the mask gives a seamless dark visor gradient
    for _ in range(220):
        new_vals = {}
        for (x, y) in mask:
            acc = [0.0, 0.0, 0.0]
            total = 0.0
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx, ny = x + dx, y + dy
                    wt = 1.0 if dx == 0 or dy == 0 else 0.5
                    if (nx, ny) in mask:
                        v = vals[(nx, ny)]
                    elif 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 180:
                        v = px[nx, ny][:3]
                    else:
                        continue
                    acc[0] += v[0] * wt
                    acc[1] += v[1] * wt
                    acc[2] += v[2] * wt
                    total += wt
            new_vals[(x, y)] = ([acc[0] / total, acc[1] / total, acc[2] / total]
                                if total else vals[(x, y)])
        vals = new_vals
    for (x, y), v in vals.items():
        px[x, y] = (int(v[0]), int(v[1]), int(v[2]), px[x, y][3])

    # closed eyelid slits, drawn 4x supersampled with a soft glow
    pts_big = [((267, 130), 0), ((274, 132), 0), ((279, 133.5), 0), ((285, 135), 0)]
    pts_big = [(x, y) for (x, y), _ in pts_big]
    pts_small = [(248, 146), (252, 148), (256, 150)]
    ss = 4
    glow = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    dg = ImageDraw.Draw(glow)
    for pts, wd in ((pts_big, 10), (pts_small, 8)):
        dg.line([(x * ss, y * ss) for x, y in pts], fill=(80, 165, 255, 150),
                width=wd, joint="curve")
    glow = glow.filter(ImageFilter.GaussianBlur(4))
    overlay = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    overlay.alpha_composite(glow)
    d = ImageDraw.Draw(overlay)
    for pts, wd, col in ((pts_big, 2.0, (130, 204, 255, 242)),
                         (pts_small, 1.7, (120, 196, 255, 232))):
        d.line([(x * ss, y * ss) for x, y in pts], fill=col, width=int(wd * ss),
               joint="curve")
        for x, y in pts:
            r = wd * ss
            d.ellipse((x * ss - r, y * ss - r, x * ss + r, y * ss + r), fill=col)
    overlay = overlay.resize((w, h), Image.Resampling.LANCZOS)
    out.alpha_composite(overlay)
    return out


def build_robot_layers(canvas):
    size = canvas.size
    head = poly_mask(size, ROBOT_HEAD_POLY)
    cape = poly_mask(size, ROBOT_CAPE_POLY)
    body = poly_mask(size, ROBOT_BODY_POLY)
    silhouette = ImageChops.lighter(ImageChops.lighter(body, cape), head)

    # Background plate: remove the whole robot silhouette with a small margin.
    remove_mask = silhouette.filter(ImageFilter.MaxFilter(11))
    clean_bg = inpaint_region(canvas, remove_mask)
    clean_sil = clean_robot_silhouette(canvas, clean_bg, silhouette)

    # Layers reuse the clean silhouette so every moving part has a complete
    # body underneath; cape is drawn first, then torso, then head.
    head_layer = ImageChops.multiply(head.filter(ImageFilter.MaxFilter(7)), clean_sil)
    cape_layer = ImageChops.multiply(cape.filter(ImageFilter.MaxFilter(7)), clean_sil)
    body_layer = ImageChops.multiply(body.filter(ImageFilter.MaxFilter(5)), clean_sil)

    crop_box = ROBOT_CROP
    os.makedirs(UI_DIR, exist_ok=True)
    for name, mask in (("menu_robot_body", body_layer),
                       ("menu_robot_cape", cape_layer),
                       ("menu_robot_head", head_layer)):
        rgba = canvas.convert("RGBA")
        rgba.putalpha(mask)
        layer = rgba.crop(crop_box)
        out = os.path.join(UI_DIR, "%s.png" % name)
        layer.save(out, optimize=True)
        print("robot layer:", out, layer.size)
        if name == "menu_robot_head":
            blink = make_head_blink(layer)
            blink_out = os.path.join(UI_DIR, "menu_robot_head_blink.png")
            blink.save(blink_out, optimize=True)
            print("robot blink layer:", blink_out, blink.size)
    print("robot crop box:", crop_box)
    return clean_bg


# ---------------------------------------------------------------------------
# 4. World background variants (dark, atmospheric, strictly per-world palette)
# ---------------------------------------------------------------------------
def gradient_ramp_luts(stops):
    lr, lg, lb = [], [], []
    for i in range(256):
        t = i / 255.0
        for j in range(len(stops) - 1):
            t0, c0 = stops[j]
            t1, c1 = stops[j + 1]
            if t <= t1 or j == len(stops) - 2:
                k = smoothstep((t - t0) / max(1e-6, t1 - t0))
                lr.append(int(clamp(c0[0] * (1 - k) + c1[0] * k)))
                lg.append(int(clamp(c0[1] * (1 - k) + c1[1] * k)))
                lb.append(int(clamp(c0[2] * (1 - k) + c1[2] * k)))
                break
    return lr, lg, lb


def apply_ramp(img, stops):
    luma = img.convert("L")
    lr, lg, lb = gradient_ramp_luts(stops)
    return Image.merge("RGB", (luma.point(lr), luma.point(lg), luma.point(lb)))


def add_radial_glow(img, cx, cy, radius, color, strength):
    """Screen-blend a soft radial light without washing out the whole scene."""
    small = 96
    mask_s = Image.new("L", (small, small), 0)
    mp = mask_s.load()
    for y in range(small):
        for x in range(small):
            dx = (x + 0.5) / small * 2.0 - 1.0
            dy = (y + 0.5) / small * 2.0 - 1.0
            d = (dx * dx + dy * dy) ** 0.5
            if d < 1.0:
                fall = 1.0 - smoothstep(d)
                mp[x, y] = int(clamp(fall * strength * 255.0))
    # keep only the circular region inside the canvas
    side = radius * 2
    glow_mask = mask_s.resize((side, side), Image.BICUBIC)
    full = Image.new("L", img.size, 0)
    full.paste(glow_mask, (int(cx - radius), int(cy - radius)))
    color_layer = Image.new("RGB", img.size, color)
    black = Image.new("RGB", img.size, (0, 0, 0))
    overlay = Image.composite(color_layer, black, full)
    return ImageChops.screen(img, overlay)


def build_menu_backgrounds(clean_bg):
    os.makedirs(UI_DIR, exist_ok=True)
    w1_path = os.path.join(UI_DIR, "menu_bg_w1.png")
    clean_bg.save(w1_path, optimize=True)
    print("menu bg:", w1_path, clean_bg.size)
    for wid in range(2, 6):
        out = apply_ramp(clean_bg, WORLD_RAMPS[wid])
        for cx, cy, radius, color, strength in WORLD_GLOWS[wid]:
            out = add_radial_glow(out, cx, cy, radius, color, strength)
        path = os.path.join(UI_DIR, "menu_bg_w%d.png" % wid)
        out.save(path, optimize=True)
        print("menu bg:", path, out.size)


# ---------------------------------------------------------------------------
# 5. Standing robot 007 cutout from the reference (kept for archive previews).
# ---------------------------------------------------------------------------
def build_robot_cutout():
    im = Image.open(ROBOT_REF).convert("RGB")
    w, h = im.size
    px = im.load()

    def is_bg(r, g, b, y):
        if r >= 96 or g >= 175:
            return False
        if ((x - 382) / 56.0) ** 2 + ((y - 120) / 40.0) ** 2 <= 1.0:
            return False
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
            if (len(comp) >= 150 and density >= 0.05 and cw >= 5 and ch >= 5
                    and maxy <= 860):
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


def main():
    build_logo()
    canvas = build_menu_canvas()
    clean_bg = build_robot_layers(canvas)
    build_menu_backgrounds(clean_bg)
    build_robot_cutout()


if __name__ == "__main__":
    main()
