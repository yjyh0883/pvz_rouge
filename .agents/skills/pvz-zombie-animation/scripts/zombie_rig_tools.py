#!/usr/bin/env python3
"""Reusable pure Python + Pillow helpers for the pvz-zombie-animation (Method 4C) pipeline.

Provides:
  - remove_white_bg()        : flood-fill white background removal + anti-halo feather
  - extract_components()     : connected-component splitter with nearby speck/spark merging
  - darken_rgb()             : depth shading for far-side limbs (default 0.80x)
  - soften_inner_shoulder()  : soften hard black inner cut-edge on sleeve cap (alpha stays 255)
  - build_arm_stump()        : PvZ1 torn sleeve cuff + dark cavity + 4x double-knobby bone
  - build_gripping_fists()   : 4x two-layer curled zombie fist (fist_back + fist_front)
  - split_boot_cuff()        : fallback elliptical front-lip split for legacy separate boots
  - measure_shaft_angle()    : linear fit shaft centerline angle (degrees) for weapon props
  - make_treadmill_bg()      : foot-lock verification grass background with ruler ticks
"""
from __future__ import annotations

import math
from collections import deque
from PIL import Image, ImageDraw


def remove_white_bg(im: Image.Image, thr: int = 236, sat_max: int = 20, punch_enclosed: bool = False) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()

    def is_bg(r: int, g: int, b: int) -> bool:
        return r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat_max

    bg = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not bg[i] and is_bg(*px[x, y][:3]):
                bg[i] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            i = y * w + x
            if not bg[i] and is_bg(*px[x, y][:3]):
                bg[i] = 1
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                ni = ny * w + nx
                if not bg[ni] and is_bg(*px[nx, ny][:3]):
                    bg[ni] = 1
                    q.append((nx, ny))
    for y in range(h):
        for x in range(w):
            if bg[y * w + x]:
                px[x, y] = (0, 0, 0, 0)

    if punch_enclosed:
        seen = bytearray(w * h)
        for y in range(h):
            for x in range(w):
                i = y * w + x
                if seen[i] or px[x, y][3] == 0:
                    continue
                r, g, b, _ = px[x, y]
                if r >= 244 and g >= 244 and b >= 244 and (max(r, g, b) - min(r, g, b)) <= 10:
                    q2: deque[tuple[int, int]] = deque([(x, y)])
                    seen[i] = 1
                    pts: list[tuple[int, int]] = []
                    while q2:
                        cx, cy = q2.popleft()
                        pts.append((cx, cy))
                        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < w and 0 <= ny < h:
                                ni = ny * w + nx
                                if not seen[ni] and px[nx, ny][3] > 0:
                                    nr, ng, nb, _ = px[nx, ny]
                                    if nr >= 244 and ng >= 244 and nb >= 244 and (max(nr, ng, nb) - min(nr, ng, nb)) <= 10:
                                        seen[ni] = 1
                                        q2.append((nx, ny))
                    if 8 <= len(pts) <= 2200:
                        for hx, hy in pts:
                            px[hx, hy] = (0, 0, 0, 0)

    updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0 or px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0:
                lum = (r + g + b) / 3.0
                sat = max(r, g, b) - min(r, g, b)
                if lum >= 224 and sat <= 24:
                    updates.append((x, y, (0, 0, 0, 0)))
                elif lum >= 182 and sat <= 28:
                    updates.append((x, y, (r, g, b, int(a * max(0.0, (246.0 - lum) / 64.0)))))
    for x, y, val in updates:
        px[x, y] = val
    return im


def extract_components(cut: Image.Image, expected: int, min_area: int = 800, merge_dist: float = 35.0) -> list[Image.Image]:
    w, h = cut.size
    px = cut.load()
    seen = bytearray(w * h)
    comps = []
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i] or px[x, y][3] <= 18:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            pts = []
            x0 = x1 = x
            y0 = y1 = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                if cx < x0: x0 = cx
                if cx > x1: x1 = cx
                if cy < y0: y0 = cy
                if cy > y1: y1 = cy
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not seen[ni] and px[nx, ny][3] > 18:
                            seen[ni] = 1
                            q.append((nx, ny))
            comps.append((len(pts), [x0, y0, x1 + 1, y1 + 1], pts))
    comps.sort(key=lambda t: t[0], reverse=True)
    majors = [{"bb": list(c[1]), "pts": list(c[2])} for c in comps[:expected] if c[0] >= min_area]
    if len(majors) != expected:
        raise ValueError(f"Expected {expected} components, got {len(majors)} (top={[c[0] for c in comps[:10]]})")
    for n, bb, pts in comps[expected:]:
        if n < 5:
            continue
        mcx, mcy = (bb[0] + bb[2]) * 0.5, (bb[1] + bb[3]) * 0.5
        best = None
        best_d = 1e9
        for mj in majors:
            b = mj["bb"]
            d = math.hypot(max(0.0, b[0] - mcx, mcx - b[2]), max(0.0, b[1] - mcy, mcy - b[3]))
            if d < best_d:
                best_d = d
                best = mj
        if best is not None and best_d <= merge_dist:
            best["pts"].extend(pts)
            b = best["bb"]
            b[0] = min(b[0], bb[0]); b[1] = min(b[1], bb[1])
            b[2] = max(b[2], bb[2]); b[3] = max(b[3], bb[3])
    majors.sort(key=lambda mj: (mj["bb"][0] + mj["bb"][2]) * 0.5)
    out = []
    for mj in majors:
        x0, y0, x1, y1 = mj["bb"]
        fr = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        fpx = fr.load()
        for px0, py0 in mj["pts"]:
            fpx[px0 - x0, py0 - y0] = px[px0, py0]
        bb = fr.getbbox()
        out.append(fr.crop(bb) if bb else fr)
    return out


