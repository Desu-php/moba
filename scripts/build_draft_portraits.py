"""Embed the draft artwork for Studio and offline places. Requires Python 3.14 and Pillow."""
from base64 import b64encode
from compression import zstd
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def encode(rgba):
    # Keep six bits per color channel and opaque alpha. Reduces the replicated payload.
    pixels = bytearray(rgba)
    for channel in range(3):
        pixels[channel::4] = bytes(value & 0xFC for value in pixels[channel::4])
    payload = b64encode(zstd.compress(pixels, level=15)).decode()
    return f'--!strict\n-- Generated from assets/draft/portraits.png\nreturn "{payload}"\n'


if __name__ == "__main__":
    with Image.open(ROOT / "assets/draft/portraits.png") as atlas:
        assert atlas.size == (324, 252)
        source = encode(atlas.convert("RGBA").tobytes())
    (ROOT / "src/client/Controllers/DraftPortraitPixels.luau").write_bytes(source.encode())
