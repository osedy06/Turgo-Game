# Piezas de tuneo para los carros de Turbo Chaos (100 % propias, modeladas por código con bpy).
# Cada pieza se exporta a assets/cars/parts/<pieza>.glb con su origen en el punto de anclaje.
# Ejes de Blender: +Y = frente del carro, +Z = arriba (glTF lo convierte a -Z / +Y en Godot).
# Nombres de material que el juego reemplaza en vivo:
#   Mat_Secondary (color "franja y alerón" del garaje), Mat_Chrome, Mat_Dark, Mat_Neon, Mat_Light, Mat_Rim
# Uso: python3 build_tuning_parts.py   (o blender -b -P build_tuning_parts.py)
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "cars", "parts"))
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global M
    M = {
        "accent": mat("Mat_Secondary", (0.9, 0.2, 0.1), 0.3, 0.3),
        "chrome": mat("Mat_Chrome", (0.8, 0.82, 0.88), 0.15, 0.9),
        "dark": mat("Mat_Dark", (0.05, 0.06, 0.08), 0.6, 0.2),
        "neon": mat("Mat_Neon", (0.2, 0.9, 1.0), 0.2, 0.0, 5.0),
        "light": mat("Mat_Light", (1.0, 0.97, 0.8), 0.2, 0.0, 6.0),
        "rim": mat("Mat_Rim", (0.7, 0.72, 0.78), 0.25, 0.8),
    }


