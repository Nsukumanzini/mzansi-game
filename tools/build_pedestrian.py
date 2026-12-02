"""Build the skinned pedestrian and six in-place animation clips with Blender."""
from collections import defaultdict
from pathlib import Path
from math import pi, sin, cos, radians
import json
import sys
import bpy
from mathutils import Vector, Quaternion

source = Path(sys.argv[sys.argv.index("--") + 1])
output = Path(__file__).resolve().parents[1] / "assets/original/pedestrian.glb"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

points, uv, faces = [], [], []
visible = {"body", "helper-l-eye", "helper-r-eye"}
for line in (source / "base.obj").read_text().splitlines():
    fields = line.split()
    if not fields:
        continue
    kind, *values = fields
    if kind == "v":
        points.append(Vector(map(float, values)))
    elif kind == "vt":
        uv.append(tuple(map(float, values[:2])))
    elif kind == "g":
        group = values[0]
    elif kind == "f" and group in visible:
        faces.append((group, [tuple(int(i) - 1 for i in val.split("/")[:2]) for val in values]))

for line in (source / "african-male-young.target").read_text().splitlines():
    if line and not line.startswith("#"):
        index, *delta = line.split()
        points[int(index)] += Vector(map(float, delta))

indices = sorted({index for _, face in faces for index, _ in face})
mapping = {index: local for local, index in enumerate(indices)}
lowest = min(points[i].y for i in indices)

def coord(point):
    return Vector((point.x, -point.z, point.y - lowest)) * .105

vertices = [coord(points[i]) for i in indices]
mesh = bpy.data.meshes.new("Pedestrian surface")
mesh.from_pydata(vertices, [], [[mapping[index] for index, _ in face] for _, face in faces])
mesh.update()
person = bpy.data.objects.new("Kabelo", mesh)
bpy.context.collection.objects.link(person)
for name, color, roughness in [
    ("Skin", (.29, .115, .059), .63),
    ("Olive jersey", (.106, .132, .068), .91),
    ("Indigo denim", (.035, .068, .107), .92),
    ("Leather trainers", (.042, .045, .048), .78),
    ("Rubber soles", (.17, .16, .14), .89),
    ("Short hair", (.022, .014, .011), .95),
    ("Eye whites", (.51, .39, .31), .31),
    ("Brown iris", (.060, .025, .014), .31),
]:
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    mesh.materials.append(material)

uv_layer = mesh.uv_layers.new()
for polygon, (group, face) in zip(mesh.polygons, faces):
    x, y, z = sum((points[index] for index, _ in face), Vector()) / len(face)
    if group != "body":
        material_index = 7 if z > 1.30 else 6
    elif y < lowest + .32:
        material_index = 4
    elif y < lowest + 1.1:
        material_index = 3
    elif y < .75 and abs(x) < 2.7:
        material_index = 2
    elif y < 6.2 and abs(x) < 3.3:
        material_index = 1
    elif y > 7.8 and (z < .65 or y > 8.2):
        material_index = 5
    else:
        material_index = 0
    polygon.material_index = material_index
    polygon.use_smooth = True
    for loop, (_, uv_index) in zip(polygon.loop_indices, face):
        uv_layer.data[loop].uv = uv[uv_index]

definition = json.loads((source / "default.mhskel").read_text())
weights = json.loads((source / "default_weights.mhw").read_text())["weights"]
armature = bpy.data.armatures.new("MakeHuman skeleton")
rig = bpy.data.objects.new("PedestrianRig", armature)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
def joint(name):
    indices = definition["joints"][name]
    return coord(sum((points[i] for i in indices), Vector()) / len(indices))

for name, spec in definition["bones"].items():
    bone = armature.edit_bones.new(name)
    bone.head = joint(spec["head"])
    bone.tail = joint(spec["tail"])
for name, spec in definition["bones"].items():
    if spec["parent"]:
        armature.edit_bones[name].parent = armature.edit_bones[spec["parent"]]
