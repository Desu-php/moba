"""Build the SingleLane kit library from the project root using Blender 5.2.

    blender -b --factory-startup --python-exit-code 1 -P scripts/valley/bake.py

To pack manual edits to the saved scene without recreating the models:

    blender -b assets/valley/Valley.blend --python-exit-code 1 -P scripts/valley/bake.py -- --from-blend

Each kit has one or more editable objects sharing a "kit" custom property.
Colours come from the material's viewport swatch. Export positions are relative
to the centre of the kit's bounding box, independent of its display location.
"""

import base64
import ctypes as ct
import ctypes.util
import os
from pathlib import Path
import struct
import sys
from xml.etree import ElementTree as ET

import bpy
from mathutils import Color, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SCENE = ROOT / "assets/valley/Valley.blend"
OUTPUT = ROOT / "src/client/Controllers/ValleyMedia.rbxmx"
ROWS = (
    ("Guardians", 33, "WestGuardian EastGuardian"),
    ("Sanctuaries", 12, "WatchHouse CedarGate Rampart RockGate Relief Ruin Steps"),
    ("Valley", -9, "Mesa Cliff Boulder Maple Pine Sakura DeadTree Bamboo"),
    ("Detail", -24, "SunBanner SunLamp Brush Tuft MoonLamp MoonBanner"),
)

# LocalRigMedia.readMesh uses little-endian counts, packed vertices and
# zero-based indices. Normals and UVs are indexed with the position.
VERTEX = struct.Struct("<6h2H")
TRI = struct.Struct("<3H")
CHUNK = 90000


def make_scene():
    sys.path.insert(0, str(HERE))
    import guardians
    import nature
    import shrines

    bpy.ops.wm.read_factory_settings(use_empty=True)
    for module in (guardians, shrines, nature):
        module.build()
    # Kit builders supply exact sRGB swatches. Keep the saved Blender file in
    # working linear RGB so rendered previews and later edits agree with them.
    for mat in bpy.data.materials:
        mat.diffuse_color = (*Color(mat.diffuse_color[:3]).from_srgb_to_scene_linear(), 1)
        mat.use_nodes = True
        surface = mat.node_tree.nodes.get("Principled BSDF")
        surface.inputs["Base Color"].default_value = mat.diffuse_color
        surface.inputs["Roughness"].default_value = .84
    bpy.context.view_layer.update()


def kits():
    result = {}
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and "kit" in obj:
            result.setdefault(obj["kit"], []).append(obj)
    assert set(result) == {name for _, _, row in ROWS for name in row.split()}
    return {k: sorted(v, key=lambda o: o.name) for k, v in sorted(result.items())}


def limits(points):
    axes = list(zip(*points))
    low, high = Vector(map(min, axes)), Vector(map(max, axes))
    return (low + high) * .5, high - low


def save_scene(groups):
    scene = bpy.context.scene
    scene.view_settings.view_transform = 'Standard'
    for label, y, row in ROWS:
        group = bpy.data.collections.new(label)
        scene.collection.children.link(group)
        names = row.split()
        sizes = [limits(o.matrix_world @ v.co for o in groups[k] for v in o.data.vertices)
                 for k in names]
        gap = 5 if label != "Guardians" else 22
        x = -(sum(size.x for _,size in sizes) + gap * (len(names)-1)) / 2
        for name, (center, size) in zip(names, sizes):
            section = bpy.data.collections.new(name)
            group.children.link(section)
            delta = Vector((x+size.x/2, y, size.z/2)) - center
            for obj in groups[name]:
                scene.collection.objects.unlink(obj)
                section.objects.link(obj)
                obj.location += delta
            x += size.x + gap
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                space = area.spaces.active
                space.overlay.show_overlays = False
                space.shading.color_type = 'MATERIAL'
                space.shading.show_cavity = True
                view = space.region_3d
                view.view_perspective = 'ORTHO'
                view.view_distance = 108
                view.view_location = (0, 4, 16)
                view.view_rotation = Vector((0, 1, -.48)).to_track_quat('-Z', 'Y')
    SCENE.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(SCENE), compress=True)


