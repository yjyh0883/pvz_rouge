#!/usr/bin/env python3
"""Bake classic PvZ1 Zombotany plant-zombie spritesheets from official repo assets.

Tracks true per-frame anatomical landmarks (eyes, red tie, brown shoulder peak, neck socket)
on assets/zombies/basic/sheet.png, performs diagonal collar-preserving head removal,
bridges stems cleanly inside the suit collar, and composites animated plant heads!

Pure Python + Pillow (no numpy).
"""
from __future__ import annotations

import json
import pathlib
from collections import deque
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[1]
BASIC_DIR = ROOT / "assets" / "zombies" / "basic"
PLANTS_DIR = ROOT / "assets" / "plants"
ZOMBIES_DIR = ROOT / "assets" / "zombies"
PARTS_DIR = ZOMBIES_DIR / "parts"
SCRATCH = ROOT / "tmp" / "zombotany"

SRC_CW, SRC_CH = 123, 187
OUT_CW, OUT_CH = 160, 187
BODY_DX = 32  # Left headroom so peashooter / gatling snouts never clip


def measure_landmarks(cell: Image.Image) -> dict[str, float]:
    """Detect zombie eyes, red tie top, and brown shoulder peak -> true neck socket."""
    w, h = cell.size
    px = cell.load()
    eyes = [
        (x, y)
        for y in range(25, 110)
        for x in range(15, w - 10)
        if px[x, y][3] > 200 and px[x, y][0] > 215 and px[x, y][1] > 215 and px[x, y][2] > 195 and abs(px[x, y][0] - px[x, y][1]) < 18
    ]
    ex = sum(t[0] for t in eyes) / len(eyes) if eyes else 56.0
    ey = sum(t[1] for t in eyes) / len(eyes) if eyes else 60.0

    ties = [
        (x, y)
        for y in range(60, 130)
        for x in range(w)
        if px[x, y][3] > 150 and px[x, y][0] > 120 and px[x, y][1] < 60 and px[x, y][2] < 60
    ]
    if ties:
        ty = float(min(t[1] for t in ties))
        top_t = [t[0] for t in ties if t[1] <= ty + 10]
        tx = sum(top_t) / len(top_t)
    else:
        tx, ty = ex + 4.0, ey + 24.0

    suits = [
        (x, y)
        for y in range(55, 125)
        for x in range(int(ex), w)
        if px[x, y][3] > 150 and px[x, y][0] > 62 and px[x, y][1] > 38 and px[x, y][2] < 58 and px[x, y][0] > px[x, y][1] + 14
    ]
    if suits:
        sy = float(min(t[1] for t in suits))
        top_s = [t[0] for t in suits if t[1] <= sy + 6]
        sx = sum(top_s) / len(top_s)
    else:
        sx, sy = tx + 14.0, ty - 8.0

    # Anatomical neck socket sits BETWEEN front chest tie and back shoulder peak
    nx = tx * 0.38 + sx * 0.62
    ny = sy + 2.0
    return {"ex": ex, "ey": ey, "tx": tx, "ty": ty, "sx": sx, "sy": sy, "nx": nx, "ny": ny}


def collar_line_y(x: float, lm: dict[str, float]) -> float:
    """Diagonal line from front red-tie collar up-right to the brown shoulder peak."""
    x0, y0 = lm["tx"] - 4.0, lm["ty"] - 1.0
    x1, y1 = lm["sx"] + 6.0, lm["sy"] - 2.0
    if abs(x1 - x0) < 1e-4:
        return min(y0, y1)
    t = max(0.0, min(1.0, (x - x0) / (x1 - x0)))
    return y0 + (y1 - y0) * t


