"""Puts the pictures of tests/pick.gd side by side: python tools/pick_sheet.py"""
from PIL import Image, ImageDraw, ImageFont
f = ImageFont.truetype("arialbd.ttf", 26)
for k, top in {"men": 150, "bugs": 120, "both": 120}.items():
    o = Image.new("RGB", (1280, 520))
    for i, v in enumerate(["today", "D", "E"]):
        im = Image.open(f"_scratch/pick_{k}_{v}.jpg").crop((428, top, 852, top + 520)); d = ImageDraw.Draw(im)
        d.text((12, 8), v if v == "today" else {"men": "Guard ", "bugs": "Gaunt ", "both": "Both "}[k] + v, font=f, fill="white", stroke_width=3, stroke_fill="black"); o.paste(im, (i * 428, 0))
    o.save(f"_scratch/battle_{k}.jpg", quality=88)