def palette():
    colours = {mat.name: bytes(round(c*255) for c in Color(mat.diffuse_color[:3]).from_scene_linear_to_srgb())
               for mat in bpy.data.materials}
    entries = sorted(set(colours.values()))
    columns = 16
    rows = 1
    while columns * rows < len(entries):
        rows *= 2
    # Centre every face on a solid swatch, with a gutter on every side.
    # Mirrored rows also allow inspection in UV tools with a bottom-left origin.
    tile = 8
    texture = bytearray(struct.pack("<HH", columns*tile, 2*rows*tile))
    uv = {}
    for j in range(rows):
        row = bytearray()
        for i in range(columns):
            index = j*columns+i
            colour = entries[index] if index < len(entries) else b"\0\0\0"
            if index < len(entries):
                uv[colour] = (round((i+.5)*65535/columns), round((j+.5)*65535/(2*rows)))
            row.extend((colour+b"\xff")*tile)
        texture.extend(row*tile)
    stride = tile*columns*tile*4
    for j in reversed(range(rows)):
        texture.extend(texture[4+j*stride:4+(j+1)*stride])
    print(f"Palette: {len(entries)} colours, {columns*tile} x {2*rows*tile}")
    return bytes(texture), {name: uv[colour] for name,colour in colours.items()}


def roblox(p):
    return Vector((p.x, p.z, -p.y))


def pack_mesh(objects, uv):
    points, triangles = [], []
    graph = bpy.context.evaluated_depsgraph_get()
    # Subtract the display offset before multiplying. Otherwise a short edge
    # far from the scene origin can acquire a slightly different quantized
    # normal when repacking the saved .blend and split an indexed face.
    anchor = objects[0].evaluated_get(graph).matrix_world.translation.copy()
    for obj in objects:
        evaluated = obj.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        transform = evaluated.matrix_world.copy()
        transform.translation -= anchor
        flip = transform.to_3x3().determinant() < 0
        start = len(points)
        points.extend(roblox(transform @ v.co) for v in mesh.vertices)
        mesh.calc_loop_triangles()
        for face in mesh.loop_triangles:
            corners = tuple(start + i for i in face.vertices)
            triangles.append((corners[::-1] if flip else corners,
                              uv[mesh.materials[face.material_index].name]))
        evaluated.to_mesh_clear()

    center, size = limits(points)
    assert min(size) > 0
    factor = 7 * 4096 * 2 / max(size)
    q = [tuple(round(v * factor) for v in (p-center)) for p in points]
    vertices, faces = {}, bytearray()
    for (a,b,c), coords in triangles:
        normal = (points[b]-points[a]).cross(points[c]-points[a]).normalized()
        assert normal.length > .99
        n = tuple(round(k*32767) for k in normal)
        indices = []
        for i in (a,b,c):
            record = VERTEX.pack(*q[i], *n, *coords)
            indices.append(vertices.setdefault(record, len(vertices)))
        faces.extend(TRI.pack(*indices))
    assert 0 < len(vertices) <= 60000 and 0 < len(triangles) <= 20000
    data = struct.pack("<HH", len(vertices), len(triangles)) + b"".join(vertices) + faces
    return size, data


class Zstd:
    def __init__(self):
        self.lib = ct.CDLL(os.getenv("ZSTD_LIBRARY") or ctypes.util.find_library("zstd")
                            or r"C:\Program Files\Git\mingw64\bin\libzstd.dll")
        block = [ct.c_void_p, ct.c_size_t, ct.c_void_p, ct.c_size_t]
        for fn, args in ((self.lib.ZSTD_compressBound, [ct.c_size_t]),
                         (self.lib.ZSTD_compress, block + [ct.c_int]),
                         (self.lib.ZSTD_decompress, block)):
            fn.argtypes = args
            fn.restype = ct.c_size_t

    def encode(self, data):
        buf = ct.create_string_buffer(self.lib.ZSTD_compressBound(len(data)))
        n = self.lib.ZSTD_compress(buf, len(buf), data, len(data), 15)
        assert 0 < n <= len(buf)
        return base64.b64encode(buf.raw[:n]).decode("ascii")

    def decode(self, text, expected):
        data = base64.b64decode(text, validate=True)
        buf = ct.create_string_buffer(expected)
        assert self.lib.ZSTD_decompress(buf, expected, data, len(data)) == expected
        return buf.raw


