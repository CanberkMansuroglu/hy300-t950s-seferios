#!/usr/bin/env python3
"""Build a replacement bootloader logo with EXACTLY the byte size and format of the original.

Usage: python3 61-bootlogo.py <original-bootup.bmp> [output.bmp]

Why the original is needed: u-boot on this device loads /logo_files/bootup.bmp from the
odm_ext partition with a fixed size (env: ext4LogoSz). The new file must therefore have
the same length and BMP layout. This script copies the original header byte for byte and
replaces only the pixel data. On the test unit the original was 1280x720, 16-bit RGB565,
bottom-up, 70-byte header, 1843272 bytes in total.

Also writes <output>.preview.png. Open the BMP and the PNG: they must look identical
before you install anything.
Requires Pillow.
"""
import struct
import sys

from PIL import Image

import pixelart as px

if len(sys.argv) < 2:
    sys.exit(__doc__)
src = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else "bootup-new.bmp"

orig = open(src, "rb").read()
if orig[:2] != b"BM":
    sys.exit("Not a BMP file")
(offset,) = struct.unpack_from("<I", orig, 10)
width, height = struct.unpack_from("<ii", orig, 18)
(bpp,) = struct.unpack_from("<H", orig, 28)
(comp,) = struct.unpack_from("<I", orig, 30)
masks = struct.unpack_from("<III", orig, 54) if comp == 3 else None
print(f"Original: {len(orig)} bytes, {width}x{height}, {bpp} bpp, compression={comp}, "
      f"data offset={offset}, masks={[hex(m) for m in masks] if masks else None}")
if comp not in (0, 3) or bpp not in (16, 24, 32):
    sys.exit("Unexpected BMP format. Stop here and inspect the file by hand.")

# Static logo = the animation's first frame: sky, corner brackets and a bare cursor.
im = px.frame(0, t=2)
im.save(out + ".preview.png")
w, h = width, abs(height)
if (w, h) != (px.W, px.H):
    im = im.resize((w, h), Image.NEAREST)

rgb565 = bool(masks and masks[0] == 0xF800)
row_size = ((bpp * w + 31) // 32) * 4
pix = im.load()
data = bytearray()
rows = range(h - 1, -1, -1) if height > 0 else range(h)  # positive height = bottom-up
for y in rows:
    row = bytearray()
    for x in range(w):
        r, g, b = pix[x, y]
        if bpp == 16:
            v = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3) if rgb565 \
                else ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3)
            row += struct.pack("<H", v)
        elif bpp == 24:
            row += bytes((b, g, r))
        else:
            row += bytes((b, g, r, 255))
    data += row + b"\0" * (row_size - len(row))

if offset + len(data) > len(orig):
    sys.exit("New pixel data is larger than the original file. Stop.")
new = orig[:offset] + bytes(data) + orig[offset + len(data):]
assert len(new) == len(orig) and new[:offset] == orig[:offset]
open(out, "wb").write(new)
print(f"Wrote {out}: {len(new)} bytes (same size as original: {len(new) == len(orig)})")
print(f"Preview: {out}.preview.png")