def darken_rgb(im: Image.Image, factor: float = 0.80) -> Image.Image:
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (int(round(r * factor)), int(round(g * factor)), int(round(b * factor)), a)
    return out


def soften_inner_shoulder(im: Image.Image, fill_rgb: tuple[int, int, int], x_max: int, y_min: int, y_max: int, lum_thr: float = 52.0, edge_dist: int = 10) -> Image.Image:
    """Replace dark ink outline along the inner-left sleeve cap with matching fabric color while keeping alpha opaque."""
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(max(0, y_min), min(h, y_max)):
        for x in range(0, min(w, x_max)):
            r, g, b, a = px[x, y]
            if a < 180 or (r + g + b) / 3.0 >= lum_thr:
                continue
            if any(px[max(0, x - dx), y][3] < 120 for dx in range(1, edge_dist)):
                px[x, y] = (fill_rgb[0], fill_rgb[1], fill_rgb[2], a)
    return out


def build_arm_stump(front_arm: Image.Image, cut_ratio: float = 0.34, bone_angle_deg: float = 34.0, cavity_rgb: tuple[int, int, int] = (32, 34, 14)) -> Image.Image:
    """Create PvZ1 torn sleeve stump + dark cavity + 4x double-knobby ivory bone sharing front_arm canvas/pivot."""
    w, h = front_arm.size
    S = 3
    sw, sh = w * S, h * S
    arm_hi = front_arm.resize((sw, sh), Image.Resampling.LANCZOS)
    cut_y_mid = h * cut_ratio
    px0 = front_arm.load()
    band_xs = [x for y in range(max(0, int(cut_y_mid - 4)), min(h, int(cut_y_mid + 5))) for x in range(w) if px0[x, y][3] > 120]
    lx, rx = float(min(band_xs)), float(max(band_xs))
    cx_arm = (lx + rx) * 0.5
    span = max(20.0, rx - lx)
    tear_pts = [((lx - 1.0) + (i / 8.0) * (span + 2.0), cut_y_mid + (span * 0.085) * (1.0 if i % 2 == 0 else -1.0) - span * 0.14 * (i / 8.0 - 0.5)) for i in range(9)]

    def tear_y(x: float) -> float:
        if x <= tear_pts[0][0]: return tear_pts[0][1]
        for i in range(len(tear_pts) - 1):
            x0, y0 = tear_pts[i]; x1, y1 = tear_pts[i + 1]
            if x0 <= x <= x1:
                return y0 + (y1 - y0) * ((x - x0) / max(1e-5, x1 - x0))
        return tear_pts[-1][1]

    sleeve_hi = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    apx, spx = arm_hi.load(), sleeve_hi.load()
    for y in range(min(sh, int((cut_y_mid + span * 0.35) * S))):
        for x in range(sw):
            if apx[x, y][3] > 0 and y <= tear_y(x / S) * S:
                spx[x, y] = apx[x, y]

    tl = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    ImageDraw.Draw(tl).line([(x * S, y * S) for (x, y) in tear_pts], fill=(28, 30, 14, 255), width=max(3, int(round(span * 0.048 * S))), joint="curve")
    tl_masked = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    tl_masked.paste(tl, (0, 0), arm_hi.getchannel("A"))

    cav = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    ImageDraw.Draw(cav).ellipse([(lx + 1.0) * S, (cut_y_mid - span * 0.14) * S, (rx - 1.0) * S, (cut_y_mid + span * 0.24) * S], fill=cavity_rgb + (255,))

    bsz = int(round(span * 1.9 * S))
    bone = Image.new("RGBA", (bsz, bsz), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bone)
    bcx, sw_b, lr, ow = bsz * 0.5, span * 0.21 * S, span * 0.195 * S, max(4, int(round(span * 0.048 * S)))
    yt, yb = bsz * 0.18, bsz * 0.58
    out_c, base_c, shade_c, hi_c = (32, 26, 20, 255), (232, 226, 206, 255), (182, 174, 148, 255), (252, 250, 242, 255)
    bd.rounded_rectangle([bcx - sw_b - ow, yt, bcx + sw_b + ow, yb + ow], radius=int(sw_b), fill=out_c)
    bd.ellipse([bcx - lr * 1.85 - ow, yb - lr - ow, bcx + lr * 0.15 + ow, yb + lr + ow], fill=out_c)
    bd.ellipse([bcx - lr * 0.15 - ow, yb - lr - ow, bcx + lr * 1.85 + ow, yb + lr + ow], fill=out_c)
    bd.rounded_rectangle([bcx - sw_b, yt + ow, bcx + sw_b, yb], radius=int(sw_b * 0.9), fill=base_c)
    bd.ellipse([bcx - lr * 1.85, yb - lr, bcx + lr * 0.15, yb + lr], fill=base_c)
    bd.ellipse([bcx - lr * 0.15, yb - lr, bcx + lr * 1.85, yb + lr], fill=base_c)
    bd.rectangle([bcx + sw_b * 0.25, yt + ow * 2, bcx + sw_b, yb - lr * 0.4], fill=shade_c)
    bd.ellipse([bcx - lr * 1.5, yb - lr * 0.6, bcx - lr * 0.3, yb + lr * 0.3], fill=hi_c)
    bd.ellipse([bcx + lr * 0.3, yb - lr * 0.6, bcx + lr * 1.4, yb + lr * 0.2], fill=hi_c)
    bd.rounded_rectangle([bcx - sw_b * 0.7, yt + ow * 2, bcx - sw_b * 0.15, yb - lr * 0.5], radius=ow, fill=hi_c)

    bone_rot = bone.rotate(bone_angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
    stump_hi = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    stump_hi.alpha_composite(cav, (0, 0))
    stump_hi.alpha_composite(bone_rot, (int(cx_arm * S - bone_rot.width * 0.44), int(cut_y_mid * S - bone_rot.height * 0.30)))
    stump_hi.alpha_composite(sleeve_hi, (0, 0))
    stump_hi.alpha_composite(tl_masked, (0, 0))
    return stump_hi.resize((w, h), Image.Resampling.LANCZOS)


def build_gripping_fists(
    base_rgb: tuple[int, int, int] = (140, 156, 130),
    shade_rgb: tuple[int, int, int] = (96, 110, 88),
    hi_rgb: tuple[int, int, int] = (176, 192, 162),
    nail_rgb: tuple[int, int, int] = (204, 208, 184),
    ink_rgb: tuple[int, int, int] = (22, 26, 18),
    size: int = 96,
) -> tuple[Image.Image, Image.Image]:
    """Return (fist_back, fist_front) oriented horizontally so a weapon shaft passes between them at y=size/2."""
    S = 4
    W = H = size * S
    cx, cy = W * 0.5, H * 0.5
    ink, base, shade, hi, nail = ink_rgb + (255,), base_rgb + (255,), shade_rgb + (255,), hi_rgb + (255,), nail_rgb + (255,)
    ow = 3.0 * S

    fb = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(fb)
    bd.ellipse([cx - 24 * S - ow, cy - 20 * S - ow, cx + 24 * S + ow, cy + 16 * S + ow], fill=ink)
    bd.ellipse([cx - 24 * S, cy - 20 * S, cx + 24 * S, cy + 16 * S], fill=shade)
    bd.ellipse([cx - 21 * S, cy - 18 * S, cx + 19 * S, cy + 9 * S], fill=base)
    bd.ellipse([cx - 14 * S, cy - 14 * S, cx + 10 * S, cy - 4 * S], fill=hi)
    bd.rounded_rectangle([cx - 20 * S - ow * 0.8, cy + 2 * S, cx + 20 * S + ow * 0.8, cy + 19 * S + ow * 0.8], radius=int(8 * S), fill=ink)
    bd.rounded_rectangle([cx - 20 * S, cy + 2 * S, cx + 20 * S, cy + 19 * S], radius=int(7 * S), fill=shade)

    ff = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(ff)
    for fx, fy, fw, fh, bright in [(-18.2, -10, 11.4, 27, 0.96), (-6.2, -11, 11.8, 29, 1.0), (5.8, -10, 11.6, 28, 0.97), (17.4, -8, 10.8, 24, 0.90)]:
        x0, x1 = cx + (fx - fw * 0.5) * S, cx + (fx + fw * 0.5) * S
        y0, y1 = cy + fy * S, cy + (fy + fh) * S
        rad = int(fw * 0.50 * S)
        fd.rounded_rectangle([x0 - ow * 0.8, y0 - ow * 0.8, x1 + ow * 0.8, y1 + ow * 0.8], radius=rad + int(ow * 0.5), fill=ink)
        fd.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=(base if bright >= 0.96 else shade))
        fd.rounded_rectangle([x0 + S, y0 + (fh * 0.58) * S, x1 - S, y1], radius=int(rad * 0.7), fill=shade)
        fd.ellipse([x0 + 2 * S, y0 + 2.5 * S, x1 - 2.5 * S, y0 + 10.5 * S], fill=hi)
        my = y0 + (fh * 0.48) * S
        fd.arc([x0 + 1.5 * S, my - 2 * S, x1 - 1.5 * S, my + 3.5 * S], start=195, end=345, fill=ink, width=max(2, int(1.3 * S)))
        fd.ellipse([x0 + 2.6 * S, y1 - 7.5 * S, x1 - 2.6 * S, y1 - 2.8 * S], fill=nail, outline=ink, width=max(1, int(0.85 * S)))

    th = Image.new("RGBA", (60 * S, 36 * S), (0, 0, 0, 0))
    thd = ImageDraw.Draw(th)
    thd.rounded_rectangle([6 * S, 6 * S, 44 * S, 24 * S], radius=int(9 * S), fill=ink)
    thd.rounded_rectangle([9 * S, 9 * S, 41 * S, 21 * S], radius=int(7 * S), fill=base)
    thd.ellipse([12 * S, 10.5 * S, 28 * S, 16.5 * S], fill=hi)
    thd.ellipse([31 * S, 11.5 * S, 38 * S, 18.5 * S], fill=nail, outline=ink, width=max(1, int(0.8 * S)))
    ff.alpha_composite(th.rotate(-18, resample=Image.Resampling.BICUBIC, expand=True), (int(cx - 29 * S), int(cy - 28 * S)))
    return fb.resize((size, size), Image.Resampling.LANCZOS), ff.resize((size, size), Image.Resampling.LANCZOS)