def item(parent, kind, name):
    child = ET.SubElement(parent, "Item", {"class": kind})
    props = ET.SubElement(child, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    return child


def write_xml(buffers, sizes, zstd):
    root = ET.Element("roblox", version="4")
    folder = item(root, "Folder", "ValleyMedia")
    metrics = item(folder, "Folder", "Metrics")
    for name, size in sizes.items():
        values = item(metrics, "Vector3Value", name)
        vector = ET.SubElement(values.find("Properties"), "Vector3", name="Value")
        for axis, value in zip("XYZ", size):
            ET.SubElement(vector, axis).text = f"{value:.6f}"
    for name, data in buffers.items():
        model = item(folder, "Folder", name)
        text = zstd.encode(data)
        for i in range(0, len(text), CHUNK):
            piece = item(model, "StringValue", f"Block{i//CHUNK:03}")
            ET.SubElement(piece.find("Properties"), "string", name="Value").text = text[i:i+CHUNK]
    ET.indent(root)
    return ET.tostring(root, encoding="utf-8") + b"\n"


def verify(xml, buffers, sizes, zstd):
    def children(parent):
        return {i.findtext("Properties/string[@name='Name']"):i for i in parent.findall("Item")}
    folders = children(ET.fromstring(xml).find("Item"))
    metrics = children(folders.pop("Metrics"))
    assert metrics.keys() == sizes.keys() and folders.keys() == buffers.keys()
    count = 0
    for name, folder in folders.items():
        pieces = children(folder)
        text = "".join(pieces[k].findtext("Properties/string[@name='Value']") for k in sorted(pieces))
        raw = zstd.decode(text, len(buffers[name]))
        assert raw == buffers[name]
        n, m = struct.unpack_from("<HH", raw)
        if name == "Pixels":
            assert len(raw) == 4 + n*m*4
            continue
        v = metrics[name].find("Properties/Vector3[@name='Value']")
        assert all(abs(float(v.findtext(a))-s)<.00001 for a,s in zip("XYZ", sizes[name]))
        start = 4 + n*VERTEX.size
        assert len(raw) == start + m*TRI.size
        vertices = list(VERTEX.iter_unpack(raw[4:start]))
        p = [Vector(v[:3]) for v in vertices]
        center, extent = limits(p)
        assert center.length < 1 and 0 < min(extent) <= max(extent) <= 14*4096
        for a,b,c in TRI.iter_unpack(raw[start:]):
            assert vertices[a][3:] == vertices[b][3:] == vertices[c][3:]
            normal = (p[b]-p[a]).cross(p[c]-p[a]).normalized()
            assert normal.dot(Vector(vertices[a][3:6])/32767) > .98, (name,a,b,c)
        count += m
        print(name, n, "vertices,", m, "triangles,", tuple(round(k,3) for k in sizes[name]))
    print(f"Verified {len(metrics)} meshes, {count} triangles, {len(xml)} bytes XML")


if __name__ == "__main__":
    rebuild = "--from-blend" not in sys.argv
    if rebuild:
        make_scene()
    groups = kits()
    pixels, uvs = palette()
    sizes, buffers = {}, {"Pixels":pixels}
    for name, objects in groups.items():
        sizes[name], buffers[name] = pack_mesh(objects, uvs)
    codec = Zstd()
    xml = write_xml(buffers, sizes, codec)
    verify(xml, buffers, sizes, codec)
    if rebuild:
        save_scene(groups)
    OUTPUT.write_bytes(xml)
