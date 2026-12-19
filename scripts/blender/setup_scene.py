"""Scena degli asset di BIG Katan BENG!: modelli cel-shaded retro space-punk da renderizzare in sprite.

Idempotente: svuota e ricrea collezioni, materiali, modelli e Action a ogni lancio.
Scala: 1 lato di esagono = 1.0 unità. Asse Z in alto, la base di ogni pedina poggia in (0, 0, 0).

    blender --background --factory-startup --python scripts/blender/setup_scene.py -- --save assets/blender/pieces.blend

Le misure vengono dalla Sezione 8 della scheda (SCHEDA_GIOCO.md) e da TableView (PIECE_WIDTH, ROUTE_GAP,
ROUTE_THICK). Lo script controlla gli ingombri e si ferma con errore se un modello è fuori misura.
"""
import json
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# ---------------- Misure (in lati di esagono) ----------------

ROUTE_GAP = 0.17
ROUTE_THICK = 0.3
FPS = 24

# nome: (larghezza del modello, vista, tinta del giocatore, action -> (fotogrammi, ciclo))
# vista "side" = 3/4 dall'alto come le pedine di oggi; "top" = dall'alto (si ruota lungo il lato nel gioco).
SPECS = {
    "outpost": {"width": 0.8, "view": "side", "tint": True, "actions": {"build": (12, False)}},
    "city": {"width": 1.08, "view": "side", "tint": True, "actions": {"build": (12, False)}},
    "spaceport": {"width": 1.08, "view": "side", "tint": True, "actions": {"build": (12, False)}},
    "metropolis": {"width": 1.3, "view": "side", "tint": True, "actions": {"build": (14, False)}},
    "route": {"width": 1.0 - 2.0 * ROUTE_GAP, "view": "top", "tint": True, "actions": {"connect": (8, False)}},
    "ship": {"width": 0.86, "view": "top", "tint": True, "actions": {"idle": (1, True)}},
    "corsair": {"width": 0.9, "view": "side", "tint": False, "actions": {"idle": (1, True)}},
    "raider": {"width": 1.15, "view": "side", "tint": False,
               "actions": {"enter": (12, False), "idle_warp": (16, True), "exit": (10, False)}},
}

# ---------------- Pulizia ----------------


