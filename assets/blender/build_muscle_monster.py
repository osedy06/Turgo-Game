import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler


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


def set_smooth(obj):
    if obj.type != "MESH":
        return
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def add_bevel(obj, width=0.03, segments=2):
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


def add_box(name, loc, size, mat, rot=(0, 0, 0), bevel_w=0.025, parent=None):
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


def add_torus(name, loc, major_r, minor_r, mat, rot=(0, 0, 0), major_seg=32, minor_seg=12, parent=None):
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


def build_sculpted_muscle_shell(mat_body, mat_accent, mat_secondary, mat_glass, mat_dark, parent):
    """
    Sculpts a sleek beveled fastback muscle car body along +Y (forward) and +Z (up)
    with sculpted hood, flared fenders, raked windshield, fastback roofline, and rear haunches.
    """
    # Cross-section profiles along Y (from rear tail -1.52 to front nose +1.56)
    # Each profile: (y, half_width_bot, half_width_mid, half_width_top, z_bot, z_belt, z_top)
    profiles = [
        (-1.54, 0.72, 0.79, 0.71, 0.66, 0.96, 1.04),  # Rear tail
        (-1.26, 0.77, 0.86, 0.76, 0.68, 1.02, 1.12),  # Rear quarter flare
        (-0.88, 0.80, 0.88, 0.78, 0.72, 1.06, 1.13),  # Rear wheel arch peak
        (-0.52, 0.76, 0.82, 0.75, 0.54, 1.03, 1.10),  # Behind door
        (0.32,  0.76, 0.82, 0.75, 0.54, 1.02, 1.09),  # Front door / cowl
        (0.86,  0.80, 0.88, 0.78, 0.72, 1.03, 1.09),  # Front wheel arch peak
        (1.30,  0.77, 0.84, 0.75, 0.64, 0.98, 1.05),  # Front fender
        (1.56,  0.72, 0.79, 0.71, 0.60, 0.92, 0.99),  # Nose front
    ]

    bm = bmesh.new()
    rings = []
    for (y, w_bot, w_mid, w_top, z_bot, z_belt, z_top) in profiles:
        # 8-vertex closed loop per cross section (CCW viewed from +Y)
        pts = [
            Vector((-w_bot, y, z_bot)),
            Vector(( w_bot, y, z_bot)),
            Vector(( w_mid, y, (z_bot + z_belt) * 0.52)),
            Vector(( w_mid * 0.98, y, z_belt)),
            Vector(( w_top, y, z_top)),
            Vector((-w_top, y, z_top)),
            Vector((-w_mid * 0.98, y, z_belt)),
            Vector((-w_mid, y, (z_bot + z_belt) * 0.52)),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    # Connect rings
    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        n = len(r0)
        for j in range(n):
            jn = (j + 1) % n
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))

    # Cap front & rear
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("MuscleHullMesh")
    bm.to_mesh(mesh)
    bm.free()

    hull = bpy.data.objects.new("MuscleHull", mesh)
    bpy.context.collection.objects.link(hull)
    hull.data.materials.append(mat_body)      # slot 0
    hull.data.materials.append(mat_accent)    # slot 1 (front nose wrap)
    hull.data.materials.append(mat_dark)      # slot 2 (underside / recessed grille)

    # Assign Mat_Accent (lime green) to the front nose faces (y > 0.72) just like the reference image!
    for poly in hull.data.polygons:
        cy = poly.center.y
        cz = poly.center.z
        if cy > 0.72 and cz > 0.62:
            poly.material_index = 1
        elif cz < 0.60:
            poly.material_index = 2
        else:
            poly.material_index = 0

    add_bevel(hull, 0.045, 3)
    sub = hull.modifiers.new(name="Subsurf", type="SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    set_smooth(hull)
    hull.parent = parent

    # --- Sculpted Fastback Cabin / Greenhouse ---
    cab_profiles = [
        (-1.12, 0.68, 0.56, 1.07, 1.15),  # Fastback tail blend
        (-0.62, 0.69, 0.55, 1.06, 1.46),  # Rear roof corner
        ( 0.02, 0.69, 0.55, 1.05, 1.47),  # Front roof corner
        ( 0.42, 0.71, 0.63, 1.04, 1.10),  # Windshield base
    ]
    bm_c = bmesh.new()
    c_rings = []
    for (y, wb, wt, zb, zt) in cab_profiles:
        pts = [
            Vector((-wb, y, zb)),
            Vector(( wb, y, zb)),
            Vector(( wt, y, zt)),
            Vector((-wt, y, zt)),
        ]
        c_rings.append([bm_c.verts.new(p) for p in pts])

    for i in range(len(c_rings) - 1):
        r0, r1 = c_rings[i], c_rings[i + 1]
        for j in range(4):
            jn = (j + 1) % 4
            bm_c.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    bm_c.faces.new(list(reversed(c_rings[0])))
    bm_c.faces.new(c_rings[-1])
    bmesh.ops.recalc_face_normals(bm_c, faces=bm_c.faces)

    cab_mesh = bpy.data.meshes.new("CabinMesh")
    bm_c.to_mesh(cab_mesh)
    bm_c.free()

    cabin = bpy.data.objects.new("Cabin", cab_mesh)
    bpy.context.collection.objects.link(cabin)
    cabin.data.materials.append(mat_body)
    add_bevel(cabin, 0.04, 2)
    set_smooth(cabin)
    cabin.parent = parent

    # Tinted recessed glass panes (windshield, side windows, rear glass)
    add_box("Windshield", (0.0, 0.21, 1.28), (1.06, 0.05, 0.40), mat_glass, rot=(math.radians(46.0), 0.0, 0.0), bevel_w=0.015, parent=parent)
    add_box("RearGlass", (0.0, -0.84, 1.29), (1.02, 0.05, 0.46), mat_glass, rot=(math.radians(-58.0), 0.0, 0.0), bevel_w=0.015, parent=parent)
    for side in (-1.0, 1.0):
        add_box(f"SideWinFront_{'L' if side < 0 else 'R'}", (side * 0.62, -0.18, 1.27), (0.06, 0.56, 0.29), mat_glass, rot=(0.0, side * math.radians(-18.0), 0.0), bevel_w=0.012, parent=parent)
        add_box(f"SideWinRear_{'L' if side < 0 else 'R'}", (side * 0.62, -0.62, 1.26), (0.06, 0.28, 0.25), mat_glass, rot=(0.0, side * math.radians(-18.0), 0.0), bevel_w=0.012, parent=parent)
        # Side mirrors
        add_box(f"MirrorStem_{'L' if side < 0 else 'R'}", (side * 0.77, 0.24, 1.08), (0.14, 0.06, 0.05), mat_dark, bevel_w=0.01, parent=parent)
        add_box(f"MirrorCap_{'L' if side < 0 else 'R'}", (side * 0.85, 0.22, 1.12), (0.15, 0.11, 0.10), mat_body, bevel_w=0.025, parent=parent)

    # Center white racing stripe flush on hood & roof (Mat_Secondary)
    add_box("RoofStripe", (0.0, -0.32, 1.472), (0.32, 0.64, 0.014), mat_secondary, bevel_w=0.004, parent=parent)
    add_box("HoodStripeFront", (0.0, 1.32, 1.036), (0.32, 0.44, 0.014), mat_secondary, rot=(math.radians(-6.5), 0.0, 0.0), bevel_w=0.004, parent=parent)

    # Stylized jagged lime lightning/flame side panels (Mat_Accent) flush on flanks
    for side in (-1.0, 1.0):
        add_box(f"SideFlash1_{'L' if side < 0 else 'R'}", (side * 0.818, 0.05, 0.82), (0.02, 0.86, 0.22), mat_accent, rot=(math.radians(-14.0), 0.0, 0.0), bevel_w=0.005, parent=parent)
        add_box(f"SideFlash2_{'L' if side < 0 else 'R'}", (side * 0.824, -0.30, 0.86), (0.02, 0.56, 0.14), mat_accent, rot=(math.radians(18.0), 0.0, 0.0), bevel_w=0.005, parent=parent)
        add_box(f"DoorBadge_{'L' if side < 0 else 'R'}", (side * 0.832, -0.10, 0.82), (0.018, 0.40, 0.22), mat_secondary, rot=(math.radians(-8.0), 0.0, 0.0), bevel_w=0.005, parent=parent)

    # Upper half-arch wheel fender flares framing the 4 monster tires cleanly (no lower protrusion!)
    for sx in (-1.0, 1.0):
        for sy in (-0.90, 0.88):
            bm_f = bmesh.new()
            segs = 12
            rad_in = 0.48
            rad_out = 0.56
            w_f = 0.14
            prev_ring = None
            for k in range(segs + 1):
                ang = (float(k) / float(segs)) * math.pi # 0..180 deg top arch only!
                cy = sy + math.cos(ang) * rad_in
                cz = 0.62 + math.sin(ang) * rad_in * 0.82
                cy2 = sy + math.cos(ang) * rad_out
                cz2 = 0.62 + math.sin(ang) * rad_out * 0.82
                x_in = sx * 0.76
                x_out = sx * (0.76 + w_f)
                ring = [
                    bm_f.verts.new(Vector((x_in, cy, cz))),
                    bm_f.verts.new(Vector((x_out, cy, cz))),
                    bm_f.verts.new(Vector((x_out, cy2, cz2))),
                    bm_f.verts.new(Vector((x_in, cy2, cz2))),
                ]
                if prev_ring is not None:
                    for j in range(4):
                        jn = (j + 1) % 4
                        bm_f.faces.new((prev_ring[j], prev_ring[jn], ring[jn], ring[j]))
                prev_ring = ring
            bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
            fmesh = bpy.data.meshes.new(f"FenderMesh_{sx}_{sy}")
            bm_f.to_mesh(fmesh)
            bm_f.free()
            fobj = bpy.data.objects.new(f"FenderFlare_{'L' if sx < 0 else 'R'}_{'F' if sy > 0 else 'R'}", fmesh)
            bpy.context.collection.objects.link(fobj)
            assign_mat(fobj, mat_dark)
            add_bevel(fobj, 0.015, 2)
            set_smooth(fobj)
            fobj.parent = parent


def build_front_grille_and_bullbar(mat_dark, mat_neon, parent):
    # Recessed black radiator grille box
    add_box("FrontGrille", (0.0, 1.56, 0.81), (1.36, 0.09, 0.28), mat_dark, bevel_w=0.02, parent=parent)
    # Recessed grille horizontal slats
    for z in (0.76, 0.82, 0.88):
        add_box(f"GrilleSlat_{z:.2f}", (0.0, 1.60, z), (0.78, 0.04, 0.03), mat_dark, bevel_w=0.006, parent=parent)

    # Bright glowing round headlights (Mat_Neon) + lower fog lights
    for sx in (-0.52, 0.52):
        add_cyl(f"Headlight_{'L' if sx < 0 else 'R'}", (sx, 1.60, 0.82), 0.115, 0.06, mat_neon, rot=(math.radians(90.0), 0.0, 0.0), segs=20, parent=parent)
        add_torus(f"HeadlightBezel_{'L' if sx < 0 else 'R'}", (sx, 1.61, 0.82), 0.125, 0.022, mat_dark, rot=(math.radians(90.0), 0.0, 0.0), major_seg=20, minor_seg=8, parent=parent)
        add_cyl(f"Foglight_{'L' if sx < 0 else 'R'}", (sx * 0.92, 1.56, 0.61), 0.055, 0.05, mat_neon, rot=(math.radians(90.0), 0.0, 0.0), segs=14, parent=parent)

    # Heavy Black Tubular Steel Bull-Bar Bumper (like the reference image!)
    add_box("FrontBumperMain", (0.0, 1.64, 0.68), (1.58, 0.13, 0.11), mat_dark, bevel_w=0.035, parent=parent)
    add_cyl("BullBarTop", (0.0, 1.69, 0.90), 0.042, 0.92, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=14, parent=parent)
    add_cyl("BullBarMid", (0.0, 1.71, 0.77), 0.042, 0.96, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=14, parent=parent)
    for sx in (-0.42, 0.42):
        add_box(f"BullUpright_{'L' if sx < 0 else 'R'}", (sx, 1.68, 0.78), (0.085, 0.11, 0.44), mat_dark, rot=(math.radians(-10.0), 0.0, 0.0), bevel_w=0.025, parent=parent)

    # Rear bumper & taillights
    add_box("RearBumper", (0.0, -1.56, 0.68), (1.46, 0.12, 0.12), mat_dark, bevel_w=0.03, parent=parent)
    add_box("RearPanel", (0.0, -1.54, 0.88), (1.32, 0.06, 0.22), mat_dark, bevel_w=0.015, parent=parent)


def build_v8_supercharger(mat_chrome, mat_dark, mat_red, parent):
    """Sculpts the iconic chrome V8 Supercharger sticking out of the muscle hood."""
    eng_y = 0.86
    eng_z = 1.06

    # Red engine block base tucked cleanly under the chrome blower
    add_box("EngineBlock", (0.0, eng_y, eng_z + 0.03), (0.44, 0.56, 0.18), mat_red, bevel_w=0.02, parent=parent)

    # Left & Right chrome V8 valve covers with bolt ribs
    for sx in (-1.0, 1.0):
        add_box(f"ValveCover_{'L' if sx < 0 else 'R'}", (sx * 0.31, eng_y, eng_z + 0.12), (0.18, 0.58, 0.14), mat_chrome, rot=(0.0, sx * math.radians(22.0), 0.0), bevel_w=0.025, parent=parent)
        for by in (-0.18, 0.0, 0.18):
            add_cyl(f"ValveBolt_{sx}_{by}", (sx * 0.34, eng_y + by, eng_z + 0.19), 0.022, 0.03, mat_red, rot=(0.0, sx * math.radians(22.0), 0.0), segs=10, parent=parent)

    # Ribbed horizontal chrome supercharger blower cylinder
    add_cyl("BlowerCore", (0.0, eng_y, eng_z + 0.26), 0.18, 0.56, mat_chrome, rot=(math.radians(90.0), 0.0, 0.0), segs=22, bevel_w=0.02, parent=parent)
    for ry in (-0.20, -0.10, 0.0, 0.10, 0.20):
        add_torus(f"BlowerRib_{ry:.2f}", (0.0, eng_y + ry, eng_z + 0.26), 0.185, 0.022, mat_chrome, rot=(math.radians(90.0), 0.0, 0.0), major_seg=22, minor_seg=8, parent=parent)

    # Front belt & pulleys
    add_cyl("TopPulley", (0.0, eng_y + 0.32, eng_z + 0.26), 0.11, 0.07, mat_chrome, rot=(math.radians(90.0), 0.0, 0.0), segs=18, parent=parent)
    add_cyl("TopPulleyHub", (0.0, eng_y + 0.36, eng_z + 0.26), 0.055, 0.04, mat_dark, rot=(math.radians(90.0), 0.0, 0.0), segs=12, parent=parent)
    add_cyl("BotPulley", (0.0, eng_y + 0.32, eng_z + 0.05), 0.09, 0.07, mat_chrome, rot=(math.radians(90.0), 0.0, 0.0), segs=18, parent=parent)
    add_box("DriveBelt", (0.0, eng_y + 0.32, eng_z + 0.155), (0.16, 0.045, 0.24), mat_dark, bevel_w=0.01, parent=parent)

    # Iconic Top Chrome Bug-Catcher Intake Scoop with 3 Red Butterfly Valves!
    add_box("IntakeScoop", (0.0, eng_y + 0.02, eng_z + 0.50), (0.48, 0.54, 0.19), mat_chrome, bevel_w=0.045, parent=parent)
    add_box("IntakeNeck", (0.0, eng_y, eng_z + 0.39), (0.34, 0.38, 0.10), mat_chrome, bevel_w=0.02, parent=parent)
    for rx in (-0.145, 0.0, 0.145):
        add_cyl(f"IntakeRing_{rx:.2f}", (rx, eng_y + 0.28, eng_z + 0.50), 0.066, 0.05, mat_dark, rot=(math.radians(90.0), 0.0, 0.0), segs=16, parent=parent)
        add_cyl(f"IntakeValve_{rx:.2f}", (rx, eng_y + 0.295, eng_z + 0.50), 0.056, 0.03, mat_red, rot=(math.radians(90.0), 0.0, 0.0), segs=16, parent=parent)


def build_gt_spoiler(mat_body, mat_dark, parent):
    # High-mounted sculpted GT wing with angled endplates (matching reference image!)
    for sx in (-0.54, 0.54):
        add_box(f"SpoilerStrutA_{'L' if sx < 0 else 'R'}", (sx, -1.24, 1.24), (0.06, 0.12, 0.38), mat_dark, rot=(math.radians(-16.0), 0.0, 0.0), bevel_w=0.015, parent=parent)
        add_box(f"SpoilerStrutB_{'L' if sx < 0 else 'R'}", (sx, -1.34, 1.22), (0.05, 0.09, 0.36), mat_dark, rot=(math.radians(16.0), 0.0, 0.0), bevel_w=0.012, parent=parent)
    add_box("SpoilerWing", (0.0, -1.30, 1.44), (1.64, 0.34, 0.08), mat_body, rot=(math.radians(-8.0), 0.0, 0.0), bevel_w=0.025, parent=parent)
    for sx in (-0.84, 0.84):
        add_box(f"SpoilerEndplate_{'L' if sx < 0 else 'R'}", (sx, -1.30, 1.46), (0.06, 0.42, 0.26), mat_body, rot=(math.radians(-12.0), 0.0, 0.0), bevel_w=0.02, parent=parent)


def build_suspension_frame(mat_dark, mat_gold, parent):
    # Heavy chassis ladder frame, solid axles, differentials & golden coilover shocks
    add_box("ChassisSubframe", (0.0, 0.0, 0.50), (0.72, 2.20, 0.16), mat_dark, bevel_w=0.02, parent=parent)
    for ay in (-0.90, 0.88):
        add_cyl(f"Axle_{'F' if ay > 0 else 'R'}", (0.0, ay, 0.48), 0.065, 1.65, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=12, parent=parent)
        # Differential pumpkin
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.14, location=(0.0, ay, 0.48))
        diff = bpy.context.active_object
        diff.name = f"Diff_{'F' if ay > 0 else 'R'}"
        assign_mat(diff, mat_dark)
        set_smooth(diff)
        diff.parent = parent
        # Diagonal suspension links & golden shocks
        for sx in (-0.54, 0.54):
            add_cyl(f"Shock_{sx}_{ay}", (sx, ay, 0.68), 0.048, 0.42, mat_gold, rot=(0.0, sx * math.radians(14.0), 0.0), segs=10, parent=parent)
            add_cyl(f"LinkArm_{sx}_{ay}", (sx * 0.7, ay * 0.5, 0.48), 0.036, 0.90, mat_dark, rot=(math.radians(90.0), 0.0, 0.0), segs=8, parent=parent)


