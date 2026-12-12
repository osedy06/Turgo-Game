import bpy
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.38, metallic=0.1, emission=None, emission_strength=0.0, coat=0.25):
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


def set_smooth(obj):
    if obj.type != "MESH":
        return
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    obj.data.update()


def add_bevel(obj, width=0.03, segs=2):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segs
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def add_box(loc, size, mat, rot=(0, 0, 0), bevel_w=0.025):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    if bevel_w > 0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    return obj


def add_cyl(loc, radius, depth, mat, rot=(0, 0, 0), segs=20, bevel_w=0.02):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    if bevel_w > 0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    return obj


def add_torus(loc, maj_r, min_r, mat, rot=(0, 0, 0), maj_s=24, min_s=10):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=maj_r, minor_radius=min_r,
        major_segments=maj_s, minor_segments=min_s,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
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
# 1. INFLATABLE RACING ARCH (Checkered Start / Finish Inflatable Arch!)
# =========================================================================
def build_inflatable_arch():
    clear_scene()
    m_main = make_mat("Mat_ArchMain", (0.98, 0.36, 0.04), roughness=0.32, coat=0.55)
    m_white = make_mat("Mat_White", (0.95, 0.96, 0.98), roughness=0.35, coat=0.4)
    m_dark = make_mat("Mat_Dark", (0.04, 0.045, 0.06), roughness=0.45)
    m_glow = make_mat("Mat_ArchGlow", (1.0, 0.80, 0.10), roughness=0.2, emission=(1.0, 0.80, 0.10), emission_strength=2.2)

    parts = []
    arch_r = 5.05
    tube_r = 0.72
    segs = 18

    # Weighted base shoes on left and right
    for sx in (-arch_r, arch_r):
        parts.append(add_cyl((sx, 0, 0.28), 1.02, 0.56, m_dark, segs=20, bevel_w=0.06))
        parts.append(add_cyl((sx, 0, 1.05), tube_r, 1.25, m_white, segs=20, bevel_w=0.08))

    # Puffy inflatable segmented arch from 0 to 180 deg!
    for i in range(segs):
        a0 = (i / float(segs)) * math.pi
        a1 = ((i + 1) / float(segs)) * math.pi
        am = (a0 + a1) * 0.5
        cx = math.cos(am) * arch_r
        cz = 1.45 + math.sin(am) * (arch_r * 0.82)
        seg_len = (arch_r * (a1 - a0)) * 1.12

        # Center crown banner vs checkered legs
        if 6 <= i <= 11:
            mat = m_main
        elif i % 2 == 0:
            mat = m_white
        else:
            mat = m_dark
        # Tangent rotation around Y
        rot_y = am
        parts.append(add_cyl((cx, 0, cz), tube_r * (1.12 if 6 <= i <= 11 else 0.98), seg_len, mat, rot=(0, rot_y, 0), segs=18, bevel_w=0.09))

    # Glowing header banner strip at crown
    parts.append(add_box((0, 0, 5.58), (4.6, 1.56, 0.65), m_glow, bevel_w=0.08))

    join_and_export(parts, "InflatableArch", "inflatable_arch.glb")


# =========================================================================
# 2. FESTIVAL GRANDSTAND (Colorful Bleachers + Striped Canopy + Flags!)
# =========================================================================
def build_grandstand():
    clear_scene()
    m_steel = make_mat("Mat_Steel", (0.24, 0.28, 0.34), roughness=0.38, metallic=0.72)
    m_red = make_mat("Mat_Red", (0.88, 0.10, 0.12), roughness=0.35, coat=0.3)
    m_blue = make_mat("Mat_Blue", (0.06, 0.42, 0.92), roughness=0.35, coat=0.3)
    m_yellow = make_mat("Mat_Yellow", (0.98, 0.72, 0.04), roughness=0.32, coat=0.3)
    m_white = make_mat("Mat_White", (0.95, 0.96, 0.98), roughness=0.38)
    m_dark = make_mat("Mat_Dark", (0.08, 0.09, 0.12), roughness=0.55)

    parts = []
    width = 10.6
    # Base platform
    parts.append(add_box((0, 0, 0.25), (width, 5.2, 0.5), m_steel, bevel_w=0.04))

    # 4 stepped bleacher seating tiers facing +Y
    seat_mats = [m_red, m_blue, m_yellow, m_red]
    for tier in range(4):
        ty = 1.65 - tier * 1.15
        tz = 0.85 + tier * 0.80
        parts.append(add_box((0, ty, tz - 0.18), (width - 0.4, 1.15, 0.24), m_steel, bevel_w=0.02))
        parts.append(add_box((0, ty - 0.12, tz + 0.08), (width - 0.6, 0.62, 0.26), seat_mats[tier], bevel_w=0.04))

    # Side walls & back safety railing
    for sx in (-width * 0.5 + 0.2, width * 0.5 - 0.2):
        parts.append(add_box((sx, -0.4, 2.2), (0.35, 4.8, 3.6), m_steel, bevel_w=0.04))
        parts.append(add_cyl((sx, -2.3, 3.6), 0.14, 5.6, m_steel, segs=10, bevel_w=0.01))
        parts.append(add_cyl((sx, 2.1, 3.3), 0.12, 4.8, m_steel, segs=10, bevel_w=0.01))

    # Striped festival canopy awning on top!
    stripe_count = 9
    sw = width / float(stripe_count)
    for i in range(stripe_count):
        sx = -width * 0.5 + sw * (i + 0.5)
        cmat = m_red if (i % 3 == 0) else (m_white if (i % 3 == 1) else m_yellow)
        parts.append(add_box((sx, -0.1, 5.85), (sw - 0.04, 5.4, 0.22), cmat, rot=(math.radians(8.0), 0, 0), bevel_w=0.03))

    # 3 festive banner flags along the roof ridge
    flag_mats = [m_blue, m_yellow, m_red]
    for idx, fx in enumerate((-3.4, 0.0, 3.4)):
        parts.append(add_cyl((fx, -2.1, 6.9), 0.07, 1.8, m_white, segs=8, bevel_w=0.01))
        parts.append(add_box((fx + 0.55, -2.1, 7.35), (1.05, 0.08, 0.62), flag_mats[idx], bevel_w=0.015))

    # Front safety barrier skirt
    parts.append(add_box((0, 2.55, 0.92), (width, 0.18, 0.85), m_blue, bevel_w=0.03))
    parts.append(add_box((0, 2.65, 0.92), (width - 0.8, 0.08, 0.28), m_yellow, bevel_w=0.01))

    join_and_export(parts, "Grandstand", "grandstand.glb")


