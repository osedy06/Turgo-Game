import bpy
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.35, metallic=0.15, emission=None, emission_strength=0.0, coat=0.3):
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


def add_box(loc, size, mat, rot=(0, 0, 0), bevel_w=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    if bevel_w > 0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    return obj


def add_cyl(loc, radius, depth, mat, rot=(0, 0, 0), segs=24, bevel_w=0.02):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    if bevel_w > 0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    return obj


def add_cone(loc, r1, r2, depth, mat, rot=(0, 0, 0), segs=12):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj)
    return obj


def add_torus(loc, maj_r, min_r, mat, rot=(0, 0, 0), maj_s=28, min_s=10):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=maj_r, minor_radius=min_r,
        major_segments=maj_s, minor_segments=min_s,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj)
    return obj


def join_objects(objs, name, origin_loc=(0.0, 0.0, 0.0)):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    # Shift mesh vertices so object origin is exact origin_loc
    cursor_old = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = Vector(origin_loc)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = cursor_old
    set_smooth(res)
    return res


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    print("Exported:", path)


# =========================================================================
# 1. PINBALL BUMPER (Glowing Neon Round Bouncer!)
# =========================================================================
def build_pinball_bumper():
    clear_scene()
    m_dark = make_mat("Mat_Dark", (0.04, 0.05, 0.08), roughness=0.45, metallic=0.4)
    m_steel = make_mat("Mat_Steel", (0.28, 0.32, 0.40), roughness=0.28, metallic=0.75)
    m_neon = make_mat("Mat_Neon", (0.0, 0.92, 0.85), roughness=0.15, emission=(0.0, 0.92, 0.85), emission_strength=3.4)
    m_cap = make_mat("Mat_BumperCap", (0.95, 0.25, 0.08), roughness=0.22, metallic=0.25, coat=0.7)

    parts = []
    parts.append(add_cyl((0, 0, 0.14), 1.25, 0.28, m_dark, segs=28, bevel_w=0.04))
    parts.append(add_cyl((0, 0, 0.42), 1.12, 0.34, m_steel, segs=28, bevel_w=0.04))
    parts.append(add_torus((0, 0, 0.44), 1.16, 0.11, m_neon, maj_s=32, min_s=12))
    parts.append(add_cyl((0, 0, 0.68), 0.92, 0.22, m_cap, segs=28, bevel_w=0.05))
    parts.append(add_torus((0, 0, 0.78), 0.56, 0.06, m_neon, maj_s=28, min_s=10))
    # 6 metallic side ribs
    for i in range(6):
        ang = (i / 6.0) * math.tau
        parts.append(add_box((math.cos(ang) * 1.10, math.sin(ang) * 1.10, 0.32), (0.16, 0.14, 0.32), m_dark, rot=(0, 0, ang), bevel_w=0.02))

    join_objects(parts, "PinballBumper", (0, 0, 0))
    export_glb("pinball_bumper.glb")


