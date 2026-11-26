"""
Taxi Nocturno - hero taxi generator.
Builds a smooth, beveled sedan-style taxi and exports it as a GLB asset.
Run with Blender 4.4:
  blender -b -P tools/blender_build_taxi.py
"""
import bpy
import bmesh
import math
import os
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSET_DIR = os.path.join(ROOT, "assets", "models", "vehicles", "taxi")
PREVIEW_DIR = os.path.join(ROOT, "docs")
os.makedirs(ASSET_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Scene reset
# ---------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.resolution_x = 1100
scene.render.resolution_y = 620
scene.render.film_transparent = False
scene.view_settings.view_transform = "Filmic"
scene.view_settings.look = "Medium High Contrast"


def make_material(name, base, metallic=0.0, roughness=0.5, emission=None,
                  emission_strength=0.0, coat=0.0, coat_roughness=0.1):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        raise RuntimeError("No Principled BSDF in material " + name)
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat > 0.0:
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = coat_roughness
        elif "Clearcoat" in bsdf.inputs:
            bsdf.inputs["Clearcoat"].default_value = coat
            bsdf.inputs["Clearcoat Roughness"].default_value = coat_roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


MAT_PAINT = make_material("TaxiPaint", (0.86, 0.43, 0.008), 0.35, 0.22, coat=1.0, coat_roughness=0.05)
MAT_DARK = make_material("DarkTrim", (0.012, 0.013, 0.016), 0.2, 0.4)
MAT_RUBBER = make_material("Rubber", (0.008, 0.008, 0.010), 0.0, 0.82)
MAT_GLASS = make_material("TintedGlass", (0.006, 0.012, 0.020), 0.55, 0.045)
MAT_CHROME = make_material("Chrome", (0.72, 0.74, 0.78), 1.0, 0.09)
MAT_RIM = make_material("Rim", (0.26, 0.28, 0.31), 0.92, 0.22)
MAT_HEADLIGHT = make_material("Headlight", (1.0, 0.96, 0.85), 0.2, 0.08,
                              emission=(1.0, 0.93, 0.78), emission_strength=6.0)
MAT_TAILLIGHT = make_material("Taillight", (0.35, 0.008, 0.004), 0.1, 0.1,
                              emission=(1.0, 0.03, 0.01), emission_strength=3.5)
MAT_SIGN = make_material("SignGlow", (0.9, 0.55, 0.08), 0.0, 0.25,
                         emission=(1.0, 0.62, 0.12), emission_strength=2.5)
MAT_PLATE = make_material("Plate", (0.75, 0.76, 0.72), 0.0, 0.35)

ALL_OBJECTS = []


def link(obj):
    bpy.context.collection.objects.link(obj)
    ALL_OBJECTS.append(obj)
    return obj


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        try:
            bpy.ops.object.modifier_apply(modifier=mod.name)
        except Exception:
            obj.modifiers.remove(mod)


def shade_smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


def add_bevel(obj, width=0.02, segments=2, angle=math.radians(35)):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = angle
    mod.harden_normals = True
    return mod


def mesh_from_loft(name, sections, profile_res=18, closed_caps=True):
    """sections: list of (y, half_width, bottom, top)."""
    verts = []
    for (y, hw, bottom, top) in sections:
        cz = (bottom + top) * 0.5
        hz = (top - bottom) * 0.5
        for i in range(profile_res):
            a = math.tau * i / profile_res
            # Superellipse: exponent < 1 gives a rounded rectangle.
            x = hw * math.copysign(abs(math.cos(a)) ** 0.48, math.cos(a))
            z = cz + hz * math.copysign(abs(math.sin(a)) ** 0.48, math.sin(a))
            verts.append((x, y, z))
    faces = []
    n = profile_res
    for s in range(len(sections) - 1):
        for i in range(n):
            a = s * n + i
            b = s * n + (i + 1) % n
            c = (s + 1) * n + (i + 1) % n
            d = (s + 1) * n + i
            faces.append((a, b, c, d))
    if closed_caps:
        faces.append(tuple(range(n - 1, -1, -1)))
        faces.append(tuple(range((len(sections) - 1) * n, len(sections) * n)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    link(obj)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return obj


# ---------------------------------------------------------------------------
# Body
# ---------------------------------------------------------------------------
body_sections = [
    (-2.24, 0.64, 0.36, 0.64),
    (-2.12, 0.82, 0.31, 0.77),
    (-1.82, 0.92, 0.26, 0.86),
    (-1.25, 0.97, 0.24, 0.94),
    (-0.62, 1.00, 0.23, 1.02),
    (0.10, 1.00, 0.23, 1.04),
    (0.82, 0.985, 0.24, 1.02),
    (1.48, 0.95, 0.26, 0.97),
    (2.02, 0.87, 0.30, 0.86),
    (2.20, 0.70, 0.36, 0.71),
]
body = mesh_from_loft("Body", body_sections, profile_res=20)
body.data.materials.append(MAT_PAINT)
body.data.materials.append(MAT_DARK)
shade_smooth(body)

# Wheel arches, cut with cylinders along X.
for wy in (-1.42, 1.44):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.49, depth=2.2,
                                        location=(0.0, wy, 0.39),
                                        rotation=(0.0, math.radians(90), 0.0))
    cutter = bpy.context.object
    cutter.name = "ArchCutter"
    mod = body.modifiers.new("WheelArches", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)

apply_modifiers(body)
add_bevel(body, 0.014, 2)
apply_modifiers(body)
shade_smooth(body)

# ---------------------------------------------------------------------------
# Cabin / greenhouse
# ---------------------------------------------------------------------------
cabin_sections = [
    (-1.06, 0.79, 0.99, 1.05),
    (-0.72, 0.835, 0.99, 1.24),
    (-0.30, 0.855, 0.99, 1.46),
    (0.42, 0.855, 0.99, 1.48),
    (0.94, 0.83, 0.99, 1.34),
    (1.32, 0.77, 0.99, 1.06),
]
cabin = mesh_from_loft("Cabin", cabin_sections, profile_res=20)
cabin.data.materials.append(MAT_PAINT)
cabin.data.materials.append(MAT_GLASS)
shade_smooth(cabin)
for poly in cabin.data.polygons:
    # Roof and bottom are painted, the side/front/rear surfaces are glass.
    if poly.normal.z > 0.95 or poly.normal.z < -0.78:
        poly.material_index = 0
    else:
        poly.material_index = 1
apply_modifiers(cabin)
add_bevel(cabin, 0.012, 2)
apply_modifiers(cabin)
shade_smooth(cabin)


def beveled_box(name, size, loc, material, bevel=0.02, rot=(0, 0, 0), segments=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(material)
    if bevel > 0:
        add_bevel(obj, bevel, segments, math.radians(45))
        apply_modifiers(obj)
    shade_smooth(obj)
    return obj


# Pillars and roof details.
for side in (-1.0, 1.0):
    beveled_box("PillarB", (0.045, 0.07, 0.44), (side * 0.862, 0.10, 1.22), MAT_DARK, bevel=0.01)
    beveled_box("Beltline", (0.025, 2.32, 0.028), (side * 0.875, 0.15, 1.005), MAT_CHROME,
                bevel=0.005)
    beveled_box("Skirt", (0.05, 2.7, 0.13), (side * 0.96, 0.03, 0.31), MAT_DARK, bevel=0.01)
    beveled_box("DoorSeamA", (0.012, 0.012, 0.54), (side * 1.005, -0.24, 0.72), MAT_DARK, bevel=0.0)
    beveled_box("DoorSeamB", (0.012, 0.012, 0.54), (side * 1.005, 0.78, 0.72), MAT_DARK, bevel=0.0)
    beveled_box("HandleFront", (0.035, 0.18, 0.035), (side * 1.012, 0.05, 0.93), MAT_CHROME, bevel=0.008)
    beveled_box("HandleRear", (0.035, 0.18, 0.035), (side * 1.012, 1.02, 0.93), MAT_CHROME, bevel=0.008)
    beveled_box("Mirror", (0.16, 0.10, 0.07), (side * 1.01, -0.80, 1.06), MAT_PAINT,
                bevel=0.015)
    beveled_box("MirrorGlass", (0.12, 0.012, 0.055), (side * 1.01, -0.855, 1.06), MAT_GLASS,
                bevel=0.004)

# Front and rear bumpers, grille, lights.
beveled_box("FrontBumper", (1.86, 0.28, 0.24), (0, -2.20, 0.48), MAT_DARK, bevel=0.05, segments=3)
beveled_box("RearBumper", (1.86, 0.28, 0.24), (0, 2.20, 0.48), MAT_DARK, bevel=0.05, segments=3)
beveled_box("FrontValance", (1.55, 0.14, 0.13), (0, -2.30, 0.34), MAT_DARK, bevel=0.02)
beveled_box("Grille", (0.94, 0.09, 0.22), (0, -2.31, 0.70), MAT_DARK, bevel=0.02)
for i in range(4):
    beveled_box("GrilleSlat", (0.82, 0.015, 0.025), (0, -2.365, 0.63 + i * 0.045),
                MAT_CHROME, bevel=0.003)
beveled_box("PlateFront", (0.44, 0.02, 0.12), (0, -2.345, 0.49), MAT_PLATE, bevel=0.005)
beveled_box("PlateRear", (0.44, 0.02, 0.12), (0, 2.345, 0.55), MAT_PLATE, bevel=0.005)

for side in (-1.0, 1.0):
    beveled_box("Headlight", (0.34, 0.06, 0.12), (side * 0.44, -2.245, 0.80),
                MAT_HEADLIGHT, bevel=0.02, segments=3)
    beveled_box("HeadlightTrim", (0.39, 0.03, 0.16), (side * 0.44, -2.225, 0.80),
                MAT_CHROME, bevel=0.01)
    beveled_box("Taillight", (0.48, 0.06, 0.15), (side * 0.61, 2.245, 0.78),
                MAT_TAILLIGHT, bevel=0.02, segments=3)
    beveled_box("TaillightTrim", (0.54, 0.03, 0.19), (side * 0.61, 2.225, 0.78),
                MAT_DARK, bevel=0.01)

# Exhaust.
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.05, depth=0.18,
                                    location=(-0.45, 2.30, 0.30),
                                    rotation=(math.radians(90), 0, 0))
exhaust = bpy.context.object
exhaust.name = "Exhaust"
exhaust.data.materials.append(MAT_CHROME)
shade_smooth(exhaust)
ALL_OBJECTS.append(exhaust)

# Roof sign.
beveled_box("SignBase", (1.0, 0.30, 0.20), (0, 0.02, 1.555), MAT_DARK, bevel=0.03)
beveled_box("SignGlow", (0.94, 0.02, 0.13), (0, -0.14, 1.555), MAT_SIGN, bevel=0.01)
beveled_box("SignGlowRear", (0.94, 0.02, 0.13), (0, 0.18, 1.555), MAT_SIGN, bevel=0.01)
beveled_box("Antenna", (0.02, 0.02, 0.34), (0.55, 1.24, 1.55), MAT_DARK, bevel=0.005)

# ---------------------------------------------------------------------------
# Wheels
# ---------------------------------------------------------------------------
def create_wheel(name, x, y):
    # Build the wheel around the origin, then place its object origin at the hub.
    parts = []
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.37, depth=0.26,
                                        end_fill_type="NGON",
                                        location=(0, 0, 0),
                                        rotation=(0, math.radians(90), 0))
    tire = bpy.context.object
    tire.name = name + "_Tire"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    add_bevel(tire, 0.045, 3, math.radians(40))
    apply_modifiers(tire)
    tire.data.materials.append(MAT_RUBBER)
    shade_smooth(tire)
    parts.append(tire)

    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.245, depth=0.275,
                                        location=(0.0, 0, 0),
                                        rotation=(0, math.radians(90), 0))
    rim = bpy.context.object
    rim.name = name + "_Rim"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    rim.data.materials.append(MAT_RIM)
    bevel_mod = rim.modifiers.new("RimEdge", "BEVEL")
    bevel_mod.width = 0.012
    bevel_mod.segments = 2
    apply_modifiers(rim)
    shade_smooth(rim)
    parts.append(rim)

    # Brake disc visible between the spokes.
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.19, depth=0.29,
                                        location=(0, 0, 0),
                                        rotation=(0, math.radians(90), 0))
    disc = bpy.context.object
    disc.name = name + "_Disc"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    disc.data.materials.append(MAT_RUBBER)
    parts.append(disc)

    for i in range(5):
        a = math.tau * i / 5
        spoke = beveled_box(name + "_Spoke", (0.075, 0.055, 0.34),
                            (0.135, 0, 0), MAT_RIM, bevel=0.012)
        spoke.rotation_euler[0] = a
        bpy.context.view_layer.objects.active = spoke
        spoke.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        parts.append(spoke)

    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.075, depth=0.30,
                                        location=(0, 0, 0),
                                        rotation=(0, math.radians(90), 0))
    hub = bpy.context.object
    hub.name = name + "_Hub"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    hub.data.materials.append(MAT_RIM)
    shade_smooth(hub)
    parts.append(hub)

    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = tire
    bpy.ops.object.join()
    wheel = bpy.context.object
    wheel.name = name
    wheel.location = (x, y, 0.37)

    # Steering pivot at the hub.
    pivot = bpy.data.objects.new(name + "_Pivot", None)
    link(pivot)
    pivot.location = (x, y, 0.37)
    pivot.empty_display_size = 0.2
    wheel.parent = pivot
    wheel.matrix_parent_inverse = Matrix.Identity(4)
    wheel.location = (0, 0, 0)
    return wheel, pivot


