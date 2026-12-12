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


def add_cyl(loc, r1, r2, depth, mat, rot=(0, 0, 0), segs=10, smooth=False):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj, smooth)
    return obj


def add_ico(loc, radius, scale_v, mat, rot=(0, 0, 0), subdiv=2, jitter=0.16, seed=1):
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


def add_torus(loc, maj_r, min_r, mat, rot=(0, 0, 0), maj_s=24, min_s=8):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=maj_r, minor_radius=min_r,
        major_segments=maj_s, minor_segments=min_s,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    assign_mat(obj, mat)
    set_smooth(obj, True)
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


def add_pine(loc, sc, m_trunk, m_leaf, m_snow=None):
    x, y, z = loc
    parts = [
        add_cyl((x, y, z + 0.55 * sc), 0.22 * sc, 0.16 * sc, 1.1 * sc, m_trunk, segs=7),
        add_cyl((x, y, z + 1.55 * sc), 1.15 * sc, 0.08 * sc, 1.65 * sc, m_leaf, segs=7),
        add_cyl((x, y, z + 2.45 * sc), 0.88 * sc, 0.06 * sc, 1.45 * sc, m_leaf, segs=7),
        add_cyl((x, y, z + 3.25 * sc), 0.60 * sc, 0.02 * sc, 1.15 * sc, m_snow if m_snow else m_leaf, segs=7),
    ]
    return parts


# 1. MOUNTAIN PEAK ISLAND (Cordillera Montaña / Forestal!)
def build_mountain_peak_island():
    clear_scene()
    m_rock = make_mat("Mat_MtnRock", (0.36, 0.34, 0.38), roughness=0.90)
    m_grass = make_mat("Mat_MtnGrass", (0.20, 0.54, 0.24), roughness=0.82)
    m_snow = make_mat("Mat_MtnSnow", (0.94, 0.97, 1.0), roughness=0.55)
    m_trunk = make_mat("Mat_Trunk", (0.34, 0.20, 0.12), roughness=0.90)
    m_pine = make_mat("Mat_Pine", (0.12, 0.42, 0.20), roughness=0.78)

    parts = [
        add_cyl((0, 0, -5.8), 1.2, 5.4, 6.4, m_rock, segs=9),
        add_cyl((0, 0, -1.8), 5.6, 6.4, 2.4, m_rock, segs=10),
        add_cyl((0, 0, -0.35), 6.4, 6.0, 0.85, m_grass, segs=10),
        # Towering rocky alpine peak + snow cap on one half of the island!
        add_cyl((-2.2, 1.4, 2.6), 3.4, 0.6, 5.2, m_rock, segs=7),
        add_cyl((-2.2, 1.4, 4.6), 1.45, 0.12, 2.1, m_snow, segs=7),
        add_ico((2.6, -2.0, 0.55), 0.95, (1.2, 1.0, 0.8), m_rock, seed=101),
    ]
    parts.extend(add_pine((2.6, 1.6, 0.0), 1.15, m_trunk, m_pine))
    parts.extend(add_pine((0.8, -2.5, 0.0), 0.90, m_trunk, m_pine))
    parts.extend(add_pine((-3.4, -1.8, 0.0), 0.80, m_trunk, m_pine))
    join_and_export(parts, "MountainPeakIsland", "mountain_peak_island.glb")