# =========================================================================
# 3. TIRE STACK (Colorful Racing Tire Barrier Cluster!)
# =========================================================================
def build_tire_stack():
    clear_scene()
    m_black = make_mat("Mat_TireBlack", (0.03, 0.035, 0.045), roughness=0.72)
    m_red = make_mat("Mat_TireRed", (0.85, 0.10, 0.10), roughness=0.52)
    m_white = make_mat("Mat_TireWhite", (0.94, 0.95, 0.97), roughness=0.52)

    parts = []
    # 3 adjacent stacks of 3 tires each
    stacks = [(-0.95, 0.0, [m_red, m_white, m_red]), (0.0, 0.15, [m_black, m_black, m_white]), (0.95, -0.05, [m_white, m_red, m_white])]
    for (sx, sy, mats) in stacks:
        for h_idx, mat in enumerate(mats):
            parts.append(add_torus((sx, sy, 0.24 + h_idx * 0.42), 0.40, 0.21, mat, maj_s=20, min_s=10))

    join_and_export(parts, "TireStack", "tire_stack.glb")


# =========================================================================
# 4. NEON ARROW GANTRY (Glowing >>> Turn / Speed Indicator Sign!)
# =========================================================================
def build_neon_arrow_gantry():
    clear_scene()
    m_steel = make_mat("Mat_Steel", (0.18, 0.22, 0.28), roughness=0.38, metallic=0.75)
    m_dark = make_mat("Mat_Dark", (0.04, 0.05, 0.07), roughness=0.5)
    m_neon = make_mat("Mat_ArrowNeon", (0.0, 0.95, 0.88), roughness=0.15, emission=(0.0, 0.95, 0.88), emission_strength=3.4)

    parts = []
    # Steel truss mast
    for sx in (-0.95, 0.95):
        parts.append(add_box((sx, 0, 1.35), (0.24, 0.24, 2.7), m_steel, bevel_w=0.02))
        parts.append(add_box((sx, 0, 0.14), (0.55, 0.55, 0.28), m_dark, bevel_w=0.03))
    # Sign frame
    parts.append(add_box((0, 0, 2.55), (2.8, 0.28, 1.25), m_dark, bevel_w=0.04))
    parts.append(add_box((0, 0, 3.18), (2.9, 0.32, 0.10), m_steel, bevel_w=0.02))
    parts.append(add_box((0, 0, 1.92), (2.9, 0.32, 0.10), m_steel, bevel_w=0.02))

    # 3 bold glowing >>> chevrons on front & back faces!
    for fy in (-0.16, 0.16):
        for cx in (-0.75, 0.0, 0.75):
            parts.append(add_box((cx, fy, 2.72), (0.58, 0.08, 0.18), m_neon, rot=(0, math.radians(-35.0), 0), bevel_w=0.015))
            parts.append(add_box((cx, fy, 2.38), (0.58, 0.08, 0.18), m_neon, rot=(0, math.radians(35.0), 0), bevel_w=0.015))

    join_and_export(parts, "NeonArrowGantry", "neon_arrow_gantry.glb")


if __name__ == "__main__":
    build_inflatable_arch()
    build_grandstand()
    build_tire_stack()
    build_neon_arrow_gantry()
    print("PACK 2 COMPLETE!")