bpy.ops.object.mode_set(mode="OBJECT")

person.parent = rig
modifier = person.modifiers.new("Skin deform", "ARMATURE")
modifier.object = rig
per_vertex = defaultdict(list)
for bone, assignments in weights.items():
    for index, value in assignments:
        if index in mapping and value > .001:
            per_vertex[index].append((bone, value))
groups = {name: person.vertex_groups.new(name=name) for name in weights}
for index in indices:
    influences = sorted(per_vertex[index], key=lambda item: item[1], reverse=True)[:4]
    total = sum(value for _, value in influences)
    if not total:
        influences, total = [("root", 1)], 1
    for bone, value in influences:
        groups[bone].add([mapping[index]], value / total, "REPLACE")

bpy.context.scene.render.fps = 30
rig.animation_data_create()

def rotate(name, pitch=0, roll=0):
    bone = rig.pose.bones[name]
    rest = bone.bone.matrix_local.to_quaternion()
    rotation = Quaternion((1, 0, 0), radians(pitch)) @ Quaternion((0, 1, 0), radians(roll))
    bone.rotation_quaternion = rest.inverted() @ rotation @ rest

def pose(frame, pitch, knee, arms, elbows, height=0, lean=0):
    rotate("spine01", lean)
    root = rig.pose.bones["root"]
    root.location = root.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, height))
    root.keyframe_insert("location", frame=frame, group="root")
    for i, side in enumerate(("L", "R")):
        sign = 1 if side == "L" else -1
        rotate("upperleg01." + side, pitch[i], sign * 7)
        rotate("lowerleg01." + side, -knee[i])
        rotate("upperarm01." + side, arms[i], sign * 28)
        rotate("lowerarm01." + side, elbows[i])
        rotate("foot." + side, -(pitch[i] - knee[i]) * .33)
    for bone in rig.pose.bones:
        if bone.name == "spine01" or bone.name.startswith(("upperleg01.", "lowerleg01.", "upperarm01.", "lowerarm01.", "foot.")):
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)

def gait(cycle, amplitude, arm):
    for index in range(9):
        phase = index * pi / 4
        wave = (cos(phase), -cos(phase))
        pose(1 + round(cycle * index / 8), [amplitude * w for w in wave],
             [-7 - max(0, -w) * (28 if amplitude < 36 else 56) for w in wave],
             [-arm * w for w in wave], [12 + arm * .9] * 2,
             abs(sin(phase)) * (.025 if amplitude < 36 else .047), 3 if amplitude < 36 else 10)

def idle():
    for frame, height in [(1, 0), (31, .012), (61, 0)]:
        pose(frame, (0, 0), (-3, -3), (0, 0), (9, 9), height)

def clip(name, samples):
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    samples()
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, action)
    track.mute = True

clip("Idle", idle)
clip("Walk", lambda: gait(24, 27, 18))
clip("Sprint", lambda: gait(16, 45, 39))
clip("Takeoff", lambda: (
    pose(1, (20, 22), (-34, -36), (-20, -22), (20, 20), -.10, 10),
    pose(6, (31, -10), (-40, -13), (29, 21), (30, 31), .015, 4)))
clip("Airborne", lambda: (
    pose(1, (31, -10), (-40, -13), (29, 21), (30, 31), .015, 4),
    pose(10, (14, 8), (-21, -20), (15, 19), (26, 23), 0, 5),
    pose(20, (28, 5), (-36, -18), (24, 14), (26, 25), 0, 3)))
clip("Land", lambda: (
    pose(1, (14, 14), (-20, -20), (12, 12), (21, 21)),
    pose(4, (29, 29), (-53, -53), (-24, -24), (24, 24), -.16, 12),
    pose(11, (0, 0), (-3, -3), (0, 0), (9, 9))))
for track in rig.animation_data.nla_tracks:
    track.mute = False
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                           export_animation_mode="NLA_TRACKS", export_def_bones=True)
