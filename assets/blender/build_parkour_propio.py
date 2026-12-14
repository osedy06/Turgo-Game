# Piezas del parkour de Turbo Chaos 3D, 100 % propias (modeladas por código con bpy).
# Reemplazan las piezas que salían del parkour.glb generado con IA.
# Cada pieza se exporta a assets/parkour/propio/<pieza>.glb en METROS, con el origen abajo
# al centro y el largo sobre el eje X (Blender: +Z arriba; glTF lo pasa a +Y arriba).
# Uso: python3 build_parkour_propio.py   (o blender -b -P build_parkour_propio.py)
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "parkour", "propio"))
os.makedirs(OUT, exist_ok=True)
M = {}


def mat(name, rgb, rough=0.5, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = tuple(c ** 2.2 for c in rgb)  # colores escritos en sRGB -> lineal
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M.clear()
    M.update({
        "steel": mat("Acero", (0.42, 0.44, 0.47), 0.45, 0.85),
        "dark": mat("AceroOscuro", (0.09, 0.09, 0.1), 0.6, 0.6),
        "yellow": mat("AmarilloObra", (0.95, 0.62, 0.05), 0.45, 0.3),
        "black": mat("NegroFranja", (0.03, 0.03, 0.03), 0.6, 0.1),
        "wood": mat("Tablon", (0.42, 0.27, 0.13), 0.85, 0.0),
        "rubber": mat("Caucho", (0.04, 0.04, 0.045), 0.9, 0.0),
        "red": mat("RojoSeñal", (0.8, 0.07, 0.05), 0.4, 0.2),
        "white": mat("BlancoSeñal", (0.92, 0.92, 0.9), 0.4, 0.1),
        "asphalt": mat("Asfalto", (0.12, 0.12, 0.13), 0.85, 0.0),
        "rust": mat("Oxido", (0.38, 0.17, 0.08), 0.8, 0.35),
        "light": mat("Foco", (1.0, 0.85, 0.5), 0.2, 0.0, 4.0),
    })


def _link(bm, name, material, bevel=0.0, segs=2, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(material)
    if bevel > 0:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(40)
        mod.harden_normals = False
    for p in me.polygons:
        p.use_smooth = smooth
    if smooth:
        try:
            o.data.set_sharp_from_angle(angle=math.radians(35))
        except Exception:
            pass
    return o


def box(loc, size, material, bevel=0.02, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if rot is not None:
        bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    return _link(bm, "box", material, bevel)


def tube(p0, p1, r, material, segs=10, cap=True):
    """Tubo redondo entre dos puntos."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    if L < 1e-5:
        return None
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, segments=segs, radius1=r, radius2=r, depth=L)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(p0 + p1) * 0.5, verts=bm.verts)
    return _link(bm, "tube", material, 0.0, smooth=True)


def ring(center, axis, radius, r, material, segs=48, rsegs=12):
    bm = bmesh.new()
    # toro: barrido de un círculo
    for i in range(segs):
        pass
    o = None
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=r, major_segments=segs,
                                     minor_segments=rsegs, location=center)
    o = bpy.context.active_object
    q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = q
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    bm.free()
    return o


def prism_from_profile(profile_xz, y0, y1, material, bevel=0.0, smooth=False):
    """Extruye un perfil cerrado (puntos x,z) a lo largo de Y desde y0 hasta y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in profile_xz]
    b = [bm.verts.new((x, y1, z)) for x, z in profile_xz]
    n = len(profile_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _link(bm, "prism", material, bevel, smooth=smooth)


def corrugated_wall(x0, x1, y, z0, z1, depth, pitch, material, outward):
    """Pared corrugada de contenedor: perfil trapezoidal a lo largo de X, en el plano y=cte."""
    pts = []
    x = x0
    s = 1.0 if outward > 0 else -1.0
    while x < x1 - 1e-4:
        p = min(pitch, x1 - x)
        pts += [(x, 0.0), (x + p * 0.18, depth * s), (x + p * 0.5, depth * s), (x + p * 0.68, 0.0)]
        x += p
    pts.append((x1, 0.0))
    bm = bmesh.new()
    lo = [bm.verts.new((px, y + py, z0)) for px, py in pts]
    hi = [bm.verts.new((px, y + py, z1)) for px, py in pts]
    for i in range(len(pts) - 1):
        f = bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
    # cara trasera (espesor) para que no se vea hueca
    lo2 = [bm.verts.new((px, y - 0.03 * s, z0)) for px, _ in (pts[0], pts[-1])]
    hi2 = [bm.verts.new((px, y - 0.03 * s, z1)) for px, _ in (pts[0], pts[-1])]
    bm.faces.new((lo2[1], lo2[0], hi2[0], hi2[1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if (f.normal.y > 0) != (s > 0) and abs(f.normal.y) > 0.3 and len(f.verts) == 4 and f.calc_center_median().y * s > y * s - 0.001:
            f.normal_flip()
    return _link(bm, "wall", material)


def corrugated_wall_x(x, y0, y1, z0, z1, depth, pitch, material, outward):
    """Igual pero para las caras de los extremos (plano x=cte, corrugado a lo largo de Y)."""
    o = corrugated_wall(y0, y1, 0.0, z0, z1, depth, pitch, material, outward)
    o.data.transform(Matrix.Rotation(-math.pi * 0.5, 4, "Z"))
    o.data.transform(Matrix.Translation((x, 0, 0)))
    return o


def finish(name):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    # origen abajo al centro
    bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
    mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
    mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    off = Vector(((mn.x + mx.x) * 0.5, (mn.y + mx.y) * 0.5, mn.z))
    o.data.transform(Matrix.Translation(-off - o.location))
    o.location = (0, 0, 0)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("%-20s %6d tris  size x=%.2f y(alto)=%.2f z=%.2f" % (name, tris, mx.x - mn.x, mx.z - mn.z, mx.y - mn.y))


# ---------------------------------------------------------------- piezas

def contenedor(name, color, L=12.19, W=2.44, H=2.59):
    reset()
    paint = mat("Pintura_" + name, color, 0.55, 0.35)
    hx, hy = L * 0.5, W * 0.5
    post = 0.16
    # postes de esquina y vigas del marco
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (hx - post * 0.5), sy * (hy - post * 0.5), H * 0.5), (post, post, H - 0.02), paint, 0.015)
            # esquineros (cantoneras ISO) arriba y abajo con hueco
            for z in (0.09, H - 0.09):
                box((sx * (hx - 0.09), sy * (hy - 0.09), z), (0.18, 0.18, 0.18), M["dark"], 0.012)
                box((sx * (hx - 0.005), sy * (hy - 0.09), z), (0.02, 0.1, 0.06), M["black"], 0.0)
                box((sx * (hx - 0.09), sy * (hy - 0.005), z), (0.1, 0.02, 0.06), M["black"], 0.0)
    for sy in (-1, 1):
        for z, h in ((0.12, 0.24), (H - 0.08, 0.16)):
            box((0, sy * (hy - 0.08), z), (L - 0.36, 0.16, h), paint, 0.015)
    for sx in (-1, 1):
        box((sx * (hx - 0.08), 0, H - 0.08), (0.16, W - 0.36, 0.16), paint, 0.015)
        box((sx * (hx - 0.08), 0, 0.12), (0.16, W - 0.36, 0.24), paint, 0.015)
    # paredes laterales corrugadas
    for sy in (-1, 1):
        corrugated_wall(-hx + 0.16, hx - 0.16, sy * (hy - 0.07), 0.24, H - 0.16, 0.045, 0.28, paint, sy)
    # frente corrugado
    corrugated_wall_x(-(hx - 0.07), -(hy - 0.16), hy - 0.16, 0.24, H - 0.16, 0.04, 0.28, paint, -1)
    # techo con nervios
    box((0, 0, H - 0.04), (L - 0.3, W - 0.3, 0.05), paint, 0.0)
    n = int(L / 0.45)
    for i in range(n):
        x = -hx + 0.3 + (L - 0.6) * (i + 0.5) / n
        box((x, 0, H - 0.005), (0.16, W - 0.34, 0.03), paint, 0.008)
    # piso y travesaños inferiores
    box((0, 0, 0.2), (L - 0.3, W - 0.3, 0.06), M["wood"], 0.0)
    for i in range(int(L / 0.6)):
        x = -hx + 0.3 + i * 0.6
        box((x, 0, 0.06), (0.1, W - 0.3, 0.12), M["dark"], 0.006)
    # bolsillos de montacargas
    for sx in (-1.6, 1.6):
        for sy in (-1, 1):
            box((sx, sy * (hy - 0.06), 0.1), (0.36, 0.06, 0.12), M["black"], 0.0)
    # puertas traseras: dos hojas con paneles, 4 barras de cierre con levas
    xd = hx - 0.06
    for sy in (-1, 1):
        box((xd, sy * (W * 0.25 - 0.08) , H * 0.5 + 0.04), (0.05, W * 0.5 - 0.22, H - 0.42), paint, 0.01)
        for k in range(4):
            z = 0.45 + k * (H - 0.9) / 3.0
            box((xd + 0.03, sy * (W * 0.25 - 0.08), z), (0.03, W * 0.5 - 0.3, 0.07), paint, 0.006)
        for k, yy in enumerate((0.18, 0.52)):
            y = sy * yy
            tube((xd + 0.08, y, 0.3), (xd + 0.08, y, H - 0.3), 0.025, M["steel"], 10)
            for z in (0.4, H * 0.5, H - 0.4):
                box((xd + 0.08, y, z), (0.06, 0.08, 0.1), M["steel"], 0.01)
            box((xd + 0.12, y + 0.06 * sy, 1.15), (0.04, 0.16, 0.05), M["steel"], 0.01)
        # bisagras
        for z in (0.5, H * 0.5, H - 0.5):
            box((xd + 0.03, sy * (hy - 0.14), z), (0.06, 0.06, 0.18), M["steel"], 0.008)
    finish(name)


def contenedor_lp(name, color, L=12.19, W=2.44, H=2.59):
    """Versión liviana (para los núcleos de las torres, donde hay miles): misma silueta."""
    reset()
    paint = mat("Pintura_" + name.replace("_lp", ""), color, 0.55, 0.35)
    hx, hy = L * 0.5, W * 0.5
    box((0, 0, H * 0.5), (L - 0.1, W - 0.1, H - 0.1), paint, 0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (hx - 0.08), sy * (hy - 0.08), H * 0.5), (0.16, 0.16, H), M["dark"], 0.0)
    for sy in (-1, 1):
        for z in (0.1, H - 0.08):
            box((0, sy * (hy - 0.04), z), (L, 0.1, 0.18), paint, 0.0)
        for i in range(10):
            x = -hx + 0.6 + i * (L - 1.2) / 9
            box((x, sy * (hy - 0.02), H * 0.5), (0.5, 0.06, H - 0.4), paint, 0.0)
    for sy in (-1, 1):
        for yy in (0.18, 0.52):
            box((hx, sy * yy, H * 0.5), (0.06, 0.05, H - 0.5), M["steel"], 0.0)
    finish(name)


def pila_contenedores():
    reset()
    cols = [(0.72, 0.18, 0.08), (0.08, 0.3, 0.6), (0.12, 0.45, 0.2), (0.85, 0.55, 0.08), (0.55, 0.55, 0.58)]
    L, W, H = 6.06, 2.44, 2.59
    for lvl in range(5):
        paint = mat("PilaColor%d" % lvl, cols[lvl], 0.55, 0.35)
        ang = (0.06 if lvl % 2 else -0.05) + (0.02 * lvl)
        rot = Matrix.Rotation(ang, 4, "Z")
        z0 = lvl * H
        hx, hy = L * 0.5, W * 0.5
        # caja con marco y corrugado simplificado (paredes con nervios)
        for sx in (-1, 1):
            for sy in (-1, 1):
                p = rot @ Vector((sx * (hx - 0.08), sy * (hy - 0.08), 0))
                box((p.x, p.y, z0 + H * 0.5), (0.16, 0.16, H - 0.02), paint, 0.012, rot)
                for z in (0.09, H - 0.09):
                    box((p.x, p.y, z0 + z), (0.18, 0.18, 0.18), M["dark"], 0.01, rot)
        box((0, 0, z0 + H * 0.5), (L - 0.2, W - 0.2, H - 0.3), paint, 0.01, rot)
        for i in range(int(L / 0.28)):
            x = -hx + 0.2 + i * 0.28
            for sy in (-1, 1):
                p = rot @ Vector((x, sy * (hy - 0.08), 0))
                box((p.x, p.y, z0 + H * 0.5), (0.12, 0.05, H - 0.4), paint, 0.006, rot)
        for i in range(int(W / 0.28)):
            y = -hy + 0.2 + i * 0.28
            for sx in (-1, 1):
                p = rot @ Vector((sx * (hx - 0.08), y, 0))
                box((p.x, p.y, z0 + H * 0.5), (0.05, 0.12, H - 0.4), paint, 0.006, rot)
        for sy in (-1, 1):
            p = rot @ Vector((hx + 0.02, sy * 0.4, 0))
            tube((p.x, p.y, z0 + 0.3), (p.x, p.y, z0 + H - 0.3), 0.025, M["steel"], 8)
    finish("pila_contenedores")


def viga_i(L=4.0, H=0.6, W=0.36, name="viga_i"):
    reset()
    tf, tw = 0.04, 0.025
    prof = [(-W / 2, 0), (W / 2, 0), (W / 2, tf), (tw / 2, tf), (tw / 2, H - tf), (W / 2, H - tf), (W / 2, H),
            (-W / 2, H), (-W / 2, H - tf), (-tw / 2, H - tf), (-tw / 2, tf), (-W / 2, tf)]
    o = prism_from_profile(prof, -L / 2, L / 2, M["rust"], 0.006)
    o.data.transform(Matrix.Rotation(math.pi * 0.5, 4, "Z"))  # largo sobre X
    # rigidizadores y placas de unión con pernos
    for x in [-L / 2 + 0.25 + i * (L - 0.5) / 4 for i in range(5)]:
        for sy in (-1, 1):
            box((x, sy * (W / 4 + tw / 4), H / 2), (0.02, W / 2 - tw / 2 - 0.01, H - 2 * tf), M["rust"], 0.004)
    for sx in (-1, 1):
        x = sx * (L / 2 - 0.2)
        for sy in (-1, 1):
            box((x, sy * (tw / 2 + 0.012), H / 2), (0.34, 0.02, H * 0.7), M["steel"], 0.004)
            for bx in (-0.1, 0.1):
                for bz in (-0.15, 0.0, 0.15):
                    tube((x + bx, sy * (tw / 2 + 0.02), H / 2 + bz), (x + bx, sy * (tw / 2 + 0.045), H / 2 + bz), 0.018, M["dark"], 6)
    finish(name)


def viga_reticulada(L=10.0, H=1.6, W=1.0):
    reset()
    y = M["yellow"]
    r = 0.06
    for sy in (-1, 1):
        for z in (r, H - r):
            tube((-L / 2, sy * (W / 2 - r), z), (L / 2, sy * (W / 2 - r), z), r, y, 12)
    n = 10
    for i in range(n + 1):
        x = -L / 2 + L * i / n
        for sy in (-1, 1):
            tube((x, sy * (W / 2 - r), r), (x, sy * (W / 2 - r), H - r), r * 0.7, y, 10)
            if i < n:
                x2 = -L / 2 + L * (i + 1) / n
                a, b = (r, H - r) if i % 2 == 0 else (H - r, r)
                tube((x, sy * (W / 2 - r), a), (x2, sy * (W / 2 - r), b), r * 0.55, y, 8)
        for z in (r, H - r):
            tube((x, -(W / 2 - r), z), (x, W / 2 - r, z), r * 0.55, y, 8)
        if i < n:
            x2 = -L / 2 + L * (i + 1) / n
            tube((x, -(W / 2 - r), r), (x2, W / 2 - r, r), r * 0.45, y, 8)
            tube((x, -(W / 2 - r), H - r), (x2, W / 2 - r, H - r), r * 0.45, y, 8)
    # nodos (cartelas)
    for i in range(n + 1):
        x = -L / 2 + L * i / n
        for sy in (-1, 1):
            for z in (r, H - r):
                box((x, sy * (W / 2 - r), z), (0.2, 0.03, 0.2), y, 0.01)
    finish("viga_reticulada")


def andamio(W=1.2, H=4.0, D=1.1):
    reset()
    s = M["steel"]
    r = 0.03
    pts = [(sx * W / 2, sy * D / 2) for sx in (-1, 1) for sy in (-1, 1)]
    for x, y in pts:
        tube((x, y, 0.08), (x, y, H), r, s, 8)
        box((x, y, 0.04), (0.16, 0.16, 0.02), M["dark"], 0.004)
        tube((x, y, 0.0), (x, y, 0.08), 0.015, M["dark"], 6)
    for z in (0.15, H / 2, H - 0.05):
        for sy in (-1, 1):
            tube((-W / 2, sy * D / 2, z), (W / 2, sy * D / 2, z), r * 0.8, s, 6)
        for sx in (-1, 1):
            tube((sx * W / 2, -D / 2, z), (sx * W / 2, D / 2, z), r * 0.8, s, 6)
    # crucetas en X en los lados largos
    for sy in (-1, 1):
        for z0, z1 in ((0.15, H / 2), (H / 2, H - 0.05)):
            tube((-W / 2, sy * D / 2, z0), (W / 2, sy * D / 2, z1), r * 0.6, M["yellow"], 6)
            tube((W / 2, sy * D / 2, z0), (-W / 2, sy * D / 2, z1), r * 0.6, M["yellow"], 6)
    # abrazaderas
    for x, y in pts:
        for z in (0.15, H / 2, H - 0.05):
            box((x, y, z), (0.08, 0.08, 0.07), M["dark"], 0.008)
    # tablones arriba y a media altura
    for z in (H / 2 + 0.05, H + 0.03):
        for k in range(4):
            yy = -D / 2 + 0.14 + k * (D - 0.28) / 3
            box((0, yy, z), (W + 0.2, 0.24, 0.04), M["wood"], 0.01)
    finish("andamio")


def plataforma(L=11.0, W=9.5, H=4.2, baranda=False):
    reset()
    s = M["steel"]
    # cubierta de rejilla con marco
    box((0, 0, H - 0.15), (L, W, 0.3), M["dark"], 0.03)
    for i in range(int(L / 0.25)):
        x = -L / 2 + 0.12 + i * 0.25
        box((x, 0, H + 0.01), (0.04, W - 0.1, 0.03), s, 0.0)
    for sy in (-1, 1):
        box((0, sy * (W / 2 - 0.1), H - 0.2), (L, 0.2, 0.4), M["yellow"], 0.02)
        # franjas de peligro
        for k in range(int(L / 0.6)):
            x = -L / 2 + 0.3 + k * 0.6
            box((x, sy * (W / 2 + 0.005), H - 0.2), (0.25, 0.01, 0.38), M["black"], 0.0, Matrix.Rotation(0.6, 4, "Y"))
    # patas con riostras
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (L / 2 - 0.5), sy * (W / 2 - 0.5)
            box((x, y, (H - 0.3) / 2), (0.35, 0.35, H - 0.3), s, 0.02)
            box((x, y, 0.04), (0.8, 0.8, 0.08), M["dark"], 0.01)
    for sy in (-1, 1):
        y = sy * (W / 2 - 0.5)
        tube((-L / 2 + 0.5, y, 0.4), (L / 2 - 0.5, y, H - 0.5), 0.07, s)
        tube((L / 2 - 0.5, y, 0.4), (-L / 2 + 0.5, y, H - 0.5), 0.07, s)
    for sx in (-1, 1):
        x = sx * (L / 2 - 0.5)
        tube((x, -W / 2 + 0.5, 0.4), (x, W / 2 - 0.5, H - 0.5), 0.07, s)
    if baranda:
        top = H
        for sy in (-1, 1):
            y = sy * (W / 2 - 0.15)
            tube((-L / 2 + 0.1, y, top + 1.1), (L / 2 - 0.1, y, top + 1.1), 0.05, M["yellow"])
            tube((-L / 2 + 0.1, y, top + 0.55), (L / 2 - 0.1, y, top + 0.55), 0.035, M["yellow"])
            for k in range(9):
                x = -L / 2 + 0.1 + k * (L - 0.2) / 8
                tube((x, y, top), (x, y, top + 1.1), 0.045, M["yellow"])
            box((0, y, top + 0.08), (L, 0.04, 0.16), M["yellow"], 0.005)
        # barandas cortas en un extremo + foco
        x = L / 2 - 0.15
        tube((x, -W / 2 + 0.15, top + 1.1), (x, W / 2 - 0.15, top + 1.1), 0.05, M["yellow"])
        for k in range(7):
            y = -W / 2 + 0.15 + k * (W - 0.3) / 6
            tube((x, y, top), (x, y, top + 1.1), 0.045, M["yellow"])
        tube((x, W / 2 - 0.15, top + 1.1), (x, W / 2 - 0.15, top + 3.0), 0.06, s)
        box((x - 0.15, W / 2 - 0.15, top + 3.0), (0.4, 0.25, 0.22), M["dark"], 0.02)
        box((x - 0.36, W / 2 - 0.15, top + 3.0), (0.02, 0.2, 0.16), M["light"], 0.0)
    finish("plataforma_baranda" if baranda else "plataforma")


def truss_column(x, y, z0, z1, w, mat_, r=0.07, step=1.6):
    pts = [(x + sx * w / 2, y + sy * w / 2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for px, py in pts:
        tube((px, py, z0), (px, py, z1), r, mat_, 10)
    n = max(1, int((z1 - z0) / step))
    for i in range(n):
        za = z0 + (z1 - z0) * i / n
        zb = z0 + (z1 - z0) * (i + 1) / n
        for k in range(4):
            a, b = pts[k], pts[(k + 1) % 4]
            tube((a[0], a[1], za), (b[0], b[1], za), r * 0.5, mat_, 6)
            if i % 2 == 0:
                tube((a[0], a[1], za), (b[0], b[1], zb), r * 0.45, mat_, 6)
            else:
                tube((b[0], b[1], za), (a[0], a[1], zb), r * 0.45, mat_, 6)


def truss_jib(y0, y1, z, w, h, mat_, r=0.06, step=1.5):
    """Pluma triangular a lo largo de Y."""
    pb = [(-w / 2, z), (w / 2, z)]
    top = (0.0, z + h)
    for px, pz in pb:
        tube((px, y0, pz), (px, y1, pz), r, mat_, 10)
    tube((top[0], y0, top[1]), (top[0], y1, top[1]), r, mat_, 10)
    n = max(1, int(abs(y1 - y0) / step))
    for i in range(n + 1):
        y = y0 + (y1 - y0) * i / n
        tube((pb[0][0], y, z), (pb[1][0], y, z), r * 0.5, mat_, 6)
        for px, pz in pb:
            tube((px, y, pz), (top[0], y, top[1]), r * 0.5, mat_, 6)
        if i < n:
            y2 = y0 + (y1 - y0) * (i + 1) / n
            for px, pz in pb:
                tube((px, y, pz), (top[0], y2, top[1]), r * 0.4, mat_, 6)


def grua():
    reset()
    y_, s = M["yellow"], M["steel"]
    H = 13.2
    # base con estabilizadores y contrapeso de concreto
    box((0, 0, 0.3), (2.6, 2.6, 0.6), M["dark"], 0.04)
    for a in (0, 1, 2, 3):
        rot = Matrix.Rotation(a * math.pi / 2 + math.pi / 4, 4, "Z")
        p = rot @ Vector((3.2, 0, 0))
        box((p.x / 2, p.y / 2, 0.25), (4.6, 0.4, 0.4), y_, 0.03, rot)
        box((p.x, p.y, 0.1), (0.9, 0.9, 0.2), M["dark"], 0.02)
    for k in range(4):
        box((0, 0, 0.75 + k * 0.32), (2.2, 2.2, 0.3), mat("Concreto", (0.55, 0.55, 0.52), 0.9), 0.03)
    truss_column(0, 0, 0.6, H, 1.6, y_)
    # corona giratoria y cabina
    box((0, 0, H + 0.3), (2.2, 2.2, 0.6), y_, 0.05)
    tube((0, 0, H), (0, 0, H + 0.2), 1.0, M["dark"], 24)
    box((1.4, 1.0, H + 0.4), (1.3, 1.5, 1.5), y_, 0.08)
    box((2.06, 1.0, H + 0.6), (0.02, 1.3, 0.8), mat("Vidrio", (0.2, 0.35, 0.45), 0.05, 0.5), 0.0)
    # torre de punta
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube((sx * 0.7, sy * 0.7, H + 0.6), (0, 0, H + 4.6), 0.07, y_)
    # pluma (Y+) y contrapluma (Y-)
    jib = 18.6 * 0.66
    cjib = 18.6 - jib
    truss_jib(0.0, jib, H + 0.6, 1.2, 1.3, y_)
    box((0, -cjib * 0.5, H + 0.75), (1.4, cjib, 0.3), y_, 0.03)
    for k in range(4):
        box((0, -cjib + 0.6 + k * 0.62, H + 1.35), (1.8, 0.55, 0.9), mat("Concreto", (0.55, 0.55, 0.52), 0.9), 0.03)
    tube((0, 0, H + 4.6), (0, jib * 0.7, H + 1.9), 0.035, s, 6)
    tube((0, 0, H + 4.6), (0, jib, H + 1.9), 0.03, s, 6)
    tube((0, 0, H + 4.6), (0, -cjib + 0.3, H + 0.9), 0.035, s, 6)
    # carro, cable y gancho
    yc = jib * 0.62
    box((0, yc, H + 0.45), (1.0, 0.8, 0.25), M["dark"], 0.03)
    tube((0, yc, H + 0.35), (0, yc, H - 5.0), 0.02, s, 6)
    box((0, yc, H - 5.2), (0.5, 0.25, 0.4), M["red"], 0.04)
    ring((0, yc, H - 5.7), (1, 0, 0), 0.22, 0.06, s, 24, 8)
    for k in range(int(jib / 1.0)):
        if k % 2 == 0:
            box((0.62, k * 1.0 + 0.5, H + 0.6), (0.02, 1.0, 0.18), M["red"], 0.0)
    finish("grua")


def loop_pista():
    """Rizo vertical con rampas de entrada y salida, montado en estructura de acero."""
    reset()
    R, W, T = 5.8, 5.0, 0.35
    SHIFT = W + 0.6
    a = M["asphalt"]
    # banda del rizo: barrido de un perfil rectangular por un círculo con desplazamiento lateral
    segs = 96
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        t = i / segs
        ang = -math.pi / 2 + t * 2 * math.pi
        off = (t - 0.5) * SHIFT  # el rizo se corre de lado para que entrada y salida no choquen
        cx, cz = R * math.cos(ang), R + 0.4 + R * math.sin(ang)
        n = Vector((math.cos(ang), 0, math.sin(ang)))
        row = []
        for (py, pr) in ((-W / 2, 0), (W / 2, 0), (W / 2, T), (-W / 2, T)):
            p = Vector((cx, py + off, cz)) + n * pr
            row.append(bm.verts.new(p))
        rows.append(row)
    for i in range(segs):
        for k in range(4):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 4], rows[i + 1][(k + 1) % 4], rows[i + 1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _link(bm, "loopband", a, 0.0, smooth=True)
    o.data.transform(Matrix.Translation((0, 0, 0)))
    # bordillos rojo/blanco en los bordes del rizo
    for i in range(segs):
        ang0 = -math.pi / 2 + 2 * math.pi * i / segs
        ang1 = -math.pi / 2 + 2 * math.pi * (i + 1) / segs
        o0 = (i / segs - 0.5) * SHIFT
        o1 = ((i + 1) / segs - 0.5) * SHIFT
        for sy in (-1, 1):
            p0 = Vector((R * math.cos(ang0), sy * (W / 2 + 0.12) + o0, R + 0.4 + R * math.sin(ang0)))
            p1 = Vector((R * math.cos(ang1), sy * (W / 2 + 0.12) + o1, R + 0.4 + R * math.sin(ang1)))
            tube(p0, p1, 0.16, M["red"] if i % 2 else M["white"], 8)
    # rampas de entrada y salida
    for sx in (-1, 1):
        L = 7.2
        prof = [(0, 0), (sx * L, 0), (sx * L, 0.12), (0, 0.4 + T)]
        yo = -sx * SHIFT * 0.5
        pr = prism_from_profile(prof, yo - W / 2, yo + W / 2, a)
        for k in range(8):
            x0, x1 = sx * L * k / 8, sx * L * (k + 1) / 8
            z0 = 0.4 + T - (0.28 + T) * k / 8
            z1 = 0.4 + T - (0.28 + T) * (k + 1) / 8
            for sy in (-1, 1):
                tube((x0, yo + sy * (W / 2 + 0.12), z0), (x1, yo + sy * (W / 2 + 0.12), z1), 0.16, M["red"] if k % 2 else M["white"], 8)
    # estructura de soporte
    s = M["steel"]
    for sy in (-1, 1):
        y = sy * (W / 2 + SHIFT / 2 + 0.6)
        for k in range(12):
            ang = 2 * math.pi * k / 12
            p = Vector((R * math.cos(ang), y, R + 0.4 + R * math.sin(ang)))
            tube((0, y, R + 0.4), p, 0.09, s)
            q = Vector((R * math.cos(ang + math.pi / 6), y, R + 0.4 + R * math.sin(ang + math.pi / 6)))
            tube(p, q, 0.12, s)
        tube((0, y, 0), (0, y, R + 0.4), 0.25, s)
        tube((-R, y, 0), (0, y, R + 0.4), 0.16, s)
        tube((R, y, 0), (0, y, R + 0.4), 0.16, s)
        box((0, y, R + 0.4), (0.8, 0.5, 0.8), M["yellow"], 0.05)
    yy = W / 2 + SHIFT / 2 + 0.6
    tube((0, -yy, R + 0.4), (0, yy, R + 0.4), 0.22, M["yellow"])
    for sx in (-R, 0, R):
        box((sx, 0, 0.05), (1.4, 2 * yy + 1.0, 0.1), M["dark"], 0.02)
    finish("loop")


def kicker(L=13.7, W=7.7, H=7.9):
    """Rampa de salto curva (cuarto de tubo) sobre estructura de andamio."""
    reset()
    a = M["asphalt"]
    segs = 40
    T = 0.3
    prof_top = []
    for i in range(segs + 1):
        t = i / segs
        x = -L / 2 + L * t
        z = H * (t ** 2.2) * 0.92 + 0.2
        prof_top.append((x, z))
    bm = bmesh.new()
    rows = []
    for x, z in prof_top:
        rows.append([bm.verts.new((x, y, zz)) for y, zz in ((-W / 2, z), (W / 2, z), (W / 2, z - T), (-W / 2, z - T))])
    for i in range(segs):
        for k in range(4):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 4], rows[i + 1][(k + 1) % 4], rows[i + 1][k]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _link(bm, "kickband", a, 0.0, smooth=True)
    for i in range(segs):
        (x0, z0), (x1, z1) = prof_top[i], prof_top[i + 1]
        for sy in (-1, 1):
            tube((x0, sy * (W / 2 + 0.1), z0 + 0.05), (x1, sy * (W / 2 + 0.1), z1 + 0.05), 0.14,
                 M["red"] if (i // 2) % 2 else M["white"], 8)
    # labio metálico y chevrons
    x, z = prof_top[-1]
    box((x - 0.1, 0, z + 0.02), (0.25, W, 0.08), M["steel"], 0.02)
    for k in range(5):
        xx = -L / 2 + 2.0 + k * 1.8
        zz = H * (((xx + L / 2) / L) ** 2.2) * 0.92 + 0.2
        for sy in (-1, 1):
            box((xx, sy * 0.9, zz + 0.01), (0.25, 1.6, 0.02), M["yellow"], 0.0,
                Matrix.Rotation(sy * 0.6, 4, "Z"))
    # andamiaje debajo
    s = M["steel"]
    for k in range(1, 7):
        xx = -L / 2 + L * k / 7
        zz = H * ((k / 7) ** 2.2) * 0.92 + 0.2 - T
        for sy in (-1, 0, 1):
            tube((xx, sy * (W / 2 - 0.3), 0), (xx, sy * (W / 2 - 0.3), zz), 0.08, s)
        tube((xx, -(W / 2 - 0.3), zz * 0.5), (xx, W / 2 - 0.3, zz * 0.5), 0.05, s)
        if k > 1:
            xp = -L / 2 + L * (k - 1) / 7
            zp = H * (((k - 1) / 7) ** 2.2) * 0.92 + 0.2 - T
            for sy in (-1, 1):
                tube((xp, sy * (W / 2 - 0.3), 0.1), (xx, sy * (W / 2 - 0.3), zz - 0.1), 0.05, M["yellow"])
    box((0, 0, 0.05), (L, W, 0.1), M["dark"], 0.02)
    finish("kicker")


if __name__ == "__main__":
    contenedor("contenedor_a", (0.75, 0.2, 0.07))
    contenedor("contenedor_b", (0.07, 0.28, 0.58))
    contenedor("contenedor_c", (0.13, 0.42, 0.2))
    contenedor_lp("contenedor_a_lp", (0.75, 0.2, 0.07))
    contenedor_lp("contenedor_b_lp", (0.07, 0.28, 0.58))
    contenedor_lp("contenedor_c_lp", (0.13, 0.42, 0.2))
    pila_contenedores()
    viga_i()
    viga_reticulada()
    andamio()
    plataforma()
    plataforma(L=12.3, W=9.9, H=4.2, baranda=True)
    grua()
    loop_pista()
    kicker()
