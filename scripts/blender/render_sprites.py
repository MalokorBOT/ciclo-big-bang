"""Renderizza gli asset della scena (setup_scene.py) in fogli di sprite per il tavolo, più manifest.json.

    blender --background assets/blender/pieces.blend --python scripts/blender/render_sprites.py -- --out assets/table/sprites

Per ogni asset: camera ortografica fissa (vista "side" a 35 gradi dall'alto come le pedine di oggi, o "top" dall'alto
per gli asset che il gioco gira lungo il lato), sfondo trasparente, EEVEE. L'inquadratura è la stessa per tutti i
fotogrammi di tutte le Action dell'asset, così il punto di base (pivot) non si muove. Il manifest dice per ogni asset:
fotogrammi, colonne del foglio, larghezza e altezza dell'immagine in lati di esagono, pivot (0..1 dall'alto a sinistra),
larghezza del modello e le Action (primo fotogramma, quanti, fps, ciclo).
"""
import json
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Euler, Vector

PX_PER_SIDE = 220
MARGIN = 0.06
COLUMNS = 8
SIDE_ELEVATION = 35.0


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[argv.index("--out") + 1] if "--out" in argv else "assets/table/sprites"
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    return os.path.abspath(out), only


def setup_render(scene):
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_percentage = 100
    try:
        scene.eevee.taa_render_samples = 16
    except AttributeError:
        pass
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (0.06, 0.06, 0.08, 1)
    background.inputs["Strength"].default_value = 1.0


def rig(scene):
    for name in ("BKB_Camera", "BKB_Sun", "BKB_Fill"):
        if name in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[name], do_unlink=True)
    cam = bpy.data.objects.new("BKB_Camera", bpy.data.cameras.new("BKB_Camera"))
    cam.data.type = "ORTHO"
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.clip_start = 0.01
    cam.data.clip_end = 100.0
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("BKB_Sun", bpy.data.lights.new("BKB_Sun", "SUN"))
    sun.data.energy = 3.2
    sun.rotation_euler = Euler((math.radians(40), math.radians(-28), math.radians(-35)))
    scene.collection.objects.link(sun)
    return cam


def point_camera(cam, view, elevation=SIDE_ELEVATION):
    if view == "top":
        cam.rotation_euler = Euler((0, 0, 0))
    else:
        cam.rotation_euler = Euler((math.radians(90 - elevation), 0, 0))
    direction = cam.rotation_euler.to_matrix() @ Vector((0, 0, 1))
    cam.location = direction * 20.0
    bpy.context.view_layer.update()


def assign(root, action):
    ad = root.animation_data
    for track in ad.nla_tracks:
        track.mute = True
    ad.action = action
    if hasattr(ad, "action_slot") and ad.action_slot is None and len(action.slots) > 0:
        ad.action_slot = action.slots[0]


def release(root):
    ad = root.animation_data
    ad.action = None
    for track in ad.nla_tracks:
        track.mute = False


def bounds(scene, cam, root, actions):
    """Estremi (in coordinate della camera) di tutti i fotogrammi di tutte le Action, contorni compresi."""
    to_cam = cam.matrix_world.inverted()
    lo = Vector((1e9, 1e9))
    hi = Vector((-1e9, -1e9))
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for action, frames in actions:
        assign(root, action)
        for f in range(1, frames + 1):
            scene.frame_set(f)
            depsgraph = bpy.context.evaluated_depsgraph_get()
            for obj in root.children_recursive:
                if obj.type != "MESH":
                    continue
                evaluated = obj.evaluated_get(depsgraph)
                mesh = evaluated.to_mesh()
                for v in mesh.vertices:
                    p = to_cam @ (evaluated.matrix_world @ v.co)
                    lo.x, lo.y = min(lo.x, p.x), min(lo.y, p.y)
                    hi.x, hi.y = max(hi.x, p.x), max(hi.y, p.y)
                evaluated.to_mesh_clear()
    release(root)
    return lo, hi


