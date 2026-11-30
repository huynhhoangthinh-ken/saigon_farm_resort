"""Shrink large JPG/PNG files in a build folder in place (same names, so no HTML changes)."""
import os
import sys
from io import BytesIO

from PIL import Image

MIN_BYTES = 300_000
MAX_SIDE = 1920
MAX_SIDE_PATTERN = 1200


def shrink(path):
    im = Image.open(path)
    ext = path.lower().rsplit('.', 1)[-1]
    limit = MAX_SIDE if ext in ('jpg', 'jpeg') else MAX_SIDE_PATTERN
    if max(im.size) > limit:
        im.thumbnail((limit, limit), Image.LANCZOS)
    buf = BytesIO()
    if ext in ('jpg', 'jpeg'):
        im.convert('RGB').save(buf, 'JPEG', quality=80, progressive=True, optimize=True)
    else:
        mode = 'RGBA' if im.mode in ('RGBA', 'LA', 'P') else 'RGB'
        im.convert(mode).quantize(256, method=Image.Quantize.FASTOCTREE).save(buf, 'PNG', optimize=True)
    data = buf.getvalue()
    if len(data) < os.path.getsize(path) * 0.9:
        with open(path, 'wb') as f:
            f.write(data)


def main(root):
    before = after = 0
    for dirpath, _, files in os.walk(root):
        for name in files:
            path = os.path.join(dirpath, name)
            if not name.lower().endswith(('.jpg', '.jpeg', '.png')) or os.path.getsize(path) < MIN_BYTES:
                continue
            before += os.path.getsize(path)
            try:
                shrink(path)
            except Exception as e:
                print(f'  skip {path}: {e}')
            after += os.path.getsize(path)
    print(f'  images: {before / 1e6:.0f} MB -> {after / 1e6:.0f} MB')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'dist-site')
