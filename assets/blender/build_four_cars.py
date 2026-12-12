import bpy
import bmesh
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\cars"
BLEND_DIR = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\blender"
PREVIEW_DIR = r"C:\Users\Osedy\.gemini\antigravity\brain\aed401ef-768b-484a-a9a1-e529198d6cb0\scratch"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.35, metallic=0.1, emission=None, emission_strength=0.0, coat=0.0):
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


def create_palette(body_rgb, accent_rgb, secondary_rgb, neon_rgb, rim_rgb):
    return {
        "body": make_mat("Mat_Body", body_rgb, roughness=0.22, metallic=0.22, coat=0.75),
        "accent": make_mat("Mat_Accent", accent_rgb, roughness=0.24, metallic=0.14, coat=0.60),
        "secondary": make_mat("Mat_Secondary", secondary_rgb, roughness=0.26, metallic=0.10, coat=0.45),
        "neon": make_mat("Mat_Neon", neon_rgb, roughness=0.14, metallic=0.05, emission=neon_rgb, emission_strength=3.2),
        "glass": make_mat("Mat_Glass", (0.02, 0.03, 0.05), roughness=0.05, metallic=0.58, coat=0.95),
        "chrome": make_mat("Mat_Chrome", (0.86, 0.89, 0.94), roughness=0.11, metallic=0.95),
        "dark": make_mat("Mat_Dark", (0.025, 0.028, 0.036), roughness=0.62, metallic=0.15),
        "carbon": make_mat("Mat_Dark_Carbon", (0.04, 0.045, 0.055), roughness=0.35, metallic=0.30),
        "rim": make_mat("Mat_Rim", rim_rgb, roughness=0.20, metallic=0.82),
        "brake": make_mat("Mat_Brake", (0.95, 0.04, 0.04), roughness=0.15, metallic=0.10, emission=(0.95, 0.05, 0.05), emission_strength=2.6),
        "headlight": make_mat("Mat_Headlight", (0.95, 0.98, 1.0), roughness=0.08, metallic=0.10, emission=(0.95, 0.98, 1.0), emission_strength=3.4),
        "gold": make_mat("Mat_ShockGold", (0.92, 0.62, 0.05), roughness=0.25, metallic=0.75),
    }


