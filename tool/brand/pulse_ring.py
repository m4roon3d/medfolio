"""Draws medfolio's Pulse ring icon and writes every PNG under assets/brand/.

Run from the repo root: python3 tool/brand/pulse_ring.py  (needs: pip install cairosvg)
The art sits on Android's 108-unit adaptive-icon grid; launchers show the middle 72 units.
"""
import pathlib
import cairosvg

root = pathlib.Path(__file__).resolve().parents[2]
out = root / "assets/brand"

BG = '''<defs><radialGradient id="bg" cx="0.5" cy="0.4" r="0.7">
<stop offset="0" stop-color="#0F3D2B"/><stop offset="1" stop-color="#04140D"/></radialGradient></defs>
<rect width="108" height="108" fill="url(#bg)"/>'''

def mark(mono=False):
    ring = "#FFFFFF" if mono else "url(#ring)"
    dot = "#FFFFFF" if mono else "#FF7D97"
    track = "" if mono else '<circle cx="54" cy="54" r="22" fill="none" stroke="#FFFFFF" stroke-opacity=".08" stroke-width="6"/>'
    defs = "" if mono else '''<defs><linearGradient id="ring" x1="0" y1="1" x2="1" y2="0">
<stop offset="0" stop-color="#00A86B"/><stop offset="1" stop-color="#7DF0C0"/></linearGradient></defs>'''
    return f'''{defs}{track}
<path d="M54 32 A22 22 0 1 0 73.05 43" fill="none" stroke="{ring}" stroke-width="6" stroke-linecap="round"/>
<circle cx="73.05" cy="43" r="4.6" fill="{dot}"/>
<path d="M39 55 H46 L49.5 47 L54.5 63 L58 54 H69" fill="none" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>'''

def svg(body, view="0 0 108 108"):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}">{body}</svg>'

def png(name, body, size, view="0 0 108 108"):
    cairosvg.svg2png(bytestring=svg(body, view).encode(), write_to=str(out / name), output_width=size, output_height=size)

FULL = BG + mark()
# Square icon cropped to the launcher view: legacy Android launchers, web app icons and favicon.
png("app-icon-1024.png", FULL, 1024, "18 18 72 72")
# Adaptive icon layers.
png("app-icon-background.png", BG, 1024)
png("app-icon-foreground.png", mark(), 1024)
png("app-icon-monochrome.png", mark(mono=True), 1024)
# In-app logo: the launcher view (middle 72 units) with rounded corners.
LOGO = f'<clipPath id="c"><rect x="18" y="18" width="72" height="72" rx="17"/></clipPath><g clip-path="url(#c)">{FULL}</g>'
png("logo.png", LOGO, 256, "18 18 72 72")
(root / "tool/brand/pulse-ring.svg").write_text(svg(FULL))
print("Wrote icons to", out)
