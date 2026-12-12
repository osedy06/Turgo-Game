import bpy
import math
import os
import random
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.65, metallic=0.05, emission=None, emission_strength=0.0, coat=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
        if emission is not None and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def set_smooth(obj, smooth=True):
    if obj.type != "MESH":
        return
    obj.data.polygons.foreach_set("use_smooth", [smooth] * len(obj.data.polygons))
    obj.data.update()


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def add_box(loc, size, mat, rot=(0, 0, 0), bevel_w=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    if bevel_w > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = 2
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32.0)
    set_smooth(obj, True)
    return obj


def add_cyl(loc, r1, r2, depth, mat, rot=(0, 0, 0), segs=12, smooth=True):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj, smooth)
    return obj


def add_ico(loc, radius, scale_v, mat, rot=(0, 0, 0), subdiv=1, jitter=0.14, seed=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc, rotation=rot)
    obj = bpy.context.active_object
    rng = random.Random(seed)
    for v in obj.data.vertices:
        f = 1.0 + rng.uniform(-jitter, jitter)
        v.co.x *= scale_v[0] * f
        v.co.y *= scale_v[1] * f
        v.co.z *= scale_v[2] * f
    obj.data.update()
    assign_mat(obj, mat)
    set_smooth(obj, False)
    return obj


def join_and_export(objs, name, filename, origin_loc=(0.0, 0.0, 0.0)):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    cursor_old = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = Vector(origin_loc)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = cursor_old

    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    print("Exported:", path)


def build_cactus_parts(base_loc, scale_f, m_cactus, m_flower):
    bx, by, bz = base_loc
    parts = []
    # Main ribbed trunk + rounded top cap
    parts.append(add_cyl((bx, by, bz + 1.45 * scale_f), 0.34 * scale_f, 0.30 * scale_f, 2.9 * scale_f, m_cactus, segs=10))
    parts.append(add_ico((bx, by, bz + 2.92 * scale_f), 0.30 * scale_f, (1.0, 1.0, 0.9), m_cactus, subdiv=2, jitter=0.02))
    # Right arm (horizontal elbow + vertical riser + cap)
    parts.append(add_cyl((bx + 0.44 * scale_f, by, bz + 1.45 * scale_f), 0.21 * scale_f, 0.21 * scale_f, 0.65 * scale_f, m_cactus, rot=(0, math.radians(90), 0), segs=10))
    parts.append(add_cyl((bx + 0.72 * scale_f, by, bz + 2.02 * scale_f), 0.22 * scale_f, 0.19 * scale_f, 1.15 * scale_f, m_cactus, segs=10))
    parts.append(add_ico((bx + 0.72 * scale_f, by, bz + 2.60 * scale_f), 0.19 * scale_f, (1.0, 1.0, 0.9), m_cactus, subdiv=2, jitter=0.02))
    # Left arm (slightly higher)
    parts.append(add_cyl((bx - 0.42 * scale_f, by, bz + 1.80 * scale_f), 0.20 * scale_f, 0.20 * scale_f, 0.60 * scale_f, m_cactus, rot=(0, math.radians(90), 0), segs=10))
    parts.append(add_cyl((bx - 0.68 * scale_f, by, bz + 2.28 * scale_f), 0.20 * scale_f, 0.17 * scale_f, 0.95 * scale_f, m_cactus, segs=10))
    parts.append(add_ico((bx - 0.68 * scale_f, by, bz + 2.76 * scale_f), 0.17 * scale_f, (1.0, 1.0, 0.9), m_cactus, subdiv=2, jitter=0.02))
    # Cute desert blossom on top
    parts.append(add_ico((bx, by, bz + 3.24 * scale_f), 0.11 * scale_f, (1.1, 1.1, 0.8), m_flower, subdiv=1, jitter=0.05))
    return parts


# 1. DESERT CACTUS SAGUARO
def build_desert_cactus():
    clear_scene()
    m_cactus = make_mat("Mat_Cactus", (0.20, 0.56, 0.18), roughness=0.78)
    m_flower = make_mat("Mat_Blossom", (0.98, 0.78, 0.12), roughness=0.5, emission=(0.98, 0.78, 0.12), emission_strength=0.45)
    parts = build_cactus_parts((0, 0, 0), 1.0, m_cactus, m_flower)
    join_and_export(parts, "DesertCactus", "desert_cactus.glb")


