#!/usr/bin/env python3
"""Fetch and extract open-source PvZ community sprites and CC-BY item icons."""

import os
import re
import shutil
import subprocess
import urllib.request
from PIL import Image, ImageSequence

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP_DIR = r"C:\Users\乖奇熊\.gemini\antigravity\brain\5eb2b1ad-0b3c-4ba6-a030-ae46e0642d78\scratch\asset_tmp"

PYPVZ_URL = "https://github.com/wszqkzqk/pypvz.git"
NEWPVZJS_URL = "https://github.com/i-Eureka/NewPvzJs-v1.6.git"
GAME_ICONS_RAW = "https://raw.githubusercontent.com/game-icons/icons/master/"

SVG_SPECS = [
    ("lorc/shuriken.svg", "assets/items/star_compass.svg", "#231a3a", "#ffd24c", "#ffe66d"),
    ("lorc/lantern-flame.svg", "assets/items/blaze_brazier.svg", "#3b160d", "#ff7830", "#ffbe44"),
    ("delapouite/spiked-wall.svg", "assets/items/bastion_plate.svg", "#2b2416", "#d8a84a", "#f2d680"),
    ("lorc/mushroom-cloud.svg", "assets/items/spore_censer.svg", "#281438", "#c56cff", "#e5a6ff"),
    ("lorc/mine-explosion.svg", "assets/items/blast_detonator.svg", "#3a1212", "#ff5840", "#ff9f43"),
    ("lorc/snowflake-1.svg", "assets/items/cryo_crystal.svg", "#0e2a3b", "#5ce1ff", "#b3f4ff"),
    ("lorc/crystal-shine.svg", "assets/items/relic_star_emblem.svg", "#33200a", "#ffd94d", "#fff2a6"),
    ("lorc/sunbeams.svg", "assets/items/relic_sun_vault.svg", "#382406", "#ffbe2e", "#fff07c"),
]


def run_cmd(cmd, cwd=None):
    subprocess.run(cmd, cwd=cwd, check=True)


def sparse_clone(url, dest, sparse_paths):
    if os.path.exists(dest):
        shutil.rmtree(dest)
    run_cmd(["git", "clone", "--depth", "1", "--filter=blob:none", "--sparse", url, dest])
    run_cmd(["git", "sparse-checkout", "set", "--no-cone"] + sparse_paths, cwd=dest)


def _frame_sort_key(filename):
    m = re.search(r"(\d+)(?=\.png$)", filename, re.IGNORECASE)
    return (int(m.group(1)) if m else 0, filename)


