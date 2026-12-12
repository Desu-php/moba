"""Run Blender -b assets/akatsuki-fortress/GedoMazo.blend -P scripts/bake_gedo_monument.py from the repo root."""
import base64
import ctypes
import ctypes.util
import os
import struct
from math import sqrt, cos, sin, pi
from pathlib import Path
from xml.etree import ElementTree as ET

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# The numbered collections are the relief. The plinth stays physical on the server.
points, normals, colors, faces = [], [], [], []
for collection in bpy.context.scene.collection.children:
    if not collection.name[0].isdigit():
        continue
    for obj in collection.objects:
        # Keep the authored mesh intact. Simplify only evaluated export copies.
        modifier = obj.modifiers.new("Game LOD", "DECIMATE")
        modifier.ratio = .55 if len(obj.data.vertices) > 36 else .85
        evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        matrix = obj.matrix_world
        normal_matrix = matrix.to_3x3().inverted().transposed()
        color = tuple(round(255 * c ** (1 / 2.2)) for c in obj.active_material.diffuse_color[:3])
        start = len(points)
        for v in mesh.vertices:
            x, y, z = matrix @ v.co
            a, b, c = normal_matrix @ v.normal
            points.append(Vector((x, z, -y)))
            normals.append(Vector((a, c, -b)).normalized())
            colors.append(color)
        faces.extend(tuple(start + i for i in tri.vertices) for tri in mesh.loop_triangles)

        evaluated.to_mesh_clear()
        obj.modifiers.remove(modifier)
assert 0 < len(points) < 60000 and 0 < len(faces) < 20000
tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
# Bake short-range ambient occlusion into vertex colors, no separate texture.
rays = []
for i in range(24):
    w = (i + .5) / 24
    a = i * 2.399963
    rays.append((sqrt(w)*cos(a), sqrt(w)*sin(a), sqrt(1-w)))

# MeshPart preserves the supplied local origin. Center it for correct culling.
center = Vector([(min(axis) + max(axis)) / 2 for axis in zip(*points)])
data = bytearray(struct.pack('<HH3f', len(points), len(faces), *center))
for p, n, rgb in zip(points, normals, colors):
    u = n.orthogonal().normalized()
    v = n.cross(u)
    origin = p + n * .035
    occlusion = 0
    for x, y, z in rays:
        distance = tree.ray_cast(origin, u*x + v*y + n*z, 6)[3]
        if distance is not None:
            occlusion += 1 - distance / 6
    shade = 1.07 - .55 * occlusion / len(rays)
    data.extend(struct.pack('<3h3b3B', *(round(a * 640) for a in (p - center)),
                            *(round(a * 127) for a in n),
                            *(min(255, round(a * shade)) for a in rgb)))
for f in faces:
    data.extend(struct.pack('<3H', *f))

lib = ctypes.CDLL(os.getenv('ZSTD_LIBRARY') or ctypes.util.find_library('zstd')
                  or r'C:\Program Files\Git\mingw64\bin\libzstd.dll')
buf = ctypes.create_string_buffer(lib.ZSTD_compressBound(len(data)))
size = lib.ZSTD_compress(buf, len(buf), bytes(data), len(data), 16)
assert 0 < size <= len(buf)
encoded = base64.b64encode(buf.raw[:size]).decode('ascii')
root = ET.Element('roblox', version='4')
folder = ET.SubElement(root, 'Item', {'class':'Folder', 'referent':'Monument'})
ET.SubElement(ET.SubElement(folder, 'Properties'), 'string', name='Name').text = 'GedoRelief'
for i in range(0, len(encoded), 90000):
    name = f'Block{i//90000:03}'
    item = ET.SubElement(folder, 'Item', {'class':'StringValue', 'referent':name})
    props = ET.SubElement(item, 'Properties')
    ET.SubElement(props, 'string', name='Name').text = name
    ET.SubElement(props, 'string', name='Value').text = encoded[i:i+90000]
ET.indent(root)
ET.ElementTree(root).write('src/client/GedoRelief.rbxmx', encoding='utf-8')
print('Gedo Mazo:', len(points), 'vertices,', len(faces), 'triangles,', size, 'bytes')
