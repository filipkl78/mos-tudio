# render_arenas.py - renders preview shots of the arenas exported by harness.luau (parts with their Roblox Textures,
# props from the prop pack GLBs) in headless Blender, so the arenas can be looked at before they go into Studio.
#   python render_arenas.py -- <arenas.json> <StealAnEgg dir> <out_dir> [shot,shot,...]
# Roblox -> Blender: (x, y, z) -> (x, -z, y). Textures tile per face in studs like Roblox Textures (StudsPerTile,
# offsets, V = 0 at a side face's top edge so rim lips stay on top); ZIndex 2 overlays (specks, shade) are drawn as
# alpha layers just above the face. Lighting is an approximation of the arena looks, not Roblox's renderer.
import bpy, sys, os, json, math
import mathutils
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
JSON, ROOT, OUT = argv[0], argv[1], argv[2]
ONLY = argv[3].split(",") if len(argv) > 3 and argv[3] else None
os.makedirs(OUT, exist_ok=True)
D = json.load(open(JSON))
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

M = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))           # Roblox -> Blender axes


def to_b(v):
    return Vector((v[0], -v[2], v[1]))


def cf_parts(cf):
    p = Vector(cf[0:3])
    R = Matrix((cf[3:6], cf[6:9], cf[9:12]))
    return p, R


# ---------------------------------------------------------------- materials
IMG = {}


def image(tex):
    """rbxassetid://tex/<name> -> textures/<name>.png"""
    name = tex.split("/")[-1]
    if name not in IMG:
        path = os.path.join(ROOT, "textures", name + ".png")
        IMG[name] = bpy.data.images.load(path) if os.path.exists(path) else None
    return IMG[name]


MATS = {}


def mat_tex(tex, overlay):
    key = (tex, overlay)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(("ovl_" if overlay else "tex_") + tex.split("/")[-1])
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.85
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = image(tex)
    t.interpolation = "Closest"
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if overlay:
        nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            m.blend_method = "BLEND"
    MATS[key] = m
    return m


def mat_plain():
    if "plain" not in MATS:
        m = bpy.data.materials.new("plain")
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.8
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
        MATS["plain"] = m
    return MATS["plain"]