# 2. WARNING SIGN 3D (Triangular Yellow Caution Sign on Wooden Post!)
def build_warning_sign():
    clear_scene()
    m_wood = make_mat("Mat_PostWood", (0.34, 0.20, 0.10), roughness=0.88)
    m_yellow = make_mat("Mat_SignYellow", (0.99, 0.78, 0.06), roughness=0.32, emission=(0.99, 0.72, 0.04), emission_strength=0.42)
    m_black = make_mat("Mat_SignBlack", (0.05, 0.06, 0.08), roughness=0.45)

    parts = []
    # Wooden post
    parts.append(add_box((0, 0, 1.15), (0.20, 0.20, 2.3), m_wood, bevel_w=0.02))
    # Triangular black backing + yellow sign face (3-sided cylinder rotated upright!)
    parts.append(add_cyl((0, 0.04, 2.45), 1.08, 1.08, 0.12, m_black, rot=(math.radians(90), 0, math.radians(30)), segs=3, smooth=False))
    parts.append(add_cyl((0, 0.0, 2.45), 0.94, 0.94, 0.15, m_yellow, rot=(math.radians(90), 0, math.radians(30)), segs=3, smooth=False))
    # Bold exclamation mark on front & back faces!
    for fy in (-0.09, 0.09):
        parts.append(add_box((0, fy, 2.55), (0.16, 0.05, 0.62), m_black, bevel_w=0.01))
        parts.append(add_box((0, fy, 2.08), (0.17, 0.05, 0.17), m_black, bevel_w=0.01))

    join_and_export(parts, "WarningSign3D", "warning_sign_3d.glb")


# 3. BOULDER CLUSTER (Sculpted Canyon Rocks)
def build_boulder_cluster():
    clear_scene()
    m_rock1 = make_mat("Mat_RockWarm", (0.68, 0.36, 0.20), roughness=0.90)
    m_rock2 = make_mat("Mat_RockDark", (0.48, 0.25, 0.15), roughness=0.92)
    parts = [
        add_ico((0.0, 0.0, 0.68), 0.95, (1.25, 1.05, 0.82), m_rock1, subdiv=2, jitter=0.16, seed=11),
        add_ico((1.05, 0.35, 0.42), 0.62, (1.15, 0.95, 0.78), m_rock2, subdiv=2, jitter=0.18, seed=22),
        add_ico((-0.85, -0.45, 0.35), 0.52, (1.10, 1.15, 0.72), m_rock2, subdiv=1, jitter=0.15, seed=33),
    ]
    join_and_export(parts, "BoulderCluster", "boulder_cluster.glb")


# 4. CANYON MESA FLOATING ISLAND (Stratified Cliff + Sandy Plateau + Cacti + Rocks!)
def build_canyon_mesa_island():
    clear_scene()
    m_cliff_a = make_mat("Mat_CliffA", (0.72, 0.34, 0.18), roughness=0.90)
    m_cliff_b = make_mat("Mat_CliffB", (0.50, 0.23, 0.13), roughness=0.92)
    m_sand = make_mat("Mat_MesaSand", (0.90, 0.68, 0.40), roughness=0.88)
    m_cactus = make_mat("Mat_Cactus", (0.20, 0.56, 0.18), roughness=0.78)
    m_flower = make_mat("Mat_Blossom", (0.98, 0.78, 0.12), roughness=0.5, emission=(0.98, 0.78, 0.12), emission_strength=0.45)

    parts = []
    # Tapered stratified floating canyon island (top surface strictly at Z = 0.0!)
    parts.append(add_cyl((0, 0, -5.8), 1.4, 5.2, 6.2, m_cliff_b, segs=9, smooth=False))
    parts.append(add_cyl((0.2, -0.1, -2.1), 5.4, 6.5, 2.8, m_cliff_a, segs=10, smooth=False))
    parts.append(add_cyl((0, 0, -0.45), 6.6, 6.3, 0.95, m_sand, segs=11, smooth=False))

    # Secondary rocky step plateau on one corner
    parts.append(add_cyl((-3.2, 2.2, 0.65), 2.5, 2.2, 1.35, m_cliff_a, segs=8, smooth=False))
    parts.append(add_cyl((-3.2, 2.2, 1.40), 2.25, 2.1, 0.30, m_sand, segs=8, smooth=False))

    # Sculpted boulders + 2 cacti on top of the floating mesa!
    parts.append(add_ico((2.8, -1.8, 0.55), 0.95, (1.3, 1.0, 0.75), m_cliff_b, subdiv=2, jitter=0.16, seed=41))
    parts.append(add_ico((-1.6, -3.2, 0.42), 0.72, (1.1, 1.2, 0.70), m_cliff_a, subdiv=2, jitter=0.18, seed=42))
    parts.extend(build_cactus_parts((-3.0, 2.1, 1.50), 0.85, m_cactus, m_flower))
    parts.extend(build_cactus_parts((3.2, 1.5, 0.0), 0.72, m_cactus, m_flower))

    join_and_export(parts, "CanyonMesaIsland", "canyon_mesa_island.glb")


