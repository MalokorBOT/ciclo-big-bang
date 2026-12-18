"""Costruisce le 20 placche di un pianeta e le esporta in un solo file GLB.

Avvio:  blender --background --python tools/blender/build_plates.py
Regole del gioco: oggetti "Plate_00".."Plate_19", origine al centro del pianeta, raggio esterno circa 1.
Il rilievo viene da un rumore 3D sulla posizione, quindi è continuo da una placca all'altra.
"""
import json
import math
import os

import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models", "planet_plates.glb"))
N = 14                 # suddivisioni per lato della placca
INNER = 0.84           # raggio della faccia interna
GAP = 0.03             # fessura tra le placche
RELIEF = 0.05          # altezza massima del rilievo
BEVEL = 0.16           # quanto del bordo scende verso la fessura (in coordinate baricentriche)


def to_blender(v):
    # Godot (Y in alto) -> Blender (Z in alto). L'esportazione glTF fa il passaggio inverso.
    return Vector((v[0], -v[2], v[1]))


def fbm(p, octaves, scale):
    total, amp, freq = 0.0, 0.5, scale
    for _ in range(octaves):
        total += amp * noise.noise(p * freq)
        amp *= 0.5
        freq *= 2.1
    return total


def height(direction, edge):
    """Rilievo in un punto della sfera. edge: 0 sul bordo della placca, 1 al centro."""
    continents = fbm(direction + Vector((3.1, 1.7, 5.3)), 4, 1.6)          # -0.5..0.5 circa
    land = max(0.0, continents + 0.08)
    ridged = 1.0 - abs(noise.noise(direction * 5.5 + Vector((9.0, 2.0, 4.0))))
    mountains = land * ridged * ridged
    detail = fbm(direction + Vector((7.0, 7.0, 7.0)), 3, 9.0) * 0.12
    h = -0.012 + land * 0.035 + mountains * 0.06 + detail * (0.3 + land)
    h = max(-0.02, min(RELIEF, h))
    # Bordo smussato: la placca scende verso la fessura.
    rim = min(1.0, edge / BEVEL)
    rim = rim * rim * (3.0 - 2.0 * rim)
    return h * rim - 0.022 * (1.0 - rim)


def build_plate(index, a, b, c):
    center = (a + b + c) / 3.0
    a, b, c = a.lerp(center, GAP), b.lerp(center, GAP), c.lerp(center, GAP)
    verts, faces = [], []
    grid = {}
    for i in range(N + 1):
        for j in range(N + 1 - i):
            u, v = i / N, j / N
            w = 1.0 - u - v
            direction = (a * w + b * u + c * v).normalized()
            edge = min(u, v, w) * 3.0
            grid[(i, j)] = len(verts)
            verts.append(direction * (1.0 + height(direction, edge)))
    for i in range(N):
        for j in range(N - i):
            faces.append((grid[(i, j)], grid[(i + 1, j)], grid[(i, j + 1)]))
            if j < N - i - 1:
                faces.append((grid[(i + 1, j)], grid[(i + 1, j + 1)], grid[(i, j + 1)]))
    # Bordo: una seconda fila di vertici (copia) per avere uno spigolo netto tra cima e pareti.
    rim_keys = [(k, 0) for k in range(N + 1)] + [(N - k, k) for k in range(1, N + 1)] + [(0, N - k) for k in range(1, N)]
    top_rim, bottom_rim = [], []
    for key in rim_keys:
        p = verts[grid[key]]
        top_rim.append(len(verts))
        verts.append(p.copy())
        # Sotto la placca la roccia è irregolare.
        d = p.normalized()
        rough = noise.noise(d * 14.0 + Vector((index, 0.0, 0.0))) * 0.012
        bottom_rim.append(len(verts))
        verts.append(d * (INNER + rough))
    count = len(rim_keys)
    for k in range(count):
        n = (k + 1) % count
        faces.append((top_rim[k], bottom_rim[k], bottom_rim[n]))
        faces.append((top_rim[k], bottom_rim[n], top_rim[n]))
    # Fondo: ventaglio verso un punto centrale.
    bottom_center = len(verts)
    verts.append(center.normalized() * (INNER - 0.015))
    for k in range(count):
        n = (k + 1) % count
        faces.append((bottom_center, bottom_rim[n], bottom_rim[k]))

    mesh = bpy.data.meshes.new("Plate_%02d" % index)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    # Normali verso l'esterno: se la prima faccia guarda il centro, si inverte tutto.
    first = mesh.polygons[0]
    if first.normal.dot(first.center) < 0.0:
        mesh.flip_normals()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new("Plate_%02d" % index, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with open(os.path.join(HERE, "plate_topology.json"), "r", encoding="utf-8") as f:
        topo = json.load(f)
    points = [to_blender(v).normalized() for v in topo["vertices"]]
    tris = 0
    for index, face in enumerate(topo["faces"]):
        obj = build_plate(index, points[face[0]], points[face[1]], points[face[2]])
        tris += len(obj.data.polygons)
    radii = [v.co.length for o in bpy.data.objects for v in o.data.vertices]
    print("placche: %d, triangoli: %d, raggio min %.3f max %.3f" % (len(bpy.data.objects), tris, min(radii), max(radii)))
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_normals=True,
                              export_materials="NONE", export_yup=True)
    print("scritto", OUT)


main()
