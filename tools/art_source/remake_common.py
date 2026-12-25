#!/usr/bin/env python3
"""Shared helpers for Method 4C zombie remake prepare_parts.py and bake.py scripts."""
from __future__ import annotations

import importlib.util
import json
import math
import shutil
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[2]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
BAKE_12F_PATH = ROOT / "tools" / "bake_12f_walk_sheets.py"
RIG_TOOLS_PATH = ROOT / ".agents" / "skills" / "pvz-zombie-animation" / "scripts" / "zombie_rig_tools.py"

L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC


def load_mod(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def get_pipeline_mods():
    return (
        load_mod("pvz_ingest_rm", INGEST_PATH),
        load_mod("pvz_bake12_rm", BAKE_12F_PATH),
        load_mod("pvz_rig_rm", RIG_TOOLS_PATH),
    )


def alpha_bbox(im: Image.Image, thr: int = 32):
    return im.getchannel("A").point(lambda x: 255 if x >= thr else 0).getbbox()


def darken(im: Image.Image, factor: float) -> Image.Image:
    a = im.getchannel("A")
    rgb = ImageEnhance.Brightness(im.convert("RGB")).enhance(factor).convert("RGBA")
    rgb.putalpha(a)
    return rgb


def make_far_depth(im: Image.Image, brightness: float = 0.80, contrast: float = 0.90) -> Image.Image:
    """Darken background-side limb ~18-20% and dampen harsh specular highlights."""
    a = im.getchannel("A")
    rgb = ImageEnhance.Contrast(im.convert("RGB")).enhance(contrast)
    rgb = ImageEnhance.Brightness(rgb).enhance(brightness).convert("RGBA")
    rgb.putalpha(a)
    return rgb


def char_scorch(im: Image.Image, darkness: float = 0.44, tint: tuple[int, int, int] = (46, 38, 32)) -> Image.Image:
    """Create a soot-darkened charred prop variant preserving outline & alpha."""
    out = im.convert("RGBA").copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = (r * 0.299 + g * 0.587 + b * 0.114) / 255.0
            # Keep ink lines dark, char bright areas with soot gradient toward top
            top_bias = max(0.0, 1.0 - y / max(1.0, h * 0.72)) * 0.35
            nr = int(max(12, min(255, (r * darkness + tint[0] * (1.0 - darkness)) * (1.0 - top_bias))))
            ng = int(max(10, min(255, (g * darkness + tint[1] * (1.0 - darkness)) * (1.0 - top_bias))))
            nb = int(max(10, min(255, (b * darkness + tint[2] * (1.0 - darkness)) * (1.0 - top_bias))))
            if lum < 0.16:
                nr, ng, nb = r, g, b
            px[x, y] = (nr, ng, nb, a)
    return out


def add_cracks(
    im: Image.Image,
    stage: int,
    crack_color: tuple[int, int, int] = (24, 20, 18),
    highlight_color: tuple[int, int, int] | None = (225, 244, 255),
    chip_top: bool = False,
) -> Image.Image:
    """Draw PvZ-style cartoon fracture cracks (stage 1 = light cracks, stage 2 = heavy shatter + edge chips)."""
    out = im.convert("RGBA").copy()
    w, h = out.size
    a_mask = out.getchannel("A")
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay)
    lw = max(2, int(round(min(w, h) * 0.018)))
    # Primary crack lines in relative coords
    lines1 = [
        [(0.32, 0.20), (0.42, 0.36), (0.36, 0.50), (0.48, 0.64)],
        [(0.42, 0.36), (0.56, 0.42), (0.64, 0.34)],
    ]
    lines2 = lines1 + [
        [(0.66, 0.18), (0.58, 0.35), (0.72, 0.52), (0.60, 0.72)],
        [(0.36, 0.50), (0.20, 0.58), (0.26, 0.74)],
        [(0.58, 0.35), (0.46, 0.28), (0.28, 0.32)],
        [(0.48, 0.64), (0.42, 0.80)],
    ]
    use_lines = lines1 if stage == 1 else lines2
    for seg in use_lines:
        pts = [(x * w, y * h) for x, y in seg]
        if highlight_color is not None:
            hpts = [(x + lw * 0.6, y + lw * 0.5) for x, y in pts]
            dr.line(hpts, fill=highlight_color + (190,), width=max(1, lw - 1), joint="curve")
        dr.line(pts, fill=crack_color + (255,), width=lw, joint="curve")
    if stage >= 2:
        # Darken slightly for heavy wear
        rgb = ImageEnhance.Brightness(out.convert("RGB")).enhance(0.86).convert("RGBA")
        rgb.putalpha(a_mask)
        out = rgb
    # Mask overlay strictly inside original opaque pixels
    masked_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    masked_ov.paste(overlay, (0, 0), a_mask)
    out.alpha_composite(masked_ov)
    if stage >= 2 and chip_top:
        cd = ImageDraw.Draw(out)
        # Small cartoon notch bite out of top-left edge
        cd.polygon(
            [(w * 0.16, h * 0.08), (w * 0.30, h * 0.12), (w * 0.24, h * 0.26), (w * 0.12, h * 0.20)],
            fill=(0, 0, 0, 0),
        )
        # Redraw crisp ink border around chip edge
        cd.line(
            [(w * 0.16, h * 0.08), (w * 0.24, h * 0.26), (w * 0.30, h * 0.12)],
            fill=crack_color + (255,),
            width=max(2, lw),
        )
    return out