wheel_fl, pivot_fl = create_wheel("Wheel_FL", -0.93, -1.42)
wheel_fr, pivot_fr = create_wheel("Wheel_FR", 0.93, -1.42)
wheel_rl, pivot_rl = create_wheel("Wheel_RL", -0.93, 1.44)
wheel_rr, pivot_rr = create_wheel("Wheel_RR", 0.93, 1.44)

# ---------------------------------------------------------------------------
# Merge static geometry to keep draw calls low (body + details share one mesh).
# ---------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
static_meshes = []
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    name = str(obj.name)
    if name.startswith("Sign") or name.startswith("Wheel"):
        continue
    obj.select_set(True)
    static_meshes.append(obj)
body_obj = bpy.data.objects.get("Body")
if body_obj is not None and static_meshes:
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    body_obj.name = "VehicleBody"

# ---------------------------------------------------------------------------
# Root hierarchy
# ---------------------------------------------------------------------------
root = bpy.data.objects.new("TaxiModel", None)
link(root)
root.empty_display_size = 0.5
for obj in list(bpy.context.scene.objects):
    if obj is root:
        continue
    if obj.parent is None:
        obj.parent = root

# ---------------------------------------------------------------------------
# Export GLB + blend source
# ---------------------------------------------------------------------------
for obj in bpy.context.selected_objects:
    obj.select_set(False)