def split_boot_cuff(im: Image.Image, cx: float, cy: float, rx: float, ry: float) -> tuple[Image.Image, Image.Image]:
    """Fallback split for legacy separate boots along elliptical front cuff lip (2px overlap prevents seams)."""
    im = im.convert("RGBA")
    w, h = im.size
    back, front = Image.new("RGBA", (w, h), (0, 0, 0, 0)), Image.new("RGBA", (w, h), (0, 0, 0, 0))
    spx, bpx, fpx = im.load(), back.load(), front.load()
    for x in range(w):
        dx = (x - cx) / rx
        lip_y = (cy + ry * math.sqrt(1.0 - dx * dx)) if abs(dx) <= 1.0 else cy
        for y in range(h):
            p = spx[x, y]
            if p[3] == 0: continue
            if y <= lip_y + 2.0: bpx[x, y] = p
            if y >= lip_y - 0.5: fpx[x, y] = p
    return back, front


def measure_shaft_angle(im: Image.Image, x_start: int, x_end: int, step: int = 20) -> tuple[float, float, float]:
    """Linear-fit a weapon shaft centerline over [x_start, x_end]; returns (angle_deg, mid_x, mid_y)."""
    im = im.convert("RGBA")
    px = im.load()
    pts = []
    for x in range(max(0, x_start), min(im.width, x_end), step):
        ys = [y for y in range(im.height) if px[x, y][3] > 180]
        if ys:
            pts.append((float(x), sum(ys) / len(ys)))
    mx = sum(t[0] for t in pts) / len(pts)
    my = sum(t[1] for t in pts) / len(pts)
    denom = sum((t[0] - mx) ** 2 for t in pts)
    slope = sum((t[0] - mx) * (t[1] - my) for t in pts) / max(1e-6, denom)
    return math.degrees(math.atan(slope)), mx, my


def make_treadmill_bg(w: int, h: int, gy: int, scroll_x: float, step_px: float) -> Image.Image:
    cv = Image.new("RGBA", (w, h), (74, 133, 56, 255))
    dr = ImageDraw.Draw(cv)
    off = scroll_x % (step_px * 2.0)
    x = off - step_px * 2.0
    idx = 0
    while x < w + step_px:
        if idx % 2 == 0:
            dr.rectangle([int(round(x)), gy - 12, int(round(x + step_px)) - 1, h], fill=(64, 118, 48, 255))
        tx = int(round(x))
        dr.line([(tx, gy), (tx, gy + 14)], fill=(255, 250, 210, 235), width=2)
        idx += 1
        x += step_px
    dr.line([(0, gy), (w, gy)], fill=(255, 230, 112, 224), width=2)
    return cv