def make_broken_debris(im: Image.Image) -> Image.Image:
    """Split an armored prop into a jagged broken shard silhouette for armor-pop debris."""
    out = im.convert("RGBA").copy()
    w, h = out.size
    mask = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(mask)
    dr.polygon(
        [
            (w * 0.06, h * 0.22),
            (w * 0.56, h * 0.14),
            (w * 0.68, h * 0.34),
            (w * 0.48, h * 0.48),
            (w * 0.72, h * 0.64),
            (w * 0.52, h * 0.88),
            (w * 0.10, h * 0.82),
        ],
        fill=255,
    )
    a = ImageChops.multiply(out.getchannel("A"), mask)
    out.putalpha(a)
    bb = alpha_bbox(out)
    if bb:
        pad = 4
        out = out.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(w, bb[2] + pad), min(h, bb[3] + pad)))
    return add_cracks(out, 2, chip_top=False)


def punch_white_holes_in_region(
    im: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    thr: int = 230,
    sat_max: int = 22,
    min_px: int = 12,
    max_px: int = 20000,
) -> int:
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    cleared = 0
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            i = y * w + x
            if seen[i]:
                continue
            r, g, b, a = px[x, y]
            if a == 0 or not (r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat_max):
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            pts = []
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not seen[ni]:
                            nr, ng, nb, na = px[nx, ny]
                            if na > 0 and nr >= thr and ng >= thr and nb >= thr and (max(nr, ng, nb) - min(nr, ng, nb)) <= sat_max:
                                seen[ni] = 1
                                q.append((nx, ny))
            if min_px <= len(pts) <= max_px:
                for hx, hy in pts:
                    px[hx, hy] = (0, 0, 0, 0)
                cleared += len(pts)
    return cleared


def keep_near_components(im: Image.Image, min_px: int = 20) -> Image.Image:
    w, h = im.size
    ap = im.getchannel("A").load()
    px = im.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    seen = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i] or ap[x, y] <= 18:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            pts = []
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and ap[nx, ny] > 18:
                        seen[ny * w + nx] = 1
                        q.append((nx, ny))
            if len(pts) >= min_px:
                for cx, cy in pts:
                    op[cx, cy] = px[cx, cy]
    return out


def sys_font(size: int):
    for fp in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf"):
        if Path(fp).exists():
            return ImageFont.truetype(fp, size)
    return ImageFont.load_default(size=size)