def wipe():
    for collection in list(bpy.data.collections):
        if collection.name in ("Base_Ref", "Pieces") or collection.name.startswith("Asset_"):
            for obj in list(collection.all_objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(collection)
    for obj in list(bpy.data.objects):
        if obj.get("bkb"):
            bpy.data.objects.remove(obj, do_unlink=True)
    for action in list(bpy.data.actions):
        if action.get("bkb"):
            bpy.data.actions.remove(action)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for material in list(bpy.data.materials):
        if material.get("bkb"):
            bpy.data.materials.remove(material)


def collection(name, parent=None):
    col = bpy.data.collections.new(name)
    (parent or bpy.context.scene.collection).children.link(col)
    return col


# ---------------- Materiali ----------------


def toon_material(name, color, steps=(0.0, 0.35, 0.7), shades=(0.38, 0.68, 1.0), glow=0.0):
    """Toon_SpacePunk: luce diffusa -> Shader to RGB -> ColorRamp a tacche nette, AO leggero, emissione."""
    mat = bpy.data.materials.new(name)
    mat["bkb"] = True
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value = (1, 1, 1, 1)
    to_rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    elements = ramp.color_ramp.elements
    while len(elements) < len(steps):
        elements.new(0.5)
    for element, at, shade in zip(elements, steps, shades):
        element.position = at
        element.color = (shade, shade, shade, 1)
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.15
    ao_mix = nodes.new("ShaderNodeMix")
    ao_mix.data_type = "RGBA"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Factor"].default_value = 0.35
    base = nodes.new("ShaderNodeMix")
    base.data_type = "RGBA"
    base.blend_type = "MULTIPLY"
    base.inputs["Factor"].default_value = 1.0
    base.inputs["B"].default_value = color
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.0 + glow
    links.new(diffuse.outputs["BSDF"], to_rgb.inputs["Shader"])
    links.new(to_rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], ao_mix.inputs["A"])
    links.new(ao.outputs["AO"], ao_mix.inputs["B"])
    links.new(ao_mix.outputs["Result"], base.inputs["A"])
    links.new(base.outputs["Result"], emission.inputs["Color"])
    links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def flat_material(name, color, strength=1.0):
    """Colore pieno senza ombre: contorni neri e parti accese."""
    mat = bpy.data.materials.new(name)
    mat["bkb"] = True
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = color
    emission.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_materials():
    m = {}
    # Le pedine sono grigio chiaro: il gioco le moltiplica per il colore del giocatore.
    m["hull"] = toon_material("Toon_SpacePunk", (0.92, 0.92, 0.92, 1))
    m["panel"] = toon_material("Toon_SpacePunk_Panel", (0.66, 0.67, 0.7, 1))
    m["dark"] = toon_material("Toon_SpacePunk_Dark", (0.3, 0.31, 0.34, 1))
    m["glass"] = toon_material("Toon_SpacePunk_Glass", (0.78, 0.9, 1.0, 1), shades=(0.6, 0.85, 1.0))
    m["lamp"] = flat_material("Lamp_Amber", (1.0, 0.72, 0.25, 1), 2.0)
    m["lamp_white"] = flat_material("Lamp_White", (1.0, 1.0, 1.0, 1), 1.5)
    m["outline"] = flat_material("Outline_Black", (0.0, 0.0, 0.0, 1), 1.0)
    m["outline"].use_backface_culling = True
    # Corsaro e Razziatore hanno i loro colori (non si tingono).
    m["rust"] = toon_material("Toon_SpacePunk_Rust", (0.55, 0.22, 0.16, 1))
    m["iron"] = toon_material("Toon_SpacePunk_Iron", (0.28, 0.26, 0.3, 1))
    m["void"] = flat_material("BlackHole_Core", (0.0, 0.0, 0.0, 1), 1.0)
    m["disk_hot"] = flat_material("BlackHole_Disk", (1.0, 0.45, 0.1, 1), 1.0)
    m["disk_cold"] = flat_material("BlackHole_Disk_Outer", (0.5, 0.2, 0.95, 1), 1.0)
    return m


# ---------------- Geometria ----------------


def mesh_object(name, build, material, col, parent, loc=(0, 0, 0), rot=(0, 0, 0), outline=0.016):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    # Normali sempre verso fuori: il guscio del contorno cresce dalla parte giusta.
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj["bkb"] = True
    col.objects.link(obj)
    obj.parent = parent
    obj.location = loc
    obj.rotation_euler = rot
    mesh.materials.append(material)
    for poly in mesh.polygons:
        poly.use_smooth = False
    if outline > 0.0:
        # Contorno nero: guscio a normali invertite col materiale del contorno, visto solo da dietro.
        mesh.materials.append(MATS["outline"])
        mod = obj.modifiers.new("Outline", "SOLIDIFY")
        mod.thickness = outline
        mod.offset = 1.0
        mod.use_flip_normals = True
        mod.use_rim = False
        mod.material_offset = 1
    return obj


def box(sx, sy, sz):
    def build(bm):
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(0, 0, sz * 0.5), verts=bm.verts)
    return build


def cylinder(radius, height, sides=6, radius_top=None):
    def build(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius,
                              radius2=radius if radius_top is None else radius_top, depth=height)
        bmesh.ops.translate(bm, vec=(0, 0, height * 0.5), verts=bm.verts)
        if sides == 6:
            # Un angolo dell'esagono verso +X: la larghezza della base è il diametro.
            bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(30), 3, "Z"))
    return build


def dome(radius, segments=10):
    def build(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=max(4, segments // 2), radius=radius)
        for vert in [v for v in bm.verts if v.co.z < -1e-4]:
            vert.co.z = 0.0
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    return build


def torus(major, minor, segments=24):
    def build(bm):
        ring = []
        for i in range(segments):
            a = math.tau * i / segments
            ring.append([])
            for j in range(6):
                b = math.tau * j / 6
                r = major + minor * math.cos(b)
                ring[-1].append(bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b) * 0.35)))
        for i in range(segments):
            for j in range(6):
                a, b = ring[i][j], ring[(i + 1) % segments][j]
                c, d = ring[(i + 1) % segments][(j + 1) % 6], ring[i][(j + 1) % 6]
                bm.faces.new((a, b, c, d))
    return build


