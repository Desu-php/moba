"""Run in Blender on Katon-Review.blend after flames.py. No place edits.

Render the four continuous flows from the approved scene. Alpha is kept
straight for Roblox. Only the short seam is blended, in premultiplied RGBA.
The camera looks down -Z. The mouth on all four tracks is (-5.9, .2).
"""
from pathlib import Path
import importlib.util
import sys
import xml.etree.ElementTree as ET
import bpy
import numpy as np

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "build"
OUT = BUILD / "katon-casts-480"
OUT.mkdir(exist_ok=True,parents=True)
spec = importlib.util.spec_from_file_location('costume', ROOT/'assets/madara/model/export_runtime.py')
encoder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(encoder)
sc = bpy.context.scene
marks = sorted(m.frame for m in sc.timeline_markers)
assert len(marks)==11 and sc.render.fps==24 and sc.frame_end==1016
frames,overlap = 30,5
w,h = 480,288
shots = (("FireBreath",1,26),("FireLine",6,30),("FireFront",7,31),("ObitoRanbu",9,36))
r = sc.render
r.film_transparent = True
r.image_settings.media_type = 'IMAGE'
r.image_settings.file_format = 'PNG'
r.image_settings.color_mode = 'RGBA'
r.image_settings.color_depth = '8'
r.dither_intensity = 0
r.resolution_x,r.resolution_y,r.resolution_percentage = w,h,100
sc.camera.data.ortho_scale = 12.8
sc.camera.location = (.18,.2,64)
sc.cycles.samples = 20
# Unlink the gallery, labels and floor reflections but keep the animated
# fire and airborne cinders. Parent .blend remains unchanged.
for o in list(sc.objects):
    if o.type=='CAMERA': continue
    if (any(c.name.startswith('00  ') for c in o.users_collection)
        or o.location.z>=15 or o.name.startswith('Heat haze')):
        bpy.data.objects.remove(o,do_unlink=True)

def render(frame):
    target = OUT/f"{frame:04d}.png"
    if '--repack' not in sys.argv or not target.exists():
        sc.frame_set(frame)
        r.filepath = str(target)
        bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(str(target),check_existing=False)
    im.alpha_mode = 'CHANNEL_PACKED'
    im.colorspace_settings.name = 'Non-Color'
    data = np.empty(w*h*4,dtype=np.float32)
    im.pixels.foreach_get(data)
    bpy.data.images.remove(im)
    rgba = data.reshape(h,w,4)[::-1].copy()
    assert .018 < rgba[:,:,3].mean() < .6
    assert rgba[:,:3,3].mean()<.01 and rgba[:,-1:,3].mean()<.04
    return rgba

def cycle(start):
    data = np.stack([render(start+i) for i in range(frames+overlap)])
    for i in range(overlap):
        a,b = data[frames+i],data[i]
        k = (i+1)/(overlap+1)
        aa,ab = a[:,:,3:]*(1-k),b[:,:,3:]*k
        b[:,:,:3] = (a[:,:,:3]*aa+b[:,:,:3]*ab)/np.maximum(aa+ab,1e-7)
        b[:,:,3:] = aa+ab
    rgba = np.rint(data[:frames]*255).astype(np.uint8)
    rgba[rgba[...,3]==0]=0
    assert len({f.tobytes() for f in rgba})==frames
    # 2 by 3 frames per page, no resampling in the client.
    return rgba.reshape(5,3,2,h,w,4).transpose(0,1,3,2,4,5).reshape(5,3*h,2*w,4)

base = ET.parse(BUILD/'KatonMedia.rbxmx')
folder = base.getroot().find("Item")
assert not any(v.text=="Casts" for v in folder.iter('string'))
casts = encoder.item(folder,"Casts")
for name,chapter,offset in shots:
    start = marks[chapter-1]+offset
    assert start+frames+overlap<=marks[chapter]
    for i,sheet in enumerate(cycle(start)):
        encoder.packed(casts,name+str(i),sheet.tobytes())
    print('Baked',name,start,frames)
ET.indent(base)
base.write(BUILD/'KatonRuntime.rbxmx',encoding='utf-8')