def render_components_overview(title: str, parts: dict[str, Image.Image], out_path: Path) -> None:
    keys = list(parts.keys())
    tw, th = 220, 250
    cols = min(6, max(4, math.ceil(len(keys) / 2)))
    rows = (len(keys) + cols - 1) // cols
    ov = Image.new("RGBA", (tw * cols, th * rows + 46), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((14, 10), title, font=sys_font(20), fill=(235, 248, 240))
    for i, k in enumerate(keys):
        c_idx, r_idx = i % cols, i // cols
        x0, y0 = c_idx * tw + 8, 46 + r_idx * th + 6
        cw_t, ch_t = tw - 16, th - 36
        bg = Image.new("RGBA", (cw_t, ch_t), (68, 108, 62, 255))
        bd = ImageDraw.Draw(bg)
        for yy in range(0, ch_t, 16):
            for xx in range(0, cw_t, 16):
                if (xx // 16 + yy // 16) % 2 == 0:
                    bd.rectangle((xx, yy, min(cw_t - 1, xx + 15), min(ch_t - 1, yy + 15)), fill=(82, 124, 74, 255))
        sub = parts[k].copy()
        sub.thumbnail((cw_t - 12, ch_t - 12), L)
        bg.alpha_composite(sub, ((cw_t - sub.width) // 2, (ch_t - sub.height) // 2))
        ov.alpha_composite(bg, (x0, y0))
        dr.text((x0 + 2, y0 + ch_t + 4), k, font=sys_font(12), fill=(224, 246, 232))
    ov.convert("RGB").save(out_path, "PNG")


def jaw_frame(base: Image.Image, delta: float, freeze_y: int = 160, center_x: float = 84.0, jaw_start_y: float = 163.0, span_y: float = 68.0) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - center_x) / max(32.0, w * 0.42)) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - jaw_start_y) / max(20.0, span_y)))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8)
            yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    fy = max(0, min(h - 1, freeze_y))
    if fy > 0:
        # Guarantee pixel-exact upper head / eyes freeze
        out.paste(base.crop((0, 0, w, fy)), (0, 0))
    return out


def paint_part(c: Image.Image, sprites: dict, spec: dict, S: int, name: str, anchor: tuple[float, float], angle_deg: float = 0.0, scale_xy: tuple[float, float] = (1.0, 1.0), alpha: float = 1.0) -> None:
    src = sprites[name]
    sx, sy = scale_xy
    if abs(sx - 1.0) > 1e-3 or abs(sy - 1.0) > 1e-3:
        src = src.resize((max(1, int(round(src.width * sx))), max(1, int(round(src.height * sy)))), L)
    if alpha < 0.999:
        src = src.copy()
        a = src.getchannel("A").point(lambda v: int(v * alpha))
        src.putalpha(a)
    px, py = spec[name][1]
    ax, ay = anchor
    a_rad = math.radians(angle_deg)
    co, si = math.cos(a_rad), math.sin(a_rad)
    x = src.width * px
    y = src.height * py
    c.alpha_composite(
        src.transform(
            c.size,
            Image.Transform.AFFINE,
            (co, -si, x - (co * ax - si * ay) * S, si, co, y - (si * ax + co * ay) * S),
            B,
        )
    )


def point_world(spec: dict, name: str, anchor: tuple[float, float], angle_deg: float, uv: tuple[float, float]) -> tuple[float, float]:
    w, h = spec[name][0]
    px, py = spec[name][1]
    x = (uv[0] - px) * w
    y = (uv[1] - py) * h
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
    return anchor[0] + co * x + si * y, anchor[1] - si * x + co * y


def footlock(c: Image.Image, sprites: dict, spec: dict, S: int, name: str, hip: tuple[float, float], foot: tuple[float, float], sole_u: float = 0.44) -> None:
    im = sprites[name]
    w, h = im.size
    x0 = w * spec[name][1][0]
    y0 = h * spec[name][1][1]
    x1 = w * sole_u
    y1 = h - round(2.5 * S)
    hx, hy = hip
    fx, fy = foot
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0
    ty = hy * S - dy * y0
    c.alpha_composite(
        im.transform(
            c.size,
            Image.Transform.AFFINE,
            (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy),
            B,
        )
    )


