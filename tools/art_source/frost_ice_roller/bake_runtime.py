from PIL import Image, ImageEnhance, ImageDraw, ImageFilter
from pathlib import Path
import math, json, sys

BASE = Path(__file__).resolve().parent
SRC = BASE / "parts"
OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
parts = {p.stem: Image.open(p).convert("RGBA") for p in SRC.glob("*.png")}
W, H = 270, 200


def build_drum_barrel_mask(im: Image.Image) -> Image.Image:
    # Restrict rolling cleats strictly to the dark steel barrel cylinder between the two snow rims.
    w, h = im.size
    mask = Image.new("L", (w, h), 0)
    px = im.load()
    mp = mask.load()
    cx, cy = 148.0, 168.0
    for y in range(28, 302):
        yn = (y - cy) / 138.0
        if abs(yn) > 1.0:
            continue
        # Barrel curves leftward along the front profile
        bow = math.sqrt(max(0.0, 1.0 - yn * yn))
        x_min = int(66 - 30 * bow)
        x_max = int(244 - 22 * bow)
        for x in range(max(0, x_min), min(w, x_max)):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            # Exclude black outer ink contours and thick opaque white snow rims
            if lum < 44:
                continue
            # Keep bluish-steel reflections (allow bright specular band inside the barrel interior)
            is_snow_edge = (r > 205 and g > 218 and b > 235 and (x < x_min + 26 or x > x_max - 26 or y < 60 or y > 282))
            if is_snow_edge:
                continue
            mp[x, y] = 255
    return mask.filter(ImageFilter.GaussianBlur(1.2))


DRUM_BARREL_MASK = build_drum_barrel_mask(parts["drum"])


def animate_drum(im: Image.Image, progress: float, turns: float = 0.5) -> Image.Image:
    # Rolling LEFT: front cylinder surface travels TOP -> DOWN; visible right end-cap rotates CCW (+angle).
    out = im.copy()
    w, h = out.size

    # 1) Rolling curved steel tread ribs + bolted seam plates + frost streaks on front cylinder barrel
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    num_ribs = 8  # 4 visible on front hemisphere
    # Shift by exact multiple of 1/num_ribs per loop for seamless looping across n frames
    rib_shift = progress * turns * num_ribs
    cy_mid = 166.0
    ry = 136.0
    for k in range(num_ribs * 2):
        # Angle on visible front hemisphere: -pi/2 (top) -> +pi/2 (bottom)
        u = ((k + rib_shift) % num_ribs) / float(num_ribs)
        theta = (u - 0.5) * math.pi
        depth = math.cos(theta)  # 0 at top/bottom silhouette, 1 at front face
        if depth <= 0.08:
            continue
        sin_t = math.sin(theta)
        y_base = cy_mid + sin_t * ry
        # Subtle 3/4 perspective tilt matching the existing barrel ribs
        pts_dark = []
        pts_hi = []
        pts_bolt = []
        for s in range(13):
            t = s / 12.0
            x = 28.0 + t * 224.0
            # Left edge curves downward slightly relative to right edge
            y = y_base + (t - 0.5) * 18.0 + (1.0 - abs(t * 2.0 - 1.0)) * (-sin_t * 6.0)
            pts_dark.append((x, y + 2.2 * depth))
            pts_hi.append((x, y - 2.0 * depth))
            if s in (2, 5, 8, 10):
                pts_bolt.append((x, y))
        alpha_d = int(145 * depth)
        alpha_h = int((175 if sin_t < 0.2 else 95) * depth)
        w_line = max(1, round(4.8 * depth))
        # Dark groove shadow
        od.line(pts_dark, fill=(22, 30, 44, alpha_d), width=w_line)
        # Bright metallic / frost highlight edge
        od.line(pts_hi, fill=(195, 220, 245, alpha_h), width=max(1, round(3.0 * depth)))
        # Alternating frost/ice clump patch along half the ribs so motion pops unmistakably (loop-seamless!)
        if k % 2 == 0:
            bx = 96.0 if (k % 4 == 0) else 174.0
            by = y_base + (bx / 224.0 - 0.5) * 18.0
            rw = max(3, round(18.0 * depth))
            rh = max(2, round(6.5 * depth))
            od.ellipse((bx - rw, by - rh, bx + rw, by + rh), fill=(212, 236, 255, int(150 * depth)))
            od.ellipse((bx - rw * 0.6, by - rh * 0.7, bx + rw * 0.6, by + rh * 0.4), fill=(242, 250, 255, int(130 * depth)))
        # Crisp rivet heads traveling down the drum
        r_b = max(1.5, 3.0 * depth)
        for bx, by in pts_bolt:
            od.ellipse((bx - r_b, by - r_b, bx + r_b, by + r_b), fill=(36, 48, 66, int(170 * depth)))
            od.ellipse((bx - r_b * 0.55, by - r_b * 0.55, bx + r_b * 0.25, by + r_b * 0.25), fill=(220, 235, 250, int(165 * depth)))

    # Mask strictly inside the steel barrel interior
    masked_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    masked_ov.paste(ov, (0, 0), DRUM_BARREL_MASK)
    out = Image.alpha_composite(out, masked_ov)

    # 2) Rotate the entire visible right end-cap steel disc + radial weld seams + outer bolts CCW (+angle)
    ex0, ey0, ex1, ey1 = 247, 74, 360, 272
    ew, eh = ex1 - ex0, ey1 - ey0
    cap_disc = out.crop((ex0, ey0, ex1, ey1)).resize((eh, eh), Image.Resampling.LANCZOS)
    cd = ImageDraw.Draw(cap_disc)
    c_mid = eh * 0.5
    # Add 4 subtle riveted radial weld lines + outer rim bolts so rotation reads even past the axle arm
    for s in range(4):
        ang = s * (math.pi * 0.5)
        x_in = c_mid + math.cos(ang) * (eh * 0.22)
        y_in = c_mid + math.sin(ang) * (eh * 0.22)
        x_out = c_mid + math.cos(ang) * (eh * 0.45)
        y_out = c_mid + math.sin(ang) * (eh * 0.45)
        cd.line([(x_in, y_in), (x_out, y_out)], fill=(28, 36, 52, 110), width=3)
        cd.line([(x_in + 2, y_in - 1), (x_out + 2, y_out - 1)], fill=(185, 205, 228, 95), width=2)
    for b_idx in range(8):
        ang = b_idx * (math.pi * 0.25) + 0.2
        bx = c_mid + math.cos(ang) * (eh * 0.39)
        by = c_mid + math.sin(ang) * (eh * 0.39)
        cd.ellipse((bx - 6, by - 6, bx + 6, by + 6), fill=(30, 38, 52, 195))
        cd.ellipse((bx - 3, by - 4, bx + 2, by + 1), fill=(210, 225, 240, 195))
    # Rotate counter-clockwise (positive angle in PIL) -> rolling LEFT!
    cap_rot = cap_disc.rotate(360.0 * progress * turns, Image.Resampling.BICUBIC).resize((ew, eh), Image.Resampling.LANCZOS)
    cap_mask = Image.new("L", (ew, eh), 0)
    ImageDraw.Draw(cap_mask).ellipse((4, 4, ew - 5, eh - 5), fill=255)
    cap_mask = cap_mask.filter(ImageFilter.GaussianBlur(1.2))
    out.paste(cap_rot, (ex0, ey0), cap_mask)
    return out


