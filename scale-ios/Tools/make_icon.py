#!/usr/bin/env python3
"""Generates the Scale app icon as SVG (render it with render_icon.js).

The icon is the scale's own dial: the same curvature as `DialGeometry` in the app
(disc radius : window width = 300 : 358), ticks hanging radially from the rim, no
numerals, and the red index line from the top edge down to 70% of the height.
Only the big black ticks get a glass treatment; the small gray ticks, the line and
the (very slightly brushed) field are plain.

    python3 Tools/make_icon.py [variant] > icon.svg
"""
import math
import sys

S = 1024                      # canvas; iOS masks it to the squircle itself
CX = S / 2

# Dial geometry, from the app (Dial/ScaleDial.swift) but curved more tightly for the
# icon, so the second pair of black ticks shows, lightly cut by the edges.
CURVE = 0.74
R = CURVE * S                 # 758
RIM_TOP = 256                 # where the rim crosses the index line: 25% down
CY = RIM_TOP + R

STEP_DEG = 8.5                # angle between ticks (icon-scale; the app uses ~2°)
MAJOR_EVERY = 4               # three small ticks between big ones
MAJOR_OFFSET = 2              # big ticks two steps either side of the line: symmetric
MAJOR_LEN, MINOR_LEN = 345, 200
MAJOR_W, MINOR_W = 54, 34

LINE_W = 40
LINE_BOTTOM = 0.70 * S        # "from the top down to like 70% of the app height"

INDEX_RED = "#E63C23"         # Palette.index (0.902, 0.235, 0.137)
SMALL_GRAY = "#C8CBCF"        # small ticks: plain light gray
BRUSH = 0.05                  # strength of the field's brushing: very slight


def ticks(phase=0.0):
    """(angle in degrees, is_major) for every tick visible across the canvas.
    The red line stands where the middle small tick would be (that tick is left
    out), so the pattern reads black · gray · line · gray · black."""
    out = []
    half = math.degrees(math.asin(min((S / 2 + 60) / R, 1)))
    k_min = math.floor(-half / STEP_DEG - phase) - 1
    k_max = math.ceil(half / STEP_DEG - phase) + 1
    for k in range(k_min, k_max + 1):
        a = (k + phase) * STEP_DEG
        if abs(a) > half + STEP_DEG:
            continue
        if k == 0:
            continue  # under the line
        if abs(k) > MAJOR_OFFSET + MAJOR_EVERY - 1:
            continue  # only the one pair of big ticks; the arc ends in small ticks
        out.append((a, (abs(k) - MAJOR_OFFSET) % MAJOR_EVERY == 0))
    return out


def flat_tick_svg(a):
    """A small tick: plain light gray, no glass, no shadow."""
    rad = math.radians(a)
    x = CX + R * math.sin(rad)
    y = CY - R * math.cos(rad)
    r = MINOR_W / 2
    return f'''
  <g transform="translate({x:.2f},{y:.2f}) rotate({a:.3f})">
    <rect x="{-r}" y="0" width="{MINOR_W}" height="{MINOR_LEN}" rx="{r}" ry="{r}" fill="{SMALL_GRAY}"/>
  </g>'''


def tick_svg(a, major, idx):
    if not major:
        return flat_tick_svg(a)
    length = MAJOR_LEN if major else MINOR_LEN
    w = MAJOR_W if major else MINOR_W
    rad = math.radians(a)
    x = CX + R * math.sin(rad)
    y = CY - R * math.cos(rad)
    body = "glassBlack" if major else "glassGray"
    rim = "rimBlack" if major else "rimGray"
    r = w / 2
    # Local frame: the tick hangs from (0,0) down to (0,length), centered on x=0.
    shape = f'<rect x="{-r}" y="0" width="{w}" height="{length}" rx="{r}" ry="{r}"/>'
    highlight_w = w * 0.22
    return f'''
  <g transform="translate({x:.2f},{y:.2f}) rotate({a:.3f})">
    <g filter="url(#contact)">{shape.replace('<rect', '<rect fill="#000" opacity="{0}"'.format(0.30 if major else 0.16))}</g>
    <g>{shape.replace('<rect', f'<rect fill="url(#{body})"')}</g>
    <g>{shape.replace('<rect', f'<rect fill="url(#{body}Depth)"')}</g>
    <g>{shape.replace('<rect', f'<rect fill="none" stroke="url(#{"edgeBlack" if major else "edgeGray"})" stroke-width="{5 if major else 5}" filter="url(#edgeSoft)"')}</g>
    <rect x="{-r + w*0.16:.2f}" y="{w*0.30:.2f}" width="{highlight_w:.2f}" height="{length - w*0.75:.2f}" rx="{highlight_w/2:.2f}"
          fill="url(#streak)" opacity="{0.80 if major else 0.85}" filter="url(#soft)"/>
    <ellipse cx="0" cy="{r*0.62:.2f}" rx="{r*0.62:.2f}" ry="{r*0.30:.2f}" fill="#fff" opacity="{0.55 if major else 0.65}" filter="url(#soft)"/>
    <g>{shape.replace('<rect', f'<rect fill="none" stroke="url(#{rim})" stroke-width="{2.2 if major else 1.1}"')}</g>
  </g>'''


