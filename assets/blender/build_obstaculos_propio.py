# Parte 46: más piezas propias para el Parkour (bpy, sin IA).
#  bloque_cuadros_a..d : cubo de 1 m con la cara de arriba a cuadros (se escala en el juego)
#  disco_colgante      : disco a cuadros de 1 m de radio con borde amarillo/negro y cable
#  diana               : diana de aterrizaje (anillos) de 1 m de radio, 4 cm de alto
#  arco_roca           : arco natural de roca que pasa por encima de la carretera (luz 10 m)
#  cubo_cristal        : cubo hueco de cristal con aristas de neón (la ruta pasa por dentro)
# Uso: python3 build_obstaculos_propio.py
import bpy, bmesh, math, random, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_parkour_propio import reset, mat, _link, finish, box, tube, M
from mathutils import Vector, noise


def checker_top(z, half_x, half_y, n, m1, m2, name="top"):
    for mm, par in ((m1, 0), (m2, 1)):
        bm = bmesh.new()
        for i in range(n):
            for j in range(n):
                if (i + j) % 2 != par:
                    continue
                x0 = -half_x + 2 * half_x * i / n
                x1 = -half_x + 2 * half_x * (i + 1) / n
                y0 = -half_y + 2 * half_y * j / n
                y1 = -half_y + 2 * half_y * (j + 1) / n
                vs = [bm.verts.new((x0, y0, z)), bm.verts.new((x1, y0, z)), bm.verts.new((x1, y1, z)), bm.verts.new((x0, y1, z))]
                bm.faces.new(vs)
        _link(bm, name, mm)


def bloque(name, c1, c2, side):
    reset()
    a = mat("Cuadro1_" + name, c1, 0.5, 0.1)
    b = mat("Cuadro2_" + name, c2, 0.5, 0.1)
    s = mat("Lado_" + name, side, 0.55, 0.2)
    box((0, 0, 0.5), (1.0, 1.0, 1.0), s, 0.0)
    checker_top(1.002, 0.5, 0.5, 6, a, b)
    # Franja amarilla y negra arriba
    for k in range(8):
        mm = M["yellow"] if k % 2 == 0 else M["black"]
        t = -0.5 + (k + 0.5) / 8.0
        for sx in (-1, 1):
            box((sx * 0.503, t, 0.94), (0.01, 0.125, 0.1), mm, 0.0)
            box((t, sx * 0.503, 0.94), (0.125, 0.01, 0.1), mm, 0.0)
    finish(name)


def disco():
    reset()
    a = mat("DiscoBlanco", (0.92, 0.92, 0.9), 0.5, 0.1)
    b = mat("DiscoNegro", (0.06, 0.06, 0.07), 0.5, 0.1)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=1.0, radius2=1.0, depth=0.18)
    bmesh.ops.translate(bm, vec=(0, 0, -0.09), verts=bm.verts)
    _link(bm, "base", M["yellow"], smooth=True)
    # cuadros en anillos/sectores
    for mm, par in ((a, 0), (b, 1)):
        bm = bmesh.new()
        for r in range(4):
            r0, r1 = 0.95 * r / 4, 0.95 * (r + 1) / 4
            for s in range(16):
                if (r + s) % 2 != par:
                    continue
                t0, t1 = math.tau * s / 16, math.tau * (s + 1) / 16
                vs = [bm.verts.new((math.cos(t0) * r0, math.sin(t0) * r0, 0.003)), bm.verts.new((math.cos(t0) * r1, math.sin(t0) * r1, 0.003)),
                      bm.verts.new((math.cos(t1) * r1, math.sin(t1) * r1, 0.003)), bm.verts.new((math.cos(t1) * r0, math.sin(t1) * r0, 0.003))]
                bm.faces.new(vs)
        _link(bm, "cuadros", mm)
    # Cables a un gancho 10 m arriba
    for k in range(3):
        t = math.tau * k / 3
        tube((math.cos(t) * 0.85, math.sin(t) * 0.85, 0.0), (0, 0, 10.0), 0.025, M["dark"], 6)
    tube((0, 0, 10.0), (0, 0, 10.6), 0.12, M["steel"], 10)
    finish("disco_colgante")


def diana():
    reset()
    cols = [(0.85, 0.1, 0.08), (0.95, 0.95, 0.92), (0.12, 0.45, 0.9), (0.95, 0.95, 0.92), (0.95, 0.75, 0.1)]
    for k, c in enumerate(cols):
        r = 1.0 - k * 0.19
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=r, radius2=r, depth=0.02)
        bmesh.ops.translate(bm, vec=(0, 0, 0.01 + k * 0.004), verts=bm.verts)
        _link(bm, "anillo%d" % k, mat("Diana%d" % k, c, 0.5, 0.0, 0.6 if k == 4 else 0.0))
    finish("diana")


