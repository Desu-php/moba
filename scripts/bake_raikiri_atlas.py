"""Run with Blender in background mode. Bake the isolated Storm FX for the in-game billboard."""
import base64
from pathlib import Path
import tempfile
from zipfile import ZipFile
import json

import bpy
import numpy as np
import zstandard

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/kakashi/motion/storm-connections"
MODULE = ROOT / "src/client/Controllers/StormLightning"
TILE = 128
COLUMNS = 8
ROWS = 4


def grade_hand_lightning(pixels):
    # Blue edges separate the discharge from pale sleeves. Keep the hottest pixels white.
    opacity = pixels[:, :, 3:4].astype(np.float32) / 255
    core = np.clip((opacity - .60) / .32, 0, 1)
    edge_tint = np.array([.22, .70, 1.0], dtype=np.float32)
    pixels[:, :, :3] = np.rint(pixels[:, :, :3] * (edge_tint + (1 - edge_tint) * core))
    pixels[:, :, 3:4] = np.rint(255 * opacity * (1.35 - .35 * opacity))


def bake():
    bpy.ops.wm.open_mainfile(filepath=str(ART / "Raikiri-FX.blend"))
    scene = bpy.context.scene
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
    scene.render.resolution_x = scene.render.resolution_y = TILE
    scene.render.resolution_percentage = 100
    scene.render.dither_intensity = 0
    scene.render.use_persistent_data = True
    scene.render.image_settings.color_mode = "RGB"
    scene.cycles.samples = 32
    with ZipFile(ART / "Raikiri-FX-Source.zip") as archive:
        emitters = json.loads(archive.read("emitters.json"))["phases"]["2kksskl1_atk1"]
    # The contact flash belongs on the target. Remove its emitters from the handheld loop.
    contact = [collection for collection in scene.collection.children
               if not emitters[int(collection.name[:2]) - 1]["bone"].startswith("2kks00t0 r")]
    clips = [(range(3, 19, 2), 2.7, True),
             (range(29, 61, 2), 4.0, True),
             ([23, 24, 25, 26, 28, 30, 32, 35], 6.8, False)]
    atlas = np.zeros((TILE * ROWS, TILE * COLUMNS, 4), dtype=np.uint8)
    with tempfile.TemporaryDirectory() as temp:
        scene.render.filepath = str(Path(temp) / "frame.png")
        tile = 0
        for frames, width, hand_only in clips:
            scene.camera.data.ortho_scale = width
            for collection in contact:
                collection.hide_render = hand_only
            for frame in frames:
                scene.frame_set(frame)
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(scene.render.filepath, check_existing=False)
                linear = np.empty(TILE * TILE * 4, dtype=np.float32)
                image.pixels.foreach_get(linear)
                bpy.data.images.remove(image)
                rgb = linear.reshape(TILE, TILE, 4)[::-1, :, :3]
                rgb = np.where(rgb <= .0031308, rgb * 12.92, 1.055 * rgb ** (1 / 2.4) - .055)
                alpha = np.max(rgb, axis=2, keepdims=True)
                rgba = np.concatenate([rgb / np.maximum(alpha, 1 / 255), alpha], axis=2)
                pixels = (np.clip(rgba, 0, 1) * 255).round().astype(np.uint8)
                if hand_only:
                    grade_hand_lightning(pixels)
                assert pixels[:, :, 3].max() > 48, frame
                y, x = divmod(tile, COLUMNS)
                atlas[y*TILE:(y+1)*TILE, x*TILE:(x+1)*TILE] = pixels
                tile += 1
    # A plain StringValue travels with both Rojo builds and the standalone place.
    packed = zstandard.ZstdCompressor(level=15).compress(atlas.tobytes())
    (MODULE / "Atlas.txt").write_bytes(base64.b64encode(packed))


if __name__ == "__main__":
    MODULE.mkdir(parents=True, exist_ok=True)
    bake()
