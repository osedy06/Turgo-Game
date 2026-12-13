# Separa las ruedas de los carros de Edu (carros.glb) para que giren en el juego.
# Entrada: /tmp/edu/a_<estilo>.blend (carro ya alineado: +Y frente, piso en z=0) y wfit.json
# (centro y radio de cada rueda medidos en vistas laterales). Salida: assets/cars/edu/<estilo>.glb
# con los objetos Body y Wheel_FL/FR/RL/RR (origen en el eje de cada rueda) y el material Mat_EduTex.
import bpy, bmesh, json, os, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "cars", "edu"))
W = json.load(open(sys.argv[-1] if sys.argv[-1].endswith(".json") else "/tmp/edu/wfit.json"))
FILES = {"muscle": "muscle_street_v8", "sport": "sport_hyper_gt", "formula": "formula_apex_f1",
         "offroad": "offroad_baja_4x4", "monster": "muscle_monster_v8"}
KEYS = {"RF": "Wheel_FR", "LF": "Wheel_FL", "RB": "Wheel_RR", "LB": "Wheel_RL"}

for name, fname in FILES.items():
    bpy.ops.wm.open_mainfile(filepath=f"/tmp/edu/a_{name}.blend")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    body.name = "Body"
    mat = bpy.data.materials.new("Mat_EduTex")
    body.data.materials.clear()
    body.data.materials.append(mat)
    for key, wname in KEYS.items():
        w = W[name][key]
        sx = 1.0 if key[0] == "R" else -1.0
        cy, cz, r = w["cy"], w["cz"], w["r"]
        co = np.array([v.co[:] for v in body.data.vertices])
        d = np.hypot(co[:, 1] - cy, co[:, 2] - cz)
        side = co[:, 0] * sx > 0.25
        inside = side & (d < r * 0.95)
        x_out = np.abs(co[inside, 0]).max()
        width = 0.95 * r
        x_in = x_out - width
        sel = side & (d < r * 1.04) & (np.abs(co[:, 0]) > x_in)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bm.verts.ensure_lookup_table()
        faces = [f for f in bm.faces if all(sel[v.index] for v in f.verts)]
        # nueva malla con esas caras
        wm = bmesh.new()
        vmap = {}
        for f in faces:
            vs = []
            for v in f.verts:
                if v.index not in vmap:
                    vmap[v.index] = wm.verts.new(v.co)
                vs.append(vmap[v.index])
            try:
                nf = wm.faces.new(vs)
            except ValueError:
                continue
        # copiar UV
        uv_src = bm.loops.layers.uv.active
        uv_dst = wm.loops.layers.uv.new("UVMap")
        wm.faces.ensure_lookup_table()
        for f, nf in zip(faces, wm.faces):
            for l, nl in zip(f.loops, nf.loops):
                nl[uv_dst].uv = l[uv_src].uv
        center = Vector((sx * (x_out - width / 2), cy, cz))
        for v in wm.verts:
            v.co -= center
        me = bpy.data.meshes.new(wname)
        wm.to_mesh(me)
        wm.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(wname, me)
        ob.location = center
        bpy.context.collection.objects.link(ob)
        bmesh.ops.delete(bm, geom=faces, context="FACES")
        bm.to_mesh(body.data)
        bm.free()
        print(name, wname, "centro", [round(c, 3) for c in center], "r", r, "caras", len(faces))
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname + ".glb"), export_format="GLB",
                              export_image_format="NONE")