def clear_pngs(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for fn in os.listdir(out_dir):
        if fn.lower().endswith(".png"):
            os.remove(os.path.join(out_dir, fn))


def copy_png_sequence(src_dir, out_rel):
    out_dir = os.path.join(ROOT, out_rel.replace("/", os.sep))
    clear_pngs(out_dir)
    files = [f for f in os.listdir(src_dir) if f.lower().endswith(".png")]
    files.sort(key=_frame_sort_key)
    for idx, fn in enumerate(files):
        dst = os.path.join(out_dir, f"frame_{idx:02d}.png")
        with Image.open(os.path.join(src_dir, fn)) as im:
            im.convert("RGBA").save(dst, "PNG")
    print(f"Copied {len(files)} frames -> {out_rel}")
    return len(files)


def copy_single_file(src_path, out_rel):
    dst_path = os.path.join(ROOT, out_rel.replace("/", os.sep))
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    with Image.open(src_path) as im:
        im.convert("RGBA").save(dst_path, "PNG")
    print(f"Copied file -> {out_rel}")


def extract_gifs(gif_paths, out_rel):
    out_dir = os.path.join(ROOT, out_rel.replace("/", os.sep))
    clear_pngs(out_dir)
    frame_idx = 0
    for src_path in gif_paths:
        with Image.open(src_path) as im:
            canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
            for frame in ImageSequence.Iterator(im):
                disposal = getattr(frame, "disposal_method", 2)
                prev_canvas = canvas.copy() if disposal == 3 else None
                rgba = frame.convert("RGBA")
                canvas = Image.alpha_composite(canvas, rgba)
                out_path = os.path.join(out_dir, f"frame_{frame_idx:02d}.png")
                canvas.save(out_path, "PNG")
                frame_idx += 1
                if disposal == 2:
                    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
                elif disposal == 3 and prev_canvas is not None:
                    canvas = prev_canvas
    print(f"Extracted {frame_idx} GIF frames -> {out_rel}")
    return frame_idx


def fetch_and_style_svgs():
    for src_rel, dst_rel, bg_col, border_col, fg_col in SVG_SPECS:
        url = GAME_ICONS_RAW + src_rel
        req = urllib.request.Request(url, headers={"User-Agent": "pvz-rouge-asset-fetch"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            svg_text = resp.read().decode("utf-8")
        badge = f'<rect x="14" y="14" width="484" height="484" rx="76" fill="{bg_col}" stroke="{border_col}" stroke-width="20"/>'
        # Replace black square background path with themed rounded badge, then tint foreground paths
        svg_text = re.sub(r'<path[^>]*d="M0 0h512v512H0z"[^>]*/>', badge, svg_text, count=1)
        svg_text = re.sub(r'fill="#fff"', f'fill="{fg_col}"', svg_text, flags=re.IGNORECASE)
        svg_text = re.sub(r'fill="#ffffff"', f'fill="{fg_col}"', svg_text, flags=re.IGNORECASE)
        dst_path = os.path.join(ROOT, dst_rel.replace("/", os.sep))
        os.makedirs(os.path.dirname(dst_path), exist_ok=True)
        with open(dst_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(svg_text)
        print(f"Styled SVG -> {dst_rel}")


def main():
    os.makedirs(TMP_DIR, exist_ok=True)
    try:
        pypvz_dir = os.path.join(TMP_DIR, "pypvz")
        sparse_clone(
            PYPVZ_URL,
            pypvz_dir,
            [
                "resources/graphics/Cards",
                "resources/graphics/Plants/PotatoMine",
                "resources/graphics/Plants/FumeShroom",
                "resources/graphics/Plants/TallNut",
                "resources/graphics/Plants/StarFruit",
                "resources/graphics/Plants/Chomper",
                "resources/graphics/Plants/TorchWood",
                "resources/graphics/Bullets/Fume",
                "resources/graphics/Bullets/StarBullet",
                "resources/graphics/Bullets/Fireball",
                "resources/graphics/Zombies/Zomboni",
            ],
        )
        gfx = os.path.join(pypvz_dir, "resources", "graphics")
        cards_map = {
            "card_potatomine.png": "assets/cards/card_potato_mine.png",
            "card_fumeshroom.png": "assets/cards/card_fume_shroom.png",
            "card_tallnut.png": "assets/cards/card_tall_nut.png",
            "card_starfruit.png": "assets/cards/card_starfruit.png",
            "card_chomper.png": "assets/cards/card_chomper.png",
            "card_torchwood.png": "assets/cards/card_torchwood.png",
        }
        for src_fn, dst_rel in cards_map.items():
            copy_single_file(os.path.join(gfx, "Cards", src_fn), dst_rel)

        seq_jobs = [
            ("Plants/PotatoMine/PotatoMine", "assets/plants/potato_mine"),
            ("Plants/PotatoMine/PotatoMineInit", "assets/plants/potato_mine/init"),
            ("Plants/PotatoMine/PotatoMineExplode", "assets/effects/potato_mine_explode"),
            ("Plants/FumeShroom/FumeShroom", "assets/plants/fume_shroom"),
            ("Plants/FumeShroom/FumeShroomAttack", "assets/plants/fume_shroom/attack"),
            ("Bullets/Fume", "assets/effects/fume"),
            ("Plants/TallNut/TallNut", "assets/plants/tall_nut/idle"),
            ("Plants/TallNut/TallNut_cracked1", "assets/plants/tall_nut/cracked1"),
            ("Plants/TallNut/TallNut_cracked2", "assets/plants/tall_nut/cracked2"),
            ("Plants/StarFruit", "assets/plants/starfruit"),
            ("Plants/Chomper/Chomper", "assets/plants/chomper"),
            ("Plants/Chomper/ChomperAttack", "assets/plants/chomper/attack"),
            ("Plants/Chomper/ChomperDigest", "assets/plants/chomper/digest"),
            ("Plants/TorchWood", "assets/plants/torchwood"),
            ("Bullets/Fireball", "assets/effects/fireball_anim"),
            ("Zombies/Zomboni/Zomboni", "assets/zombies/zomboni/walk"),
            ("Zombies/Zomboni/Zomboni", "assets/zombies/zomboni/eat"),
            ("Zombies/Zomboni/ZomboniDamaged1", "assets/zombies/zomboni/damaged1"),
            ("Zombies/Zomboni/ZomboniDamaged2", "assets/zombies/zomboni/damaged2"),
            ("Zombies/Zomboni/ZomboniDie", "assets/zombies/zomboni/die"),
            ("Zombies/Zomboni/ZomboniBoomDie", "assets/zombies/zomboni/boom_die"),
        ]
        for src_rel, dst_rel in seq_jobs:
            copy_png_sequence(os.path.join(gfx, src_rel.replace("/", os.sep)), dst_rel)

        copy_single_file(os.path.join(gfx, "Bullets", "StarBullet", "StarBullet_0.png"), "assets/effects/star.png")
        copy_single_file(os.path.join(gfx, "Bullets", "Fireball", "Fireball_0.png"), "assets/effects/fireball.png")

        newpvz_dir = os.path.join(TMP_DIR, "newpvzjs")
        sparse_clone(
            NEWPVZJS_URL,
            newpvz_dir,
            [
                "images/Zombies/DancingZombie",
                "images/Zombies/BackupDancer",
                "images/Zombies/Imp",
            ],
        )
        z_root = os.path.join(newpvz_dir, "images", "Zombies")
        gif_jobs = [
            ([os.path.join(z_root, "DancingZombie", "DancingZombie.gif")], "assets/zombies/dancing/walk"),
            ([os.path.join(z_root, "DancingZombie", "Attack.gif")], "assets/zombies/dancing/eat"),
            ([os.path.join(z_root, "DancingZombie", "Summon1.gif"), os.path.join(z_root, "DancingZombie", "Summon2.gif")], "assets/zombies/dancing/summon"),
            ([os.path.join(z_root, "DancingZombie", "LostHead.gif")], "assets/zombies/dancing/lost_head_walk"),
            ([os.path.join(z_root, "DancingZombie", "LostHeadAttack.gif")], "assets/zombies/dancing/lost_head_eat"),
            ([os.path.join(z_root, "DancingZombie", "Die.gif")], "assets/zombies/dancing/die"),
            ([os.path.join(z_root, "DancingZombie", "Head.gif")], "assets/zombies/dancing/head_drop"),
            ([os.path.join(z_root, "DancingZombie", "BoomDie.gif")], "assets/zombies/dancing/boom_die"),
            ([os.path.join(z_root, "BackupDancer", "BackupDancer.gif")], "assets/zombies/backup_dancer/walk"),
            ([os.path.join(z_root, "BackupDancer", "Attack.gif")], "assets/zombies/backup_dancer/eat"),
            ([os.path.join(z_root, "BackupDancer", "LostHead.gif")], "assets/zombies/backup_dancer/lost_head_walk"),
            ([os.path.join(z_root, "BackupDancer", "LostHeadAttack.gif")], "assets/zombies/backup_dancer/lost_head_eat"),
            ([os.path.join(z_root, "BackupDancer", "Die.gif")], "assets/zombies/backup_dancer/die"),
            ([os.path.join(z_root, "BackupDancer", "Head.gif")], "assets/zombies/backup_dancer/head_drop"),
            ([os.path.join(z_root, "BackupDancer", "BoomDie.gif")], "assets/zombies/backup_dancer/boom_die"),
            ([os.path.join(z_root, "Imp", "Zombie.gif")], "assets/zombies/imp/walk"),
            ([os.path.join(z_root, "Imp", "ZombieAttack.gif")], "assets/zombies/imp/eat"),
            ([os.path.join(z_root, "Imp", "ZombieLostHead.gif")], "assets/zombies/imp/lost_head_walk"),
            ([os.path.join(z_root, "Imp", "ZombieLostHeadAttack.gif")], "assets/zombies/imp/lost_head_eat"),
            ([os.path.join(z_root, "Imp", "ZombieDie.gif")], "assets/zombies/imp/die"),
            ([os.path.join(z_root, "Imp", "ZombieHead.gif")], "assets/zombies/imp/head_drop"),
        ]
        for srcs, dst_rel in gif_jobs:
            extract_gifs(srcs, dst_rel)

        fetch_and_style_svgs()
        print("Community assets fetched and processed successfully.")
    finally:
        if os.path.exists(TMP_DIR):
            shutil.rmtree(TMP_DIR, ignore_errors=True)


if __name__ == "__main__":
    main()
