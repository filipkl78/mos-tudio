# preview_glb.py - re-import an exported prop pack GLB and render a close contact sheet of chosen props, the way
# Roblox will get them (atlas x vertex colour). Use it to judge shapes up close after voxel_kit.finish().
#   python preview_glb.py -- <pack.glb> <atlas.png> <out.png> [Name,Name,...] [cols]
import bpy, sys, os, math
import mathutils

argv = sys.argv[sys.argv.index("--") + 1:]
GLB, ATLAS, OUT = argv[0], argv[1], argv[2]
NAMES = argv[3].split(",") if len(argv) > 3 and argv[3] else None
COLS = int(argv[4]) if len(argv) > 4 else 4

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
img = bpy.data.images.load(ATLAS)
pm = bpy.data.materials.new("Prev"); pm.use_nodes = True
pn = pm.node_tree; pb = pn.nodes["Principled BSDF"]
t2 = pn.nodes.new("ShaderNodeTexImage"); t2.image = img; t2.interpolation = "Closest"
vc = pn.nodes.new("ShaderNodeVertexColor")
mx = pn.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1
pn.links.new(t2.outputs["Color"], mx.inputs[6]); pn.links.new(vc.outputs["Color"], mx.inputs[7])
pn.links.new(mx.outputs[2], pb.inputs["Base Color"]); pb.inputs["Roughness"].default_value = .8

meshes = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
names = [n for n in (NAMES or sorted(meshes)) if n in meshes]
for o in bpy.data.objects:
    if o.type == "MESH" and o.name not in names:
        o.hide_render = True
objs = []
for n in names:
    o = meshes[n]
    if o.data.color_attributes:
        vc.layer_name = o.data.color_attributes[0].name
    o.data.materials.clear(); o.data.materials.append(pm)
    o.parent = None
    objs.append(o)
bpy.context.view_layer.update()
sizes = [max(o.dimensions) for o in objs]
step = max(sizes) + 6
for i, o in enumerate(objs):
    o.rotation_euler = (math.radians(90), 0, 0)          # glTF Y-up -> Blender Z-up (import keeps the node rotation)
    o.location = ((i % COLS) * step, -(i // COLS) * step, 0)
bpy.context.view_layer.update()
scn = bpy.context.scene
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scn.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
scn.view_settings.view_transform = "Standard"
scn.render.resolution_x, scn.render.resolution_y = 1800, 1200
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); sun.data.energy = 4.0
sun.rotation_euler = (math.radians(45), 0, math.radians(35)); scn.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
rows = (len(objs) + COLS - 1) // COLS
cx, cy = (min(COLS, len(objs)) - 1) * step / 2, -(rows - 1) * step / 2
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(min(COLS, len(objs)) * step * 1.1, rows * step * 1.6)
cam.location = (cx - 60, cy - 100, 80 + max(sizes) * .4)
cam.rotation_euler = (mathutils.Vector((cx, cy, max(sizes) * .35)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scn.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("rendered", names)
