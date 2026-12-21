"""Pack Blender surface groups using Madara's LocalRigMedia format."""
from collections import defaultdict
import struct
import sys
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Vector
from atelier import AXES, BODY, ROOT

sys.path.insert(0, str(ROOT / 'assets/madara/model'))
from export_runtime import item, packed, encode


class Package:
    def __init__(self):
        self.xml = ET.Element('roblox', version='4')
        self.root = item(self.xml, 'RosterMedia')
        self.tints = ['--!strict', '-- Generated from assets/roster by Blender. Body colors only.',
                      'local palettes: {[string]: {[string]: string}} = {']

    def add(self, scene):
        key = scene['CostumeKey']
        self.tints.append('\t'+key+' = {')
        for body in BODY:
            name = scene.objects[body].data.materials[0].name
            assert name.startswith('#'), body
            self.tints.append(f'\t\t{body} = "{name[1:7]}",')
        self.tints.append('\t},')
        palette = {}
        groups = defaultdict(list)
        for ob in scene.objects:
            ob.hide_viewport = False
        bpy.context.view_layer.update()
        for ob in sorted(scene.objects,key=lambda o:o.name):
            surface = ob.get('Surface')
            if not surface:
                continue
            body = ob['StudioBody']
            expected = 'Head' if surface.startswith('Face') else 'RightHand' if surface in ('Blade','Nunchaku') else surface
            assert body == expected, (key,surface,body)
            local = (scene.objects['Hilt pivot'].matrix_world.inverted() if surface == 'Blade' else
                     Matrix.Translation(-scene.objects[body].matrix_world.translation))
            transform = local @ ob.matrix_world
            mesh = ob.data
            mesh.calc_loop_triangles()
            for tri in mesh.loop_triangles:
                rgb = bytes.fromhex(mesh.materials[tri.material_index].name[1:7])
                color = palette.setdefault(rgb,len(palette))
                pts = [AXES @ (transform @ mesh.vertices[i].co) for i in tri.vertices]
                normal = (pts[1]-pts[0]).cross(pts[2]-pts[0])
                if normal.length < 1e-8:
                    continue
                normal.normalize()
                if len(mesh.polygons)==1 and normal.dot(sum(pts,Vector())) < 0:
                    pts.reverse()
                    normal.negate()
                groups[surface].append((pts,normal,color))
        assert 0 < len(palette) <= 64 and 'Head' in groups and 'UpperTorso' in groups, (key,len(palette))
        library = item(self.root,key)
        centers = item(library,'Centers')
        surfaces = item(library,'Surfaces')
        for name,tris in sorted(groups.items()):
            coords = [p for tri,_,_ in tris for p in tri]
            assert all(max(p[i] for p in coords)-min(p[i] for p in coords) > .001
                       for i in range(3)), ('Flat mesh',key,name)
            center, source = encode(tris)
            packed(surfaces,name,source)
            item(centers,name,','.join(f'{x:.6f}' for x in center))
        colors = list(palette)+[bytes(3)]*(64-len(palette))
        pixels = b''.join(colors[y//16*8+x//16]+b'\xff' for y in range(128) for x in range(128))
        packed(library,'Pixels',struct.pack('<HH',128,128)+pixels)
        item(library,'Fallback',scene['Fallback'])
        count = sum(len(v) for k,v in groups.items() if not k.startswith('Face'))
        count += max((len(v) for k,v in groups.items() if k.startswith('Face')), default=0)
        print('Costume',key,'max triangles',count,'materials',len(palette),'surfaces',len(groups))

    def finish(self):
        ET.indent(self.xml)
        (ROOT/'src/client/Controllers/RosterMedia.rbxmx').write_bytes(ET.tostring(self.xml,encoding='utf-8'))
        (ROOT/'src/shared/Config/RosterTints.luau').write_text(
            '\n'.join(self.tints+['}','return table.freeze(palettes)','']),encoding='utf-8',newline='\n')