# =========================================================================
# 2. CRUSHER GATE (Industrial Hydraulic Press with moving Hammer!)
# =========================================================================
def build_crusher_gate():
    clear_scene()
    m_steel = make_mat("Mat_Steel", (0.14, 0.17, 0.22), roughness=0.36, metallic=0.72)
    m_yellow = make_mat("Mat_HazardYellow", (0.95, 0.62, 0.02), roughness=0.32, metallic=0.2, coat=0.4)
    m_dark = make_mat("Mat_Dark", (0.03, 0.035, 0.045), roughness=0.55, metallic=0.3)
    m_chrome = make_mat("Mat_Chrome", (0.85, 0.88, 0.92), roughness=0.14, metallic=0.92)
    m_warn = make_mat("Mat_WarnRed", (0.95, 0.10, 0.08), roughness=0.2, emission=(0.95, 0.10, 0.08), emission_strength=3.0)

    # Static Gantry Frame
    frame_parts = []
    for sx in (-4.4, 4.4):
        frame_parts.append(add_box((sx, 0, 0.35), (1.35, 2.2, 0.7), m_steel, bevel_w=0.05))
        frame_parts.append(add_box((sx, 0, 2.85), (0.95, 1.35, 4.5), m_steel, bevel_w=0.05))
        frame_parts.append(add_box((sx, 0, 1.25), (1.02, 1.42, 0.45), m_yellow, bevel_w=0.03))
        frame_parts.append(add_box((sx, 0, 4.15), (1.02, 1.42, 0.45), m_yellow, bevel_w=0.03))
        # Warning beacon light on top of each pillar
        frame_parts.append(add_cyl((sx, 0, 5.45), 0.26, 0.36, m_warn, segs=16, bevel_w=0.04))

    # Overhead crossbeam with hazard stripes
    frame_parts.append(add_box((0, 0, 5.15), (9.8, 1.55, 0.92), m_steel, bevel_w=0.05))
    for i in range(-4, 5):
        mat_s = m_yellow if (i % 2 == 0) else m_dark
        frame_parts.append(add_box((i * 0.95, 0, 5.15), (0.55, 1.62, 0.72), mat_s, rot=(0, math.radians(18.0), 0), bevel_w=0.02))
    # Top hydraulic motor housing
    frame_parts.append(add_box((0, 0, 5.85), (3.2, 1.8, 0.75), m_steel, bevel_w=0.05))
    join_objects(frame_parts, "Frame", (0, 0, 0))

    # Separate Moving Hammer (origin at Z=2.6 in Blender -> Y=2.6 in Godot)
    hammer_parts = []
    # Twin chrome hydraulic rods extending upward into crossbeam
    for hx in (-1.3, 1.3):
        hammer_parts.append(add_cyl((hx, 0, 4.0), 0.22, 2.6, m_chrome, segs=18, bevel_w=0.02))
    # Heavy industrial press block
    hammer_parts.append(add_box((0, 0, 2.55), (5.2, 1.85, 1.35), m_steel, bevel_w=0.06))
    for i in range(-2, 3):
        mat_s = m_yellow if (i % 2 == 0) else m_dark
        hammer_parts.append(add_box((i * 0.95, 0, 2.25), (0.58, 1.92, 0.55), mat_s, bevel_w=0.02))
    # Heavy bottom crushing plate
    hammer_parts.append(add_box((0, 0, 1.82), (5.45, 2.0, 0.24), m_dark, bevel_w=0.04))
    join_objects(hammer_parts, "Hammer", (0, 0, 2.6))

    export_glb("crusher_gate.glb")


# =========================================================================
# 3. SPIKED ROLLER (Spinning Red & Chrome Spiked Drum!)
# =========================================================================
def build_spiked_roller():
    clear_scene()
    m_steel = make_mat("Mat_Steel", (0.16, 0.19, 0.25), roughness=0.36, metallic=0.72)
    m_red = make_mat("Mat_RollerRed", (0.78, 0.08, 0.06), roughness=0.28, metallic=0.25, coat=0.5)
    m_yellow = make_mat("Mat_HazardYellow", (0.95, 0.62, 0.02), roughness=0.32, metallic=0.2)
    m_chrome = make_mat("Mat_Chrome", (0.86, 0.89, 0.93), roughness=0.14, metallic=0.94)

    # Static Side Mounts
    frame_parts = []
    for sx in (-4.3, 4.3):
        frame_parts.append(add_box((sx, 0, 0.30), (1.1, 2.1, 0.60), m_yellow, bevel_w=0.04))
        frame_parts.append(add_box((sx, 0, 1.15), (0.85, 1.35, 1.45), m_steel, bevel_w=0.05))
        frame_parts.append(add_cyl((sx, 0, 1.15), 0.42, 0.95, m_chrome, rot=(0, math.radians(90.0), 0), segs=18, bevel_w=0.02))
    join_objects(frame_parts, "Frame", (0, 0, 0))

    # Separate Spinning Roller Drum (origin at Z=1.15 in Blender -> Y=1.15 in Godot!)
    roller_parts = []
    drum_r = 0.72
    roller_parts.append(add_cyl((0, 0, 1.15), drum_r, 7.8, m_red, rot=(0, math.radians(90.0), 0), segs=24, bevel_w=0.04))
    for band_x in (-3.2, -1.6, 0.0, 1.6, 3.2):
        roller_parts.append(add_torus((band_x, 0, 1.15), drum_r + 0.02, 0.06, m_steel, rot=(0, math.radians(90.0), 0), maj_s=24, min_s=8))

    # 5 rows x 10 sharp beveled chrome spikes!
    rows_x = (-3.0, -1.5, 0.0, 1.5, 3.0)
    for r_idx, rx in enumerate(rows_x):
        phase = 0.31 if (r_idx % 2 == 1) else 0.0
        for s in range(10):
            ang = phase + (s / 10.0) * math.tau
            sy = math.cos(ang) * (drum_r + 0.24)
            sz = 1.15 + math.sin(ang) * (drum_r + 0.24)
            # Point cone radially outward from (rx, 0, 1.15)
            roller_parts.append(add_cone((rx, sy, sz), 0.16, 0.03, 0.56, m_chrome, rot=(ang - math.radians(90.0), 0, 0), segs=8))
    join_objects(roller_parts, "Roller", (0, 0, 1.15))

    export_glb("spiked_roller.glb")