def frame_camera(scene, cam, lo, hi, margin):
    size = (hi - lo) * (1.0 + margin)
    res_x = max(8, int(math.ceil(size.x * PX_PER_SIDE)))
    res_y = max(8, int(math.ceil(size.y * PX_PER_SIDE)))
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    cam.data.ortho_scale = res_x / PX_PER_SIDE
    centre = (lo + hi) * 0.5
    offset = cam.rotation_euler.to_matrix() @ Vector((centre.x, centre.y, 0))
    cam.location = cam.location + offset
    bpy.context.view_layer.update()
    return res_x, res_y, centre


def pivot_of(res, centre):
    """Dove cade l'origine dell'asset (la base) nell'immagine: 0..1 da sinistra e dall'alto.
    La camera punta all'origine e poi si sposta di `centre`: l'origine finisce in -centre."""
    width = res[0] / PX_PER_SIDE
    height = res[1] / PX_PER_SIDE
    u = 0.5 - centre.x / width
    v = 0.5 + centre.y / height
    return [round(u, 4), round(v, 4)]


def render_frames(scene, root, actions, folder):
    paths = []
    for action, frames in actions:
        assign(root, action)
        for f in range(1, frames + 1):
            scene.frame_set(f)
            path = os.path.join(folder, "%s_%03d.png" % (action.name, f))
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            paths.append(path)
    release(root)
    return paths


def pack(paths, res, out_path):
    count = len(paths)
    columns = min(COLUMNS, count)
    rows = int(math.ceil(count / columns))
    w, h = res
    sheet = np.zeros((rows * h, columns * w, 4), dtype=np.float32)
    for i, path in enumerate(paths):
        image = bpy.data.images.load(path)
        pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
        bpy.data.images.remove(image)
        r, c = divmod(i, columns)
        sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = pixels
    out = bpy.data.images.new(os.path.basename(out_path), columns * w, rows * h, alpha=True)
    out.pixels = sheet[::-1].ravel()
    out.filepath_raw = out_path
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    return columns


def main():
    out, only = args()
    os.makedirs(out, exist_ok=True)
    scene = bpy.context.scene
    specs = json.loads(scene["bkb_specs"])
    widths = json.loads(scene["bkb_widths"])
    setup_render(scene)
    cam = rig(scene)
    manifest_path = os.path.join(out, "manifest.json")
    manifest = {"version": 1, "px_per_side": PX_PER_SIDE, "assets": {}}
    if only and os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
    roots = {o["asset"]: o for o in bpy.data.objects if o.get("asset") and o.type == "EMPTY"}
    temp = tempfile.mkdtemp(prefix="bkb_sprites_")
    for asset, spec in specs.items():
        if only and asset not in only:
            continue
        # Solo l'asset di turno, al centro.
        for name, root in roots.items():
            root.location = (0, 0, 0) if name == asset else (0, 0, -1000)
            for col in root.users_collection:
                col.hide_render = name != asset
        actions = []
        for name, (frames, loop) in spec["actions"].items():
            actions.append((bpy.data.actions["%s_%s" % (asset, name)], frames))
        point_camera(cam, spec["view"], spec.get("elevation", SIDE_ELEVATION))
        lo, hi = bounds(scene, cam, roots[asset], actions)
        res_x, res_y, centre = frame_camera(scene, cam, lo, hi, 0.0 if asset == "route" else MARGIN)
        res = (res_x, res_y)
        paths = render_frames(scene, roots[asset], actions, temp)
        columns = pack(paths, res, os.path.join(out, asset + ".png"))
        start = 0
        entry_actions = {}
        for name, (frames, loop) in spec["actions"].items():
            entry_actions[name] = {"start": start, "count": frames, "fps": scene.render.fps, "loop": bool(loop)}
            start += frames
        manifest["assets"][asset] = {
            "sheet": asset + ".png", "frame": list(res), "columns": columns,
            "width": round(res[0] / PX_PER_SIDE, 4), "height": round(res[1] / PX_PER_SIDE, 4),
            "pivot": pivot_of(res, centre), "model_width": widths[asset], "tint": spec["tint"], "view": spec["view"], "hud": spec.get("hud", False),
            "actions": entry_actions,
        }
        print("BKB reso:", asset, res, "fotogrammi", len(paths))
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)
    print("BKB manifest:", manifest_path)


main()