def erase_zombie_head(cell: Image.Image, lm: dict[str, float]) -> Image.Image:
    """Erase the original zombie head cleanly above the diagonal brown jacket collar line,
    keeping the entire suit torso, back shoulder curve, red tie, white shirt, and raised hands intact."""
    out = cell.copy()
    w, h = out.size
    px = out.load()
    ex, ey, tx, ty, sx, sy = lm["ex"], lm["ey"], lm["tx"], lm["ty"], lm["sx"], lm["sy"]
    max_erase_y = int(max(ty, sy) + 12)
    for y in range(0, min(h, max_erase_y)):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            # Always protect far-left raised eating hands
            if x < tx - 20 and y > ey + 4:
                continue
            # Always protect brown suit jacket & red tie below diagonal collar
            is_tie = (r > 110 and g < 65 and b < 65)
            is_suit = (r > 56 and g > 34 and b < 62 and r > g + 12)
            is_white_shirt = (r > 175 and g > 168 and b > 148 and y >= ty - 2)
            cy = collar_line_y(float(x), lm)
            if y < cy - 1.0:
                if not (is_tie and y >= ty - 3):
                    px[x, y] = (0, 0, 0, 0)
            elif y <= ty + 8:
                # Directly inside the open collar zone (between tie & shoulder), strip remaining grey-green head/chin pixels
                is_head_skin = (abs(r - g) < 30 and g >= b and r < 192 and g > 92 and b > 72)
                is_mouth_or_eye = (x <= tx + 4 and y <= ty + 2 and (r > 195 and g > 190 and b > 170))
                if not is_tie and not is_suit and not is_white_shirt and (is_head_skin or is_mouth_or_eye or (x < sx - 4 and y < cy + 4)):
                    px[x, y] = (0, 0, 0, 0)
    # Remove any small disconnected hair/outline specks floating above the collar
    seen = bytearray(w * h)
    for y in range(0, min(h, int(ty) + 6)):
        for x in range(w):
            i = y * w + x
            if seen[i] or px[x, y][3] == 0:
                continue
            q = deque([(x, y)])
            seen[i] = 1
            pts = []
            while q:
                cx, cy2 = q.popleft()
                pts.append((cx, cy2))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx2, ny2 = cx + dx, cy2 + dy
                    if 0 <= nx2 < w and 0 <= ny2 < h:
                        ni = ny2 * w + nx2
                        if not seen[ni] and px[nx2, ny2][3] > 0:
                            seen[ni] = 1
                            q.append((nx2, ny2))
            if len(pts) < 260 and max(t[1] for t in pts) < ty + 2:
                for hx, hy in pts:
                    px[hx, hy] = (0, 0, 0, 0)
    return out


def load_head_seq(rel_dir: str, max_y: int, flip_x: bool, scale: float, rotate_deg: float = 0.0, max_count: int = 24) -> list[Image.Image]:
    d = PLANTS_DIR / rel_dir
    files = sorted(p for p in d.glob("frame_*.png"))[:max_count]
    out: list[Image.Image] = []
    for fp in files:
        im = Image.open(fp).convert("RGBA")
        if 0 < max_y < im.height:
            im = im.crop((0, 0, im.width, max_y))
        if flip_x:
            im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if abs(rotate_deg) > 0.01:
            im = im.rotate(rotate_deg, resample=Image.Resampling.BICUBIC, expand=True)
        nw = max(1, round(im.width * scale))
        nh = max(1, round(im.height * scale))
        out.append(im.resize((nw, nh), Image.Resampling.LANCZOS))
    return out


