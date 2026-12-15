# Utilería propia de Turbo Chaos 3D (Carrera y Parkour), modelada por código con bpy.
# Usa las mismas herramientas que build_parkour_propio.py. Exporta a assets/props/propio/<pieza>.glb
# en metros, origen abajo al centro, largo en X.
# Uso: python3 build_decor_propio.py
import bpy, math, os, sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_parkour_propio as B
from build_parkour_propio import box, tube, ring, prism_from_profile, mat, M

B.OUT = os.path.normpath(os.path.join(B.HERE, "..", "props", "propio"))
os.makedirs(B.OUT, exist_ok=True)


def rounded_rect(w, d, r, segs=4):
    pts = []
    for cx, cy, a0 in ((w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180), (w / 2 - r, -d / 2 + r, 270)):
        for k in range(segs + 1):
            a = math.radians(a0 + 90 * k / segs)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def extrude_xy(profile, z0, z1, material, bevel=0.0):
    """Extruye un perfil (x,y) en vertical de z0 a z1."""
    import bmesh
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z0)) for x, y in profile]
    b = [bm.verts.new((x, y, z1)) for x, y in profile]
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return B._link(bm, "ext", material, bevel)


def pilar_columna():
    """Columna de 1 m de alto (el juego la estira en vertical): sección redondeada con estrías."""
    B.reset()
    c = mat("ConcretoPilar", (0.62, 0.62, 0.6), 0.9)
    extrude_xy(rounded_rect(1.9, 1.5, 0.35, 5), 0.0, 1.0, c)
    for sx in (-1, 1):
        box((sx * 0.96, 0, 0.5), (0.06, 0.5, 1.0), mat("ConcretoOscuro", (0.45, 0.45, 0.44), 0.9), 0.0)
    for sy in (-1, 1):
        box((0, sy * 0.76, 0.5), (0.9, 0.05, 1.0), mat("ConcretoOscuro", (0.45, 0.45, 0.44), 0.9), 0.0)
    B.finish("pilar_columna")


def pilar_cabezal(W=7.0):
    """Cabezal tipo martillo con apoyos de neopreno y franjas reflectivas."""
    B.reset()
    c = mat("ConcretoPilar", (0.62, 0.62, 0.6), 0.9)
    prof = [(-W / 2, 1.1), (W / 2, 1.1), (W / 2, 0.75), (1.1, 0.0), (-1.1, 0.0), (-W / 2, 0.75)]
    o = prism_from_profile(prof, -1.2, 1.2, c, 0.04)
    for k in range(5):
        x = -W / 2 + 0.7 + k * (W - 1.4) / 4
        box((x, 0, 1.2), (0.5, 0.6, 0.2), M["black"], 0.02)
        box((x, 0, 1.33), (0.6, 0.7, 0.06), M["steel"], 0.01)
    for sx in (-1, 1):
        for k in range(6):
            box((sx * (W / 2 - 0.02), -1.0 + k * 0.4, 0.93), (0.02, 0.2, 0.3), M["yellow"] if k % 2 else M["black"], 0.0)
    B.finish("pilar_cabezal")