def arco_roca():
    reset()
    roca = mat("RocaArco", (0.5, 0.42, 0.33), 0.92, 0.0)
    pasto = mat("PastoArco", (0.3, 0.56, 0.18), 0.85, 0.0)
    # Arco: tubo grueso deformado por ruido siguiendo media elipse (luz 10 m, alto 9 m)
    bm = bmesh.new()
    rings, segs = 28, 14
    rows = []
    for i in range(rings + 1):
        t = math.pi * i / rings
        cx, cz = -6.5 * math.cos(t), 8.0 * math.sin(t)
        th = 1.6 + 1.1 * (1 - math.sin(t)) + 0.35 * noise.noise(Vector((i * 0.4, 0, 0)))
        nx, nz = -math.cos(t), math.sin(t)  # normal hacia afuera de la elipse aprox.
        tx, tz = math.sin(t) * 6.5, math.cos(t) * 8.0
        L = math.hypot(tx, tz)
        tx, tz = tx / L, tz / L
        nx, nz = -tz, tx
        row = []
        for s in range(segs):
            a = math.tau * s / segs
            n = noise.noise(Vector((i * 0.5, s * 0.7, 3.3)))
            rr = th * (1 + 0.25 * n)
            ox = nx * math.cos(a) * rr
            oz = nz * math.cos(a) * rr
            oy = math.sin(a) * rr * 1.2
            row.append(bm.verts.new((cx + ox, oy, cz + oz - 0.6)))
        rows.append(row)
    for i in range(rings):
        for s in range(segs):
            s2 = (s + 1) % segs
            bm.faces.new((rows[i][s], rows[i][s2], rows[i + 1][s2], rows[i + 1][s]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _link(bm, "arco", roca, smooth=True)
    random.seed(4)
    for k in range(7):
        t = random.uniform(0.25, 2.9)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=random.uniform(0.5, 0.9),
                                              location=(-6.5 * math.cos(t), random.uniform(-0.6, 0.6), 8.0 * math.sin(t) + 1.0))
        o = bpy.context.active_object
        o.data.materials.append(pasto)
        for p in o.data.polygons:
            p.use_smooth = True
    finish("arco_roca")


def cubo_cristal():
    reset()
    vidrio = mat("VidrioCubo", (0.55, 0.85, 1.0), 0.05, 0.2, 0.25)
    vidrio.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.28
    vidrio.blend_method = "BLEND"
    vidrio.use_backface_culling = False
    neon = mat("NeonCubo", (0.2, 1.0, 0.9), 0.3, 0.0, 3.0)
    neon2 = mat("NeonCubo2", (1.0, 0.3, 0.9), 0.3, 0.0, 3.0)
    e = 0.06
    for x in (-0.5, 0.5):
        for y in (-0.5, 0.5):
            box((x, y, 0.5), (e, e, 1.0), neon, 0.0)
        box((x, 0, 1.0), (e, 1.0, e), neon2, 0.0)
        box((x, 0, 0.0), (e, 1.0, e), neon2, 0.0)
    for y in (-0.5, 0.5):
        box((0, y, 1.0), (1.0, e, e), neon, 0.0)
        box((0, y, 0.0), (1.0, e, e), neon, 0.0)
    # paredes laterales y techo de cristal (los lados del cubo que cruzan la ruta quedan abiertos)
    box((0, -0.5, 0.5), (1.0, 0.01, 1.0), vidrio, 0.0)
    box((0, 0.5, 0.5), (1.0, 0.01, 1.0), vidrio, 0.0)
    box((0, 0, 1.0), (1.0, 1.0, 0.01), vidrio, 0.0)
    finish("cubo_cristal")


if __name__ == "__main__":
    bloque("bloque_cuadros_a", (0.95, 0.55, 0.1), (0.98, 0.85, 0.2), (0.9, 0.4, 0.08))
    bloque("bloque_cuadros_b", (0.2, 0.6, 0.95), (0.55, 0.85, 1.0), (0.12, 0.4, 0.8))
    bloque("bloque_cuadros_c", (0.9, 0.15, 0.2), (1.0, 0.5, 0.5), (0.7, 0.1, 0.15))
    bloque("bloque_cuadros_d", (0.98, 0.85, 0.15), (1.0, 0.97, 0.6), (0.85, 0.7, 0.1))
    disco()
    diana()
    arco_roca()
    cubo_cristal()
