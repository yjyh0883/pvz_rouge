#!/usr/bin/env python3
"""Extract original PvZ zombie animations, limb/armor parts, and seed chooser UI assets."""

import os
import shutil
from PIL import Image, ImageSequence

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GIF_BASE = os.path.join(ROOT, "素材", "Plants-vs-zombies-main", "663", "images", "Zombies")
PARTS_SRC = os.path.join(ROOT, "素材", "zombie_extracted", "02_掉臂与断肢_专题", "断臂与掉落贴图")
ARMOR_SRC = os.path.join(ROOT, "素材", "zombie_extracted", "03_防具受损状态_专题")
CHOOSER_SRC = os.path.join(ROOT, "素材", "pvz1extracted", "01_种子包素材", "06_种子选择界面")

ZOMBIE_OUT = os.path.join(ROOT, "assets", "zombies")
PARTS_OUT = os.path.join(ZOMBIE_OUT, "parts")
CHOOSER_OUT = os.path.join(ROOT, "assets", "ui", "seed_chooser")


def extract_gif(gif_rel_paths, out_dir):
    if isinstance(gif_rel_paths, str):
        gif_rel_paths = [gif_rel_paths]
    os.makedirs(out_dir, exist_ok=True)
    # Remove stale PNGs in out_dir
    for fn in os.listdir(out_dir):
        if fn.endswith(".png"):
            os.remove(os.path.join(out_dir, fn))

    frame_idx = 0
    for rel in gif_rel_paths:
        src_path = os.path.join(GIF_BASE, rel)
        with Image.open(src_path) as im:
            canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
            for frame in ImageSequence.Iterator(im):
                disposal = getattr(frame, "disposal_method", 2)
                prev_canvas = canvas.copy() if disposal == 3 else None
                rgba = frame.convert("RGBA")
                # Composite current frame onto canvas
                canvas = Image.alpha_composite(canvas, rgba)
                out_path = os.path.join(out_dir, f"frame_{frame_idx:02d}.png")
                canvas.save(out_path, "PNG")
                frame_idx += 1
                if disposal == 2:
                    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
                elif disposal == 3 and prev_canvas is not None:
                    canvas = prev_canvas
    return frame_idx