# 2. ICE GLACIER ISLAND (Reino de Hielo / Nieve!)
def build_ice_glacier_island():
    clear_scene()
    m_ice_deep = make_mat("Mat_IceDeep", (0.12, 0.48, 0.78), roughness=0.22, metallic=0.18, coat=0.7)
    m_ice_glow = make_mat("Mat_IceGlow", (0.45, 0.90, 1.0), roughness=0.14, metallic=0.15, emission=(0.35, 0.85, 1.0), emission_strength=1.1, coat=0.8)
    m_snow = make_mat("Mat_SnowCap", (0.93, 0.97, 1.0), roughness=0.60)
    m_trunk = make_mat("Mat_Trunk", (0.30, 0.22, 0.16), roughness=0.90)
    m_pine_ice = make_mat("Mat_PineIce", (0.20, 0.50, 0.58), roughness=0.72)

    parts = [
        add_cyl((0, 0, -6.2), 0.9, 5.2, 7.0, m_ice_deep, segs=8),
        add_cyl((0, 0, -1.9), 5.4, 6.5, 2.4, m_ice_deep, segs=9),
        add_cyl((0, 0, -0.35), 6.5, 6.2, 0.85, m_snow, segs=9),
        # Jagged glowing crystal glacier spires!
        add_cyl((-2.4, 1.6, 2.5), 1.75, 0.12, 5.0, m_ice_glow, rot=(math.radians(8), math.radians(-10), 0), segs=6),
        add_cyl((-0.9, 2.8, 1.6), 1.15, 0.08, 3.3, m_ice_glow, rot=(math.radians(-12), math.radians(14), 0), segs=6),
        add_cyl((3.0, -1.5, 1.4), 1.05, 0.08, 2.9, m_ice_glow, rot=(math.radians(10), math.radians(16), 0), segs=6),
    ]
    parts.extend(add_pine((2.2, 1.9, 0.0), 1.05, m_trunk, m_pine_ice, m_snow))
    parts.extend(add_pine((-2.6, -2.0, 0.0), 0.85, m_trunk, m_pine_ice, m_snow))
    join_and_export(parts, "IceGlacierIsland", "ice_glacier_island.glb")


# 3. VOLCANIC MAGMA ISLAND (Cumbre Volcánica!)
def build_volcanic_island():
    clear_scene()
    m_basalt = make_mat("Mat_Basalt", (0.14, 0.11, 0.12), roughness=0.88, metallic=0.12)
    m_char = make_mat("Mat_CharRock", (0.26, 0.14, 0.12), roughness=0.86)
    m_lava = make_mat("Mat_LavaGlow", (1.0, 0.30, 0.02), roughness=0.22, emission=(1.0, 0.34, 0.02), emission_strength=3.2)

    parts = [
        add_cyl((0, 0, -6.0), 1.1, 5.4, 6.6, m_basalt, segs=8),
        add_cyl((0, 0, -1.8), 5.6, 6.4, 2.4, m_char, segs=9),
        add_cyl((0, 0, -0.35), 6.4, 6.0, 0.85, m_basalt, segs=9),
        # Volcanic cone with glowing lava crater & magma veins!
        add_cyl((-1.6, 1.2, 2.0), 3.3, 1.35, 4.2, m_basalt, segs=8),
        add_cyl((-1.6, 1.2, 4.05), 1.15, 1.20, 0.35, m_lava, segs=8),
        # Glowing lava rivers & jagged obsidian spikes
        add_cyl((2.0, -1.2, 0.05), 1.8, 1.5, 0.18, m_lava, segs=7),
        add_cyl((2.9, 1.8, 1.5), 0.72, 0.05, 3.1, m_char, rot=(math.radians(12), math.radians(-14), 0), segs=5),
        add_cyl((-3.2, -2.0, 1.2), 0.65, 0.05, 2.5, m_basalt, rot=(math.radians(-16), math.radians(12), 0), segs=5),
    ]
    join_and_export(parts, "VolcanicIsland", "volcanic_island.glb")


