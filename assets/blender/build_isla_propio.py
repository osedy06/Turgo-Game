# Parte 46: isla flotante de roca con pasto y cascada, 100 % propia (bpy).
# Sale en assets/parkour/propio/isla_flotante.glb (metros, origen abajo al centro).
# Uso: python3 build_isla_propio.py
import bpy, bmesh, math, random, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_parkour_propio as bpp
from build_parkour_propio import reset, mat, _link, M
from mathutils import Vector, Matrix, noise


def finish(name):
    # Como bpp.finish, pero el origen queda abajo y CENTRADO EN LA ISLA (no en la caja que
    # incluye la cascada), para que la carretera pase por el medio del pasto
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    mnz = min(v.co.z for v in o.data.vertices)
    o.data.transform(Matrix.Translation((0, 0, -mnz)))
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(bpp.OUT, name + ".glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    print("%-20s %6d tris  pasto a %.2f m sobre el origen" % (name, tris, -mnz))


def roca(R=8.0, H=12.0, seed=3):
    random.seed(seed)
    bm = bmesh.new()
    rings = 10
    segs = 32
    verts = []
    for r in range(rings + 1):
        t = r / rings
        z = -H * t
        rad = R * (1.0 - t ** 1.6) * (1.0 - 0.15 * t) + 0.6
        row = []
        for s in range(segs):
            a = math.tau * s / segs
            p = Vector((math.cos(a), math.sin(a), 0.0))
            n = noise.noise(Vector((p.x * 1.7 + seed, p.y * 1.7, t * 3.0)))
            rr = rad * (1.0 + 0.22 * n + 0.08 * math.sin(a * 5 + t * 7))
            zz = z + (0.0 if r == 0 else 0.9 * noise.noise(Vector((p.x * 3, p.y * 3, t * 5 + 9))))
            row.append(bm.verts.new((p.x * rr, p.y * rr, zz)))
        verts.append(row)
    for r in range(rings):
        for s in range(segs):
            s2 = (s + 1) % segs
            bm.faces.new((verts[r][s], verts[r][s2], verts[r + 1][s2], verts[r + 1][s]))
    bm.faces.new([verts[0][s] for s in range(segs)])
    tip = bm.verts.new((0.0, 0.0, -H - 1.2))
    for s in range(segs):
        bm.faces.new((verts[rings][(s + 1) % segs], verts[rings][s], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _link(bm, "roca", M["roca"], smooth=True), verts


def isla():
    reset()
    M["roca"] = mat("Roca", (0.42, 0.36, 0.3), 0.92, 0.0)
    M["roca2"] = mat("RocaOscura", (0.27, 0.23, 0.2), 0.95, 0.0)
    M["pasto"] = mat("Pasto", (0.3, 0.56, 0.18), 0.85, 0.0)
    M["hoja"] = mat("Arbusto", (0.18, 0.42, 0.14), 0.8, 0.0)
    agua = mat("Cascada", (0.75, 0.92, 1.0), 0.05, 0.0, 0.35)
    agua.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.72
    agua.blend_method = "BLEND"
    agua.use_backface_culling = False
    R = 8.0
    roca(R, 12.0)
    # Pasto encima (disco irregular con borde que cuelga un poco)
    bm = bmesh.new()
    segs = 32
    top = []
    bot = []
    for s in range(segs):
        a = math.tau * s / segs
        n = noise.noise(Vector((math.cos(a) * 1.7 + 3, math.sin(a) * 1.7, 0.0)))
        rr = R * (1.0 + 0.22 * n + 0.08 * math.sin(a * 5)) + 0.35
        top.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, 0.05)))
        bot.append(bm.verts.new((math.cos(a) * rr * 0.97, math.sin(a) * rr * 0.97, -0.7 - 0.4 * abs(math.sin(a * 3)))))
    bm.faces.new(top)
    for s in range(segs):
        s2 = (s + 1) % segs
        bm.faces.new((top[s], bot[s], bot[s2], top[s2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _link(bm, "pasto", M["pasto"], smooth=True)
    # Rocas sueltas y arbustos en la orilla (la carretera pasa por el centro, a lo largo de X)
    random.seed(7)
    for k in range(9):
        a = random.uniform(0, math.tau)
        rr = random.uniform(R * 0.72, R * 0.95)
        x, y = math.cos(a) * rr, math.sin(a) * rr
        if abs(y) < 3.2:
            continue
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=random.uniform(0.7, 1.3), location=(x, y, 0.5))
        o = bpy.context.active_object
        o.scale = (1.0, 1.0, random.uniform(0.6, 1.0))
        o.data.materials.append(M["hoja"] if k % 3 else M["roca2"])
        for p in o.data.polygons:
            p.use_smooth = True
    # Cascada: sale de una poza en el borde (lado +Y) y cae 22 m ensanchándose
    ang = math.radians(70)
    ex, ey = math.cos(ang) * (R + 0.2), math.sin(ang) * (R + 0.2)
    bm = bmesh.new()
    rows = []
    for k in range(13):
        t = k / 12
        z = 0.1 - 22.0 * t
        out = 0.6 + 3.2 * t ** 0.6
        w = 1.4 + 2.2 * t
        cx = ex + math.cos(ang) * out
        cy = ey + math.sin(ang) * out
        tx, ty = -math.sin(ang), math.cos(ang)
        rows.append((bm.verts.new((cx - tx * w, cy - ty * w, z)), bm.verts.new((cx + tx * w, cy + ty * w, z))))
    for k in range(12):
        a0, b0 = rows[k]
        a1, b1 = rows[k + 1]
        bm.faces.new((a0, b0, b1, a1))
    _link(bm, "cascada", agua)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.6, depth=0.2, location=(ex - math.cos(ang) * 1.2, ey - math.sin(ang) * 1.2, 0.12))
    bpy.context.active_object.data.materials.append(agua)
    finish("isla_flotante")


if __name__ == "__main__":
    isla()
