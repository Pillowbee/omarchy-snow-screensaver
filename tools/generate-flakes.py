#!/usr/bin/env python3
"""Generate four small, simple snowflake textures for the Snowfall screensaver.

Each crystal keeps a six-fold silhouette but is deliberately simple: a few
branches, no secondary spurs, and slightly uneven arms. Strokes are thick
relative to the 192 px canvas because the textures are drawn at only
19-22 px on screen.
"""

import math
import random
import subprocess
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent
SIZE = 192
C = SIZE / 2
HI = SIZE * 4
WHITE = "#ffffff"


def stroke(d, width, opacity):
    return (
        f'<path d="{d}" stroke="{WHITE}" stroke-width="{width:.2f}" '
        f'opacity="{opacity:.2f}" stroke-linecap="round" '
        f'stroke-linejoin="round" fill="none"/>'
    )


def line(x1, y1, x2, y2, width, opacity):
    return stroke(f"M {x1:.2f},{y1:.2f} L {x2:.2f},{y2:.2f}", width, opacity)


def hex_ring(rng, radius, jitter, width, opacity, rotation=0.0):
    points = []
    for k in range(6):
        angle = math.radians(60 * k + rotation)
        r = radius * rng.uniform(1 - jitter, 1 + jitter)
        points.append((C + r * math.cos(angle), C + r * math.sin(angle)))
    d = "M " + " L ".join(f"{x:.2f},{y:.2f}" for x, y in points) + " Z"
    return stroke(d, width, opacity)


def arm(angle, length, rng, branches, branch_length, width_scale=1.0):
    """One simple arm in its own rotated coordinate system, pointing up."""
    parts = []
    r = rng
    bend = r.uniform(-2.0, 2.0)
    width = r.uniform(5.4, 7.0) * width_scale
    main_opacity = r.uniform(0.85, 1.0)

    mid = (bend * 0.45, -length * 0.58)
    tip = (bend, -length)
    parts.append(stroke(f"M 0,0 Q {mid[0]:.2f},{mid[1]:.2f} {tip[0]:.2f},{tip[1]:.2f}",
                        width, main_opacity))

    positions = sorted(r.uniform(0.32, 0.82) for _ in range(branches))
    for t in positions:
        bx = bend * t
        by = -length * t
        for side in (-1, 1):
            if r.random() < 0.2:
                continue  # a missing side keeps the arms uneven
            blen = branch_length * r.uniform(0.7, 1.0)
            bang = math.radians(r.uniform(32, 48))
            ex = bx + side * math.sin(bang) * blen
            ey = by - math.cos(bang) * blen
            parts.append(line(bx, by, ex, ey,
                              width * r.uniform(0.55, 0.75),
                              r.uniform(0.65, 0.92)))

    return f'<g transform="translate({C} {C}) rotate({angle:.2f})">{"".join(parts)}</g>'


def crystal(seed, kind):
    rng = random.Random(seed)
    parts = []

    if kind == "plate":
        # A simple hexagonal core with six radial spokes and short arms.
        base = rng.uniform(70, 78)
        for i in range(6):
            angle = i * 60 + rng.uniform(-2.5, 2.5)
            length = base * rng.uniform(0.86, 1.0)
            parts.append(arm(angle, length, rng, branches=1,
                             branch_length=length * 0.10, width_scale=0.9))

        outer = []
        for k in range(6):
            angle = math.radians(60 * k + rng.uniform(-4, 4))
            radius = rng.uniform(34, 42)
            outer.append((C + radius * math.cos(angle), C + radius * math.sin(angle)))
        d = "M " + " L ".join(f"{x:.2f},{y:.2f}" for x, y in outer) + " Z"
        parts.append(stroke(d, rng.uniform(5.0, 6.0), 0.9))

        for vx, vy in outer:
            parts.append(line(C, C, vx, vy, rng.uniform(4.2, 5.2),
                              rng.uniform(0.6, 0.82)))
        return "".join(parts)

    if kind == "needle":
        base = rng.uniform(76, 84)
        for i in range(6):
            angle = i * 60 + rng.uniform(-2, 2)
            length = base * rng.uniform(0.9, 1.0)
            if i == 2:
                length *= 0.82
            parts.append(arm(angle, length, rng, branches=2,
                             branch_length=length * 0.06, width_scale=0.85))
        parts.append(f'<circle cx="{C}" cy="{C}" r="4" fill="{WHITE}" opacity="0.85"/>')
    elif kind == "fern":
        base = rng.uniform(74, 80)
        for i in range(6):
            angle = i * 60 + rng.uniform(-2.5, 2.5)
            length = base * rng.uniform(0.88, 1.0)
            parts.append(arm(angle, length, rng, branches=3,
                             branch_length=length * 0.14, width_scale=0.85))
        parts.append(hex_ring(rng, 4.5, 0.1, 4.0, 0.65, rng.uniform(0, 30)))
    else:  # dendrite
        base = rng.uniform(66, 74)
        for i in range(6):
            angle = i * 60 + rng.uniform(-2, 2)
            length = base * rng.uniform(0.84, 1.0)
            if i == 4:
                length *= 0.8
            parts.append(arm(angle, length, rng, branches=2,
                             branch_length=length * 0.17))
        parts.append(hex_ring(rng, 5.5, 0.1, 5.0, 0.7, rng.uniform(0, 30)))

    return "".join(parts)


def generate(kind, seed, name):
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" '
        f'viewBox="0 0 {SIZE} {SIZE}">'
        f'<g transform="rotate({random.Random(seed + 99).uniform(0, 60):.2f} {C} {C})">'
        f"{crystal(seed, kind)}</g></svg>"
    )
    svg_path = OUT / f".{name}.svg"
    hi_path = OUT / f".{name}-hi.png"
    sharp_path = OUT / f".{name}-sharp.png"
    glow_path = OUT / f".{name}-glow.png"
    out_path = OUT / f"{name}.png"

    svg_path.write_text(svg)
    subprocess.run(["rsvg-convert", "-w", str(HI), "-h", str(HI),
                    "-o", str(hi_path), str(svg_path)], check=True)
    subprocess.run(["magick", str(hi_path), "-resize", f"{SIZE}x{SIZE}",
                    str(sharp_path)], check=True)
    subprocess.run(["magick", str(sharp_path), "-channel", "A",
                    "-blur", "0x2.5", "-evaluate", "multiply", "0.4",
                    "+channel", str(glow_path)], check=True)
    subprocess.run(["magick", str(glow_path), str(sharp_path),
                    "-compose", "over", "-composite", str(out_path)], check=True)

    for path in (svg_path, hi_path, sharp_path, glow_path):
        path.unlink()
    print(out_path.name)


if __name__ == "__main__":
    generate("dendrite", 12, "flake")
    generate("fern", 41, "flake-b")
    generate("plate", 73, "flake-c")
    generate("needle", 105, "flake-d")
