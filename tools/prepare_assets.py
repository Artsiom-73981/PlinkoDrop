#!/usr/bin/env python3
"""Prepares game assets into assets/ from plinodrop_assets/."""
import os
import shutil
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "plinodrop_assets")
EXTRA = os.path.join(SRC, "Plinko_Drop_additional_assets")
PLAY = os.path.join(SRC, "Plinko_Drop_gameplay_assets")
OUT = os.path.join(ROOT, "assets")


def trim(im: Image.Image) -> Image.Image:
    if im.mode != "RGBA":
        im = im.convert("RGBA")
    box = im.getchannel("A").point(lambda a: 255 if a > 10 else 0).getbbox()
    return im.crop(box) if box else im


def save_webp(im: Image.Image, path: str, quality: int = 92) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, "WEBP", quality=quality, method=6)


def main() -> None:
    ui_dir = os.path.join(OUT, "ui")
    balls_dir = os.path.join(OUT, "balls")
    tiles_dir = os.path.join(OUT, "tiles")
    for d in (ui_dir, balls_dir, tiles_dir):
        os.makedirs(d, exist_ok=True)

    # Copy additional screens directly and convert where needed
    shutil.copy2(os.path.join(EXTRA, "Vertical_Loading_Screen.webp"), os.path.join(ui_dir, "load_v.webp"))
    shutil.copy2(os.path.join(EXTRA, "Horizontal_Loading_Screen.webp"), os.path.join(ui_dir, "load_h.webp"))
    shutil.copy2(os.path.join(EXTRA, "Vertical_Notifications_Screen.webp"), os.path.join(ui_dir, "notice_v.webp"))
    shutil.copy2(os.path.join(EXTRA, "Horizontal_Notifications_Screen.webp"), os.path.join(ui_dir, "notice_h.webp"))
    shutil.copy2(os.path.join(EXTRA, "Icon.webp"), os.path.join(ui_dir, "icon.webp"))
    shutil.copy2(os.path.join(PLAY, "bg_asset.webp"), os.path.join(ui_dir, "bg.webp"))

    icon_im = Image.open(os.path.join(EXTRA, "Icon.webp")).convert("RGB")
    icon_im.save(os.path.join(ui_dir, "icon.png"), "PNG")

    logo_im = trim(Image.open(os.path.join(EXTRA, "Game_Name.webp")))
    save_webp(logo_im, os.path.join(ui_dir, "logo.webp"))

    coin_im = trim(Image.open(os.path.join(PLAY, "coin_asset.webp")))
    save_webp(coin_im, os.path.join(ui_dir, "coin.webp"))

    frame_raw = Image.open(os.path.join(PLAY, "plinko_frame_asset.webp")).convert("RGBA")
    save_webp(trim(frame_raw), os.path.join(ui_dir, "frame.webp"))
    pin_im = trim(frame_raw.crop((595, 86, 665, 156)))
    save_webp(pin_im, os.path.join(ui_dir, "pin.webp"))

    btns1 = Image.open(os.path.join(PLAY, "game_buttons_asset.webp")).convert("RGBA")
    cuts1 = {
        "btn_play.webp": (9, 29, 355, 155),
        "btn_sound.webp": (393, 31, 519, 153),
        "btn_mute.webp": (537, 31, 664, 153),
        "btn_plus.webp": (10, 205, 138, 328),
        "btn_minus.webp": (168, 205, 297, 328),
        "badge_ring.webp": (369, 190, 523, 337),
    }
    for name, box in cuts1.items():
        save_webp(trim(btns1.crop(box)), os.path.join(ui_dir, name))

    btns2 = Image.open(os.path.join(PLAY, "game_buttons2_asset.webp")).convert("RGBA")
    cuts2 = {
        "plaque_pink.webp": (96, 46, 447, 133),
        "plaque_purple.webp": (96, 155, 447, 244),
    }
    for name, box in cuts2.items():
        save_webp(trim(btns2.crop(box)), os.path.join(ui_dir, name))

    x_sheet = Image.open(os.path.join(PLAY, "plinko_x_buttons.webp")).convert("RGBA")
    x_boxes = [
        (43, 166, 275, 336),
        (343, 166, 573, 336),
        (647, 166, 876, 336),
        (945, 166, 1173, 336),
        (1240, 166, 1469, 336),
        (1534, 166, 1764, 336),
        (1834, 166, 2063, 336),
        (2128, 166, 2360, 336),
    ]
    for idx, box in enumerate(x_boxes):
        save_webp(trim(x_sheet.crop(box)), os.path.join(tiles_dir, f"x_{idx}.webp"))

    ball_files = [
        "plinko_ball_asset.webp",
        "plinko_ball2_asset.webp",
        "plinko_ball3_asset.webp",
        "plinko_ball4_asset.webp",
        "plinko_ball5_asset.webp",
    ]
    for idx, fname in enumerate(ball_files):
        bim = trim(Image.open(os.path.join(PLAY, fname)).convert("RGBA"))
        save_webp(bim, os.path.join(balls_dir, f"ball_{idx}.webp"))

    print("Assets prepared in", OUT)


if __name__ == "__main__":
    main()
