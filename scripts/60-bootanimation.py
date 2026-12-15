#!/usr/bin/env python3
"""Build bootanimation.zip: the brand is typed letter by letter, then a cursor blinks.

Usage: python3 60-bootanimation.py [output.zip]
The stock file is /product/media/bootanimation.zip with desc.txt "1280 720 10" and JPEG
frames; this keeps the same size, frame rate and image format.
Requires Pillow.
"""
import io
import sys
import zipfile

import pixelart as px

out = sys.argv[1] if len(sys.argv) > 1 else "bootanimation.zip"
SAVE = dict(format="JPEG", quality=95, subsampling=0)


def jpeg(im):
    buf = io.BytesIO()
    im.save(buf, **SAVE)
    return buf.getvalue()


typing = (len(px.BRAND) + 1) * 2  # two frames per typed character, starting from a bare cursor
# Entries must be STORED (uncompressed): the Android boot animation reader requires it.
with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as z:
    z.writestr("desc.txt", f"{px.W} {px.H} 10\np 1 0 part0\np 0 0 part1\n")
    for i in range(typing):
        # (i + 2) % 10 makes the twinkle phase hit 0 exactly when part1 takes over.
        # Background stays at full strength so the hand-over from the static bootloader
        # logo (61-bootlogo.py, same sky, bare cursor) has no visible dip.
        z.writestr(f"part0/{i:03d}.jpg", jpeg(px.frame(i // 2, (i + 2) % 10)))
    for j in range(10):
        z.writestr(f"part1/{j:03d}.jpg", jpeg(px.frame(len(px.BRAND), j, cursor=j < 5)))

print(f"Wrote {out}: part0 = {typing} frames (played once), part1 = 10 frames (loops until boot ends)")
