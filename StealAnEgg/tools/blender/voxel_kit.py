# voxel_kit.py - shared builder for studded voxel biome props (headless Blender 4.x / 5.x).
# Same method as every zone the throw course shipped with (taiga_props.py, sift_assets.py, ...):
#   * a prop is a dict of voxels {(x, y, z): (r, g, b)}, z is up, 1 voxel = 1 stud (G(unit=2) for big scenery)
#   * only exposed faces become quads; top faces map to the stud cell of the atlas, every other face to the plain
#     bevelled cell, so each block reads as a brick with one square stud on top
#   * colour = vertex colour x atlas; the atlas' flat cell is 0.82 grey, so colours are pre-boosted by 1 / 0.82
#   * origin bottom-centre, one MeshPart per prop, all props of a biome in ONE GLB
# Use from a biome script:
#   import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__)))
#   import voxel_kit as vk
#   vk.setup(atlas_png)  ...  g = vk.G(1, seed); g.box(...); ...  vk.finish({"Name": g, ...}, out_dir, "Biome_Props")
import bpy, os, math, random, json
import mathutils

BOOST = 1 / 0.82


class G:
    """A voxel grid. unit = studs per voxel (1 for props, 2 for mountains / big landmarks)."""

    def __init__(s, unit=1, seed=1):
        s.v, s.u, s.r = {}, unit, random.Random(seed)

    def put(s, x, y, z, c, j=0.05):                    # j = per-voxel brightness jitter (+-5% reads as natural)
        k = 1 + s.r.uniform(-j, j)
        s.v[(x, y, z)] = tuple(min(255, a * k) for a in c)

    def box(s, x0, y0, z0, x1, y1, z1, pal, j=0.05):   # inclusive bounds; pal = colour or list picked at random
        pal = pal if isinstance(pal, list) else [pal]
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                for z in range(z0, z1 + 1):
                    s.put(x, y, z, s.r.choice(pal), j)

    def blob(s, cx, cy, cz, rx, ry, rz, colfn, rough=0.25):
        """Rough ellipsoid. colfn(x, y, z, t) with t = -1 at the underside .. 1 at the top (use shade())."""
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                for z in range(int(cz - rz - 1), int(cz + rz + 2)):
                    d = ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 + ((z + .5 - cz) / rz) ** 2
                    if d <= 1 - rough * s.r.random():
                        s.put(x, y, z, colfn(x, y, z, (z + .5 - cz) / rz))

    def drop(s, x, y, z):
        s.v.pop((x, y, z), None)


def H(h):
    """'4cb23a' -> (76, 178, 58)"""
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def shade(pal):
    """4-tone palette [under, main, lit, top] -> colfn for G.blob (darker underneath, lit on top)."""
    def f(x, y, z, t):
        i = 0 if t < -0.35 else 1 if t < 0.25 else 2 if t < 0.7 else 3
        return pal[i]
    return f


def trunk(g, h, w=2, pal=((138, 90, 50), (106, 66, 36)), base_flare=True):
    """Square trunk w x w, a darker ring every 3 voxels, optional root flare."""
    for z in range(h):
        for x in range(w):
            for y in range(w):
                g.put(x, y, z, pal[1] if z % 3 == 0 else pal[0])
    if base_flare:
        for (x, y) in ((-1, 0), (w, w - 1), (0, w), (w - 1, -1)):
            g.put(x, y, 0, pal[1])


def vnoise(rng, n, per):
    """Smooth tileable value noise, n x n samples with `per` lattice cells (for heightmaps)."""
    grid = [[rng.random() for _ in range(per + 1)] for _ in range(per + 1)]
    out = [[0.0] * n for _ in range(n)]
    for j in range(n):
        for i in range(n):
            u, v = i / n * per, j / n * per
            a, b = int(u), int(v); fu, fv = u - a, v - b
            fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
            top = grid[b][a] * (1 - fu) + grid[b][a + 1] * fu
            bot = grid[b + 1][a] * (1 - fu) + grid[b + 1][a + 1] * fu
            out[j][i] = top * (1 - fv) + bot * fv
    return out


