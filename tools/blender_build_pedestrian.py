"""
Taxi Nocturno - pedestrian generator.
A rain-coated pedestrian with an umbrella. Exports to GLB for the fare NPCs.
Run: blender -b -P tools/blender_build_pedestrian.py
"""
import bpy
import math
import os
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "actors")
PREVIEW_DIR = os.path.join(ROOT, "docs")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.resolution_x = 720
scene.render.resolution_y = 900
scene.render.film_transparent = False
scene.view_settings.view_transform = "Filmic"
scene.view_settings.look = "Medium High Contrast"


def material(name, color, roughness=0.6, metallic=0.0, coat=0.0, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if coat > 0.0:
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
    if emission:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.5
    return m


MAT_COAT = material("Coat", (0.035, 0.075, 0.11), 0.72)
MAT_PANTS = material("Pants", (0.025, 0.027, 0.035), 0.8)
MAT_SKIN = material("Skin", (0.52, 0.34, 0.23), 0.55)
MAT_HAIR = material("Hair", (0.035, 0.022, 0.015), 0.75)
MAT_SHOES = material("Shoes", (0.012, 0.012, 0.015), 0.55)
MAT_UMBRELLA = material("Umbrella", (0.045, 0.05, 0.065), 0.35, coat=0.6)
MAT_METAL = material("Metal", (0.25, 0.26, 0.28), 0.25, 0.85)
MAT_BAG = material("Bag", (0.09, 0.055, 0.035), 0.65)

OBJECTS = []


def register(obj):
    OBJECTS.append(obj)
    return obj


def bevel(obj, width=0.012, segments=2):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(40)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def box(name, size, loc, mat, rot=(0, 0, 0), bevel_w=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(mat)
    bevel(obj, bevel_w)
    return register(obj)


def cylinder(name, radius, depth, loc, mat, rot=(0, 0, 0), vertices=14):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                        location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return register(obj)


def cylinder_between(name, p1, p2, radius, mat, vertices=10):
    p1 = Vector(p1)
    p2 = Vector(p2)
    mid = (p1 + p2) * 0.5
    length = (p2 - p1).length
    obj = cylinder(name, radius, length, mid, mat, vertices=vertices)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (p2 - p1).normalized().to_track_quat("Z", "Y")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return obj


def sphere(name, radius, loc, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=radius, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return register(obj)


def torso_loft():
    sections = [
        (0.62, 0.25, 0.18),
        (0.72, 0.29, 0.20),
        (0.95, 0.30, 0.21),
        (1.18, 0.28, 0.20),
        (1.34, 0.245, 0.18),
        (1.43, 0.20, 0.15),
    ]
    n = 14
    verts = []
    for z, hw, hd in sections:
        for i in range(n):
            a = math.tau * i / n
            x = hw * math.copysign(abs(math.cos(a)) ** 0.5, math.cos(a))
            y = hd * math.copysign(abs(math.sin(a)) ** 0.5, math.sin(a))
            verts.append((x, y, z))
    faces = []
    for s in range(len(sections) - 1):
        for i in range(n):
            a = s * n + i
            b = s * n + (i + 1) % n
            c = (s + 1) * n + (i + 1) % n
            d = (s + 1) * n + i
            faces.append((a, b, c, d))
    faces.append(tuple(range(n - 1, -1, -1)))
    faces.append(tuple(range((len(sections) - 1) * n, len(sections) * n)))
    mesh = bpy.data.meshes.new("CoatMesh")
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new("Coat", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(MAT_COAT)
    bevel(obj, 0.008)
    return register(obj)


# Body
torso_loft()
for side in (-1.0, 1.0):
    cylinder(f"Leg_{side}", 0.065, 0.68, (side * 0.105, 0, 0.38), MAT_PANTS)
    box(f"Shoe_{side}", (0.14, 0.27, 0.09), (side * 0.105, -0.055, 0.045), MAT_SHOES, bevel_w=0.02)
    cylinder_between(f"Arm_{side}", (side * 0.245, 0, 1.31), (side * 0.31, -0.01, 1.02), 0.052, MAT_COAT)
    sphere(f"Hand_{side}", 0.055, (side * 0.31, -0.01, 1.0), MAT_SKIN, scale=(0.8, 1.0, 1.0))

cylinder("Neck", 0.07, 0.12, (0, 0, 1.5), MAT_SKIN)
sphere("Head", 0.125, (0, 0, 1.61), MAT_SKIN, scale=(0.9, 0.92, 1.1))
sphere("Hair", 0.13, (0, 0.015, 1.66), MAT_HAIR, scale=(0.94, 0.95, 0.75))
box("Collar", (0.30, 0.20, 0.08), (0, 0, 1.39), MAT_COAT, bevel_w=0.02)
# Scarf
bpy.ops.mesh.primitive_torus_add(major_radius=0.11, minor_radius=0.035, major_segments=16,
                                 minor_segments=8, location=(0, 0, 1.45))
scarf = bpy.context.object
scarf.name = "Scarf"
scarf.data.materials.append(material("Scarf", (0.28, 0.06, 0.05), 0.8))
register(scarf)

# Right arm raised to hold the umbrella.
cylinder_between("ArmRightUpper", (0.245, 0, 1.31), (0.27, -0.02, 1.13), 0.052, MAT_COAT)
cylinder_between("ArmRightLower", (0.27, -0.02, 1.13), (0.25, -0.02, 1.23), 0.046, MAT_COAT)
sphere("HandRight", 0.055, (0.25, -0.02, 1.25), MAT_SKIN)

# Bag on the left side.
box("Bag", (0.24, 0.10, 0.30), (-0.36, 0.02, 0.72), MAT_BAG, bevel_w=0.025)
cylinder_between("BagStrap", (-0.30, 0.02, 1.0), (-0.36, 0.02, 0.88), 0.014, MAT_METAL)

# Umbrella: shaft, canopy, rim, handle.
cylinder("UmbrellaShaft", 0.011, 1.04, (0.25, -0.02, 1.65), MAT_METAL)
bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.66, radius2=0.02, depth=0.18,
                                location=(0.25, -0.02, 2.2))
canopy = bpy.context.object
canopy.name = "UmbrellaCanopy"
canopy.data.materials.append(MAT_UMBRELLA)
for p in canopy.data.polygons:
    p.use_smooth = True
register(canopy)
bpy.ops.mesh.primitive_torus_add(major_radius=0.635, minor_radius=0.012, major_segments=24,
                                 minor_segments=6, location=(0.25, -0.02, 2.11))
rim = bpy.context.object
rim.name = "UmbrellaRim"
rim.data.materials.append(MAT_METAL)
register(rim)
# Curved handle.
cylinder_between("UmbrellaHandle", (0.25, -0.02, 1.11), (0.31, -0.02, 1.06), 0.018, MAT_METAL)
sphere("UmbrellaTip", 0.026, (0.32, -0.02, 1.05), MAT_METAL)

# Root hierarchy.
root = bpy.data.objects.new("Pedestrian", None)
bpy.context.collection.objects.link(root)
for obj in bpy.context.scene.objects:
    if obj is root:
        continue
    if obj.parent is None:
        obj.parent = root

# Export.
glb_path = os.path.join(OUT_DIR, "pedestrian.glb")
bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB",
                          use_selection=False, export_apply=True,
                          export_yup=True, export_extras=True,
                          export_animations=False)
print("Exported", glb_path)

# Preview.
bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
ground = bpy.context.object
ground.data.materials.append(material("PreviewGround", (0.015, 0.018, 0.025), 0.22))
world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
if bg:
    bg.inputs[0].default_value = (0.008, 0.012, 0.022, 1)
    bg.inputs[1].default_value = 0.7

bpy.ops.object.light_add(type="AREA", location=(-3.0, -3.0, 5.0))
key = bpy.context.object
key.data.energy = 380
key.data.color = (1.0, 0.76, 0.52)
key.data.size = 3.5
key.rotation_euler = (math.radians(35), 0, math.radians(-35))

bpy.ops.object.light_add(type="AREA", location=(3.0, 2.0, 4.0))
fill = bpy.context.object
fill.data.energy = 180
fill.data.color = (0.5, 0.65, 1.0)
fill.data.size = 3.0
fill.rotation_euler = (math.radians(50), 0, math.radians(150))

bpy.ops.object.camera_add(location=(2.4, -4.4, 1.75))
cam = bpy.context.object
scene.camera = cam
target = Vector((0, 0, 1.1))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 65
scene.render.filepath = os.path.join(PREVIEW_DIR, "pedestrian_preview.png")
bpy.ops.render.render(write_still=True)
print("Preview", scene.render.filepath)