def svg(phase=0.0):
    all_ticks = ticks(phase)
    tick_markup = "".join(tick_svg(a, m, i) for i, (a, m) in enumerate(all_ticks))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">
  <defs>
    <!-- The field: the app's sterile white plastic, lit from above. Plain, no glass. -->
    <linearGradient id="field" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#F7F6F3"/>
      <stop offset="1" stop-color="#E6E5E1"/>
    </linearGradient>
    <radialGradient id="fieldGlow" cx="0.5" cy="0.18" r="0.75">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.65"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
    </radialGradient>

    <!-- Black glass: dark, glossy, a cylinder lit from the upper left. -->
    <linearGradient id="glassBlack" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#4A4F57"/>
      <stop offset="0.12" stop-color="#1D2024"/>
      <stop offset="0.55" stop-color="#0A0B0D"/>
      <stop offset="0.88" stop-color="#111316"/>
      <stop offset="1" stop-color="#3A3F46"/>
    </linearGradient>
    <linearGradient id="glassBlackDepth" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.10"/>
      <stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/>
      <stop offset="1" stop-color="#7C8794" stop-opacity="0.28"/>
    </linearGradient>
    <linearGradient id="rimBlack" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.55"/>
      <stop offset="0.45" stop-color="#FFFFFF" stop-opacity="0.10"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0.30"/>
    </linearGradient>

    <!-- Gray glass: lighter, translucent, frosted. -->
    <!-- Clear gray glass: the field shows through the middle; the curved sides
         refract more and read darker, like a glass rod on white. -->
    <linearGradient id="glassGray" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#959BA4" stop-opacity="0.90"/>
      <stop offset="0.18" stop-color="#BFC4CA" stop-opacity="0.70"/>
      <stop offset="0.45" stop-color="#D3D7DB" stop-opacity="0.62"/>
      <stop offset="0.74" stop-color="#AEB4BB" stop-opacity="0.72"/>
      <stop offset="1" stop-color="#848B95" stop-opacity="0.92"/>
    </linearGradient>
    <linearGradient id="edgeGray" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#6E7680" stop-opacity="0.55"/>
      <stop offset="0.5" stop-color="#6E7680" stop-opacity="0"/>
      <stop offset="1" stop-color="#6E7680" stop-opacity="0.65"/>
    </linearGradient>
    <linearGradient id="edgeBlack" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#9AA4B0" stop-opacity="0.35"/>
      <stop offset="0.5" stop-color="#9AA4B0" stop-opacity="0"/>
      <stop offset="1" stop-color="#9AA4B0" stop-opacity="0.25"/>
    </linearGradient>
    <linearGradient id="glassGrayDepth" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.30"/>
      <stop offset="0.5" stop-color="#FFFFFF" stop-opacity="0"/>
      <stop offset="1" stop-color="#5F6873" stop-opacity="0.16"/>
    </linearGradient>
    <linearGradient id="rimGray" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.95"/>
      <stop offset="0.5" stop-color="#FFFFFF" stop-opacity="0.35"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0.75"/>
    </linearGradient>

    <!-- The specular streak running down each tick. -->
    <linearGradient id="streak" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.95"/>
      <stop offset="0.6" stop-color="#FFFFFF" stop-opacity="0.35"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
    </linearGradient>

    <filter id="edgeSoft" x="-50%" y="-10%" width="200%" height="120%">
      <feGaussianBlur stdDeviation="1.4"/>
    </filter>
    <!-- Very slight brushing on the field: noise stretched along x, desaturated. -->
    <filter id="brushDark" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
      <feTurbulence type="fractalNoise" baseFrequency="0.0016 0.55" numOctaves="2" seed="7"/>
      <feColorMatrix type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  1.6 0 0 0 -0.75"/>
    </filter>
    <filter id="brushLight" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
      <feTurbulence type="fractalNoise" baseFrequency="0.0016 0.55" numOctaves="2" seed="7"/>
      <feColorMatrix type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  -1.6 0 0 0 0.85"/>
    </filter>
    <filter id="soft" x="-50%" y="-50%" width="200%" height="200%">
      <feGaussianBlur stdDeviation="1.6"/>
    </filter>
    <!-- Contact shadow: straight down, from the same light as the app. -->
    <filter id="contact" x="-100%" y="-50%" width="300%" height="200%">
      <feOffset dx="0" dy="9"/>
      <feGaussianBlur stdDeviation="9"/>
    </filter>
    <filter id="lineShadow" x="-100%" y="-10%" width="300%" height="130%">
      <feOffset dx="0" dy="5"/>
      <feGaussianBlur stdDeviation="5"/>
    </filter>
  </defs>

  <rect width="{S}" height="{S}" fill="url(#field)"/>
  <rect width="{S}" height="{S}" fill="url(#fieldGlow)"/>
  <rect width="{S}" height="{S}" filter="url(#brushDark)" opacity="{BRUSH}"/>
  <rect width="{S}" height="{S}" filter="url(#brushLight)" opacity="{BRUSH * 1.4}"/>
  {tick_markup}

  <!-- The index line: plain red, printed above the dial, with a soft shadow below it. -->
  <rect x="{CX - LINE_W/2}" y="-10" width="{LINE_W}" height="{LINE_BOTTOM + 10}" fill="#000" opacity="0.18" filter="url(#lineShadow)"/>
  <rect x="{CX - LINE_W/2}" y="-10" width="{LINE_W}" height="{LINE_BOTTOM + 10}" fill="{INDEX_RED}"/>
</svg>
'''


if __name__ == "__main__":
    phase = float(sys.argv[1]) if len(sys.argv) > 1 else 0.0
    sys.stdout.write(svg(phase))