# 4. AQUA CORAL ISLAND (Mar / Acuático!)
def build_aqua_coral_island():
    clear_scene()
    m_reef = make_mat("Mat_ReefRock", (0.14, 0.56, 0.64), roughness=0.58)
    m_sand = make_mat("Mat_BeachSand", (0.95, 0.86, 0.62), roughness=0.80)
    m_coral_p = make_mat("Mat_CoralPink", (0.98, 0.28, 0.58), roughness=0.40, emission=(0.98, 0.28, 0.58), emission_strength=0.9)
    m_coral_c = make_mat("Mat_CoralCyan", (0.04, 0.92, 0.86), roughness=0.35, emission=(0.04, 0.92, 0.86), emission_strength=1.2)
    m_trunk = make_mat("Mat_PalmTrunk", (0.52, 0.34, 0.18), roughness=0.84)
    m_frond = make_mat("Mat_PalmLeaf", (0.16, 0.72, 0.34), roughness=0.68)

    parts = [
        add_cyl((0, 0, -5.6), 1.3, 5.2, 6.0, m_reef, segs=9),
        add_cyl((0, 0, -1.7), 5.4, 6.4, 2.2, m_reef, segs=10),
        add_cyl((0, 0, -0.35), 6.4, 6.1, 0.85, m_sand, segs=11),
        # Glowing turquoise lagoon pool + pink & cyan reef corals!
        add_cyl((1.5, -1.0, 0.04), 2.3, 2.1, 0.16, m_coral_c, segs=10),
        add_cyl((-2.5, -1.8, 1.2), 0.55, 0.14, 2.4, m_coral_p, rot=(math.radians(14), math.radians(-12), 0), segs=7),
        add_cyl((-1.8, -2.3, 0.9), 0.42, 0.10, 1.8, m_coral_p, rot=(math.radians(-18), math.radians(15), 0), segs=7),
        add_cyl((3.2, 1.4, 1.1), 0.48, 0.10, 2.2, m_coral_c, rot=(math.radians(-12), math.radians(-18), 0), segs=7),
        # Stylized tropical palm tree!
        add_cyl((-2.2, 1.8, 1.8), 0.32, 0.20, 3.8, m_trunk, rot=(math.radians(10), math.radians(8), 0), segs=8),
    ]
    for k in range(5):
        ang = (k / 5.0) * math.tau
        parts.append(add_cyl(
            (-1.9 + math.cos(ang) * 1.15, 2.0 + math.sin(ang) * 1.15, 3.55),
            0.55, 0.04, 2.2, m_frond,
            rot=(math.radians(68) * math.sin(ang), math.radians(-68) * math.cos(ang), ang),
            segs=5
        ))
    join_and_export(parts, "AquaCoralIsland", "aqua_coral_island.glb")


# 5. SPACE ASTEROID ISLAND (Sector Espacial / Futurista!)
def build_space_asteroid_island():
    clear_scene()
    m_astro = make_mat("Mat_Astro", (0.18, 0.12, 0.32), roughness=0.78, metallic=0.25)
    m_astro2 = make_mat("Mat_AstroDark", (0.10, 0.07, 0.20), roughness=0.82, metallic=0.30)
    m_ring = make_mat("Mat_HoloCyan", (0.04, 0.94, 0.90), roughness=0.12, emission=(0.04, 0.94, 0.90), emission_strength=2.6)
    m_crys = make_mat("Mat_SpacePink", (0.86, 0.22, 0.98), roughness=0.14, emission=(0.86, 0.22, 0.98), emission_strength=2.4)

    parts = [
        add_ico((0, 0, -2.0), 5.6, (1.15, 1.05, 0.72), m_astro, subdiv=2, jitter=0.18, seed=201),
        add_ico((3.2, 2.2, 0.4), 1.7, (1.1, 0.95, 0.85), m_astro2, subdiv=2, jitter=0.18, seed=202),
        # Glowing orbital halo ring around the floating asteroid!
        add_torus((0, 0, -0.6), 7.6, 0.22, m_ring, rot=(math.radians(16), math.radians(-12), 0)),
        # Glowing cosmic violet crystals jutting out
        add_cyl((-2.0, 1.4, 2.5), 0.75, 0.05, 4.2, m_crys, rot=(math.radians(12), math.radians(-16), 0), segs=6),
        add_cyl((-0.7, 2.4, 1.7), 0.50, 0.04, 2.8, m_ring, rot=(math.radians(-15), math.radians(18), 0), segs=6),
        add_cyl((1.8, -2.4, 1.6), 0.55, 0.04, 2.6, m_crys, rot=(math.radians(18), math.radians(14), 0), segs=6),
    ]
    join_and_export(parts, "SpaceAsteroidIsland", "space_asteroid_island.glb")


if __name__ == "__main__":
    build_mountain_peak_island()
    build_ice_glacier_island()
    build_volcanic_island()
    build_aqua_coral_island()
    build_space_asteroid_island()
    print("PACK 5 WORLDS COMPLETE!")