def build_monster_wheel(name, loc, is_left, mat_dark, mat_rim, mat_neon):
    """
    Creates a single merged Monster Wheel object with its ORIGIN at the exact wheel center!
    Includes rounded tire profile, 14 angled off-road tread lugs, deep-dish 6-spoke rim,
    glowing neon rim ring, and neon lug nuts.
    """
    parts = []
    tire_r = 0.47
    tire_w = 0.46
    out_sign = -1.0 if is_left else 1.0

    # 1. Rounded thick tire carcass (smooth beveled off-road profile)
    main_tire = add_cyl("tmp_tire", (0, 0, 0), tire_r, tire_w * 0.88, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=28, bevel_w=0.075)
    parts.append(main_tire)

    # 2. 14 sleek tucked chevron monster-truck tread blocks around the tire
    num_lugs = 14
    for i in range(num_lugs):
        ang = (float(i) / float(num_lugs)) * math.tau
        for side_off in (-0.11, 0.11):
            ang_s = ang + (0.10 if side_off > 0 else -0.10)
            ly = math.cos(ang_s) * (tire_r - 0.03)
            lz = math.sin(ang_s) * (tire_r - 0.03)
            lug = add_box(
                f"tmp_lug_{i}_{side_off}",
                (side_off, ly, lz),
                (0.20, 0.09, 0.085),
                mat_dark,
                rot=(ang_s + math.radians(90.0), 0.0, math.radians(20.0 if side_off > 0 else -20.0)),
                bevel_w=0.018,
            )
            parts.append(lug)

    # 3. Deep-dish dark inner wheel well + visible 6-spoke rim + center hub!
    rim_back = add_cyl("tmp_rim_back", (out_sign * 0.02, 0, 0), 0.28, tire_w * 0.62, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=24)
    parts.append(rim_back)
    rim_lip = add_torus("tmp_rim_lip", (out_sign * 0.17, 0, 0), 0.265, 0.032, mat_rim, rot=(0.0, math.radians(90.0), 0.0), major_seg=28, minor_seg=10)
    parts.append(rim_lip)
    hub_cap = add_cyl("tmp_hub", (out_sign * 0.16, 0, 0), 0.105, 0.10, mat_dark, rot=(0.0, math.radians(90.0), 0.0), segs=16, bevel_w=0.015)
    parts.append(hub_cap)

    for s in range(6):
        ang = (float(s) / 6.0) * math.tau
        sy = math.cos(ang) * 0.16
        sz = math.sin(ang) * 0.16
        spoke = add_box(
            f"tmp_spoke_{s}",
            (out_sign * 0.175, sy, sz),
            (0.055, 0.18, 0.068),
            mat_rim,
            rot=(ang, 0.0, 0.0),
            bevel_w=0.012,
        )
        parts.append(spoke)

    # 4. Crisp Glowing Neon Rim Ring + 5 Neon Lug Bolts (clearly visible on outer face!)
    neon_ring = add_torus(
        "tmp_neon_ring",
        (out_sign * (tire_w * 0.44), 0, 0),
        0.285,
        0.024,
        mat_neon,
        rot=(0.0, math.radians(90.0), 0.0),
        major_seg=28,
        minor_seg=10,
    )
    parts.append(neon_ring)

    for b in range(5):
        ang = (float(b) / 5.0) * math.tau
        bolt = add_cyl(
            f"tmp_bolt_{b}",
            (out_sign * 0.215, math.cos(ang) * 0.068, math.sin(ang) * 0.068),
            0.016,
            0.03,
            mat_neon,
            rot=(0.0, math.radians(90.0), 0.0),
            segs=8,
        )
        parts.append(bolt)

    # Apply modifiers & join all parts into one clean Wheel mesh with origin at (0,0,0), then move to loc!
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


