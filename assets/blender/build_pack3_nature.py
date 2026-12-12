import bpy
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.65, metallic=0.04, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def set_smooth(obj):
    if obj.type != "MESH":
        return
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    obj.data.update()


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def add_cone(loc, r1, r2, depth, mat, segs=10):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj)
    return obj


def add_sphere(loc, radius, mat, scale=(1, 1, 1), segs=14, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_smooth(obj)
    return obj


def add_ico(loc, radius, mat, scale=(1, 1, 1), subdiv=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_smooth(obj)
    return obj


def join_and_export(objs, name, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    cursor_old = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = Vector((0, 0, 0))
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = cursor_old
    set_smooth(res)

    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    print("Exported:", path)


# =========================================================================
# 1. STYLIZED LAYERED PINE TREE (Board 2!)
# =========================================================================
def build_stylized_pine():
    clear_scene()
    m_trunk = make_mat("Mat_Bark", (0.14, 0.06, 0.025), roughness=0.90)
    m_g1 = make_mat("Mat_PineDark", (0.04, 0.24, 0.05), roughness=0.68)
    m_g2 = make_mat("Mat_PineMid", (0.08, 0.38, 0.06), roughness=0.65)
    m_g3 = make_mat("Mat_PineTop", (0.16, 0.54, 0.08), roughness=0.62)

    parts = []
    parts.append(add_cone((0, 0, 0.75), 0.42, 0.22, 1.5, m_trunk, segs=8))

    tiers = [
        (1.65, 1.75, 0.55, 1.55, m_g1),
        (2.65, 1.42, 0.44, 1.45, m_g2),
        (3.55, 1.08, 0.30, 1.35, m_g2),
        (4.40, 0.72, 0.05, 1.30, m_g3),
    ]
    for (z, r1, r2, h, mat) in tiers:
        parts.append(add_cone((0, 0, z), r1, r2, h, mat, segs=9))
        # Puffy scalloped branch lobes around each tier
        for b in range(6):
            ang = (b / 6.0) * math.tau + z
            parts.append(add_sphere((math.cos(ang) * r1 * 0.58, math.sin(ang) * r1 * 0.58, z - h * 0.28), r1 * 0.34, mat, scale=(1.1, 1.1, 0.65), segs=10, rings=7))

    join_and_export(parts, "StylizedPine", "stylized_pine.glb")


# =========================================================================
# 2. STYLIZED LUSH OAK TREE (Board 2!)
# =========================================================================
def build_stylized_oak():
    clear_scene()
    m_trunk = make_mat("Mat_Bark", (0.18, 0.09, 0.035), roughness=0.88)
    m_g1 = make_mat("Mat_LeafDeep", (0.06, 0.32, 0.05), roughness=0.68)
    m_g2 = make_mat("Mat_LeafMid", (0.14, 0.48, 0.07), roughness=0.64)
    m_g3 = make_mat("Mat_LeafBright", (0.26, 0.64, 0.09), roughness=0.60)

    parts = []
    # Flared gnarled trunk + 3 root buttresses
    parts.append(add_cone((0, 0, 1.15), 0.56, 0.30, 2.3, m_trunk, segs=9))
    for i in range(4):
        ang = (i / 4.0) * math.tau + 0.4
        parts.append(add_sphere((math.cos(ang) * 0.42, math.sin(ang) * 0.42, 0.22), 0.36, m_trunk, scale=(1.2, 0.85, 0.65), segs=8, rings=6))

    # Lush sculpted puffy crown cluster
    puffs = [
        ((0.0, 0.0, 3.25), 1.35, m_g2),
        ((-0.95, 0.55, 2.75), 1.05, m_g1),
        ((0.98, 0.48, 2.82), 1.08, m_g2),
        ((0.15, -1.02, 2.72), 1.04, m_g1),
        ((-0.82, -0.68, 2.95), 0.96, m_g2),
        ((0.72, -0.62, 3.32), 0.92, m_g3),
        ((-0.25, 0.78, 3.62), 0.98, m_g3),
        ((0.18, 0.12, 4.05), 0.88, m_g3),
    ]
    for (pos, rad, mat) in puffs:
        parts.append(add_sphere(pos, rad, mat, scale=(1.08, 1.05, 0.88), segs=12, rings=8))

    join_and_export(parts, "StylizedOak", "stylized_oak.glb")


# =========================================================================
# 3. MOSSY STYLIZED ROCK CLUSTER (Board 2!)
# =========================================================================
def build_mossy_rock():
    clear_scene()
    m_rock = make_mat("Mat_Rock", (0.28, 0.32, 0.36), roughness=0.84)
    m_moss = make_mat("Mat_Moss", (0.20, 0.64, 0.06), roughness=0.72)

    parts = []
    # 3 beveled low-poly boulders + lush moss caps
    parts.append(add_ico((0.0, 0.0, 0.65), 1.05, m_rock, scale=(1.25, 1.05, 0.85), subdiv=1))
    parts.append(add_ico((0.05, 0.0, 1.18), 0.76, m_moss, scale=(1.12, 0.95, 0.42), subdiv=1))

    parts.append(add_ico((-1.05, 0.42, 0.42), 0.68, m_rock, scale=(1.1, 1.0, 0.82), subdiv=1))
    parts.append(add_ico((-1.02, 0.42, 0.78), 0.48, m_moss, scale=(1.0, 0.92, 0.38), subdiv=1))

    parts.append(add_ico((0.92, -0.45, 0.36), 0.56, m_rock, scale=(1.15, 0.95, 0.78), subdiv=1))

    join_and_export(parts, "MossyRock", "mossy_rock.glb")


# =========================================================================
# 4. GLOWING MAGIC MUSHROOMS (Board 2!)
# =========================================================================
def build_glow_mushrooms():
    clear_scene()
    m_stem = make_mat("Mat_Stem", (0.78, 0.88, 0.95), roughness=0.55)
    m_cap = make_mat("Mat_GlowCap", (0.05, 0.82, 1.0), roughness=0.22, emission=(0.05, 0.82, 1.0), emission_strength=2.8)

    parts = []
    mushrooms = [
        (0.0, 0.0, 0.85, 0.46),
        (-0.55, 0.32, 0.58, 0.32),
        (0.52, 0.24, 0.66, 0.36),
        (-0.28, -0.48, 0.48, 0.26),
        (0.35, -0.44, 0.42, 0.24),
    ]
    for (mx, my, h, cap_r) in mushrooms:
        parts.append(add_cone((mx, my, h * 0.45), cap_r * 0.28, cap_r * 0.18, h, m_stem, segs=10))
        parts.append(add_sphere((mx, my, h * 0.92), cap_r, m_cap, scale=(1.0, 1.0, 0.58), segs=14, rings=8))

    join_and_export(parts, "GlowMushrooms", "glow_mushrooms.glb")


if __name__ == "__main__":
    build_stylized_pine()
    build_stylized_oak()
    build_mossy_rock()
    build_glow_mushrooms()
    print("PACK 3 COMPLETE!")