# =========================================================================
# 4. HOT WHEELS TWIN-WHEEL SPEED BOOSTER (Blue/Orange Motorized Launcher!)
# =========================================================================
def build_twin_wheel_booster():
    clear_scene()
    m_blue = make_mat("Mat_HotBlue", (0.04, 0.38, 0.90), roughness=0.26, metallic=0.2, coat=0.65)
    m_orange = make_mat("Mat_HotOrange", (0.98, 0.34, 0.02), roughness=0.26, metallic=0.15, coat=0.6)
    m_dark = make_mat("Mat_Dark", (0.03, 0.035, 0.045), roughness=0.60, metallic=0.15)
    m_steel = make_mat("Mat_Steel", (0.20, 0.24, 0.30), roughness=0.32, metallic=0.75)
    m_neon = make_mat("Mat_Neon", (0.0, 0.96, 0.85), roughness=0.15, emission=(0.0, 0.96, 0.85), emission_strength=3.2)

    # Static Blue & Orange Motorized Arch Housing
    house_parts = []
    for sx in (-3.9, 3.9):
        house_parts.append(add_box((sx, 0, 1.35), (1.7, 3.4, 2.7), m_blue, bevel_w=0.08))
        house_parts.append(add_box((sx, 0, 0.32), (1.9, 3.6, 0.64), m_orange, bevel_w=0.05))
        house_parts.append(add_box((sx, 0, 2.78), (1.5, 2.8, 0.26), m_steel, bevel_w=0.04))
    # Overhead bridge connecting the two motor pods
    house_parts.append(add_box((0, 0, 3.25), (9.4, 2.6, 1.1), m_blue, bevel_w=0.08))
    house_parts.append(add_box((0, 0, 3.85), (7.2, 1.8, 0.35), m_orange, bevel_w=0.05))
    # Glowing cyan boost chevrons on front & rear faces of arch
    for fy in (-1.34, 1.34):
        for cx in (-1.4, 0.0, 1.4):
            house_parts.append(add_box((cx, fy, 3.25), (0.85, 0.08, 0.38), m_neon, bevel_w=0.015))
    join_objects(house_parts, "Housing", (0, 0, 0))

    # Two HUGE Spinning Vertical Booster Wheels flanking the road!
    for wname, sx in (("Wheel_L", -2.55), ("Wheel_R", 2.55)):
        w_parts = []
        w_parts.append(add_cyl((sx, 0, 1.15), 1.18, 0.95, m_dark, segs=24, bevel_w=0.06))
        w_parts.append(add_cyl((sx, 0, 1.15), 0.72, 1.02, m_steel, segs=20, bevel_w=0.03))
        w_parts.append(add_torus((sx, 0, 1.65), 0.74, 0.07, m_neon, maj_s=24, min_s=8))
        # Thick rubber grip paddles around vertical wheel
        for i in range(12):
            ang = (i / 12.0) * math.tau
            w_parts.append(add_box(
                (sx + math.cos(ang) * 1.16, math.sin(ang) * 1.16, 1.15),
                (0.14, 0.20, 0.88),
                m_orange if (i % 3 == 0) else m_dark,
                rot=(0, 0, ang),
                bevel_w=0.02
            ))
        join_objects(w_parts, wname, (sx, 0, 1.15))

    export_glb("twin_wheel_booster.glb")


if __name__ == "__main__":
    build_pinball_bumper()
    build_crusher_gate()
    build_spiked_roller()
    build_twin_wheel_booster()
    print("PACK 1 COMPLETE!")