def render_preview(out_png):
    # Quick studio 3/4 preview render so we can visually inspect the sculpted car!
    bpy.ops.object.camera_add(location=(3.4, 3.8, 2.15))
    cam = bpy.context.active_object
    direction = Vector((0.0, 0.1, 0.85)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 48.0
    bpy.context.scene.camera = cam

    # Soft studio lighting
    bpy.ops.object.light_add(type="AREA", location=(4.5, 4.0, 5.5))
    key = bpy.context.active_object
    key.data.energy = 850.0
    key.data.size = 4.5
    key.rotation_euler = (Vector((0, 0, 0.8)) - key.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(-4.0, 2.0, 3.0))
    fill = bpy.context.active_object
    fill.data.energy = 320.0
    fill.data.size = 4.0
    fill.rotation_euler = (Vector((0, 0, 0.8)) - fill.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(0.0, -5.0, 3.5))
    rim_l = bpy.context.active_object
    rim_l.data.energy = 400.0
    rim_l.data.size = 3.5
    rim_l.rotation_euler = (Vector((0, 0, 0.8)) - rim_l.location).to_track_quat("-Z", "Y").to_euler()

    world = bpy.data.worlds.new("StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.92, 0.94, 0.97, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    # Try EEVEE or Cycles CPU for realistic materials!
    for eng in ("CYCLES", "BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except Exception:
            pass
    if scene.render.engine == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = 14
        scene.cycles.use_denoising = False

    scene.render.resolution_x = 720
    scene.render.resolution_y = 520
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    # Remove studio lights/camera before exporting GLB
    for obj in (cam, key, fill, rim_l):
        bpy.data.objects.remove(obj, do_unlink=True)


def main():
    clear_scene()

    # Named PBR materials in deep linear RGB (exact names used by Godot Garage for live color swapping!)
    mat_body = make_mat("Mat_Body", (0.11, 0.035, 0.34), roughness=0.26, metallic=0.18, coat=0.65)
    mat_accent = make_mat("Mat_Accent", (0.18, 0.80, 0.03), roughness=0.25, metallic=0.10, coat=0.55)
    mat_secondary = make_mat("Mat_Secondary", (0.94, 0.95, 0.97), roughness=0.28, metallic=0.06, coat=0.45)
    mat_neon = make_mat("Mat_Neon", (0.20, 1.0, 0.16), roughness=0.14, metallic=0.05, emission=(0.20, 1.0, 0.16), emission_strength=3.6)
    mat_glass = make_mat("Mat_Glass", (0.02, 0.03, 0.05), roughness=0.06, metallic=0.55, coat=0.95)
    mat_chrome = make_mat("Mat_Chrome", (0.86, 0.89, 0.93), roughness=0.12, metallic=0.94)
    mat_dark = make_mat("Mat_Dark", (0.025, 0.028, 0.035), roughness=0.65, metallic=0.12)
    mat_rim = make_mat("Mat_Rim", (0.12, 0.14, 0.18), roughness=0.24, metallic=0.78)
    mat_red = make_mat("Mat_IntakeRed", (0.78, 0.04, 0.04), roughness=0.22, metallic=0.18, emission=(0.78, 0.04, 0.04), emission_strength=0.5)
    mat_gold = make_mat("Mat_ShockGold", (0.90, 0.58, 0.04), roughness=0.28, metallic=0.70)

    # Build Body Assembly
    body_root = bpy.data.objects.new("BodyAssembly", None)
    bpy.context.collection.objects.link(body_root)

    build_sculpted_muscle_shell(mat_body, mat_accent, mat_secondary, mat_glass, mat_dark, body_root)
    build_front_grille_and_bullbar(mat_dark, mat_neon, body_root)
    build_v8_supercharger(mat_chrome, mat_dark, mat_red, body_root)
    build_gt_spoiler(mat_body, mat_dark, body_root)
    build_suspension_frame(mat_dark, mat_gold, body_root)

    body_obj = join_children_to_single_mesh(body_root, "Body")

    # Build 4 Separate Monster Wheels (exact wheel-center origins for steering & spinning in Godot!)
    # Note: In Blender +Y is forward, -X is left, +X is right, +Z is up.
    wheel_fl = build_monster_wheel("Wheel_FL", (-0.89,  0.88, 0.49), True,  mat_dark, mat_rim, mat_neon)
    wheel_fr = build_monster_wheel("Wheel_FR", ( 0.89,  0.88, 0.49), False, mat_dark, mat_rim, mat_neon)
    wheel_rl = build_monster_wheel("Wheel_RL", (-0.89, -0.90, 0.49), True,  mat_dark, mat_rim, mat_neon)
    wheel_rr = build_monster_wheel("Wheel_RR", ( 0.89, -0.90, 0.49), False, mat_dark, mat_rim, mat_neon)

    # Save editable .blend in assets/blender/ (ignored by Godot) and export clean .glb to assets/cars/
    out_dir = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\cars"
    blend_dir = r"C:\Users\Osedy\Documents\CUN\GAME\nuevo-proyecto-de-juego\assets\blender"
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(blend_dir, exist_ok=True)
    blend_path = os.path.join(blend_dir, "muscle_monster_v8.blend")
    glb_path = os.path.join(out_dir, "muscle_monster_v8.glb")
    preview_path = r"C:\Users\Osedy\.gemini\antigravity\brain\aed401ef-768b-484a-a9a1-e529198d6cb0\scratch\blender_car_preview.png"

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("Saved .blend:", blend_path)

    # Export clean .glb (Y-up, -Z forward for Godot 4!)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print("Exported .glb:", glb_path)

    # Render preview image so we can inspect the model!
    render_preview(preview_path)
    print("Rendered preview:", preview_path)


if __name__ == "__main__":
    main()
