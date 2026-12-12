#!/usr/bin/env python3
"""Generate the original, non-Google YouTube ReForge launcher icon."""

from __future__ import annotations

import argparse
import math
import struct
import zlib
from pathlib import Path


SIZE = 512
GLYPH = (
    "11110",
    "10001",
    "10001",
    "11110",
    "10100",
    "10010",
    "10001",
)


def chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def inside_rounded_square(x: int, y: int, inset: int, radius: int) -> bool:
    left, top, right, bottom = inset, inset, SIZE - inset - 1, SIZE - inset - 1
    cx = left + radius if x < left + radius else right - radius if x > right - radius else x
    cy = top + radius if y < top + radius else bottom - radius if y > bottom - radius else y
    return (x - cx) ** 2 + (y - cy) ** 2 <= radius**2


def generate() -> bytes:
    pixels = bytearray(SIZE * SIZE * 4)
    glyph_scale = 48
    glyph_width = 5 * glyph_scale
    glyph_height = 7 * glyph_scale
    glyph_left = (SIZE - glyph_width) // 2
    glyph_top = (SIZE - glyph_height) // 2 + 10

    for y in range(SIZE):
        for x in range(SIZE):
            offset = (y * SIZE + x) * 4
            if not inside_rounded_square(x, y, 8, 92):
                continue

            blend = y / (SIZE - 1)
            color = [int(22 + (8 - 22) * blend), int(117 + (50 - 117) * blend), int(196 + (102 - 196) * blend)]

            # Soft forge glow behind the letter.
            glow_distance = math.hypot(x - 360, y - 128)
            glow = max(0.0, 1.0 - glow_distance / 330.0) * 0.22
            color = [min(255, round(c + glow * g)) for c, g in zip(color, (90, 180, 150))]

            relative_x = x - glyph_left
            relative_y = y - glyph_top
            if relative_x >= 0 and relative_y >= 0:
                cell_x, cell_y = relative_x // glyph_scale, relative_y // glyph_scale
                if cell_y < 7 and cell_x < 5 and GLYPH[cell_y][cell_x] == "1":
                    color = [241, 248, 255]

            # Three small sparks make the mark distinct at launcher scale.
            for sx, sy, radius in ((365, 118, 9), (405, 158, 6), (358, 185, 5)):
                if abs(x - sx) + abs(y - sy) <= radius:
                    color = [255, 210, 102]

            pixels[offset : offset + 4] = bytes((*color, 255))

    scanlines = b"".join(b"\x00" + pixels[y * SIZE * 4 : (y + 1) * SIZE * 4] for y in range(SIZE))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", SIZE, SIZE, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(scanlines, 9)) + chunk(b"IEND", b"")


def generate_adaptive_layer(size: int, foreground: bool) -> bytes:
    """Render one ReVanced adaptive-icon layer at its required density size."""
    pixels = bytearray(size * size * 4)
    glyph_scale = 48
    glyph_width = 5 * glyph_scale
    glyph_height = 7 * glyph_scale
    glyph_left = (SIZE - glyph_width) // 2
    glyph_top = (SIZE - glyph_height) // 2 + 10

    for y in range(size):
        source_y = min(SIZE - 1, y * SIZE // size)
        for x in range(size):
            source_x = min(SIZE - 1, x * SIZE // size)
            offset = (y * size + x) * 4

            if foreground:
                relative_x = source_x - glyph_left
                relative_y = source_y - glyph_top
                is_glyph = False
                if relative_x >= 0 and relative_y >= 0:
                    cell_x, cell_y = relative_x // glyph_scale, relative_y // glyph_scale
                    is_glyph = cell_y < 7 and cell_x < 5 and GLYPH[cell_y][cell_x] == "1"
                is_spark = any(
                    abs(source_x - sx) + abs(source_y - sy) <= radius
                    for sx, sy, radius in ((365, 118, 9), (405, 158, 6), (358, 185, 5))
                )
                color = (255, 210, 102, 255) if is_spark else (241, 248, 255, 255) if is_glyph else (0, 0, 0, 0)
            else:
                blend = source_y / (SIZE - 1)
                glow_distance = math.hypot(source_x - 360, source_y - 128)
                glow = max(0.0, 1.0 - glow_distance / 330.0) * 0.22
                color = tuple(
                    min(255, round(base + glow * extra))
                    for base, extra in zip(
                        (22 + (8 - 22) * blend, 117 + (50 - 117) * blend, 196 + (102 - 196) * blend),
                        (90, 180, 150),
                    )
                ) + (255,)

            pixels[offset : offset + 4] = bytes(color)

    scanlines = b"".join(b"\x00" + pixels[y * size * 4 : (y + 1) * size * 4] for y in range(size))
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">2I5B", size, size, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(scanlines, 9))
        + chunk(b"IEND", b"")
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path(__file__).with_name("youtube-reforge.png"))
    parser.add_argument("--output-dir", type=Path, help="Write the density-specific adaptive icon layers expected by ReVanced Custom branding.")
    args = parser.parse_args()
    if args.output_dir:
        if args.output != Path(__file__).with_name("youtube-reforge.png"):
            parser.error("Use either --output or --output-dir, not both.")
        dimensions = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
        for density, size in dimensions.items():
            directory = args.output_dir / f"mipmap-{density}"
            directory.mkdir(parents=True, exist_ok=True)
            (directory / "revanced_adaptive_background_custom.png").write_bytes(generate_adaptive_layer(size, False))
            (directory / "revanced_adaptive_foreground_custom.png").write_bytes(generate_adaptive_layer(size, True))
        print(f"Generated five density-specific ReVanced adaptive icon pairs under {args.output_dir}")
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(generate())
        print(f"Generated {args.output} ({SIZE}x{SIZE} RGBA)")


if __name__ == "__main__":
    main()