# 5. PINE CLUSTER (For Snow, Ice, Forest & Grass Biomes!)
def build_pine_cluster():
    clear_scene()
    m_trunk = make_mat("Mat_Trunk", (0.34, 0.21, 0.12), roughness=0.90)
    m_leaf1 = make_mat("Mat_PineDark", (0.12, 0.44, 0.22), roughness=0.80)
    m_leaf2 = make_mat("Mat_PineLight", (0.18, 0.58, 0.28), roughness=0.78)

    parts = []
    tree_defs = [
        (0.0, 0.0, 1.15, m_leaf1),
        (1.45, 0.65, 0.82, m_leaf2),
        (-1.15, -0.55, 0.70, m_leaf2),
    ]
    for tx, ty, sc, lmat in tree_defs:
        parts.append(add_cyl((tx, ty, 0.55 * sc), 0.22 * sc, 0.16 * sc, 1.1 * sc, m_trunk, segs=8))
        parts.append(add_cyl((tx, ty, 1.55 * sc), 1.15 * sc, 0.08 * sc, 1.65 * sc, lmat, segs=8, smooth=False))
        parts.append(add_cyl((tx, ty, 2.45 * sc), 0.90 * sc, 0.06 * sc, 1.45 * sc, lmat, segs=8, smooth=False))
        parts.append(add_cyl((tx, ty, 3.25 * sc), 0.62 * sc, 0.02 * sc, 1.15 * sc, lmat, segs=8, smooth=False))

    join_and_export(parts, "PineCluster", "pine_cluster.glb")


# 6. CRYSTAL SPIRE (For Lava, Futuristic, Space & Water Biomes!)
def build_crystal_spire():
    clear_scene()
    m_base = make_mat("Mat_Obsidian", (0.10, 0.11, 0.16), roughness=0.55, metallic=0.35)
    m_crys_a = make_mat("Mat_CrystalCyan", (0.04, 0.90, 0.92), roughness=0.14, metallic=0.2, emission=(0.04, 0.90, 0.92), emission_strength=2.2, coat=0.8)
    m_crys_b = make_mat("Mat_CrystalPink", (0.92, 0.18, 0.68), roughness=0.16, metallic=0.2, emission=(0.92, 0.18, 0.68), emission_strength=2.0, coat=0.8)

    parts = [
        add_ico((0, 0, 0.28), 0.95, (1.25, 1.15, 0.45), m_base, subdiv=1, jitter=0.15, seed=71),
        add_cyl((0.0, 0.0, 1.75), 0.45, 0.04, 3.2, m_crys_a, rot=(math.radians(6), math.radians(-5), 0), segs=6, smooth=False),
        add_cyl((0.62, 0.28, 1.15), 0.30, 0.03, 2.1, m_crys_b, rot=(math.radians(-14), math.radians(18), 0), segs=6, smooth=False),
        add_cyl((-0.55, -0.32, 0.95), 0.26, 0.03, 1.75, m_crys_a, rot=(math.radians(18), math.radians(-20), 0), segs=6, smooth=False),
    ]
    join_and_export(parts, "CrystalSpire", "crystal_spire.glb")


if __name__ == "__main__":
    build_desert_cactus()
    build_warning_sign()
    build_boulder_cluster()
    build_canyon_mesa_island()
    build_pine_cluster()
    build_crystal_spire()
    print("PACK 4 BIOMES COMPLETE!")
