"""Puts the pictures of tests/pick.gd side by side: python tools/pick_sheet.py"""
from PIL import Image, ImageDraw, ImageFont
f = ImageFont.truetype("arialbd.ttf", 26)
for k, box in {"men": (320, 60, 960, 420), "bugs": (320, 180, 960, 540), "both": (320, 250, 960, 610)}.items():
    o = Image.new("RGB", (1280, 720))
    for i, v in enumerate(["today", "A", "B", "C"]):
        im = Image.open(f"_scratch/pick_{k}_{v}.jpg").crop(box); d = ImageDraw.Draw(im)
        d.text((12, 8), v if v == "today" else {"men": "Guard ", "bugs": "Gaunt ", "both": "Guard "}[k] + v, font=f, fill="white", stroke_width=3, stroke_fill="black"); o.paste(im, (i % 2 * 640, i // 2 * 360))
    o.save(f"_scratch/battle_{k}.jpg", quality=88)