def spin_face(im: Image.Image, box, angle: float) -> Image.Image:
    # Rotate just the visible bearing/hub in normalized elliptical coordinates.
    # Never rotate the 3/4 cylinder as a flat disc or move tyre contact patches.
    x0, y0, x1, y1 = box
    w = x1 - x0
    h = y1 - y0
    patch = im.crop(box).resize((h, h), Image.Resampling.LANCZOS).rotate(angle, Image.Resampling.BICUBIC).resize((w, h), Image.Resampling.LANCZOS)
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).ellipse((2, 2, w - 3, h - 3), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(1))
    out = im.copy()
    out.paste(patch, (x0, y0), mask)
    return out


def render(mode, i, n):
    c = Image.new("RGBA", (1000, 740))
    t = i / max(1, n - 1)
    prog = i / max(1, n)
    phase = 2 * math.pi * prog
    broken = mode in ("damaged2", "eat_broken", "recover_broken", "wheel_break", "die")
    breaking = mode == "wheel_break"
    if breaking:
        broken = i >= 2
    dead = mode in ("die", "die_intact")
    damaged = mode == "damaged1"
    bob = round(4 * math.sin(phase)) if mode in ("walk", "damaged1", "damaged2") else 0
    wind = (math.sin(math.pi * min(1, t / 0.75)) if mode == "roll" else (1 - t if mode == "recover" else 0))
    if mode in ("eat", "eat_broken"):
        wind = 0.45 + 0.25 * math.sin(phase)
    shake = (1 - t) * math.sin(i * 2) * 8 if breaking else 0
    down = round(bob + 4 * wind + 9 * shake / 8)

    def pl(name, x, y, w, h=None, a=0, bright=1):
        im = parts[name]
        h = h or round(im.height * w / im.width)
        if mode in ("walk", "damaged1", "damaged2", "roll"):
            turns = 1.0 if mode == "roll" else 0.5
            if name == "drum":
                im = animate_drum(im, prog, turns=turns)
            elif name in ("rear_near", "rear_far"):
                # Counter-clockwise (+angle) rolls forward to the LEFT
                im = spin_face(im, (83, 52, 152, 150), 360.0 * prog * turns)
        im = im.resize((w, h), Image.Resampling.LANCZOS)
        if bright != 1:
            im = ImageEnhance.Brightness(im).enhance(bright)
        if a:
            im = im.rotate(a, Image.Resampling.BICUBIC, expand=True)
            x -= (im.width - w) / 2
            y -= (im.height - h) / 2
        if name.startswith("shard"):
            y = min(y, 700 - im.height)
        c.alpha_composite(im, (round(x), round(y)))

    # Chassis and driver move as a linked suspension rig, tyres stay on the ground.
    pl("rear_far", 755, 523, 163, 177)
    pl("engine", 748, 234 + down, 180, 250, bright=0.85 if dead else 1)
    pl("chassis", 335, 345 + down, 526, 326, bright=0.86 if dead else 1)
    lean = wind * 7
    if dead:
        lean = 22 * t
    pl("driver_body", 455 - lean * 1.6, 271 + down + 18 * t * dead, 272, 157, lean)
    pl("rear_near", 607, 507, 177, 193)
    pl("driver_head", 474 - lean * 2.2 + shake, 135 + down + 48 * t * dead + 12 * wind, 209, 171, lean + (4 * math.sin(phase) if mode.startswith("walk") else 0))
    if not broken:
        pl("drum", 35, 275, 509, 425, bright=0.87 if damaged else (0.83 if dead else 1))
        pl("arm", 392, 429 + down, 218, 138)
    else:
        pl("rear_far", 300, 617, 76, 83)
        pl("broken_hub", 314, 469 + down, 298, 211, bright=0.84 if dead else 1)
    if breaking and i >= 2:
        k = (i - 2) / max(1, n - 3)
        for j, (nm, x, y, w, angle) in enumerate([("shard_a", 220, 474, 150, -18), ("shard_b", 270, 395, 96, 22), ("shard_c", 180, 320, 75, -15)]):
            pl(nm, x - 140 * k, y - 95 * math.sin(k * math.pi) + 165 * k * k, w, a=angle - 80 * k)
    # Fixed common ground anchor; preserve actual art alpha and avoid cropping.
    return c.resize((W, H), Image.Resampling.LANCZOS)