def draw_stem_bridge(cell: Image.Image, p_top: tuple[float, float], p_bot: tuple[float, float], width: float, fill: tuple[int, int, int, int], hi: tuple[int, int, int, int], outline: tuple[int, int, int, int]) -> None:
    """Draw a smooth anti-aliased plant stem/neck connecting head base deeply into the zombie collar."""
    S = 3
    ov = Image.new("RGBA", (cell.width * S, cell.height * S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ov)
    x0, y0 = p_top[0] * S, p_top[1] * S
    x1, y1 = p_bot[0] * S, p_bot[1] * S
    w_out = int(round((width + 3.2) * S))
    w_fill = int(round(width * S))
    w_hi = max(1, int(round(width * 0.35 * S)))
    dr.line([(x0, y0), (x1, y1)], fill=outline, width=w_out)
    dr.line([(x0, y0), (x1, y1)], fill=fill, width=w_fill)
    dr.line([(x0 - 1.2 * S, y0), (x1 - 1.2 * S, y1)], fill=hi, width=w_hi)
    # Dark collar cuff oval at the bottom where stem enters the shirt
    dr.ellipse([x1 - 10 * S, y1 - 3.5 * S, x1 + 10 * S, y1 + 4.5 * S], fill=(48, 30, 18, 220))
    cell.alpha_composite(ov.resize(cell.size, Image.Resampling.LANCZOS))


def bake_body_cache() -> dict[int, list[tuple[Image.Image, dict[str, float]]]]:
    sh = Image.open(BASIC_DIR / "sheet.png").convert("RGBA")
    counts = {0: 24, 1: 20, 2: 24, 3: 20}
    cache: dict[int, list[tuple[Image.Image, dict[str, float]]]] = {}
    for row_i, cnt in counts.items():
        frames = []
        for col in range(cnt):
            cell = sh.crop((col * SRC_CW, row_i * SRC_CH, (col + 1) * SRC_CW, (row_i + 1) * SRC_CH))
            lm = measure_landmarks(cell)
            hl = erase_zombie_head(cell, lm)
            frames.append((hl, lm))
        cache[row_i] = frames
    return cache


def composite_row(
    sheet: Image.Image,
    dst_row: int,
    body_frames: list[tuple[Image.Image, dict[str, float]]],
    head_seq: list[Image.Image],
    hdx: float,
    hdy: float,
    stem_cfg: dict | None = None,
) -> None:
    cnt = len(body_frames)
    hlen = len(head_seq)
    for col in range(cnt):
        hl, lm = body_frames[col]
        hd = head_seq[col * hlen // cnt]
        cell = Image.new("RGBA", (OUT_CW, OUT_CH), (0, 0, 0, 0))
        # Mount the opaque base of the head, not the center of its padded source canvas.
        # The collar follows the tie and shoulder even when the original eyes sway independently.
        mask = hd.getchannel("A").point(lambda a: 255 if a > 96 else 0)
        bb = mask.getbbox()
        if bb is None:
            raise ValueError(f"Empty plant head in row {dst_row}, frame {col}")
        bottom = bb[3]
        band = mask.crop((0, max(0, bottom - 6), hd.width, bottom)).getbbox()
        assert band is not None
        root_x = (band[0] + band[2]) * 0.5
        socket_x = BODY_DX + lm["nx"]
        socket_y = lm["ny"]
        top_pt = (socket_x + hdx, socket_y + hdy - 3.0)
        if stem_cfg is not None:
            bot_pt = (socket_x + float(stem_cfg["bdx"]), socket_y + float(stem_cfg["bdy"]))
            draw_stem_bridge(cell, top_pt, bot_pt, float(stem_cfg["w"]), stem_cfg["fill"], stem_cfg["hi"], stem_cfg["out"])

        cell.alpha_composite(hl, (BODY_DX, 0))
        px = round(socket_x + hdx - root_x)
        py = round(socket_y + hdy - bottom)
        cell.alpha_composite(hd, (px, py))
        sheet.alpha_composite(cell, (col * OUT_CW, dst_row * OUT_CH))


def save_head_part(im: Image.Image, fname: str) -> None:
    bb = im.getbbox()
    out = im.crop(bb) if bb else im
    out.save(PARTS_DIR / fname, "PNG")


def bake_zombie(
    zid: str,
    bodies: dict[int, list[tuple[Image.Image, dict[str, float]]]],
    head_seq: list[Image.Image],
    hdx: float,
    hdy: float,
    stem_cfg: dict | None = None,
    extra_rows: list[tuple[str, int, list[Image.Image]]] | None = None,
) -> Image.Image:
    out_dir = ZOMBIES_DIR / zid
    out_dir.mkdir(parents=True, exist_ok=True)
    base_specs = [
        ("walk",         0, 24, 12.0, True),
        ("eat",          1, 20, 12.0, True),
        ("walk_armless", 2, 24, 12.0, True),
        ("eat_armless",  3, 20, 12.0, True),
    ]
    n_rows = 4 + (len(extra_rows) if extra_rows else 0)
    sheet = Image.new("RGBA", (OUT_CW * 24, OUT_CH * n_rows), (0, 0, 0, 0))
    anims = []
    for name, r_i, cnt, fps, loop in base_specs:
        composite_row(sheet, r_i, bodies[r_i], head_seq, hdx, hdy, stem_cfg)
        anims.append({"name": name, "row": r_i, "count": cnt, "fps": fps, "loop": loop})
    if extra_rows:
        for idx, (name, src_r, seq) in enumerate(extra_rows):
            dst_r = 4 + idx
            composite_row(sheet, dst_r, bodies[src_r], seq, hdx, hdy, stem_cfg)
            anims.append({"name": name, "row": dst_r, "count": len(bodies[src_r]), "fps": 12.0, "loop": True})
    sheet.save(out_dir / "sheet.png", "PNG")
    meta = {
        "zombie_id": zid,
        "cell_w": OUT_CW,
        "cell_h": OUT_CH,
        "pos": [-22.6, -13.0],
        "scale": [0.78, 0.78],
        "animations": anims,
    }
    (out_dir / "sheet.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    save_head_part(head_seq[0], f"{zid}_head.png")
    print(f"[BAKED] {zid:20s} sheet={sheet.size} rows={n_rows}")
    return sheet


def main() -> int:
    SCRATCH.mkdir(parents=True, exist_ok=True)
    PARTS_DIR.mkdir(parents=True, exist_ok=True)
    bodies = bake_body_cache()

    pea_stem = {
        "bdx": -3.0, "bdy": 9.0, "w": 8.0,
        "fill": (118, 198, 44, 255), "hi": (176, 236, 78, 255), "out": (32, 54, 14, 255),
    }
    gat_stem = {
        "bdx": -3.0, "bdy": 9.0, "w": 8.5,
        "fill": (96, 174, 38, 255), "hi": (152, 218, 68, 255), "out": (28, 46, 14, 255),
    }
    nut_neck = {
        "bdx": -3.0, "bdy": 8.0, "w": 16.0,
        "fill": (128, 140, 114, 255), "hi": (158, 170, 144, 255), "out": (36, 36, 28, 255),
    }
    jal_neck = {
        "bdx": -3.0, "bdy": 8.0, "w": 12.0,
        "fill": (168, 24, 18, 255), "hi": (224, 62, 42, 255), "out": (42, 16, 10, 255),
    }

    pea_seq = load_head_seq("peashooter", max_y=46, flip_x=True, scale=0.98)
    gat_seq = load_head_seq("gatling_pea", max_y=52, flip_x=True, scale=0.92)
    nut_0 = load_head_seq("wallnut/idle", max_y=73, flip_x=True, scale=0.88)
    nut_1 = load_head_seq("wallnut/cracked1", max_y=73, flip_x=True, scale=0.88)
    nut_2 = load_head_seq("wallnut/cracked2", max_y=73, flip_x=True, scale=0.88)
    # Flip Jalapeno horizontally & tilt gently so its rounded chili body sits snugly upright over the collar!
    jal_seq = load_head_seq("jalapeno", max_y=84, flip_x=True, scale=0.68, rotate_deg=-4.0)

    s_pea = bake_zombie("peashooter_zombie", bodies, pea_seq, hdx=-6.0, hdy=7.0,  stem_cfg=pea_stem)
    s_gat = bake_zombie("gatling_zombie",    bodies, gat_seq, hdx=-4.0, hdy=7.0, stem_cfg=gat_stem)
    s_nut = bake_zombie(
        "wallnut_zombie", bodies, nut_0, hdx=-2.0, hdy=9.0, stem_cfg=nut_neck,
        extra_rows=[
            ("walk_dmg1", 0, nut_1), ("walk_dmg2", 0, nut_2),
            ("eat_dmg1",  1, nut_1), ("eat_dmg2",  1, nut_2),
        ],
    )
    save_head_part(nut_1[0], "wallnut_zombie_dmg1.png")
    save_head_part(nut_2[0], "wallnut_zombie_dmg2.png")
    save_head_part(nut_2[0], "wallnut_zombie_broken.png")
    s_jal = bake_zombie("jalapeno_zombie", bodies, jal_seq, hdx=-2.0, hdy=9.0, stem_cfg=jal_neck)

    # Full contact preview
    prev = Image.new("RGBA", (OUT_CW * 4, OUT_CH * 4), (74, 132, 56, 255))
    dr = ImageDraw.Draw(prev)
    panels = [
        (0, "peashooter_zombie", s_pea, [(0, 0, "walk"), (1, 10, "eat"), (2, 0, "armless"), (0, 12, "walk_f12")]),
        (1, "gatling_zombie",    s_gat, [(0, 0, "walk"), (1, 10, "eat"), (2, 0, "armless"), (0, 12, "walk_f12")]),
        (2, "wallnut_zombie",    s_nut, [(0, 0, "walk"), (4, 0, "dmg1"), (5, 0, "dmg2"), (2, 0, "armless")]),
        (3, "jalapeno_zombie",   s_jal, [(0, 0, "walk"), (1, 10, "eat"), (2, 0, "armless"), (0, 12, "walk_f12")]),
    ]
    for c, nm, sh, specs in panels:
        for r, (sr, sc, lbl) in enumerate(specs):
            cell = sh.crop((sc * OUT_CW, sr * OUT_CH, (sc + 1) * OUT_CW, (sr + 1) * OUT_CH))
            x0, y0 = c * OUT_CW, r * OUT_CH
            prev.alpha_composite(cell, (x0, y0))
            dr.rectangle([x0, y0, x0 + OUT_CW - 1, y0 + OUT_CH - 1], outline=(40, 68, 34, 255))
            dr.text((x0 + 4, y0 + 2), f"{nm} {lbl}", fill=(255, 250, 200, 255))
    prev.convert("RGB").save(SCRATCH / "zombotany_preview.png", "PNG")

    # 2x zoomed neck-seam close-up across all 4 zombies (walk f0 & walk f12)
    zcw, zch = 110 * 2, 100 * 2
    zoom = Image.new("RGBA", (zcw * 4, zch * 2), (74, 132, 56, 255))
    zdr = ImageDraw.Draw(zoom)
    for c, (nm, sh) in enumerate([("pea", s_pea), ("gat", s_gat), ("nut", s_nut), ("jal", s_jal)]):
        for r, col_i in enumerate([0, 12]):
            cell = sh.crop((col_i * OUT_CW + 32, 10, col_i * OUT_CW + 142, 110))
            zoom.alpha_composite(cell.resize((zcw, zch), Image.Resampling.NEAREST), (c * zcw, r * zch))
            zdr.text((c * zcw + 6, r * zch + 4), f"{nm} f{col_i}", fill=(255, 250, 200))
    zoom.convert("RGB").save(SCRATCH / "_debug_zbot_seams.png", "PNG")
    print("[PREVIEW]", SCRATCH / "zombotany_preview.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