def root_empty(name, col):
    root = bpy.data.objects.new(name, None)
    root["bkb"] = True
    root.empty_display_type = "PLAIN_AXES"
    col.objects.link(root)
    return root


# ---------------- Modelli ----------------


def build_outpost(col, root):
    m = MATS
    mesh_object("outpost_base", cylinder(0.4, 0.08), m["dark"], col, root)
    mesh_object("outpost_deck", cylinder(0.34, 0.05), m["panel"], col, root, (0, 0, 0.08))
    mesh_object("outpost_dome", dome(0.2), m["hull"], col, root, (0.02, 0.02, 0.13))
    mesh_object("outpost_window", box(0.1, 0.02, 0.05), m["glass"], col, root, (0.02, -0.19, 0.19), outline=0.0)
    mesh_object("outpost_tank", cylinder(0.07, 0.2, 8), m["hull"], col, root, (-0.22, 0.12, 0.13))
    mesh_object("outpost_mast", box(0.03, 0.03, 0.32), m["dark"], col, root, (0.2, 0.14, 0.13))
    mesh_object("outpost_lamp", box(0.06, 0.06, 0.06), m["lamp"], col, root, (0.2, 0.14, 0.45), outline=0.006)


def build_city(col, root):
    m = MATS
    mesh_object("city_base", cylinder(0.54, 0.09), m["dark"], col, root)
    mesh_object("city_deck", cylinder(0.47, 0.05), m["panel"], col, root, (0, 0, 0.09))
    mesh_object("city_tower_a", box(0.22, 0.22, 0.5), m["hull"], col, root, (-0.18, 0.08, 0.14))
    mesh_object("city_tower_b", box(0.18, 0.18, 0.34), m["hull"], col, root, (0.16, 0.14, 0.14))
    mesh_object("city_dome", dome(0.17), m["glass"], col, root, (0.12, -0.18, 0.14))
    mesh_object("city_band", box(0.24, 0.24, 0.04), m["dark"], col, root, (-0.18, 0.08, 0.5))
    mesh_object("city_windows", box(0.16, 0.02, 0.2), m["lamp"], col, root, (-0.18, -0.04, 0.26), outline=0.0)
    mesh_object("city_antenna", box(0.025, 0.025, 0.28), m["dark"], col, root, (-0.18, 0.08, 0.64))
    mesh_object("city_beacon", box(0.05, 0.05, 0.05), m["lamp"], col, root, (-0.18, 0.08, 0.92), outline=0.006)


def build_spaceport(col, root):
    m = MATS
    mesh_object("port_base", cylinder(0.54, 0.09), m["dark"], col, root)
    mesh_object("port_pad", cylinder(0.36, 0.04, 12), m["panel"], col, root, (0.06, 0.0, 0.09))
    mesh_object("port_ring", torus(0.3, 0.04), m["lamp"], col, root, (0.06, 0.0, 0.14), outline=0.0)
    mesh_object("port_gantry", box(0.12, 0.12, 0.6), m["hull"], col, root, (-0.34, 0.12, 0.09))
    mesh_object("port_arm", box(0.32, 0.06, 0.06), m["dark"], col, root, (-0.2, 0.12, 0.58))
    mesh_object("port_rocket", cylinder(0.08, 0.36, 8, 0.0), m["hull"], col, root, (0.06, 0.0, 0.13))
    mesh_object("port_light", box(0.05, 0.05, 0.05), m["lamp"], col, root, (-0.34, 0.12, 0.72), outline=0.006)