def heightmap_mountain(seed, n=40, peak=44, peaks=3, bands=None, cap=None, unit=2):
    """Noise-heightmap voxel mountain (the Deep Dark / Nether / Warped method). bands = list of colours bottom->top,
    cap = colour for the top voxel of each column (snow, grass, nylium...). Returns a G with unit=2 by default."""
    rng = random.Random(seed)
    g = G(unit, seed)
    bands = bands or [H("6c7179"), H("8d939c"), H("aab0b8")]
    n1, n2 = vnoise(rng, n, 3), vnoise(rng, n, 7)
    centres = [(rng.uniform(.3, .7) * n, rng.uniform(.3, .7) * n, rng.uniform(.6, 1.0)) for _ in range(peaks)]
    for y in range(n):
        for x in range(n):
            m = 0
            for cx, cy, a in centres:
                d = math.hypot(x - cx, y - cy) / (n * .5)
                m = max(m, a * max(0, 1 - d) ** 1.4)
            h = int(peak * m * (0.75 + 0.35 * n1[y][x] + 0.15 * n2[y][x]))
            for z in range(h):
                g.put(x - n // 2, y - n // 2, z, bands[min(len(bands) - 1, int(z / max(1, peak) * len(bands)))], 0.04)
            if cap and h > 0:
                g.put(x - n // 2, y - n // 2, h, cap, 0.02)
    return g


# ---------------------------------------------------------------- mesh building
DIRS = [((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
        ((-1, 0, 0), [(0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)]),
        ((0, 1, 0), [(1, 1, 0), (0, 1, 0), (0, 1, 1), (1, 1, 1)]),
        ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
        ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
        ((0, 0, -1), [(0, 1, 0), (1, 1, 0), (1, 0, 0), (0, 0, 0)])]
E = 0.5 / 256                                           # half-pixel inset in the 256 px wide atlas
UV_STUD = [(0 + E, E), (.5 - E, E), (.5 - E, 1 - E), (0 + E, 1 - E)]
UV_SIDE = [(.5 + E, E), (1 - E, E), (1 - E, 1 - E), (.5 + E, 1 - E)]
_IMG = None
_MAT = None


def setup(atlas_png):
    """Load the 256x128 stud atlas (left half = stud, right half = plain bevelled cell) and make the material."""
    global _IMG, _MAT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _IMG = bpy.data.images.load(atlas_png)
    _MAT = bpy.data.materials.new("StudVC"); _MAT.use_nodes = True
    nt = _MAT.node_tree; bsdf = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = _IMG; tx.interpolation = "Closest"
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])   # glTF baseColorTexture; COLOR_0 multiplies in Roblox
    bsdf.inputs["Roughness"].default_value = 0.85


def build(name, g):
    vox = g.v
    if not vox:
        raise ValueError(name + " has no voxels")
    xs = [k[0] for k in vox]; ys = [k[1] for k in vox]; zs = [k[2] for k in vox]
    ox = (min(xs) + max(xs) + 1) / 2; oy = (min(ys) + max(ys) + 1) / 2; oz = min(zs)
    verts, faces, cols, uvs = [], [], [], []
    for (x, y, z), c in vox.items():
        for (dx, dy, dz), quad in DIRS:
            if (x + dx, y + dy, z + dz) in vox:
                continue
            base = len(verts)
            for qx, qy, qz in quad:
                verts.append(((x + qx - ox) * g.u, (y + qy - oy) * g.u, (z + qz - oz) * g.u))
            faces.append([base, base + 1, base + 2, base + 3])
            cols.append(c)
            uvs.append(UV_STUD if dz == 1 else UV_SIDE)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces); me.update()
    uvl = me.uv_layers.new(name="UVMap")
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for poly, c, uv in zip(me.polygons, cols, uvs):
        cc = [min(1.0, v / 255 * BOOST) for v in c] + [1.0]
        for i, li in enumerate(poly.loop_indices):
            ca.data[li].color = cc
            uvl.data[li].uv = uv[i]
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    me.materials.append(_MAT)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def finish(specs, out_dir, pack_name, max_tris=20000, preview=True, cols=5, spacing=26.0):
    """Build every G in specs, export <pack_name>.glb (+ stats json, + preview png). Returns stats.
    Roblox hard limit is 20,000 tris per MeshPart; anything over max_tris raises so it is never shipped."""
    os.makedirs(out_dir, exist_ok=True)
    objs, stats = [], {}
    for name, g in specs.items():
        ob = build(name, g)
        d = ob.dimensions
        tris = len(ob.data.polygons) * 2
        if tris > max_tris:
            raise ValueError(f"{name}: {tris} tris > {max_tris}; split it or use G(unit=2)")
        objs.append(ob)
        stats[name] = {"tris": tris, "size": [round(d.x, 2), round(d.y, 2), round(d.z, 2)]}
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    glb = os.path.join(out_dir, pack_name + ".glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_normals=True, export_draco_mesh_compression_enable=False,
                              export_vertex_color="ACTIVE")
    json.dump(stats, open(os.path.join(out_dir, pack_name.lower() + "_stats.json"), "w"), indent=1)
    if preview:
        render_preview(objs, os.path.join(out_dir, pack_name.lower() + "_preview.png"), cols, spacing)
    print("STATS", json.dumps(stats))
    return stats


def render_preview(objs, path, cols=5, spacing=26.0):
    """EEVEE contact sheet with texture x vertex colour, orthographic 3/4 view. LOOK at it before importing."""
    pm = bpy.data.materials.new("Prev"); pm.use_nodes = True
    pn = pm.node_tree; pb = pn.nodes["Principled BSDF"]
    t2 = pn.nodes.new("ShaderNodeTexImage"); t2.image = _IMG; t2.interpolation = "Closest"
    vc = pn.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    mx = pn.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
    mx.inputs["Factor"].default_value = 1
    pn.links.new(t2.outputs["Color"], mx.inputs[6]); pn.links.new(vc.outputs["Color"], mx.inputs[7])
    pn.links.new(mx.outputs[2], pb.inputs["Base Color"])
    pb.inputs["Roughness"].default_value = .8
    step = max(spacing, max(max(o.dimensions.x, o.dimensions.y) for o in objs) + 4)
    for i, o in enumerate(objs):
        o.data.materials[0] = pm
        o.location = ((i % cols) * step, (i // cols) * step, 0)
    scn = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scn.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scn.view_settings.view_transform = "Standard"
    scn.render.resolution_x, scn.render.resolution_y = 2000, 1300
    w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .7, .9, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30)); scn.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
    rows = (len(objs) + cols - 1) // cols
    cx, cy = (min(cols, len(objs)) - 1) * step / 2, (rows - 1) * step / 2
    cam.data.type = "ORTHO"; cam.data.ortho_scale = max(cols, rows) * step * 1.25
    cam.location = (cx - 70, cy - 120, 110)
    cam.rotation_euler = (mathutils.Vector((cx, cy, 2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scn.render.filepath = path
    bpy.ops.render.render(write_still=True)
