import bpy
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\props"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.32, metallic=0.25, emission=None, emission_strength=0.0, coat=0.45):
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
    cursor_old = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = Vector(origin_loc)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = cursor_old
    set_smooth(res)
    return res


def build_aero_turbine_launcher():
    """
    100% Original Aero-Tech Sky Festival Turbine Accelerator Gate:
    Sleek graphite-titanium twin turbine pods + glowing plasma rings + spinning fan rotors!
    """
    clear_scene()
    m_graphite = make_mat("Mat_Graphite", (0.08, 0.10, 0.14), roughness=0.30, metallic=0.72, coat=0.5)
    m_pearl = make_mat("Mat_Pearl", (0.85, 0.89, 0.94), roughness=0.25, metallic=0.35, coat=0.6)
    m_teal = make_mat("Mat_PlasmaTeal", (0.0, 0.95, 0.84), roughness=0.14, emission=(0.0, 0.95, 0.84), emission_strength=3.6)
    m_magenta = make_mat("Mat_PlasmaMagenta", (0.88, 0.10, 0.62), roughness=0.16, emission=(0.88, 0.10, 0.62), emission_strength=3.2)
    m_chrome = make_mat("Mat_Chrome", (0.84, 0.88, 0.93), roughness=0.14, metallic=0.92)

    # Static Aero-Tech Turbine Portal Frame
    frame_parts = []
    for sx in (-4.1, 4.1):
        # Heavy angled wing pylon base
        frame_parts.append(add_box((sx, 0, 0.35), (1.75, 3.6, 0.70), m_graphite, bevel_w=0.06))
        frame_parts.append(add_box((sx, 0, 1.85), (1.15, 2.2, 2.75), m_pearl, bevel_w=0.07))
        frame_parts.append(add_box((sx * 0.98, 0, 1.85), (1.22, 0.35, 2.45), m_teal, bevel_w=0.02))
        # Circular turbine shroud housing flanking the road
        tx = sx * 0.74
        frame_parts.append(add_torus((tx, 0, 1.55), 1.15, 0.20, m_graphite, rot=(math.radians(90.0), 0, 0), maj_s=28, min_s=10))
        frame_parts.append(add_torus((tx, 0.24, 1.55), 1.14, 0.06, m_teal, rot=(math.radians(90.0), 0, 0), maj_s=28, min_s=8))
        frame_parts.append(add_torus((tx, -0.24, 1.55), 1.14, 0.06, m_magenta, rot=(math.radians(90.0), 0, 0), maj_s=28, min_s=8))

    # Sleek curved overhead energy arch with plasma induction ribs
    frame_parts.append(add_box((0, 0, 3.55), (9.4, 1.85, 0.72), m_graphite, bevel_w=0.07))
    frame_parts.append(add_box((0, 0, 3.96), (7.6, 1.25, 0.28), m_pearl, bevel_w=0.05))
    for rx in (-2.4, -0.8, 0.8, 2.4):
        frame_parts.append(add_box((rx, 0, 3.55), (0.28, 1.96, 0.56), m_magenta if (abs(rx) > 1.5) else m_teal, bevel_w=0.02))

    join_objects(frame_parts, "Housing", (0, 0, 0))

    # Two Separate Spinning Jet-Turbine Rotors (Rotor_L, Rotor_R) spinning around Y (axis facing road forward!)
    for rname, rx in (("Rotor_L", -3.03), ("Rotor_R", 3.03)):
        r_parts = []
        r_parts.append(add_cyl((rx, 0, 1.55), 0.32, 0.44, m_chrome, rot=(math.radians(90.0), 0, 0), segs=18, bevel_w=0.03))
        r_parts.append(add_cyl((rx, 0.24, 1.55), 0.16, 0.10, m_teal, rot=(math.radians(90.0), 0, 0), segs=14, bevel_w=0.01))
        for b in range(8):
            ang = (b / 8.0) * math.tau
            bx = rx + math.cos(ang) * 0.62
            bz = 1.55 + math.sin(ang) * 0.62
            r_parts.append(add_box(
                (bx, 0, bz),
                (0.68, 0.18, 0.10),
                m_chrome if (b % 2 == 0) else m_graphite,
                rot=(math.radians(22.0), -ang, 0),
                bevel_w=0.015
            ))
        join_objects(r_parts, rname, (rx, 0, 1.55))

    path = os.path.join(OUT_DIR, "turbine_launcher.glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    print("Exported original Aero-Turbine Launcher:", path)


if __name__ == "__main__":
    build_aero_turbine_launcher()