def step_pos(u: float, phase: float, cx: float, base_y: float, speed: float, scale_x: float = 0.78, lift: float = 6.5, fps: float = 12.0, nframes: float = 16.0) -> tuple[float, float]:
    q = (u + phase) % 1.0
    dx = speed * (nframes / fps) / scale_x / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, base_y
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), base_y - lift * (math.sin(math.pi * t) ** 1.15)


def padded_icon(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


def make_contact_and_seams(row_frames: list[tuple[str, list[Image.Image]]], W: int, H: int, BASE: int, out_dir: Path, seam_picks: list[tuple[str, int]]) -> None:
    cols = 8
    prev = Image.new("RGB", (cols * W, len(row_frames) * (H + 18)), (74, 132, 56))
    dr = ImageDraw.Draw(prev)
    for ri, (lbl, frs) in enumerate(row_frames):
        y0 = ri * (H + 18)
        for ci in range(cols):
            fi = min(len(frs) - 1, int(ci * len(frs) / cols))
            x0 = ci * W
            prev.paste(frs[fi], (x0, y0 + 18), frs[fi])
            dr.rectangle([x0, y0, x0 + W - 1, y0 + H + 17], outline=(52, 98, 38))
            dr.text((x0 + 4, y0 + 3), f"{lbl}[{fi}]", fill=(255, 250, 210))
        dr.line([(0, y0 + 18 + BASE), (cols * W, y0 + 18 + BASE)], fill=(255, 225, 110))
    prev.save(out_dir / "preview_contact.png", "PNG")

    by_name = {lbl: frs for lbl, frs in row_frames}
    valid_picks = [(lbl, idx) for lbl, idx in seam_picks if lbl in by_name and idx < len(by_name[lbl])]
    if not valid_picks:
        return
    sc_w, sc_h = W * 2, H * 2
    pcols = min(4, len(valid_picks))
    prows = (len(valid_picks) + pcols - 1) // pcols
    seam = Image.new("RGB", (pcols * sc_w, prows * (sc_h + 24)), (70, 126, 54))
    sd = ImageDraw.Draw(seam)
    for i, (lbl, idx) in enumerate(valid_picks):
        c, r = i % pcols, i // pcols
        x0, y0 = c * sc_w, r * (sc_h + 24)
        big = by_name[lbl][idx].resize((sc_w, sc_h), Image.Resampling.NEAREST)
        seam.paste(big, (x0, y0 + 24), big)
        sd.rectangle([x0, y0, x0 + sc_w - 1, y0 + sc_h + 23], outline=(48, 86, 36))
        sd.line([(x0, y0 + 24 + BASE * 2), (x0 + sc_w - 1, y0 + 24 + BASE * 2)], fill=(255, 225, 110))
        sd.text((x0 + 6, y0 + 4), f"{lbl}[{idx}] 2x", fill=(255, 252, 216))
    seam.save(out_dir / "preview_seams.png", "PNG")


def deploy_zombie(preview_dir: Path, zid: str, drop_parts: list[str], write_walk_eat_f0: bool = True) -> None:
    dst = ROOT / "assets" / "zombies" / zid
    dst.mkdir(parents=True, exist_ok=True)
    for fn in ("sheet.png", "sheet.json", "action_sheet.png"):
        src = preview_dir / fn
        if src.exists():
            shutil.copy2(src, dst / fn)
    parts_dst = ROOT / "assets" / "zombies" / "parts"
    parts_dst.mkdir(parents=True, exist_ok=True)
    for pf in drop_parts:
        shutil.copy2(preview_dir / pf, parts_dst / pf)
    if write_walk_eat_f0:
        meta = json.loads((preview_dir / "sheet.json").read_text(encoding="utf-8"))
        sh = Image.open(preview_dir / "sheet.png").convert("RGBA")
        cw, ch = int(meta["cell_w"]), int(meta["cell_h"])
        for anim in meta["animations"]:
            if anim["name"] in ("walk", "eat"):
                row = int(anim["row"])
                f0 = sh.crop((0, row * ch, cw, (row + 1) * ch))
                odir = dst / anim["name"]
                odir.mkdir(parents=True, exist_ok=True)
                f0.save(odir / "frame_00.png", optimize=True)