def mat_neon():
    if "neon" not in MATS:
        m = bpy.data.materials.new("neon")
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
        nt.links.new(a.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.6
        MATS["neon"] = m
    return MATS["neon"]


# ---------------------------------------------------------------- part faces
# face name -> (normal axis, sign, U axis, V axis) in the part's local space; V runs down from the top edge on sides
FACES = {
    "Top": (1, 1, (0, 1), (2, 1)), "Bottom": (1, -1, (0, 1), (2, -1)),
    "Right": (0, 1, (2, -1), (1, -1)), "Left": (0, -1, (2, 1), (1, -1)),
    "Back": (2, 1, (0, 1), (1, -1)), "Front": (2, -1, (0, -1), (1, -1)),
}
BUCKETS = {}


def bucket(key, mat):
    if key not in BUCKETS:
        BUCKETS[key] = {"mat": mat, "v": [], "f": [], "uv": [], "col": []}
    return BUCKETS[key]


def add_face(bk, corners, uvs, col):
    i = len(bk["v"])
    bk["v"].extend(corners)
    bk["f"].append((i, i + 1, i + 2, i + 3))
    bk["uv"].extend(uvs)
    bk["col"].extend([col] * 4)


def srgb2lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


for P in D["parts"]:
    p, R = cf_parts(P["cf"])
    sx, sy, sz = P["size"]
    half = (sx / 2, sy / 2, sz / 2)
    col = tuple(srgb2lin(c) for c in P["color"]) + (1.0,)
    texs = {}
    for t in P["tex"]:
        texs.setdefault(t["face"], []).append(t)
    neon = P["mat"] == "Neon"
    for fname, (ax, sg, (ua, us), (va, vs)) in FACES.items():
        # four corners of the face in local space, ordered (u0,v0) (u1,v0) (u1,v1) (u0,v1)
        def corner(su, sv, lift=0.0):
            c = [0.0, 0.0, 0.0]
            c[ax] = sg * (half[ax] + lift)
            c[ua] = us * su * half[ua]
            c[va] = vs * sv * half[va]
            w = p + R @ Vector(c)
            return to_b(w)
        quad_s = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        corners = [corner(a, b) for a, b in quad_s]
        # orient so the quad normal points outward
        n_world = to_b(R @ Vector([sg if i == ax else 0 for i in range(3)])) - to_b(Vector((0, 0, 0)))
        e1, e2 = corners[1] - corners[0], corners[3] - corners[0]
        flip = e1.cross(e2).dot(n_world) < 0
        lst = texs.get(fname, [])
        base = [t for t in lst if t["z"] <= 1]
        over = [t for t in lst if t["z"] > 1]
        dims_u, dims_v = 2 * half[ua], 2 * half[va]

        def uvs_for(t):
            out = []
            for (a, b) in quad_s:
                u = ((a + 1) / 2 * dims_u + t["ou"]) / t["su"]
                v = ((b + 1) / 2 * dims_v + t["ov"]) / t["sv"]
                out.append((u, -v))
            return out
        order = [0, 3, 2, 1] if flip else [0, 1, 2, 3]
        if base and image(base[0]["tex"]) is not None:
            bk = bucket(("tex", base[0]["tex"]), mat_tex(base[0]["tex"], False))
            uv = uvs_for(base[0])
            add_face(bk, [corners[i] for i in order], [uv[i] for i in order], col)
        else:
            bk = bucket("neon" if neon else "plain", mat_neon() if neon else mat_plain())
            add_face(bk, [corners[i] for i in order], [(0, 0)] * 4, col)
        for k, t in enumerate(over):
            if image(t["tex"]) is None:
                continue
            lc = [corner(a, b, 0.03 * (k + 1)) for a, b in quad_s]
            bk = bucket(("ovl", t["tex"]), mat_tex(t["tex"], True))
            uv = uvs_for(t)
            add_face(bk, [lc[i] for i in order], [uv[i] for i in order], col)

for key, bk in BUCKETS.items():
    me = bpy.data.meshes.new(str(key))
    me.from_pydata([tuple(v) for v in bk["v"]], [], bk["f"])
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            uvl.data[li].uv = bk["uv"][vi]
            ca.data[li].color = bk["col"][vi]
    me.materials.append(bk["mat"])
    ob = bpy.data.objects.new(str(key), me)
    scn.collection.objects.link(ob)
print("part faces:", sum(len(b["f"]) for b in BUCKETS.values()), flush=True)

# ---------------------------------------------------------------- props from the GLB packs
atlas = bpy.data.images.load(os.path.join(ROOT, "assets", "stud_atlas.png"))
pm = bpy.data.materials.new("PropPrev")
pm.use_nodes = True
pn = pm.node_tree
pb = pn.nodes["Principled BSDF"]
pb.inputs["Roughness"].default_value = .8
t2 = pn.nodes.new("ShaderNodeTexImage"); t2.image = atlas; t2.interpolation = "Closest"
vc = pn.nodes.new("ShaderNodeVertexColor")
mx = pn.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1
pn.links.new(t2.outputs["Color"], mx.inputs[6]); pn.links.new(vc.outputs["Color"], mx.inputs[7])
pn.links.new(mx.outputs[2], pb.inputs["Base Color"])
MESH = {}
for pack, glb in (("Meadow_Assets", "props/Meadow_Assets.glb"), ("Candy_Assets", "props/Candy_Assets.glb")):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, glb))
    new = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update()
    for o in new:
        if o.type == "MESH":
            me = o.data.copy()
            me.transform(o.matrix_world)                 # bake to the voxel model's own Z-up space
            if me.color_attributes:
                vc.layer_name = me.color_attributes[0].name
            me.materials.clear()
            me.materials.append(pm)
            MESH[(pack, o.name.split(".")[0])] = me
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
n = 0
HEIGHT = {}
for Pr in D["props"]:
    key = (Pr["pack"], Pr["mesh"])
    me = MESH.get(key)
    if not me:
        continue
    if key not in HEIGHT:
        zs = [v.co.z for v in me.vertices]
        HEIGHT[key] = max(zs) - min(zs)
    p, R = cf_parts(Pr["cf"])
    sy = Pr["size"][1]
    bottom = p + R @ Vector((0, -sy / 2, 0))
    s = sy / HEIGHT[key] if HEIGHT[key] > 0 else 1
    ob = bpy.data.objects.new(Pr["mesh"], me)
    scn.collection.objects.link(ob)
    rot = M @ R @ M.transposed()
    ob.matrix_world = Matrix.Translation(to_b(bottom)) @ rot.to_4x4() @ Matrix.Scale(s, 4)
    n += 1