def main():
    anim_jobs = [
        # basic
        ("basic/lost_head_walk", "Zombie/ZombieLostHead.gif"),
        ("basic/lost_head_eat", "Zombie/ZombieLostHeadAttack.gif"),
        ("basic/die", "Zombie/ZombieDie.gif"),
        ("basic/head_drop", "Zombie/ZombieHead.gif"),
        ("basic/boom_die", "Zombie/BoomDie.gif"),
        # flag
        ("flag/lost_head_walk", "FlagZombie/FlagZombieLostHead.gif"),
        ("flag/lost_head_eat", "FlagZombie/FlagZombieLostHeadAttack.gif"),
        # newspaper
        ("newspaper/lost_paper", "NewspaperZombie/LostNewspaper.gif"),
        ("newspaper/lost_head_walk", "NewspaperZombie/LostHeadWalk1.gif"),
        ("newspaper/lost_head_eat", "NewspaperZombie/LostHeadAttack1.gif"),
        ("newspaper/die", "NewspaperZombie/Die.gif"),
        ("newspaper/head_drop", "NewspaperZombie/Head.gif"),
        ("newspaper/boom_die", "NewspaperZombie/BoomDie.gif"),
        # newspaper_angry
        ("newspaper_angry/lost_head_walk", "NewspaperZombie/LostHeadWalk0.gif"),
        ("newspaper_angry/lost_head_eat", "NewspaperZombie/LostHeadAttack0.gif"),
        # polevault
        ("polevault/walk", "PoleVaultingZombie/PoleVaultingZombie.gif"),
        ("polevault/walk_alt", "PoleVaultingZombie/PoleVaultingZombieWalk.gif"),
        ("polevault/eat", "PoleVaultingZombie/PoleVaultingZombieAttack.gif"),
        ("polevault/jump", ["PoleVaultingZombie/PoleVaultingZombieJump.gif", "PoleVaultingZombie/PoleVaultingZombieJump2.gif"]),
        ("polevault/lost_head_walk", "PoleVaultingZombie/PoleVaultingZombieLostHeadWalk.gif"),
        ("polevault/lost_head_eat", "PoleVaultingZombie/PoleVaultingZombieLostHeadAttack.gif"),
        ("polevault/die", "PoleVaultingZombie/PoleVaultingZombieDie.gif"),
        ("polevault/head_drop", "PoleVaultingZombie/PoleVaultingZombieHead.gif"),
        ("polevault/boom_die", "PoleVaultingZombie/BoomDie.gif"),
        # screendoor
        ("screendoor/walk", "ScreenDoorZombie/ScreenDoorZombie.gif"),
        ("screendoor/eat", "ScreenDoorZombie/ScreenDoorZombieAttack.gif"),
        ("screendoor/lost_head_walk", "ScreenDoorZombie/LostHeadWalk1.gif"),
        ("screendoor/lost_head_eat", "ScreenDoorZombie/LostHeadAttack1.gif"),
        # football
        ("football/walk", "FootballZombie/FootballZombie.gif"),
        ("football/eat", "FootballZombie/FootballZombieAttack.gif"),
        ("football/walk_alt", "FootballZombie/FootballZombieOrnLost.gif"),
        ("football/eat_alt", "FootballZombie/FootballZombieOrnLostAttack.gif"),
        ("football/lost_head_walk", "FootballZombie/LostHead.gif"),
        ("football/lost_head_eat", "FootballZombie/LostHeadAttack.gif"),
        ("football/die", "FootballZombie/Die.gif"),
        ("football/boom_die", "FootballZombie/BoomDie.gif"),
        # jackinthebox
        ("jackinthebox/walk", "JackinTheBoxZombie/Walk.gif"),
        ("jackinthebox/eat", "JackinTheBoxZombie/Attack.gif"),
        ("jackinthebox/open", "JackinTheBoxZombie/OpenBox.gif"),
        ("jackinthebox/boom", "JackinTheBoxZombie/Boom.gif"),
        ("jackinthebox/lost_head_walk", "JackinTheBoxZombie/LostHead.gif"),
        ("jackinthebox/lost_head_eat", "JackinTheBoxZombie/LostHeadAttack.gif"),
        ("jackinthebox/die", "JackinTheBoxZombie/Die.gif"),
        ("jackinthebox/boom_die", "JackinTheBoxZombie/BoomDie.gif"),
    ]

    total_frames = 0
    for out_rel, gif_src in anim_jobs:
        out_dir = os.path.join(ZOMBIE_OUT, out_rel.replace("/", os.sep))
        cnt = extract_gif(gif_src, out_dir)
        total_frames += cnt
        print(f"Extracted {out_rel}: {cnt} frames")

    os.makedirs(PARTS_OUT, exist_ok=True)
    part_copies = [
        (os.path.join(PARTS_SRC, "ZombieArm.png"), os.path.join(PARTS_OUT, "zombie_arm.png")),
        (os.path.join(PARTS_SRC, "ZombieJackboxArm.png"), os.path.join(PARTS_OUT, "jackbox_arm.png")),
        (os.path.join(PARTS_SRC, "ZombieFootballHead.png"), os.path.join(PARTS_OUT, "football_head.png")),
        (os.path.join(ARMOR_SRC, "01_路障_TrafficCone", "Zombie_cone1.png"), os.path.join(PARTS_OUT, "cone_dmg1.png")),
        (os.path.join(ARMOR_SRC, "01_路障_TrafficCone", "Zombie_cone2.png"), os.path.join(PARTS_OUT, "cone_dmg2.png")),
        (os.path.join(ARMOR_SRC, "01_路障_TrafficCone", "Zombie_cone3.png"), os.path.join(PARTS_OUT, "cone_broken.png")),
        (os.path.join(ARMOR_SRC, "02_铁桶_Pail", "Zombie_bucket1.png"), os.path.join(PARTS_OUT, "bucket_dmg1.png")),
        (os.path.join(ARMOR_SRC, "02_铁桶_Pail", "Zombie_bucket2.png"), os.path.join(PARTS_OUT, "bucket_dmg2.png")),
        (os.path.join(ARMOR_SRC, "02_铁桶_Pail", "Zombie_bucket3.png"), os.path.join(PARTS_OUT, "bucket_broken.png")),
        (os.path.join(ARMOR_SRC, "03_防具受损状态_专题" if False else os.path.join(ARMOR_SRC, "03_铁栅门_ScreenDoor"), "Zombie_screendoor1.png"), os.path.join(PARTS_OUT, "screendoor_dmg1.png")),
        (os.path.join(ARMOR_SRC, "03_铁栅门_ScreenDoor", "Zombie_screendoor2.png"), os.path.join(PARTS_OUT, "screendoor_dmg2.png")),
        (os.path.join(ARMOR_SRC, "03_铁栅门_ScreenDoor", "Zombie_screendoor3.png"), os.path.join(PARTS_OUT, "screendoor_broken.png")),
        (os.path.join(ARMOR_SRC, "04_橄榄球头盔_FootballHelmet", "Zombie_football_helmet.png"), os.path.join(PARTS_OUT, "football_helmet_dmg1.png")),
        (os.path.join(ARMOR_SRC, "04_橄榄球头盔_FootballHelmet", "Zombie_football_helmet2.png"), os.path.join(PARTS_OUT, "football_helmet_dmg2.png")),
        (os.path.join(ARMOR_SRC, "04_橄榄球头盔_FootballHelmet", "Zombie_football_helmet3.png"), os.path.join(PARTS_OUT, "football_helmet_broken.png")),
        (os.path.join(ARMOR_SRC, "06_报纸_Newspaper", "Zombie_paper_paper1.png"), os.path.join(PARTS_OUT, "newspaper_dmg1.png")),
        (os.path.join(ARMOR_SRC, "06_报纸_Newspaper", "Zombie_paper_paper2.png"), os.path.join(PARTS_OUT, "newspaper_dmg2.png")),
        (os.path.join(ARMOR_SRC, "06_报纸_Newspaper", "Zombie_paper_paper3.png"), os.path.join(PARTS_OUT, "newspaper_broken.png")),
    ]
    for src, dst in part_copies:
        shutil.copy2(src, dst)
        print(f"Copied part -> {os.path.relpath(dst, ROOT)}")

    os.makedirs(CHOOSER_OUT, exist_ok=True)
    for fn in os.listdir(CHOOSER_SRC):
        if fn.lower().endswith(".png"):
            shutil.copy2(os.path.join(CHOOSER_SRC, fn), os.path.join(CHOOSER_OUT, fn))
            print(f"Copied UI -> assets/ui/seed_chooser/{fn}")

    print(f"Done! Total extracted animation frames: {total_frames}")


if __name__ == "__main__":
    main()