def build_metropolis(col, root):
    m = MATS
    mesh_object("metro_base", cylinder(0.65, 0.1), m["dark"], col, root)
    mesh_object("metro_deck", cylinder(0.57, 0.05), m["panel"], col, root, (0, 0, 0.1))
    mesh_object("metro_spire", cylinder(0.12, 0.95, 6, 0.04), m["hull"], col, root, (0, 0.05, 0.15))
    mesh_object("metro_ring", torus(0.24, 0.045), m["lamp"], col, root, (0, 0.05, 0.62), outline=0.0)
    for i, (x, y, h) in enumerate(((-0.34, 0.1, 0.42), (0.34, 0.14, 0.36), (-0.12, -0.32, 0.26), (0.26, -0.26, 0.3))):
        mesh_object("metro_tower_%d" % i, box(0.16, 0.16, h), m["hull"], col, root, (x, y, 0.15))
        mesh_object("metro_window_%d" % i, box(0.1, 0.02, h * 0.4), m["lamp"], col, root, (x, y - 0.085, 0.15 + h * 0.4), outline=0.0)
    mesh_object("metro_tip", box(0.05, 0.05, 0.05), m["lamp_white"], col, root, (0, 0.05, 1.1), outline=0.006)


def build_route(col, root):
    m = MATS
    length = SPECS["route"]["width"]
    # La Rotta corre lungo +X da 0 a length: nel gioco parte dal punto «from» del lato.
    mesh_object("route_rail", box(length, ROUTE_THICK * 0.62, 0.05), m["hull"], col, root, (length * 0.5, 0, 0), outline=0.01)
    ties = 5
    for i in range(ties):
        x = length * (i + 0.5) / ties
        mesh_object("route_tie_%d" % i, box(0.05, ROUTE_THICK, 0.07), m["dark"], col, root, (x, 0, 0), outline=0.006)
    mesh_object("route_light", box(length * 0.9, 0.025, 0.08), m["lamp"], col, root, (length * 0.5, 0, 0), outline=0.0)


def build_ship(col, root):
    m = MATS
    length = SPECS["ship"]["width"]
    # La Navetta punta verso +X (nel gioco si gira lungo il lato).
    mesh_object("ship_body", box(length * 0.62, 0.2, 0.12), m["hull"], col, root, (0, 0, 0))
    mesh_object("ship_nose", cylinder(0.1, length * 0.22, 6, 0.0), m["hull"], col, root, (length * 0.31, 0, 0.06), (0, math.pi / 2, 0))
    mesh_object("ship_wing", box(length * 0.3, 0.42, 0.04), m["panel"], col, root, (-length * 0.1, 0, 0.03))
    mesh_object("ship_cockpit", box(0.12, 0.1, 0.05), m["glass"], col, root, (length * 0.14, 0, 0.12))
    mesh_object("ship_engine", box(0.06, 0.14, 0.08), m["lamp"], col, root, (-length * 0.31 - 0.02, 0, 0.02), outline=0.0)


def build_corsair(col, root):
    m = MATS
    mesh_object("corsair_hull", cylinder(0.22, 0.5, 6, 0.08), m["rust"], col, root, (0, 0, 0.12))
    mesh_object("corsair_keel", box(0.5, 0.14, 0.12), m["iron"], col, root, (0, 0, 0.0))
    mesh_object("corsair_wing_l", box(0.08, 0.42, 0.04), m["iron"], col, root, (-0.32, 0, 0.3), (0.4, 0, 0))
    mesh_object("corsair_wing_r", box(0.08, 0.42, 0.04), m["iron"], col, root, (0.32, 0, 0.3), (-0.4, 0, 0))
    mesh_object("corsair_mast", box(0.03, 0.03, 0.42), m["iron"], col, root, (0, 0.02, 0.62))
    mesh_object("corsair_flag", box(0.2, 0.02, 0.12), m["outline"], col, root, (0.1, 0.02, 0.92), outline=0.0)
    mesh_object("corsair_eye", box(0.08, 0.02, 0.06), m["disk_hot"], col, root, (0, -0.19, 0.42), outline=0.0)


