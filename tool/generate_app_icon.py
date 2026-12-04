#!/usr/bin/env python3
"""Generate the ALOUNI mosque launcher icon from deterministic vector shapes."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path("assets/icons")
OUT.mkdir(parents=True, exist_ok=True)
SIZE = 1024
GOLD = (231, 190, 104, 255)
GREEN = (7, 55, 47, 255)

def draw_mosque(draw, ox=0, oy=0, scale=1.0, fill=GOLD):
    def p(x, y):
        return (int(ox + x * scale), int(oy + y * scale))
    # Central dome and crescent.
    draw.rectangle([p(330, 430), p(694, 790)], fill=fill)
    draw.pieslice([p(330, 240), p(694, 610)], 180, 360, fill=fill)
    draw.rectangle([p(330, 425), p(694, 520)], fill=fill)
    draw.rectangle([p(493, 185), p(531, 250)], fill=fill)
    draw.ellipse([p(475, 130), p(549, 204)], fill=fill)
    draw.ellipse([p(505, 116), p(566, 190)], fill=GREEN if fill == GOLD else (0,0,0,0))
    # Two minarets.
    for x in (210, 730):
        draw.rectangle([p(x + 24, 360), p(x + 70, 790)], fill=fill)
        draw.polygon([p(x, 370), p(x + 47, 275), p(x + 94, 370)], fill=fill)
        draw.rectangle([p(x + 12, 380), p(x + 82, 408)], fill=fill)
        draw.ellipse([p(x + 29, 245), p(x + 65, 281)], fill=fill)
        draw.line([p(x + 47, 245), p(x + 47, 210)], fill=fill, width=max(2, int(8*scale)))
    # Three arched openings cut into the silhouette.
    cut = GREEN if fill == GOLD else (0, 0, 0, 0)
    for x, w in ((390, 76), (474, 76), (558, 76)):
        draw.rectangle([p(x, 620), p(x+w, 790)], fill=cut)
        draw.pieslice([p(x, 570), p(x+w, 690)], 180, 360, fill=cut)
        draw.rectangle([p(x, 630), p(x+w, 690)], fill=cut)
    # Baseline.
    draw.rectangle([p(170, 790), p(854, 830)], fill=fill)

# Full-color launcher image with safe margins.
icon = Image.new("RGBA", (SIZE, SIZE), GREEN)
d = ImageDraw.Draw(icon)
d.rounded_rectangle((24, 24, SIZE-24, SIZE-24), radius=210, outline=GOLD, width=18)
draw_mosque(d, scale=0.88, ox=61, oy=48)
icon.convert("RGB").save(OUT / "mosque_icon.png", quality=95)

# Transparent adaptive foreground; Android supplies the green background.
foreground = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
fd = ImageDraw.Draw(foreground)
draw_mosque(fd, ox=0, oy=35, scale=1.0, fill=GOLD)
foreground.save(OUT / "mosque_icon_foreground.png")
print("Generated assets/icons/mosque_icon.png and mosque_icon_foreground.png")
