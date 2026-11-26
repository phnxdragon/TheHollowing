#!/usr/bin/env python3
"""Builds the DEV font sheet assets/dev/font/dev_font_8x8.png from font8x8_basic.h (public
domain, dhepper/font8x8) for the locked 93-glyph FONT_CHARSET (Pass 11 §4, CC-04).
Glyph order = FONT_CHARSET order, 16 per row. The em dash (U+2014) is a PLACEHOLDER glyph
drawn here (needs final art from the pixel-art bot). Dev art only, never ships."""
import re, json
from PIL import Image
src = open("tools/dev/font8x8_basic.h").read()
rows = re.findall(r"\{\s*((?:0x[0-9A-Fa-f]{2},?\s*){8})\}", src)
glyphs = [[int(b, 16) for b in re.findall(r"0x[0-9A-Fa-f]{2}", r)] for r in rows]
gd = open("src/ui/text_fit.gd", encoding="utf-8").read()
cs = re.search(r'const FONT_CHARSET := "(.*)"\n', gd).group(1)
cs = cs.replace('\\"', '"').replace("\\u2014", "\u2014")
assert len(cs) == 93, len(cs)
EMDASH = [0, 0, 0, 0xFF, 0, 0, 0, 0]  # PLACEHOLDER: needs final art
cols = 16; rws = (len(cs) + cols - 1) // cols
img = Image.new("P", (cols * 8, rws * 8), 0)
img.putpalette([0, 0, 0, 255, 255, 255])
for i, ch in enumerate(cs):
    g = EMDASH if ch == "\u2014" else glyphs[ord(ch)]
    for y, bits in enumerate(g):
        for x in range(8):
            if bits >> x & 1:  # font8x8: bit 0 = leftmost
                img.putpixel(((i % cols) * 8 + x, (i // cols) * 8 + y), 1)
img.save("assets/dev/font/dev_font_8x8.png", transparency=0, bits=1, optimize=True)
json.dump({"cell": [8, 8], "columns": cols, "order": cs,
           "placeholder_glyphs": {"\u2014": "PLACEHOLDER em dash, needs final art (pixel-art brief)"},
           "status": "DEV_ART"}, open("assets/dev/font/dev_font_8x8.json", "w", encoding="utf-8"),
          ensure_ascii=False, indent=1)
print("dev font: %d glyphs" % len(cs))