def build_raider(col, root):
    m = MATS
    width = SPECS["raider"]["width"]
    # Il Razziatore è un buco nero sospeso: sfera nera, disco di accrescimento caldo dentro e viola fuori.
    hole = root_empty("raider_hole", col)
    hole.parent = root
    hole.location = (0, 0, 0.45)
    mesh_object("raider_core", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=0.2),
                m["void"], col, hole, outline=0.0)
    disk = root_empty("raider_disk", col)
    disk.parent = hole
    disk.rotation_euler = (math.radians(12), 0, 0)
    mesh_object("raider_disk_hot", torus(width * 0.28, 0.09), m["disk_hot"], col, disk, outline=0.0)
    mesh_object("raider_disk_cold", torus(width * 0.44, 0.06, 32), m["disk_cold"], col, disk, outline=0.0)
    mesh_object("raider_shadow", cylinder(0.22, 0.005, 16), m["void"], col, root, outline=0.0)


BUILDERS = {"outpost": build_outpost, "city": build_city, "spaceport": build_spaceport, "metropolis": build_metropolis,
            "route": build_route, "ship": build_ship, "corsair": build_corsair, "raider": build_raider}

# ---------------- Animazioni (solo grafica) ----------------


def key(obj, frame, **values):
    for prop, value in values.items():
        setattr(obj, prop, value)
        obj.keyframe_insert(prop, frame=frame)


def finish_action(obj, name, asset, frames, loop):
    """Chiude l'Action corrente, la rinomina e la mette in una traccia NLA tutta sua."""
    action = obj.animation_data.action
    action.name = "%s_%s" % (asset, name)
    action["bkb"] = True
    action["asset"] = asset
    action["frames"] = frames
    action["loop"] = loop
    action.use_fake_user = True
    track = obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(action.name, 1, action)
    strip.name = name
    obj.animation_data.action = None
    return action


