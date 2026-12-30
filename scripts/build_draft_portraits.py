"""Render game R15 heads in Blender 5.2, then pack the draft atlas using Node 24."""
from pathlib import Path
from math import radians, sin, cos, tau
import subprocess

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/draft"
# HeroId, horizontal angle, height of focus, framing width, eye surface, background.
SHOTS = [
    ("OrangeNinja", -9, .04, 1.80, 0, "E99940"),
    ("Sasuke", 10, .035, 1.79, 1, "9984CF"),
    ("Nagato", -6, .02, 1.74, 0, "B892C9"),
    ("Obito", -11, .025, 1.73, 3, "9088B6"),
    ("Kakashi", 9, .065, 1.82, 0, "69A9A1"),
    ("Madara", -12, .005, 1.80, 4, "CB654B"),
    ("Guy", 9, .045, 1.82, 0, "57AE74"),
    ("Neji", -10, .025, 1.79, 0, "84ACD4"),
    ("Zabuza", -9, .045, 1.72, 0, "429EA9"),
    ("Itachi", 8, .015, 1.68, 1, "DC5962"),
]
SIDE = 180


def material(name, color, shaded):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    emission = tree.nodes.new("ShaderNodeEmission")
    surface = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(emission.outputs[0], surface.inputs[0])
    emission.inputs[0].default_value = (*color, 1)
    if shaded:
        # Use the costume palette with a cool shadow and a warm upper-left key.
        normal = tree.nodes.new("ShaderNodeNewGeometry")
        dot = tree.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = Vector((-.52, -.65, .55)).normalized()
        tree.links.new(normal.outputs["Normal"], dot.inputs[0])
        ramp = tree.nodes.new("ShaderNodeValToRGB")
        stops = ramp.color_ramp.elements
        stops.remove(stops[1])
        for pos, tint in [(0, (.55, .61, .77)), (.16, (.68, .74, .84)), (.19, (.90, .92, .99)),
                          (.56, (1, 1, 1)), (1, (1.21, 1.13, 1.04))]:
            stop = stops[0] if pos == 0 else stops.new(pos)
            stop.position = pos
            stop.color = (*(a*b for a, b in zip(color, tint)), 1)
        tree.links.new(dot.outputs["Value"], ramp.inputs[0])
        tree.links.new(ramp.outputs[0], emission.inputs[0])
    return mat


def backdrop(camera, width, accent):
    # Two flat rings separate dark hair and armour from the navy card.
    color = [((v/255 + .055)/1.055)**2.4 for v in bytes.fromhex(accent)]
    for i, (radius, strength) in enumerate([(1, .24), (.49, .83), (.478, .32), (.456, .57)]):
        mesh = bpy.data.meshes.new("Ring")
        mesh.from_pydata([(cos(i*tau/128)*radius, sin(i*tau/128)*radius, 0) for i in range(128)],
                         [], [list(range(128))])
        obj = bpy.data.objects.new("Ring", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.rotation_euler = camera.rotation_euler
        obj.scale = (width, width, width)
        obj.location = camera.matrix_world @ Vector((0, -.045*width, -14+i*.05))
        mesh.materials.append(material("Backdrop", [c*strength + .012 for c in color], False))


def render(hero, yaw, height, width, face, accent):
    folder = hero.lower() + "/model" if hero in ("Madara", "Kakashi") else "roster"
    path = ROOT / "assets" / folder / (hero + "-R15.blend")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    with bpy.data.libraries.load(str(path), link=False) as (src, dest):
        dest.objects = src.objects
    paints = {}
    for obj in dest.objects:
        if obj.type != "MESH":
            continue
        tag = obj.get("Surface", "")
        if tag.startswith("Face"):
            if tag != f"Face{face}":
                continue
        elif obj.hide_render or obj.hide_viewport or not obj.get("StudioBody"):
            continue
        obj.hide_render = obj.hide_viewport = False
        scene.collection.objects.link(obj)
        for index, original in enumerate(obj.data.materials):
            if original not in paints:
                paints[original] = material(original.name, original.diffuse_color[:3], True)
            obj.data.materials[index] = paints[original]
    camera = bpy.data.objects.new("Portrait", bpy.data.cameras.new("Portrait"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = width
    direction = Vector((sin(radians(yaw)), -cos(radians(yaw)), .065)).normalized()
    camera.location = Vector((0, -.37, height)) + direction*10
    camera.rotation_euler = (-direction).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.view_layer.update()
    backdrop(camera, width, accent)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 20
    scene.cycles.max_bounces = 0
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.render.resolution_x = scene.render.resolution_y = SIDE
    scene.render.resolution_percentage = 100
    scene.render.dither_intensity = 0
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "TARGA_RAW"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.filepath = str(OUT / (hero + ".tga"))
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for shot in SHOTS:
        render(*shot)
    subprocess.run(["node", "scripts/pack-draft-portraits.mjs", *[shot[0] for shot in SHOTS]],
                   cwd=ROOT, check=True)