def set_smooth(obj):
    if obj.type != "MESH":
        return
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def add_bevel(obj, width=0.025, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def add_box(name, loc, size, mat, rot=(0, 0, 0), bevel_w=0.02, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    if bevel_w > 0.0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), segs=24, bevel_w=0.0, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    if bevel_w > 0.0:
        add_bevel(obj, bevel_w, 2)
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_torus(name, loc, major_r, minor_r, mat, rot=(0, 0, 0), major_seg=28, minor_seg=10, parent=None):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=major_seg,
        minor_segments=minor_seg,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, loc, radius, mat, scale=(1, 1, 1), segs=20, rings=12, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_lofted_hull(name, profiles, mat_main, mat_accent=None, mat_dark=None, accent_fn=None, dark_fn=None, bevel_w=0.035, subsurf=1, parent=None):
    """
    profiles: list of (y, w_bot, w_mid, w_top, z_bot, z_belt, z_top)
    Builds a smooth 8-point cross-section lofted vehicle hull along +Y (forward).
    """
    bm = bmesh.new()
    rings = []
    for (y, w_bot, w_mid, w_top, z_bot, z_belt, z_top) in profiles:
        pts = [
            Vector((-w_bot, y, z_bot)),
            Vector(( w_bot, y, z_bot)),
            Vector(( w_mid, y, (z_bot + z_belt) * 0.52)),
            Vector(( w_mid * 0.97, y, z_belt)),
            Vector(( w_top, y, z_top)),
            Vector((-w_top, y, z_top)),
            Vector((-w_mid * 0.97, y, z_belt)),
            Vector((-w_mid, y, (z_bot + z_belt) * 0.52)),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        n = len(r0)
        for j in range(n):
            jn = (j + 1) % n
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_main)
    if mat_accent:
        obj.data.materials.append(mat_accent)
    if mat_dark:
        obj.data.materials.append(mat_dark)

    for poly in obj.data.polygons:
        c = poly.center
        if mat_dark and dark_fn and dark_fn(c):
            poly.material_index = 2 if mat_accent else 1
        elif mat_accent and accent_fn and accent_fn(c):
            poly.material_index = 1
        else:
            poly.material_index = 0

    if bevel_w > 0.0:
        add_bevel(obj, bevel_w, 2)
    if subsurf > 0:
        sub = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        sub.levels = subsurf
        sub.render_levels = subsurf
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_lofted_cabin(name, profiles, mat, bevel_w=0.035, subsurf=1, parent=None):
    """profiles: list of (y, wb, wt, zb, zt)"""
    bm = bmesh.new()
    rings = []
    for (y, wb, wt, zb, zt) in profiles:
        pts = [
            Vector((-wb, y, zb)),
            Vector(( wb, y, zb)),
            Vector(( wt, y, zt)),
            Vector((-wt, y, zt)),
        ]
        rings.append([bm.verts.new(p) for p in pts])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(4):
            jn = (j + 1) % 4
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if bevel_w > 0.0:
        add_bevel(obj, bevel_w, 2)
    if subsurf > 0:
        sub = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        sub.levels = subsurf
        sub.render_levels = subsurf
    set_smooth(obj)
    if parent:
        obj.parent = parent
    return obj


def add_fender_arch(name, sx, sy, z_center, rad_in, rad_out, x_start, width, mat, parent):
    bm = bmesh.new()
    segs = 12
    prev_ring = None
    for k in range(segs + 1):
        ang = (float(k) / float(segs)) * math.pi
        cy = sy + math.cos(ang) * rad_in
        cz = z_center + math.sin(ang) * rad_in * 0.86
        cy2 = sy + math.cos(ang) * rad_out
        cz2 = z_center + math.sin(ang) * rad_out * 0.86
        x_in = sx * x_start
        x_out = sx * (x_start + width)
        ring = [
            bm.verts.new((x_in, cy, cz)),
            bm.verts.new((x_out, cy, cz)),
            bm.verts.new((x_out, cy2, cz2)),
            bm.verts.new((x_in, cy2, cz2)),
        ]
        if prev_ring is not None:
            for j in range(4):
                jn = (j + 1) % 4
                bm.faces.new((prev_ring[j], prev_ring[jn], ring[jn], ring[j]))
        prev_ring = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    assign_mat(obj, mat)
    add_bevel(obj, 0.015, 2)
    set_smooth(obj)
    obj.parent = parent
    return obj


def build_styled_wheel(name, loc, is_left, radius, width, style, mats):
    """
    style: 'sport', 'muscle', 'formula', 'offroad'
    Returns a single clean joined Mesh object with origin at (0,0,0) moved to loc.
    """
    parts = []
    out_sign = -1.0 if is_left else 1.0
    out_x = out_sign * (width * 0.5)

    # Base rubber tire
    tire = add_cyl(name + "_Tire", (0, 0, 0), radius, width, mats["dark"], rot=(0, math.pi * 0.5, 0), segs=28, bevel_w=0.028)
    parts.append(tire)

    # Rim barrel & hub
    rim_r = radius * (0.64 if style == "sport" else (0.58 if style == "muscle" else (0.52 if style == "formula" else 0.50)))
    rim = add_cyl(name + "_Rim", (out_sign * 0.02, 0, 0), rim_r, width * 0.86, mats["rim"], rot=(0, math.pi * 0.5, 0), segs=22)
    parts.append(rim)

    # Glowing neon rim accent ring
    ring_r = rim_r * (1.03 if style != "formula" else 1.18)
    ring_t = 0.024 if style != "offroad" else 0.032
    ring = add_torus(name + "_Neon", (out_x - out_sign * 0.015, 0, 0), ring_r, ring_t, mats["neon"], rot=(0, math.pi * 0.5, 0), major_seg=28, minor_seg=8)
    parts.append(ring)

    # Spokes
    num_spokes = 5 if style in ("sport", "muscle") else (6 if style == "offroad" else 8)
    for k in range(num_spokes):
        ang = (float(k) / float(num_spokes)) * math.tau
        sp_len = rim_r * 0.88
        sp = add_box(
            f"{name}_Spoke_{k}",
            (out_x - out_sign * 0.02, math.cos(ang) * sp_len * 0.48, math.sin(ang) * sp_len * 0.48),
            (0.04, sp_len, 0.048 if style != "formula" else 0.03),
            mats["rim"],
            rot=(ang, 0, 0),
            bevel_w=0.006,
        )
        parts.append(sp)

    # Center lug cap
    cap = add_cyl(name + "_Cap", (out_x - out_sign * 0.01, 0, 0), rim_r * 0.28, 0.06, mats["chrome"], rot=(0, math.pi * 0.5, 0), segs=12)
    parts.append(cap)

    # Offroad aggressive tread lugs
    if style == "offroad":
        for k in range(14):
            ang = (float(k) / 14.0) * math.tau
            ly = math.cos(ang) * (radius - 0.01)
            lz = math.sin(ang) * (radius - 0.01)
            lug = add_box(
                f"{name}_Lug_{k}",
                (0.0, ly, lz),
                (width * 0.94, 0.09, 0.13),
                mats["dark"],
                rot=(ang, 0, 0),
                bevel_w=0.012,
            )
            parts.append(lug)

    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    wheel = bpy.context.active_object
    wheel.name = name
    wheel.location = loc
    set_smooth(wheel)
    return wheel


def join_children_to_single_mesh(parent_empty, final_name):
    children = [o for o in bpy.context.scene.objects if o.parent == parent_empty and o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for ch in children:
        ch.select_set(True)
    bpy.context.view_layer.objects.active = children[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = final_name
    merged.parent = None
    bpy.data.objects.remove(parent_empty, do_unlink=True)
    set_smooth(merged)
    return merged


def save_and_export(slug, render_preview_png=True):
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(BLEND_DIR, exist_ok=True)
    blend_path = os.path.join(BLEND_DIR, f"{slug}.blend")
    glb_path = os.path.join(OUT_DIR, f"{slug}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {glb_path}")

    if render_preview_png:
        png_path = os.path.join(PREVIEW_DIR, f"preview_{slug}.png")
        bpy.ops.object.camera_add(location=(3.2, 3.6, 1.95))
        cam = bpy.context.active_object
        cam.rotation_euler = (Vector((0.0, 0.0, 0.65)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = 48.0
        bpy.context.scene.camera = cam

        bpy.ops.object.light_add(type="AREA", location=(4.2, 4.0, 5.2))
        key = bpy.context.active_object
        key.data.energy = 850.0
        key.data.size = 4.2
        key.rotation_euler = (Vector((0, 0, 0.6)) - key.location).to_track_quat("-Z", "Y").to_euler()

        bpy.ops.object.light_add(type="AREA", location=(-4.0, 2.0, 3.0))
        fill = bpy.context.active_object
        fill.data.energy = 320.0
        fill.data.size = 4.0
        fill.rotation_euler = (Vector((0, 0, 0.6)) - fill.location).to_track_quat("-Z", "Y").to_euler()

        world = bpy.data.worlds.new("StudioWorld")
        bpy.context.scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.14, 0.17, 0.24, 1.0)
            bg.inputs["Strength"].default_value = 0.9

        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 12
        scene.cycles.use_denoising = False
        scene.render.resolution_x = 560
        scene.render.resolution_y = 380
        scene.render.filepath = png_path
        bpy.ops.render.render(write_still=True)
        print(f"Preview rendered: {png_path}")


# =========================================================================
# 1. DEPORTIVO — "Apex GT" Low-Slung Mid-Engine Hypercar
# =========================================================================
def build_sport_hyper_gt():
    clear_scene()
    mats = create_palette(
        body_rgb=(0.90, 0.12, 0.06),
        accent_rgb=(0.0, 0.92, 0.82),
        secondary_rgb=(0.96, 0.97, 0.99),
        neon_rgb=(0.0, 0.96, 0.84),
        rim_rgb=(0.82, 0.85, 0.90),
    )
    root = bpy.data.objects.new("BodyAssembly", None)
    bpy.context.collection.objects.link(root)

    # Low sculpted wedge hypercar hull
    hull_profiles = [
        (-1.62, 0.74, 0.86, 0.74, 0.24, 0.68, 0.78),  # Rear tail diffuser deck
        (-1.26, 0.82, 0.96, 0.80, 0.22, 0.72, 0.83),  # Wide rear haunches
        (-0.88, 0.84, 0.98, 0.82, 0.28, 0.74, 0.84),  # Rear wheel arch peak
        (-0.42, 0.76, 0.86, 0.76, 0.20, 0.68, 0.78),  # Sculpted side air-intake waist
        ( 0.42, 0.76, 0.88, 0.76, 0.20, 0.66, 0.75),  # Front door / aero crease
        ( 0.90, 0.82, 0.94, 0.79, 0.26, 0.68, 0.76),  # Front fender peak
        ( 1.38, 0.76, 0.86, 0.72, 0.20, 0.54, 0.60),  # Low diving nose
        ( 1.68, 0.64, 0.70, 0.58, 0.18, 0.40, 0.44),  # Razor splitter nose tip
    ]
    add_lofted_hull(
        "SportHull",
        hull_profiles,
        mats["body"],
        mats["accent"],
        mats["carbon"],
        accent_fn=lambda c: c.y > 1.25 and c.z < 0.34,
        dark_fn=lambda c: c.z < 0.24,
        bevel_w=0.03,
        subsurf=1,
        parent=root,
    )

    # Teardrop aerodynamic cockpit canopy
    cab_profiles = [
        (-1.10, 0.56, 0.36, 0.79, 0.84),  # Rear engine louver spine
        (-0.52, 0.64, 0.48, 0.78, 1.07),  # Rear roof apex
        ( 0.14, 0.64, 0.50, 0.74, 1.06),  # Front roof apex
        ( 0.72, 0.66, 0.56, 0.67, 0.74),  # Steep raked windshield base
    ]
    add_lofted_cabin("SportCabin", cab_profiles, mats["glass"], bevel_w=0.035, subsurf=1, parent=root)

    # Sleek painted roof arch & flush racing stripe hugging hood
    add_box("RoofCap", (0.0, -0.18, 1.02), (0.76, 0.66, 0.06), mats["body"], bevel_w=0.026, parent=root)
    add_box("RoofStripe", (0.0, -0.18, 1.052), (0.20, 0.60, 0.012), mats["secondary"], bevel_w=0.004, parent=root)
    add_box("HoodStripe", (0.0, 1.16, 0.668), (0.20, 0.86, 0.014), mats["secondary"], rot=(math.radians(-16.5), 0, 0), bevel_w=0.004, parent=root)

    # Front carbon aero splitter + side skirts + rear diffuser fins
    add_box("FrontSplitter", (0.0, 1.54, 0.19), (1.68, 0.42, 0.06), mats["carbon"], bevel_w=0.014, parent=root)
    add_box("FrontSplitterLip", (0.0, 1.72, 0.19), (1.58, 0.06, 0.035), mats["neon"], bevel_w=0.008, parent=root)
    for sx in (-1.0, 1.0):
        add_box(f"SideSkirt_{sx}", (sx * 0.86, 0.0, 0.21), (0.14, 1.38, 0.08), mats["carbon"], bevel_w=0.012, parent=root)
        add_box(f"SideIntake_{sx}", (sx * 0.81, -0.22, 0.52), (0.10, 0.58, 0.24), mats["dark"], rot=(0, 0, sx * math.radians(-10)), bevel_w=0.012, parent=root)
        add_box(f"SideAccent_{sx}", (sx * 0.86, -0.20, 0.52), (0.025, 0.60, 0.055), mats["neon"], rot=(math.radians(-12), 0, 0), bevel_w=0.006, parent=root)
        add_box(f"Mirror_{sx}", (sx * 0.82, 0.36, 0.82), (0.18, 0.12, 0.065), mats["body"], bevel_w=0.018, parent=root)
        # Sleek angled LED headlights flush with sloping hood
        add_box(f"Headlight_{sx}", (sx * 0.54, 1.44, 0.51), (0.30, 0.24, 0.045), mats["headlight"], rot=(math.radians(-26), sx * math.radians(10), sx * math.radians(-18)), bevel_w=0.008, parent=root)
        # Fender arches
        add_fender_arch(f"ArchF_{sx}", sx, 0.92, 0.38, 0.37, 0.43, 0.80, 0.14, mats["carbon"], root)
        add_fender_arch(f"ArchR_{sx}", sx, -0.90, 0.40, 0.39, 0.45, 0.84, 0.14, mats["carbon"], root)

    # Rear engine deck louvers (visible V10 engine bay glass)
    for k in range(4):
        add_box(f"Louver_{k}", (0.0, -0.82 - k * 0.14, 0.85 - k * 0.018), (0.74, 0.08, 0.03), mats["carbon"], rot=(math.radians(16), 0, 0), bevel_w=0.006, parent=root)

    # Full-width glowing rear taillight bar + rear diffuser + quad chrome exhausts
    add_box("TailBar", (0.0, -1.62, 0.62), (1.38, 0.06, 0.08), mats["brake"], bevel_w=0.01, parent=root)
    add_box("RearDiffuser", (0.0, -1.56, 0.24), (1.42, 0.22, 0.18), mats["carbon"], bevel_w=0.012, parent=root)
    for dx in (-0.48, -0.18, 0.18, 0.48):
        add_box(f"DiffFin_{dx}", (dx, -1.64, 0.22), (0.04, 0.18, 0.18), mats["dark"], bevel_w=0.006, parent=root)
    for ex in (-0.36, -0.22, 0.22, 0.36):
        add_cyl(f"Exhaust_{ex}", (ex, -1.65, 0.34), 0.055, 0.18, mats["chrome"], rot=(math.pi * 0.5, 0, 0), segs=14, parent=root)

    # Swan-neck GT Aero Wing
    for sx in (-0.42, 0.42):
        add_box(f"WingStrut_{sx}", (sx, -1.38, 0.94), (0.06, 0.22, 0.34), mats["carbon"], rot=(math.radians(-16), 0, 0), bevel_w=0.008, parent=root)
    add_box("WingBlade", (0.0, -1.46, 1.10), (1.68, 0.30, 0.055), mats["secondary"], rot=(math.radians(-9), 0, 0), bevel_w=0.012, parent=root)
    for sx in (-0.84, 0.84):
        add_box(f"WingEnd_{sx}", (sx, -1.46, 1.07), (0.045, 0.38, 0.24), mats["body"], bevel_w=0.008, parent=root)

    join_children_to_single_mesh(root, "Body")

    # 4 Low-Profile Wide Sport Wheels
    build_styled_wheel("Wheel_FL", (-0.89,  0.92, 0.35), True,  0.35, 0.30, "sport", mats)
    build_styled_wheel("Wheel_FR", ( 0.89,  0.92, 0.35), False, 0.35, 0.30, "sport", mats)
    build_styled_wheel("Wheel_RL", (-0.93, -0.90, 0.37), True,  0.37, 0.35, "sport", mats)
    build_styled_wheel("Wheel_RR", ( 0.93, -0.90, 0.37), False, 0.37, 0.35, "sport", mats)

    save_and_export("sport_hyper_gt")


# =========================================================================
# 2. MUSCLE — "V8 Street Interceptor" Lowered Widebody Muscle Coupe
# =========================================================================
def build_muscle_street_v8():
    clear_scene()
    mats = create_palette(
        body_rgb=(0.08, 0.36, 0.85),
        accent_rgb=(0.98, 0.42, 0.04),
        secondary_rgb=(0.96, 0.97, 0.99),
        neon_rgb=(1.0, 0.78, 0.12),
        rim_rgb=(0.86, 0.88, 0.92),
    )
    root = bpy.data.objects.new("BodyAssembly", None)
    bpy.context.collection.objects.link(root)

    # Muscular widebody street coupe hull (lower & sleeker than Monster 3D!)
    hull_profiles = [
        (-1.60, 0.78, 0.86, 0.78, 0.30, 0.76, 0.86),  # Broad squared muscle tail
        (-1.22, 0.84, 0.96, 0.84, 0.30, 0.80, 0.92),  # Flared coke-bottle rear haunch
        (-0.88, 0.86, 0.98, 0.85, 0.34, 0.82, 0.93),  # Rear arch
        (-0.42, 0.80, 0.88, 0.80, 0.26, 0.78, 0.88),  # Tight waist door
        ( 0.42, 0.80, 0.88, 0.80, 0.26, 0.78, 0.88),  # Front cowl
        ( 0.92, 0.85, 0.95, 0.84, 0.34, 0.78, 0.88),  # Front widebody arch
        ( 1.40, 0.82, 0.90, 0.80, 0.28, 0.74, 0.83),  # Long muscular hood
        ( 1.66, 0.76, 0.84, 0.74, 0.26, 0.68, 0.76),  # Aggressive snout
    ]
    add_lofted_hull(
        "MuscleStreetHull",
        hull_profiles,
        mats["body"],
        mats["accent"],
        mats["dark"],
        accent_fn=lambda c: abs(c.x) > 0.75 and abs(c.y) < 0.75 and c.z > 0.48 and c.z < 0.68,
        dark_fn=lambda c: c.z < 0.29,
        bevel_w=0.035,
        subsurf=1,
        parent=root,
    )

    # Fastback cabin
    cab_profiles = [
        (-1.26, 0.70, 0.56, 0.87, 0.94),  # Fastback tail blend
        (-0.62, 0.72, 0.56, 0.86, 1.24),  # Rear roof edge
        ( 0.06, 0.72, 0.56, 0.85, 1.24),  # Front roof edge
        ( 0.48, 0.74, 0.64, 0.84, 0.90),  # Windshield base
    ]
    add_lofted_cabin("MuscleCabin", cab_profiles, mats["body"], bevel_w=0.035, subsurf=1, parent=root)

    # Recessed glass + fastback rear louvers
    add_box("Windshield", (0.0, 0.25, 1.05), (0.98, 0.05, 0.34), mats["glass"], rot=(math.radians(46), 0, 0), bevel_w=0.012, parent=root)
    add_box("RearGlass", (0.0, -0.86, 1.06), (0.96, 0.05, 0.42), mats["glass"], rot=(math.radians(-60), 0, 0), bevel_w=0.012, parent=root)
    for k in range(5):
        add_box(f"FastbackLouver_{k}", (0.0, -0.68 - k * 0.11, 1.16 - k * 0.06), (0.90, 0.09, 0.025), mats["dark"], rot=(math.radians(-18), 0, 0), bevel_w=0.004, parent=root)
    for sx in (-1.0, 1.0):
        add_box(f"SideWin_{sx}", (sx * 0.61, -0.24, 1.05), (0.05, 0.72, 0.24), mats["glass"], rot=(0, sx * math.radians(-18), 0), bevel_w=0.01, parent=root)
        add_box(f"Mirror_{sx}", (sx * 0.84, 0.28, 0.90), (0.14, 0.10, 0.08), mats["body"], bevel_w=0.018, parent=root)
        # Side exhaust pipes (classic muscle side-exit chrome!)
        add_cyl(f"SidePipe_{sx}", (sx * 0.86, -0.10, 0.28), 0.055, 1.05, mats["chrome"], rot=(math.pi * 0.5, 0, 0), segs=14, parent=root)
        # Widebody fender flares
        add_fender_arch(f"ArchF_{sx}", sx, 0.92, 0.39, 0.38, 0.45, 0.82, 0.14, mats["dark"], root)
        add_fender_arch(f"ArchR_{sx}", sx, -0.90, 0.42, 0.41, 0.48, 0.85, 0.14, mats["dark"], root)

    # Twin classic racing stripes (flush on roof & hood)
    for sx in (-0.20, 0.20):
        add_box(f"RoofStripe_{sx}", (sx, -0.28, 1.236), (0.15, 0.62, 0.010), mats["secondary"], bevel_w=0.003, parent=root)
        add_box(f"HoodStripe_{sx}", (sx, 1.18, 0.855), (0.15, 0.86, 0.010), mats["secondary"], rot=(math.radians(-5), 0, 0), bevel_w=0.003, parent=root)

    # Front deep muscle grille + quad halo headlights + chin spoiler
    add_box("FrontGrille", (0.0, 1.66, 0.54), (1.44, 0.08, 0.30), mats["dark"], bevel_w=0.012, parent=root)
    add_box("FrontBumper", (0.0, 1.70, 0.32), (1.64, 0.18, 0.14), mats["chrome"], bevel_w=0.02, parent=root)
    add_box("ChinSpoiler", (0.0, 1.66, 0.21), (1.56, 0.24, 0.08), mats["dark"], bevel_w=0.012, parent=root)
    for sx in (-1.0, 1.0):
        for hx in (0.44, 0.60):
            add_cyl(f"HL_{sx}_{hx}", (sx * hx, 1.68, 0.55), 0.085, 0.06, mats["headlight"], rot=(math.pi * 0.5, 0, 0), segs=16, parent=root)
            add_torus(f"HLHalo_{sx}_{hx}", (sx * hx, 1.71, 0.55), 0.09, 0.016, mats["neon"], rot=(math.pi * 0.5, 0, 0), major_seg=18, minor_seg=6, parent=root)

    # Chrome Twin-Scoop V8 Supercharger peeking cleanly out of hood
    add_box("V8Base", (0.0, 0.96, 0.92), (0.58, 0.54, 0.18), mats["dark"], bevel_w=0.016, parent=root)
    add_box("BlowerBlock", (0.0, 0.96, 1.05), (0.46, 0.44, 0.18), mats["chrome"], bevel_w=0.018, parent=root)
    add_box("BugCatcher", (0.0, 1.00, 1.18), (0.42, 0.46, 0.12), mats["chrome"], bevel_w=0.02, parent=root)
    for bx in (-0.12, 0.0, 0.12):
        add_cyl(f"Butterfly_{bx}", (bx, 1.23, 1.18), 0.048, 0.04, mats["brake"], rot=(math.pi * 0.5, 0, 0), segs=14, parent=root)

    # Rear muscle taillight panel + bold ducktail blade wing
    add_box("RearPanel", (0.0, -1.61, 0.62), (1.52, 0.08, 0.26), mats["dark"], bevel_w=0.012, parent=root)
    for sx in (-1.0, 1.0):
        for k in range(3):
            add_box(f"TailSeg_{sx}_{k}", (sx * (0.34 + k * 0.16), -1.65, 0.63), (0.11, 0.05, 0.16), mats["brake"], bevel_w=0.008, parent=root)
    add_box("RearBumper", (0.0, -1.65, 0.36), (1.64, 0.16, 0.14), mats["chrome"], bevel_w=0.02, parent=root)
    add_box("DucktailWing", (0.0, -1.52, 0.96), (1.60, 0.24, 0.16), mats["secondary"], rot=(math.radians(32), 0, 0), bevel_w=0.015, parent=root)

    join_children_to_single_mesh(root, "Body")

    # 4 Staggered Street Drag Wheels (fatter rear tires!)
    build_styled_wheel("Wheel_FL", (-0.90,  0.92, 0.37), True,  0.37, 0.31, "muscle", mats)
    build_styled_wheel("Wheel_FR", ( 0.90,  0.92, 0.37), False, 0.37, 0.31, "muscle", mats)
    build_styled_wheel("Wheel_RL", (-0.94, -0.90, 0.40), True,  0.40, 0.39, "muscle", mats)
    build_styled_wheel("Wheel_RR", ( 0.94, -0.90, 0.40), False, 0.40, 0.39, "muscle", mats)

    save_and_export("muscle_street_v8")


# =========================================================================
# 3. FÓRMULA — "Apex GP-X" Open-Wheel Futuristic Formula Racer
# =========================================================================
def build_formula_apex_f1():
    clear_scene()
    mats = create_palette(
        body_rgb=(0.95, 0.72, 0.04),
        accent_rgb=(0.06, 0.08, 0.12),
        secondary_rgb=(0.96, 0.97, 0.99),
        neon_rgb=(0.0, 0.96, 0.84),
        rim_rgb=(0.20, 0.22, 0.26),
    )
    root = bpy.data.objects.new("BodyAssembly", None)
    bpy.context.collection.objects.link(root)

    # Central sculpted monocoque fuselage + tapered needle nose
    fuselage_profiles = [
        (-1.62, 0.16, 0.20, 0.14, 0.20, 0.46, 0.56),  # Rear gearbox tail
        (-1.05, 0.28, 0.36, 0.24, 0.18, 0.56, 0.72),  # Engine cover taper
        (-0.35, 0.38, 0.44, 0.34, 0.18, 0.62, 0.74),  # Cockpit rear bulkhead
        ( 0.45, 0.34, 0.40, 0.30, 0.20, 0.58, 0.66),  # Cockpit front cowl
        ( 1.15, 0.22, 0.26, 0.18, 0.22, 0.42, 0.48),  # Long sloping nose cone
        ( 1.78, 0.12, 0.14, 0.10, 0.20, 0.28, 0.31),  # Needle nose tip
    ]
    add_lofted_hull(
        "F1Monocoque",
        fuselage_profiles,
        mats["body"],
        mats["secondary"],
        mats["carbon"],
        accent_fn=lambda c: c.y > 1.25 and c.z > 0.25,
        dark_fn=lambda c: c.z < 0.21,
        bevel_w=0.024,
        subsurf=1,
        parent=root,
    )

    # Carbon floor plank (undertray)
    add_box("FloorPlank", (0.0, -0.22, 0.15), (1.36, 2.05, 0.05), mats["carbon"], bevel_w=0.01, parent=root)

    # Sculpted twin sidepods with glowing air intakes
    for sx in (-1.0, 1.0):
        add_box(f"Sidepod_{sx}", (sx * 0.54, -0.32, 0.38), (0.44, 1.22, 0.34), mats["body"], rot=(0, 0, sx * math.radians(6)), bevel_w=0.055, parent=root)
        add_box(f"SidepodStripe_{sx}", (sx * 0.74, -0.32, 0.40), (0.03, 1.04, 0.08), mats["secondary"], rot=(0, 0, sx * math.radians(6)), bevel_w=0.005, parent=root)
        add_box(f"RadiatorInlet_{sx}", (sx * 0.54, 0.28, 0.39), (0.34, 0.08, 0.24), mats["dark"], bevel_w=0.01, parent=root)
        add_box(f"SidepodGlow_{sx}", (sx * 0.74, -0.32, 0.22), (0.04, 1.15, 0.04), mats["neon"], bevel_w=0.006, parent=root)

        # Exposed double-wishbone carbon suspension arms connecting chassis to open wheels!
        for sy in (1.02, -1.04):
            for sz in (0.28, 0.44):
                add_box(f"Wishbone_{sx}_{sy}_{sz}", (sx * 0.54, sy, sz), (0.86, 0.05, 0.035), mats["carbon"], rot=(0, 0, sx * math.radians(8 if sy > 0 else -8)), bevel_w=0.005, parent=root)

    # Airbox roll-hoop + shark fin
    add_box("AirboxTower", (0.0, -0.36, 0.86), (0.28, 0.42, 0.34), mats["body"], rot=(math.radians(-14), 0, 0), bevel_w=0.035, parent=root)
    add_box("AirboxInlet", (0.0, -0.15, 0.94), (0.20, 0.08, 0.16), mats["dark"], bevel_w=0.01, parent=root)
    add_box("SharkFin", (0.0, -0.92, 0.80), (0.045, 0.88, 0.28), mats["secondary"], bevel_w=0.008, parent=root)

    # Open cockpit recess + Driver Helmet + Halo safety bar
    add_box("CockpitTub", (0.0, 0.02, 0.68), (0.50, 0.62, 0.14), mats["dark"], bevel_w=0.02, parent=root)
    add_sphere("DriverHelmet", (0.0, -0.04, 0.78), 0.18, mats["secondary"], scale=(0.95, 1.12, 0.95), parent=root)
    add_box("HelmetVisor", (0.0, 0.12, 0.80), (0.24, 0.12, 0.08), mats["neon"], bevel_w=0.012, parent=root)
    # Titanium Halo hoop
    add_torus("HaloHoop", (0.0, 0.04, 0.84), 0.34, 0.032, mats["carbon"], rot=(math.radians(14), 0, 0), major_seg=24, minor_seg=8, parent=root)
    add_box("HaloPillar", (0.0, 0.36, 0.76), (0.045, 0.06, 0.22), mats["carbon"], rot=(math.radians(-22), 0, 0), bevel_w=0.006, parent=root)

    # Multi-element Front Wing
    add_box("FrontWingMain", (0.0, 1.72, 0.16), (1.88, 0.34, 0.045), mats["carbon"], bevel_w=0.008, parent=root)
    add_box("FrontWingFlap", (0.0, 1.62, 0.23), (1.76, 0.16, 0.035), mats["body"], rot=(math.radians(-16), 0, 0), bevel_w=0.006, parent=root)
    for sx in (-0.94, 0.94):
        add_box(f"FWEnd_{sx}", (sx, 1.68, 0.24), (0.045, 0.42, 0.22), mats["secondary"], bevel_w=0.008, parent=root)
        add_box(f"FWGlow_{sx}", (sx, 1.68, 0.34), (0.052, 0.38, 0.035), mats["neon"], bevel_w=0.005, parent=root)

    # Giant Dual-Tier DRS Rear Wing + Rain Light
    for sx in (-0.18, 0.18):
        add_box(f"RWPillar_{sx}", (sx, -1.52, 0.68), (0.045, 0.24, 0.48), mats["carbon"], bevel_w=0.006, parent=root)
    add_box("RWLower", (0.0, -1.56, 0.88), (1.64, 0.30, 0.045), mats["body"], rot=(math.radians(-10), 0, 0), bevel_w=0.008, parent=root)
    add_box("RWUpper", (0.0, -1.62, 1.00), (1.64, 0.18, 0.04), mats["secondary"], rot=(math.radians(-24), 0, 0), bevel_w=0.008, parent=root)
    for sx in (-0.82, 0.82):
        add_box(f"RWEnd_{sx}", (sx, -1.56, 0.82), (0.045, 0.44, 0.56), mats["carbon"], bevel_w=0.008, parent=root)
        add_box(f"RWGlow_{sx}", (sx, -1.56, 1.08), (0.052, 0.40, 0.035), mats["neon"], bevel_w=0.005, parent=root)
    add_box("RainLight", (0.0, -1.68, 0.36), (0.10, 0.06, 0.16), mats["brake"], bevel_w=0.01, parent=root)

    join_children_to_single_mesh(root, "Body")

    # 4 Exposed Wide Open-Wheel F1 Slicks
    build_styled_wheel("Wheel_FL", (-0.98,  1.02, 0.37), True,  0.37, 0.36, "formula", mats)
    build_styled_wheel("Wheel_FR", ( 0.98,  1.02, 0.37), False, 0.37, 0.36, "formula", mats)
    build_styled_wheel("Wheel_RL", (-1.00, -1.04, 0.40), True,  0.40, 0.46, "formula", mats)
    build_styled_wheel("Wheel_RR", ( 1.00, -1.04, 0.40), False, 0.40, 0.46, "formula", mats)

    save_and_export("formula_apex_f1")


# =========================================================================
# 4. 4x4 — "Dakar Baja Titan 4x4" Rugged Rally Off-Roader
# =========================================================================
def build_offroad_baja_4x4():
    clear_scene()
    mats = create_palette(
        body_rgb=(0.08, 0.58, 0.24),
        accent_rgb=(0.98, 0.55, 0.04),
        secondary_rgb=(0.94, 0.95, 0.96),
        neon_rgb=(0.0, 0.96, 0.84),
        rim_rgb=(0.82, 0.65, 0.14),
    )
    root = bpy.data.objects.new("BodyAssembly", None)
    bpy.context.collection.objects.link(root)

    # High-clearance sculpted Baja 4x4 truck body
    hull_profiles = [
        (-1.56, 0.72, 0.80, 0.74, 0.58, 0.94, 1.04),  # Angled Baja pickup tail
        (-1.18, 0.78, 0.88, 0.80, 0.56, 0.98, 1.08),  # Rear fenders
        (-0.88, 0.80, 0.90, 0.82, 0.60, 1.00, 1.10),  # Rear arch
        (-0.40, 0.78, 0.84, 0.78, 0.48, 0.98, 1.08),  # Doors / rock sliders
        ( 0.44, 0.78, 0.84, 0.78, 0.48, 0.98, 1.08),  # Front cowl
        ( 0.90, 0.80, 0.90, 0.82, 0.60, 0.98, 1.08),  # Front arch
        ( 1.38, 0.76, 0.84, 0.76, 0.54, 0.94, 1.04),  # Hood front
        ( 1.58, 0.70, 0.78, 0.70, 0.54, 0.88, 0.96),  # High approach nose
    ]
    add_lofted_hull(
        "BajaHull",
        hull_profiles,
        mats["body"],
        mats["accent"],
        mats["dark"],
        accent_fn=lambda c: abs(c.x) > 0.70 and c.z > 0.60 and c.z < 0.82,
        dark_fn=lambda c: c.z < 0.52,
        bevel_w=0.032,
        subsurf=1,
        parent=root,
    )

    # Boxy rugged SUV/Rally cabin
    cab_profiles = [
        (-0.78, 0.74, 0.64, 1.06, 1.48),  # Upright rear cab wall
        ( 0.14, 0.74, 0.64, 1.06, 1.50),  # Flat sturdy roof
        ( 0.54, 0.76, 0.68, 1.04, 1.12),  # Steep off-road windshield
    ]
    add_lofted_cabin("BajaCabin", cab_profiles, mats["body"], bevel_w=0.035, subsurf=1, parent=root)

    # Glass panes + snorkel
    add_box("Windshield", (0.0, 0.34, 1.30), (1.16, 0.05, 0.36), mats["glass"], rot=(math.radians(34), 0, 0), bevel_w=0.01, parent=root)
    add_box("RearCabWin", (0.0, -0.76, 1.30), (1.06, 0.05, 0.30), mats["glass"], bevel_w=0.01, parent=root)
    for sx in (-1.0, 1.0):
        add_box(f"SideWin_{sx}", (sx * 0.68, -0.26, 1.30), (0.06, 0.84, 0.28), mats["glass"], rot=(0, sx * math.radians(-12), 0), bevel_w=0.01, parent=root)
        add_box(f"RockSlider_{sx}", (sx * 0.84, 0.0, 0.48), (0.14, 1.12, 0.10), mats["dark"], bevel_w=0.015, parent=root)
        add_fender_arch(f"ArchF_{sx}", sx, 0.90, 0.56, 0.45, 0.53, 0.78, 0.16, mats["dark"], root)
        add_fender_arch(f"ArchR_{sx}", sx, -0.88, 0.56, 0.45, 0.53, 0.78, 0.16, mats["dark"], root)
    # Snorkel on right A-pillar
    add_cyl("SnorkelTube", (0.76, 0.42, 1.24), 0.05, 0.56, mats["dark"], rot=(math.radians(26), 0, 0), segs=12, parent=root)
    add_box("SnorkelHead", (0.76, 0.28, 1.50), (0.12, 0.14, 0.10), mats["dark"], bevel_w=0.012, parent=root)

    # Roof Expedition Rack + 4 Glowing LED Rally Floodlights!
    add_box("RoofRackBase", (0.0, -0.32, 1.54), (1.16, 0.86, 0.06), mats["dark"], bevel_w=0.01, parent=root)
    for sx in (-0.56, 0.56):
        add_box(f"RackRail_{sx}", (sx, -0.32, 1.60), (0.06, 0.86, 0.10), mats["dark"], bevel_w=0.008, parent=root)
    add_box("LightBarMount", (0.0, 0.12, 1.60), (1.14, 0.10, 0.08), mats["dark"], bevel_w=0.01, parent=root)
    for lx in (-0.40, -0.14, 0.14, 0.40):
        add_cyl(f"RallyLamp_{lx}", (lx, 0.17, 1.62), 0.09, 0.12, mats["dark"], rot=(math.pi * 0.5, 0, 0), segs=14, parent=root)
        add_cyl(f"RallyLens_{lx}", (lx, 0.23, 1.62), 0.075, 0.03, mats["headlight"], rot=(math.pi * 0.5, 0, 0), segs=14, parent=root)

    # Rear Tubular Baja Bed Cage (sloping cleanly from cab roof down to rear tailgate) + Angled Spare Tire!
    for sx in (-0.60, 0.60):
        add_cyl(f"BedBar_{sx}", (sx, -1.12, 1.26), 0.042, 0.86, mats["secondary"], rot=(math.radians(-62), 0, 0), segs=12, parent=root)
    add_cyl("BedCross", (0.0, -1.46, 1.07), 0.042, 1.24, mats["secondary"], rot=(0, math.pi * 0.5, 0), segs=12, parent=root)
    # Spare tire mounted cleanly in rear bed
    add_cyl("SpareTire", (0.0, -1.18, 1.12), 0.40, 0.28, mats["dark"], rot=(math.radians(32), 0, 0), segs=20, bevel_w=0.02, parent=root)
    add_cyl("SpareRim", (0.0, -1.18, 1.12), 0.22, 0.30, mats["rim"], rot=(math.radians(32), 0, 0), segs=14, parent=root)

    # Heavy Front Steel Bullbar + Aluminum Skidplate + Twin Headlights
    add_box("FrontSkid", (0.0, 1.54, 0.42), (1.10, 0.38, 0.08), mats["chrome"], rot=(math.radians(34), 0, 0), bevel_w=0.012, parent=root)
    add_box("BajaGrille", (0.0, 1.58, 0.74), (1.36, 0.08, 0.28), mats["dark"], bevel_w=0.012, parent=root)
    add_box("BullbarTop", (0.0, 1.68, 0.84), (1.28, 0.09, 0.09), mats["dark"], bevel_w=0.016, parent=root)
    add_box("BullbarBot", (0.0, 1.70, 0.58), (1.50, 0.14, 0.12), mats["dark"], bevel_w=0.018, parent=root)
    for sx in (-0.42, 0.42):
        add_box(f"BullPost_{sx}", (sx, 1.69, 0.71), (0.09, 0.10, 0.30), mats["dark"], bevel_w=0.012, parent=root)
    for sx in (-0.54, 0.54):
        add_box(f"Headlight_{sx}", (sx, 1.61, 0.76), (0.26, 0.06, 0.18), mats["headlight"], bevel_w=0.01, parent=root)
        add_box(f"TailLight_{sx}", (sx, -1.58, 0.80), (0.24, 0.06, 0.22), mats["brake"], bevel_w=0.01, parent=root)

    # Visible Heavy Axles & Gold Coilover Suspension Shocks
    add_box("ChassisFrame", (0.0, 0.0, 0.48), (0.86, 2.55, 0.18), mats["dark"], bevel_w=0.015, parent=root)
    for sy in (-0.88, 0.90):
        add_cyl(f"Axle_{sy}", (0.0, sy, 0.44), 0.075, 1.76, mats["dark"], rot=(0, math.pi * 0.5, 0), segs=12, parent=root)
        for sx in (-0.58, 0.58):
            add_cyl(f"Shock_{sx}_{sy}", (sx, sy, 0.64), 0.055, 0.42, mats["gold"], rot=(0, sx * math.radians(12), 0), segs=12, parent=root)

    join_children_to_single_mesh(root, "Body")

    # 4 Tall Knobby Off-Road Baja Tires
    build_styled_wheel("Wheel_FL", (-0.90,  0.90, 0.44), True,  0.44, 0.38, "offroad", mats)
    build_styled_wheel("Wheel_FR", ( 0.90,  0.90, 0.44), False, 0.44, 0.38, "offroad", mats)
    build_styled_wheel("Wheel_RL", (-0.90, -0.88, 0.44), True,  0.44, 0.38, "offroad", mats)
    build_styled_wheel("Wheel_RR", ( 0.90, -0.88, 0.44), False, 0.44, 0.38, "offroad", mats)

    save_and_export("offroad_baja_4x4")


def main():
    build_sport_hyper_gt()
    build_muscle_street_v8()
    build_formula_apex_f1()
    build_offroad_baja_4x4()
    print("ALL 4 SCULPTED CARS BUILT & EXPORTED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