def tribuna():
    """Tribuna con techo voladizo, gradas, asientos de colores, barandas y banderas."""
    B.reset()
    L, D = 24.0, 9.0
    c = mat("ConcretoTribuna", (0.7, 0.7, 0.68), 0.85)
    s = M["steel"]
    # losa base
    box((0, 0, 0.3), (L + 1.0, D + 1.0, 0.6), c, 0.05)
    # gradas (escalones) subiendo hacia atrás (+Y)
    rows = 9
    seat_cols = [mat("Asiento%d" % i, col, 0.5) for i, col in enumerate([(0.85, 0.12, 0.1), (0.1, 0.35, 0.8), (0.95, 0.75, 0.05)])]
    for r in range(rows):
        y = -D / 2 + 0.6 + r * (D - 1.2) / rows
        z = 0.6 + r * 0.55
        box((0, y + 0.45, z * 0.5 + 0.3), (L, 0.9, z), c, 0.02)
        # asientos
        n = 30
        for k in range(n):
            x = -L / 2 + 0.5 + k * (L - 1.0) / (n - 1)
            sc = seat_cols[(r // 3 + (1 if abs(x) < 4 else 0)) % 3]
            box((x, y + 0.35, z + 0.32), (0.55, 0.42, 0.08), sc, 0.02)
            box((x, y + 0.58, z + 0.55), (0.55, 0.06, 0.45), sc, 0.02)
    top = 0.6 + rows * 0.55
    # muro trasero y laterales
    box((0, D / 2 + 0.1, top * 0.5 + 0.6), (L + 1.0, 0.3, top + 1.2), c, 0.03)
    for sx in (-1, 1):
        prof = [(-D / 2 - 0.4, 0.6), (D / 2 + 0.25, 0.6), (D / 2 + 0.25, top + 1.2), (-D / 2 + 0.6, 1.6)]
        o = prism_from_profile(prof, -0.15, 0.15, c, 0.02)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        o.data.transform(Matrix.Translation((sx * (L / 2 + 0.35), 0, 0)))
    # baranda delantera
    tube((-L / 2, -D / 2 - 0.2, 1.7), (L / 2, -D / 2 - 0.2, 1.7), 0.05, s)
    for k in range(13):
        x = -L / 2 + k * L / 12
        tube((x, -D / 2 - 0.2, 0.6), (x, -D / 2 - 0.2, 1.7), 0.04, s)
    # columnas y techo voladizo
    roof_z = top + 4.5
    for k in range(5):
        x = -L / 2 + 1 + k * (L - 2) / 4
        tube((x, D / 2 - 0.2, 0.6), (x, D / 2 - 0.2, roof_z), 0.18, s, 16)
        tube((x, D / 2 - 0.2, roof_z - 0.2), (x, -D / 2 - 0.6, roof_z + 0.6), 0.12, s, 12)
        tube((x, D / 2 - 0.2, top + 1.5), (x, -D / 2 - 0.6, roof_z + 0.5), 0.07, s, 10)
    roofm = mat("TechoTribuna", (0.9, 0.9, 0.92), 0.4, 0.3)
    o = box((0, -0.2, roof_z + 0.25), (L + 1.2, D + 1.4, 0.18), roofm, 0.03, Matrix.Rotation(-0.09, 4, "X"))
    for k in range(int(L / 2)):
        x = -L / 2 + 1 + k * 2
        box((x, -0.2, roof_z + 0.4), (0.1, D + 1.4, 0.12), s, 0.01, Matrix.Rotation(-0.09, 4, "X"))
    # pantalla y banderas
    box((0, D / 2 + 0.3, roof_z + 2.2), (6.0, 0.3, 3.0), M["dark"], 0.05)
    box((0, D / 2 + 0.12, roof_z + 2.2), (5.6, 0.05, 2.6), mat("Pantalla", (0.15, 0.6, 1.0), 0.2, 0.0, 2.5), 0.0)
    for sx in (-1, 1):
        x = sx * (L / 2 + 0.5)
        tube((x, D / 2, 0.6), (x, D / 2, roof_z + 5.0), 0.06, s, 8)
        box((x + sx * 0.8, D / 2, roof_z + 4.2), (1.5, 0.03, 1.0), M["red"] if sx > 0 else M["white"], 0.0)
        for k in range(4):
            box((x + sx * (0.3 + k * 0.4), D / 2 + 0.02, roof_z + 4.2), (0.2, 0.02, 1.0), M["black"] if (k % 2 == 0) == (sx > 0) else M["white"], 0.0)
    B.finish("tribuna")


def torre_luces(H=16.0):
    """Torre de iluminación de celosía con 6 reflectores."""
    B.reset()
    y_, s = M["steel"], M["steel"]
    box((0, 0, 0.25), (2.4, 2.4, 0.5), mat("ConcretoBase", (0.55, 0.55, 0.53), 0.9), 0.04)
    B.truss_column(0, 0, 0.5, H, 0.9, M["steel"], r=0.05, step=1.2)
    box((0, 0, H + 0.1), (3.6, 1.2, 0.2), M["dark"], 0.02)
    tube((-1.8, -0.6, H + 1.1), (1.8, -0.6, H + 1.1), 0.04, s, 8)
    for k in range(6):
        x = -1.5 + (k % 3) * 1.5
        z = H + 0.7 + (k // 3) * 1.1
        box((x, -0.1, z), (1.1, 0.5, 0.8), M["dark"], 0.06)
        box((x, -0.36, z), (0.95, 0.02, 0.65), M["light"], 0.0)
        for sx in (-1, 1):
            box((x + sx * 0.58, -0.1, z), (0.05, 0.25, 0.3), s, 0.01)
    # escalera
    for sx in (-1, 1):
        tube((sx * 0.25, 0.75, 0.5), (sx * 0.25, 0.75, H), 0.025, s, 6)
    for k in range(int(H / 0.35)):
        z = 0.7 + k * 0.35
        tube((-0.25, 0.75, z), (0.25, 0.75, z), 0.018, s, 6)
    box((0.9, 0.9, 0.9), (0.9, 0.7, 0.8), M["yellow"], 0.05)
    B.finish("torre_luces")


def barril():
    """Tres tambores de 200 L sobre una tarima."""
    B.reset()
    for k in range(10):
        box((-0.62 + k * 0.138, 0, 0.07), (0.1, 1.2, 0.03), M["wood"], 0.005)
    for y in (-0.5, 0.0, 0.5):
        box((0, y, 0.03), (1.3, 0.1, 0.06), M["wood"], 0.005)
    cols = [(0.85, 0.12, 0.08), (0.1, 0.35, 0.75), (0.95, 0.7, 0.05)]
    for i, (x, y) in enumerate(((-0.32, -0.3), (0.32, -0.3), (0.0, 0.3))):
        cm = mat("Tambor%d" % i, cols[i], 0.5, 0.5)
        tube((x, y, 0.09), (x, y, 0.97), 0.29, cm, 24)
        for z in (0.36, 0.66):
            ring((x, y, z), (0, 0, 1), 0.295, 0.018, cm, 24, 6)
        for z in (0.1, 0.96):
            ring((x, y, z), (0, 0, 1), 0.285, 0.02, M["steel"], 24, 6)
        tube((x + 0.15, y, 0.97), (x + 0.15, y, 0.99), 0.035, M["steel"], 10)
        box((x, y - 0.29, 0.6), (0.22, 0.01, 0.16), M["white"], 0.0)
    B.finish("barril")


def barrera_jersey(L=3.0):
    """Barrera de concreto tipo New Jersey con franjas reflectivas."""
    B.reset()
    c = mat("ConcretoBarrera", (0.75, 0.75, 0.72), 0.9)
    prof = [(-0.3, 0), (0.3, 0), (0.3, 0.08), (0.18, 0.33), (0.08, 0.81), (-0.08, 0.81), (-0.18, 0.33), (-0.3, 0.08)]
    o = prism_from_profile(prof, -L / 2, L / 2, c, 0.015)
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    n = 6
    for k in range(n):
        x = -L / 2 + (k + 0.5) * L / n
        for sy in (-1, 1):
            box((x, sy * 0.15, 0.58), (L / n - 0.05, 0.01, 0.2), M["red"] if k % 2 else M["white"], 0.0,
                Matrix.Rotation(sy * 0.2, 4, "X"))
    for sx in (-1, 1):
        box((sx * (L / 2 - 0.12), 0, 0.84), (0.1, 0.08, 0.06), M["steel"], 0.01)
    B.finish("barrera_jersey")


if __name__ == "__main__":
    pilar_columna()
    pilar_cabezal()
    tribuna()
    torre_luces()
    barril()
    barrera_jersey()