print("props placed:", n, flush=True)

# ---------------------------------------------------------------- light, world, shots
scn.render.engine = "CYCLES"                             # CPU path tracing: EEVEE on software GL is far slower here
scn.cycles.device = "CPU"
scn.cycles.samples = int(os.environ.get("SAMPLES", "24"))
scn.cycles.use_denoising = True
scn.cycles.max_bounces = 3
scn.cycles.diffuse_bounces = 2
scn.cycles.glossy_bounces = 1
scn.cycles.transparent_max_bounces = 6
scn.render.threads_mode = "AUTO"
scn.view_settings.view_transform = "Standard"
scn.view_settings.look = "None"
scn.render.resolution_x, scn.render.resolution_y = 1600, 900
scn.render.resolution_percentage = int(os.environ.get("PCT", "100"))
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.2
sun.data.angle = math.radians(2)
scn.collection.objects.link(sun)
w = bpy.data.worlds.new("W")
scn.world = w
w.use_nodes = True
bg = w.node_tree.nodes["Background"]
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scn.collection.objects.link(cam)
scn.camera = cam
cam.data.clip_end = 6000
cam.data.lens = 18

SHOTS = {
    # name: (camera pos (Roblox), look-at (Roblox), sky colour, sun yaw deg, sun elevation deg)
    "meadow_lane": ((0, 6, 70), (0, -14, 330), (.52, .74, .98), 200, 58),
    "meadow_aerial": ((-330, 175, 150), (25, -10, 400), (.52, .74, .98), 200, 58),
    "meadow_cliffside": ((300, 120, 120), (-60, -10, 420), (.52, .74, .98), 200, 58),
    "candy_lane": ((0, 6, 700), (0, -14, 960), (.98, .78, .9), 200, 60),
    "candy_aerial": ((-330, 175, 760), (25, -10, 1060), (.98, .80, .92), 200, 60),
    "overview": ((-700, 520, -150), (0, -20, 760), (.6, .78, .98), 200, 58),
    "canyon_meadow": ((0, 10, 80), (0, -4, 340), (.5, .74, .98), 200, 58),
    "canyon_jungle": ((-18, 8, 600), (12, -6, 860), (.62, .82, .9), 200, 58),
    "pastel_aerial": ((-150, 140, 2360), (40, -20, 2560), (.72, .9, .94), 200, 60),
    "farm_aerial": ((-330, 175, 1200), (25, -10, 1450), (.52, .74, .98), 200, 58),
    "candyland_aerial": ((-330, 175, 1780), (25, -10, 2030), (.98, .80, .92), 200, 60),
    "spawn_aerial": ((-260, 260, -520), (0, -24, -170), (.52, .74, .98), 200, 58),
    "hub_overview": ((-900, 1100, -1100), (0, -24, 0), (.52, .74, .98), 200, 58),
    "hub_close": ((-420, 330, -420), (20, -24, 20), (.52, .74, .98), 200, 58),
    "hub_ground": ((-30, 6, -150), (120, 0, 120), (.52, .74, .98), 200, 58),
    "spawn_ground": ((0, 4, -120), (0, 4, -260), (.52, .74, .98), 200, 58),
    "spawn_plots": ((40, 30, -60), (-210, -10, -220), (.52, .74, .98), 200, 58),
}
for name, (cp, la, sky, syaw, selev) in SHOTS.items():
    if ONLY and name not in ONLY:
        continue
    bg.inputs[0].default_value = sky + (1,)
    bg.inputs[1].default_value = 0.85
    sun.rotation_euler = (math.radians(90 - selev), 0, math.radians(syaw))
    cam.location = to_b(cp)
    d = to_b(la) - to_b(cp)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scn.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("shot", name, flush=True)
