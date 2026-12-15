#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Extract and composite Phase 1 original PvZ assets from 素材/pvz1.0汉化/images into assets/."""

import os
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "素材" / "pvz1.0汉化" / "images"
ASSETS = ROOT / "assets"


def ensure_src(name: str) -> Path:
    p = SRC_DIR / name
    if not p.exists():
        raise FileNotFoundError(f"Missing source asset: {p}")
    return p


def copy_asset(src_name: str, dst_rel: str) -> None:
    dst = ASSETS / dst_rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ensure_src(src_name), dst)


def composite_popcap_mask(
    rgb_name: str,
    mask_name: str,
    dst_rel: str,
    crop_bbox: bool = False,
    max_dim: int | None = None,
) -> None:
    rgb_im = Image.open(ensure_src(rgb_name)).convert("RGB")
    mask_im = Image.open(ensure_src(mask_name)).convert("L")
    if rgb_im.size != mask_im.size:
        mask_im = mask_im.resize(rgb_im.size, Image.LANCZOS)
    rgba = rgb_im.convert("RGBA")
    rgba.putalpha(mask_im)
    if crop_bbox:
        bbox = rgba.getbbox()
        if bbox:
            x0, y0, x1, y1 = bbox
            cropped = rgba.crop((x0, y0, x1, y1))
            padded = Image.new("RGBA", (cropped.width + 8, cropped.height + 8), (0, 0, 0, 0))
            padded.paste(cropped, (4, 4))
            rgba = padded
    if max_dim is not None and max(rgba.width, rgba.height) > max_dim:
        scale = float(max_dim) / float(max(rgba.width, rgba.height))
        nw = max(1, int(round(rgba.width * scale)))
        nh = max(1, int(round(rgba.height * scale)))
        rgba = rgba.resize((nw, nh), Image.LANCZOS)
    dst = ASSETS / dst_rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    rgba.save(dst, "PNG")


def crop_grid_cell(src_name: str, box: tuple[int, int, int, int], dst_rel: str) -> None:
    im = Image.open(ensure_src(src_name)).convert("RGBA")
    cell = im.crop(box)
    dst = ASSETS / dst_rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    cell.save(dst, "PNG")


def main() -> None:
    # 1. Store UI assets
    copy_asset("Store_Background.jpg", "ui/store/store_bg_day.jpg")
    copy_asset("Store_BackgroundNight.jpg", "ui/store/store_bg_night.jpg")
    composite_popcap_mask("Store_Car.jpg", "Store_Car_.png", "ui/store/dave_car_open.png")
    composite_popcap_mask("Store_CarClosed.jpg", "Store_CarClosed_.png", "ui/store/dave_car_closed.png")
    composite_popcap_mask("Store_Car.jpg", "Store_Car_.png", "ui/store/dave_car_node.png", crop_bbox=True, max_dim=160)
    copy_asset("Store_Sign.png", "ui/store/store_sign.png")
    copy_asset("Store_PriceTag.png", "ui/store/store_price_tag.png")
    copy_asset("Store_SpeechBubble.png", "ui/store/store_speech_bubble.png")
    copy_asset("coinbank.png", "ui/store/coin_bank.png")
    copy_asset("lock.png", "ui/store/lock.png")
    copy_asset("lock_open.png", "ui/store/lock_open.png")
    copy_asset("Store_FirstAidWallnutIcon.png", "ui/store/first_aid_wallnut.png")
    copy_asset("Store_PacketUpgrade.png", "ui/store/packet_upgrade.png")

    # 2. Map node icons
    copy_asset("SelectorScreen_Store.png", "ui/map_nodes/node_shop_keys.png")
    copy_asset("SelectorScreen_ZenGarden.png", "ui/map_nodes/node_rest_garden.png")
    copy_asset("Present.png", "ui/map_nodes/node_treasure_present.png")
    copy_asset("PresentOpen.png", "ui/map_nodes/node_treasure_open.png")
    copy_asset("ZombieNoteSmall.png", "ui/map_nodes/node_event_note.png")
    copy_asset("trophy_hi_res.png", "ui/map_nodes/node_boss_trophy.png")

    # 3. Interactive event assets
    copy_asset("SlotMachine_Overlay.png", "ui/events/slot_machine_overlay.png")
    crop_grid_cell("Scary_Pot.png", (0, 0, 80, 101), "ui/events/vase_mystery_open.png")
    crop_grid_cell("Scary_Pot.png", (80, 0, 160, 101), "ui/events/vase_plant_open.png")
    crop_grid_cell("Scary_Pot.png", (160, 0, 240, 101), "ui/events/vase_zombie_open.png")
    crop_grid_cell("Scary_Pot.png", (0, 101, 80, 202), "ui/events/vase_mystery.png")
    crop_grid_cell("Scary_Pot.png", (80, 101, 160, 202), "ui/events/vase_plant.png")
    crop_grid_cell("Scary_Pot.png", (160, 101, 240, 202), "ui/events/vase_zombie.png")
    copy_asset("moneybag_hi_res.png", "ui/events/moneybag.png")

    # 4. PvZ original item / relic icons
    copy_asset("Fertilizer.png", "items/pvz/fertilizer.png")
    copy_asset("CarKeys.png", "items/pvz/car_keys.png")
    copy_asset("Store_PacketUpgrade.png", "items/pvz/packet_upgrade.png")
    copy_asset("SeedPacket_Larger.png", "items/pvz/seed_packet_larger.png")
    copy_asset("Store_FirstAidWallnutIcon.png", "items/pvz/first_aid_wallnut.png")
    composite_popcap_mask("Credits_BigBrain.jpg", "Credits_BigBrain_.png", "items/pvz/big_brain.png", crop_bbox=True, max_dim=128)
    copy_asset("moneybag_hi_res.png", "items/pvz/moneybag.png")
    copy_asset("WateringCanGold.png", "items/pvz/watering_can_gold.png")
    copy_asset("Sunflower_trophy.png", "items/pvz/sunflower_trophy.png")
    copy_asset("Taco.png", "items/pvz/taco.png")
    copy_asset("icon_rake.png", "items/pvz/rake.png")
    copy_asset("TreeFood.png", "items/pvz/tree_food.png")
    copy_asset("chocolate.png", "items/pvz/chocolate.png")
    print("Phase 1 PvZ assets extracted successfully.")


if __name__ == "__main__":
    main()