def mat(name, rgb, rough=0.35, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def obj_from_bm(bm, name, material, bevel=0.0, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(material)
    if bevel > 0:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def box(name, loc, size, material, bevel=0.015, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    o = obj_from_bm(bm, name, material, bevel)
    o.location = loc
    o.rotation_euler = rot
    return o


def cyl(name, loc, r, depth, material, verts=16, rot=(0, 0, 0), r2=None, smooth=True, bevel=0.0, caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    o = obj_from_bm(bm, name, material, bevel, smooth)
    o.location = loc
    o.rotation_euler = rot
    return o


def tube(name, pts, r, material, verts=10):
    """Tubo que une una lista de puntos (codos con esferas)."""
    objs = []
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        d = b - a
        o = cyl(name, (a + b) / 2, r, d.length, material, verts)
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        objs.append(o)
    for p in pts[1:-1]:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=verts, v_segments=6, radius=r)
        s = obj_from_bm(bm, name + "_codo", material, 0.0, True)
        s.location = p
    return objs


def export(fname):
    for o in bpy.context.scene.objects:
        for p in o.data.polygons if o.type == "MESH" else []:
            pass
    path = os.path.join(OUT, fname)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True)
    print("exportado", path)


# ---------------------------------------------------------------- Compresor (blower)
def build_blower():
    reset()
    # Base/manifold sobre el capó
    box("Base", (0, 0, 0.04), (0.56, 0.62, 0.08), M["dark"], 0.02)
    # Cuerpo del compresor: caja redondeada cromada con costillas
    box("Carcasa", (0, 0, 0.2), (0.44, 0.52, 0.26), M["chrome"], 0.05)
    for i in range(7):
        y = -0.21 + i * 0.07
        box("Costilla", (0, y, 0.2), (0.48, 0.022, 0.22), M["chrome"], 0.008)
    # Polea y correa al frente
    cyl("Polea", (0, 0.3, 0.17), 0.1, 0.06, M["dark"], 20, (math.pi / 2, 0, 0))
    cyl("PoleaCentro", (0, 0.335, 0.17), 0.035, 0.02, M["chrome"], 12, (math.pi / 2, 0, 0))
    box("Correa", (0, 0.3, 0.06), (0.05, 0.05, 0.22), M["dark"], 0.01)
    # Sombrero de admisión con 3 bocas (pintado del color secundario)
    box("Sombrero", (0, 0.02, 0.4), (0.5, 0.46, 0.14), M["accent"], 0.04)
    for x in (-0.15, 0.0, 0.15):
        cyl("Boca", (x, 0.12, 0.49), 0.062, 0.12, M["dark"], 14)
        cyl("BocaAro", (x, 0.12, 0.555), 0.07, 0.02, M["chrome"], 14)
        cyl("Mariposa", (x, 0.12, 0.54), 0.048, 0.01, M["neon"], 12)
    # Pernos
    for x in (-0.24, 0.24):
        for y in (-0.26, 0.26):
            cyl("Perno", (x, y, 0.1), 0.018, 0.03, M["chrome"], 8)
    export("blower.glb")


# ---------------------------------------------------------------- Alerón GT
def build_wing():
    reset()
    # Soportes cuello de cisne
    for x in (-0.42, 0.42):
        tube("Soporte", [(x, 0.05, 0.0), (x, 0.0, 0.26), (x, -0.12, 0.42), (x, -0.2, 0.46)], 0.03, M["dark"], 10)
        box("Pie", (x, 0.05, 0.01), (0.1, 0.16, 0.03), M["dark"], 0.01)
    # Perfil alar (loft de un perfil aerodinámico)
    foil = [(0.22, 0.0), (0.12, 0.035), (-0.05, 0.03), (-0.2, 0.005), (-0.2, -0.008), (-0.05, -0.012), (0.12, -0.01), (0.22, 0.0)][:-1]
    bm = bmesh.new()
    rings = []
    for x in (-0.95, 0.95):
        rings.append([bm.verts.new((x, -0.2 + yy, 0.5 + zz - (yy * 0.12))) for yy, zz in foil])
    n = len(foil)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "Ala", M["accent"], 0.008, True)
    # Gurney flap y placas laterales
    box("Gurney", (0, -0.41, 0.545), (1.9, 0.02, 0.05), M["dark"], 0.005)
    for x in (-0.97, 0.97):
        box("Placa", (x, -0.2, 0.5), (0.025, 0.5, 0.26), M["dark"], 0.01)
        box("PlacaNeon", (x * 1.012, -0.2, 0.42), (0.006, 0.42, 0.03), M["neon"], 0.0)
    export("gt_wing.glb")


# ---------------------------------------------------------------- Barra de luces
def build_lightbar():
    reset()
    for x in (-0.5, 0.5):
        box("Soporte", (x, 0, 0.05), (0.06, 0.12, 0.1), M["dark"], 0.01)
    box("Carcasa", (0, 0, 0.14), (1.22, 0.14, 0.12), M["dark"], 0.03)
    for i in range(6):
        x = -0.5 + i * 0.2
        box("Foco", (x, 0.072, 0.14), (0.16, 0.01, 0.08), M["light"], 0.008)
        box("Rejilla", (x, 0.08, 0.14), (0.005, 0.006, 0.085), M["chrome"], 0.0)
    for x in (-0.64, 0.64):
        cyl("Faro", (x, 0.02, 0.16), 0.07, 0.1, M["chrome"], 16, (math.pi / 2, 0, 0))
        cyl("FaroLuz", (x, 0.075, 0.16), 0.055, 0.02, M["light"], 16, (math.pi / 2, 0, 0))
    export("light_bar.glb")


# ---------------------------------------------------------------- Defensa tubular
def build_bullbar():
    reset()
    # origen = centro del parachoques al nivel del piso
    tube("Marco", [(-0.62, 0.0, 0.18), (-0.62, 0.04, 0.6), (-0.5, 0.06, 0.72), (0.5, 0.06, 0.72), (0.62, 0.04, 0.6), (0.62, 0.0, 0.18)], 0.04, M["dark"], 12)
    tube("Travesano", [(-0.62, 0.05, 0.42), (0.62, 0.05, 0.42)], 0.035, M["dark"], 12)
    for x in (-0.22, 0.22):
        tube("Vertical", [(x, 0.06, 0.2), (x, 0.08, 0.72)], 0.03, M["chrome"], 10)
    box("Cubrecarter", (0, -0.12, 0.16), (1.1, 0.34, 0.04), M["chrome"], 0.01, (0.35, 0, 0))
    for x in (-0.42, 0.42):
        cyl("Faro", (x, 0.1, 0.78), 0.075, 0.09, M["dark"], 16, (math.pi / 2, 0, 0))
        cyl("FaroLuz", (x, 0.15, 0.78), 0.06, 0.015, M["light"], 16, (math.pi / 2, 0, 0))
    box("Gancho", (0, 0.1, 0.3), (0.14, 0.06, 0.08), M["accent"], 0.01)
    export("bullbar.glb")


# ---------------------------------------------------------------- Escapes laterales
def build_exhaust(side):
    reset()
    s = 1 if side == "r" else -1
    # tubo a lo largo del estribo; la punta sale hacia atrás (-Y)
    cyl("Tubo", (0, 0, 0), 0.07, 1.0, M["chrome"], 16, (math.pi / 2, 0, 0))
    cyl("Punta", (0, -0.56, 0), 0.085, 0.14, M["chrome"], 16, (math.pi / 2, 0, 0), r2=0.07)
    cyl("PuntaHueco", (0, -0.63, 0), 0.06, 0.012, M["dark"], 16, (math.pi / 2, 0, 0))
    cyl("Llama", (0, -0.635, 0), 0.04, 0.005, M["neon"], 12, (math.pi / 2, 0, 0))
    # protector térmico con ranuras (hacia afuera)
    box("Protector", (s * 0.045, 0.05, 0.02), (0.03, 0.7, 0.12), M["dark"], 0.012)
    for i in range(6):
        box("Ranura", (s * 0.062, -0.22 + i * 0.1, 0.02), (0.006, 0.05, 0.08), M["chrome"], 0.0)
    # entrada al chasis (codo hacia dentro)
    tube("Colector", [(0, 0.5, 0), (-s * 0.12, 0.6, 0.06)], 0.06, M["chrome"], 12)
    export(f"side_exhaust_{side}.glb")


# ---------------------------------------------------------------- Rin de 5 rayos (radio 1, mira a +X)
def build_rim():
    reset()
    # aro hueco (sin tapas) con labio exterior, para que se vean los rayos
    bm = bmesh.new()
    segs = 32
    outer = [bm.verts.new((0.0, math.cos(i * 2 * math.pi / segs), math.sin(i * 2 * math.pi / segs))) for i in range(segs)]
    inner = [bm.verts.new((0.04, 0.86 * math.cos(i * 2 * math.pi / segs), 0.86 * math.sin(i * 2 * math.pi / segs))) for i in range(segs)]
    back = [bm.verts.new((-0.06, math.cos(i * 2 * math.pi / segs), math.sin(i * 2 * math.pi / segs))) for i in range(segs)]
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((outer[i], outer[j], inner[j], inner[i]))
        bm.faces.new((back[i], back[j], outer[j], outer[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "Aro", M["rim"], 0.0, True)
    cyl("Fondo", (-0.03, 0, 0), 0.9, 0.04, M["dark"], 32, (0, math.pi / 2, 0))
    for i in range(5):
        a = i * 2 * math.pi / 5
        o = box("Rayo", (0.03, math.cos(a) * 0.5, math.sin(a) * 0.5), (0.07, 0.2, 0.82), M["rim"], 0.02)
        o.rotation_euler = (a - math.pi / 2, 0, 0)
    cyl("Centro", (0.05, 0, 0), 0.24, 0.08, M["chrome"], 20, (0, math.pi / 2, 0))
    cyl("CentroNeon", (0.095, 0, 0), 0.13, 0.02, M["neon"], 20, (0, math.pi / 2, 0))
    for i in range(5):
        a = i * 2 * math.pi / 5 + math.pi / 5
        cyl("Tuerca", (0.08, math.cos(a) * 0.17, math.sin(a) * 0.17), 0.035, 0.05, M["chrome"], 6, (0, math.pi / 2, 0))
    export("rim_tuner.glb")


build_blower()
build_wing()
build_lightbar()
build_bullbar()
build_exhaust("l")
build_exhaust("r")
build_rim()