root.select_set(True)
glb_path = os.path.join(ASSET_DIR, "taxi.glb")
bpy.ops.export_scene.gltf(
    filepath=glb_path,
    export_format="GLB",
    use_selection=False,
    export_apply=True,
    export_yup=True,
    export_extras=True,
    export_animations=False,
)
print("Exported", glb_path)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "tools", "source", "taxi.blend"))

# ---------------------------------------------------------------------------
# Preview render
# ---------------------------------------------------------------------------
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
ground = bpy.context.object
ground.name = "PreviewGround"
ground.data.materials.append(make_material("PreviewGround", (0.015, 0.017, 0.022), 0.0, 0.16))

# World: dark studio with a cool rim.
world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
if bg is not None:
    bg.inputs[0].default_value = (0.008, 0.012, 0.022, 1)
    bg.inputs[1].default_value = 0.8

bpy.ops.object.light_add(type="AREA", location=(-4.5, -3.5, 6.0))
key = bpy.context.object
key.data.energy = 900
key.data.color = (1.0, 0.78, 0.55)
key.data.shape = "DISK"
key.data.size = 5.0
key.rotation_euler = (math.radians(32), 0, math.radians(-38))

bpy.ops.object.light_add(type="AREA", location=(4.5, 2.5, 5.0))
fill = bpy.context.object
fill.data.energy = 500
fill.data.color = (0.45, 0.65, 1.0)
fill.data.size = 4.0
fill.rotation_euler = (math.radians(35), 0, math.radians(142))

bpy.ops.object.light_add(type="AREA", location=(0.0, 6.0, 4.0))
rim = bpy.context.object
rim.data.energy = 700
rim.data.color = (1.0, 0.3, 0.15)
rim.data.size = 3.0
rim.rotation_euler = (math.radians(55), 0, math.radians(180))

bpy.ops.object.camera_add(location=(4.8, -6.4, 2.5))
cam = bpy.context.object
scene.camera = cam
target = Vector((0.0, 0.0, 0.78))
direction = target - cam.location
cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 58

scene.render.filepath = os.path.join(PREVIEW_DIR, "taxi_preview.png")
bpy.ops.render.render(write_still=True)
print("Preview", scene.render.filepath)