def animate(asset, root):
    root.animation_data_create()
    for name, (frames, loop) in SPECS[asset]["actions"].items():
        end = frames
        if name == "build":
            # Sale dal suolo con un piccolo rimbalzo.
            key(root, 1, scale=(0.6, 0.6, 0.02))
            key(root, int(end * 0.6), scale=(1.04, 1.04, 1.12))
            key(root, int(end * 0.8), scale=(0.98, 0.98, 0.95))
            key(root, end, scale=(1, 1, 1))
        elif name == "connect":
            # La Rotta si estrude da un capo all'altro.
            key(root, 1, scale=(0.02, 1, 1))
            key(root, end, scale=(1, 1, 1))
        elif name == "idle":
            key(root, 1, scale=(1, 1, 1))
        elif name == "enter":
            key(root, 1, scale=(0.02, 0.02, 0.02), rotation_euler=(0, 0, -math.pi))
            key(root, int(end * 0.7), scale=(1.15, 1.15, 1.15), rotation_euler=(0, 0, -0.2))
            key(root, end, scale=(1, 1, 1), rotation_euler=(0, 0, 0))
        elif name == "idle_warp":
            # Un giro chiuso: il primo e l'ultimo fotogramma combaciano.
            key(root, 1, scale=(1, 1, 1), rotation_euler=(0, 0, 0))
            key(root, end // 2 + 1, scale=(1.04, 1.04, 0.97), rotation_euler=(0, 0, math.pi))
            key(root, end + 1, scale=(1, 1, 1), rotation_euler=(0, 0, math.tau))
        elif name == "exit":
            key(root, 1, scale=(1, 1, 1), rotation_euler=(0, 0, 0))
            key(root, int(end * 0.3), scale=(1.12, 1.12, 1.12), rotation_euler=(0, 0, 0.6))
            key(root, end, scale=(0.02, 0.02, 0.02), rotation_euler=(0, 0, math.pi * 1.5))
        finish_action(root, name, asset, frames, loop)
    root.scale = (1, 1, 1)
    root.rotation_euler = (0, 0, 0)


# ---------------- Riferimenti e controlli ----------------


def build_reference(col):
    """Un esagono di lato 1 (punta in alto come nel gioco) con i marker di angoli e lati."""
    corners = [Vector((math.cos(math.radians(60 * i - 30)), math.sin(math.radians(60 * i - 30)), 0)) for i in range(6)]
    mesh = bpy.data.meshes.new("hex_ref")
    mesh.from_pydata(corners, [(i, (i + 1) % 6) for i in range(6)], [])
    hex_obj = bpy.data.objects.new("hex_ref", mesh)
    hex_obj["bkb"] = True
    col.objects.link(hex_obj)
    for i, c in enumerate(corners):
        marker = bpy.data.objects.new("corner_%d" % i, None)
        marker["bkb"] = True
        marker.empty_display_type = "SPHERE"
        marker.empty_display_size = 0.04
        marker.location = c
        col.objects.link(marker)
        mid = (c + corners[(i + 1) % 6]) * 0.5
        edge = bpy.data.objects.new("edge_%d" % i, None)
        edge["bkb"] = True
        edge.empty_display_type = "SINGLE_ARROW"
        edge.empty_display_size = 0.15
        edge.location = mid
        along = corners[(i + 1) % 6] - c
        edge.rotation_euler = (0, math.pi / 2, math.atan2(along.y, along.x))
        col.objects.link(edge)


def model_width(root):
    """Larghezza del modello lungo X (in lati), in posa di riposo, senza contorni."""
    # Misurato nello spazio della radice: le tracce NLA (che scalano la radice) non contano.
    to_root = root.matrix_world.inverted()
    xs = []
    for obj in root.children_recursive:
        if obj.type != "MESH" or obj.name.endswith("_shadow"):
            continue
        for v in obj.data.vertices:
            xs.append((to_root @ obj.matrix_world @ v.co).x)
    return max(xs) - min(xs)


def normalize(root, wanted):
    """Navetta e Corsaro non hanno una misura nella scheda: si portano alla larghezza scelta."""
    bpy.context.view_layer.update()
    factor = wanted / model_width(root)
    for obj in root.children:
        obj.location = obj.location * factor
        obj.scale = obj.scale * factor


def check(roots):
    bpy.context.view_layer.update()
    problems = []
    report = {}
    for asset, root in roots.items():
        width = model_width(root)
        wanted = SPECS[asset]["width"]
        report[asset] = round(width, 4)
        if abs(width - wanted) > wanted * 0.05:
            problems.append("%s: largo %.3f, atteso %.3f" % (asset, width, wanted))
        names = {t.name for t in root.animation_data.nla_tracks}
        for action in SPECS[asset]["actions"]:
            if action not in names:
                problems.append("%s: manca l'Action %s" % (asset, action))
    return report, problems


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    save = argv[argv.index("--save") + 1] if "--save" in argv else None
    scene = bpy.context.scene
    scene.render.fps = FPS
    wipe()
    # La scena di partenza di Blender (cubo, luce, camera) non serve.
    for name in ("Cube", "Light", "Camera"):
        if name in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[name], do_unlink=True)
    global MATS
    MATS = make_materials()
    reference = collection("Base_Ref")
    reference.hide_render = True
    build_reference(reference)
    pieces = collection("Pieces")
    roots = {}
    for i, asset in enumerate(SPECS):
        col = collection("Asset_" + asset, pieces)
        root = root_empty(asset, col)
        root["asset"] = asset
        BUILDERS[asset](col, root)
        if asset in ("ship", "corsair"):
            normalize(root, SPECS[asset]["width"])
        animate(asset, root)
        # Nella vista del file stanno in fila; il render li mette uno per volta al centro.
        root.location = (i * 2.0, 3.0, 0.0)
        roots[asset] = root
    bpy.context.view_layer.update()
    for root in roots.values():
        root.location = (0, 0, 0)
    report, problems = check(roots)
    for i, root in enumerate(roots.values()):
        root.location = (i * 2.0, 3.0, 0.0)
    scene["bkb_specs"] = json.dumps({a: {"width": s["width"], "view": s["view"], "tint": s["tint"],
                                         "actions": {n: list(v) for n, v in s["actions"].items()}} for a, s in SPECS.items()})
    scene["bkb_widths"] = json.dumps(report)
    print("BKB larghezze dei modelli:", json.dumps(report))
    if problems:
        for p in problems:
            print("BKB ERRORE:", p)
        sys.exit(1)
    if save:
        bpy.ops.wm.save_as_mainfile(filepath=bpy.path.abspath(save) if save.startswith("//") else save)
        print("BKB salvato:", save)


MATS = {}
main()