groups1 = [("walk", 16, 12, True), ("damaged1", 16, 12, True), ("damaged2", 16, 9.6, True), ("eat", 8, 8, True), ("eat_broken", 8, 8, True)]
groups2 = [("roll", 12, 10, False), ("recover", 8, 10, False), ("wheel_break", 8, 13.333, False), ("recover_broken", 6, 10, False), ("die", 12, 12, False), ("die_intact", 12, 12, False)]
meta = {"zombie_id": "frost_ice_roller", "cell_w": W, "cell_h": H, "pos": [20, -26.2], "scale": [0.76, 0.76], "animations": []}
for file, groups in [("sheet.png", groups1), ("action_sheet.png", groups2)]:
    cols = 8
    rows = sum(math.ceil(n / cols) for _, n, _, _ in groups)
    sheet = Image.new("RGBA", (cols * W, rows * H))
    row = 0
    for mode, n, fps, loop in groups:
        m = {"name": mode, "row": row, "columns": cols, "count": n, "fps": fps, "loop": loop}
        if file != "sheet.png":
            m["sheet"] = file
        meta["animations"].append(m)
        for i in range(n):
            f = render(mode, i, n)
            bounds = f.getchannel("A").point(lambda a: 255 if a > 32 else 0).getbbox()
            assert bounds and bounds[0] > 0 and bounds[1] > 0 and bounds[2] < W and bounds[3] < H, (mode, i, bounds)
            assert abs(bounds[3] - 190) <= 2, (mode, i, bounds)
            sheet.alpha_composite(f, ((i % cols) * W, (row + i // cols) * H))
        row += math.ceil(n / cols)
    assert max(sheet.size) <= 4096
    sheet.save(OUT / file)
(OUT / "sheet.json").write_text(json.dumps(meta, indent=2), encoding="utf-8", newline="\n")
print("Baked", sum(x["count"] for x in meta["animations"]), "frames, common ground anchored at y=190")
