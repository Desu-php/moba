"""Blender 5.2 --background assets/madara/model/Madara-R15.blend --python assets/madara/model/export_runtime.py
Requires Node 24 for zstd. Rebuilds only the packed local costume, never uploads assets.
"""
import base64
import collections
from pathlib import Path
import struct
import subprocess
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
DEST = ROOT / 'src/client/Controllers/MadaraCostumeMedia.rbxmx'
AXES = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
PALETTE = {}
GROUPS = collections.defaultdict(list)


def item(parent, name, value=None):
    node = ET.SubElement(parent, "Item", {"class": "Folder" if value is None else "StringValue"})
    props = ET.SubElement(node, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    if value is not None:
        ET.SubElement(props, "string", name="Value").text = value
    return node


def packed(parent, name, source):
    # Same fixed-point vertex layout and resource cache as LocalRigMedia.
    buf = subprocess.run(
        ["node", "-e", "process.stdout.write(require('node:zlib').zstdCompressSync(require('node:fs').readFileSync(0)))"],
        input=source, capture_output=True, check=True
    ).stdout
    folder = item(parent, name)
    encoded = base64.b64encode(buf).decode('ascii')
    for i in range(0, len(encoded), 48000):
        item(folder, f"{i // 48000:03d}", encoded[i:i+48000])


def read_model():
    scene = bpy.context.scene
    # The handle origin is the palm pivot. The torso is the mount at rest.
    grip = scene.objects["Hilt"].matrix_world.inverted()
    for ob in sorted(scene.objects, key=lambda obj: obj.name):
        key = ob.get("Surface")
        if not key:
            continue
        # R15 reference blocks already use Studio-local vertex coordinates.
        segment = scene.objects[ob["StudioBody"]]
        to_local = grip if key == "Gunbai" else Matrix.Translation(-segment.matrix_world.translation)
        matrix = to_local @ ob.matrix_world
        mesh = ob.data
        mesh.calc_loop_triangles()
        for tri in mesh.loop_triangles:
            mat = mesh.materials[tri.material_index]
            rgb = bytes.fromhex(mat.name[1:7])
            color = PALETTE.setdefault(rgb, len(PALETTE))
            pts = [AXES @ (matrix @ mesh.vertices[i].co) for i in tri.vertices]
            normal = (pts[1]-pts[0]).cross(pts[2]-pts[0])
            if normal.length < 1e-8:
                continue
            normal.normalize()
            # Draw the outward face of thin ink strokes for correct diffuse light.
            if (key.startswith('Face') or len(mesh.polygons) == 1) and normal.dot(sum(pts, Vector())) < 0:
                normal.negate()
                pts.reverse()
            GROUPS[key].append((pts, normal, color))


def encode(tris):
    points = [p for tri, _, _ in tris for p in tri]
    center = Vector((min(p[i] for p in points)+max(p[i] for p in points))/2 for i in range(3))
    vertices = {}
    faces = bytearray()
    for tri, normal, color in tris:
        coord = [(color % 8 + .5) / 8, (color // 8 + .5) / 8]
        indices = []
        for p in tri:
            v = struct.pack('<6h2H', *(round(x*4096) for x in p-center),
                            *(round(x*32767) for x in normal), *(round(x*65535) for x in coord))
            indices.append(vertices.setdefault(v, len(vertices)))
        if len(set(indices)) == 3:
            faces.extend(struct.pack('<3H', *indices))
    return center, struct.pack('<HH', len(vertices), len(faces)//6)+b''.join(vertices)+faces


def export():
    read_model()
    assert 0 < len(PALETTE) <= 64
    document = ET.Element('roblox', version='4')
    root = item(document, "MadaraCostumeMedia")
    mounts = item(root, "Centers")
    surfaces = item(root, "Surfaces")
    for name in sorted(GROUPS):
        center, source = encode(GROUPS[name])
        packed(surfaces, name, source)
        item(mounts, name, ','.join(f'{x:.6f}' for x in center))
        print(name, *struct.unpack_from('<HH', source))
    # Solid swatches have an eight-pixel gutter on both sides.
    colors = list(PALETTE) + [bytes(3)] * (64-len(PALETTE))
    pixels = b''.join(colors[y//16*8 + x//16]+bytes([255]) for y in range(128) for x in range(128))
    packed(root, "Pixels", struct.pack('<HH', 128, 128)+pixels)
    ET.indent(document)
    DEST.write_bytes(ET.tostring(document, encoding='utf-8'))
    print("Triangles in use", sum(len(v) for k,v in GROUPS.items() if not k.startswith('Face') or k=='Face5'))


if __name__ == '__main__':
    export()
