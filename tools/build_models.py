"""Generate the original modular GLB environment, sedan and pedestrian meshes."""
from pathlib import Path
import math
import bpy

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/original"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

def material(name, rgb, roughness=.65, metal=0, texture=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    if texture:
        for file, socket in [("albedo", "Base Color"), ("normal", "Normal"), ("roughness", "Roughness")]:
            image = nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(str(ROOT / f"assets/vendor/{texture}/{file}.jpg"), check_existing=True)
            if file != "albedo":
                image.image.colorspace_settings.name = "Non-Color"
            if file == "normal":
                normal = nodes.new("ShaderNodeNormalMap")
                links.new(image.outputs["Color"], normal.inputs["Color"])
                links.new(normal.outputs["Normal"], shader.inputs[socket])
            else:
                links.new(image.outputs["Color"], shader.inputs[socket])
    return mat

def mesh(name, pos, size, mat, bevel=.025, rounded=False):
    if rounded:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=pos)
        radius = .5
    else:
        bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
        radius = 1
    obj = bpy.context.object
    obj.name = name
    obj.scale = [d * radius for d in size]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if not rounded and mat.node_tree.nodes.get("Image Texture"):
        uv = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            dominant = max(range(3), key=lambda axis: abs(face.normal[axis]))
            axes = [(1, 2), (0, 2), (0, 1)][dominant]
            for index in face.loop_indices:
                coordinate = obj.data.vertices[obj.data.loops[index].vertex_index].co
                uv[index].uv = (coordinate[axes[0]] / 2.5, coordinate[axes[1]] / 2.5)
    if bevel and not rounded:
        mod = obj.modifiers.new("Rounded edges", "BEVEL")
        mod.width, mod.segments = bevel, 3
        bpy.ops.object.modifier_apply(modifier=mod.name)
        mod = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if rounded:
        for face in obj.data.polygons:
            face.use_smooth = True
    obj.data.materials.append(mat)
    return obj

def export(name):
    # Merge static pieces by material into mesh surfaces for mobile draw-call budgets.
    bpy.ops.object.select_all(action="SELECT")
    objects = bpy.context.selected_objects
    if len(objects) > 1:
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        bpy.context.scene.cursor.location = (0, 0, 0)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

brick = material("Kiln-fired brick", (.4,.2,.1), texture="brick_wall_001")
plaster = material("Weathered plaster", (.65,.6,.48), texture="concrete_wall_006")
roof = material("Charcoal standing seam", (.055,.07,.08), .48, .45)
glass = material("Tinted glazing", (.055,.12,.15), .14, .55)
trim = material("Off-white trim", (.73,.68,.54))
steel = material("Galvanized steel", (.13,.15,.16), .35, .68)
door = material("Painted timber", (.15,.25,.22))
for variant in range(3):
    width, depth, wall_height = [(13,10,3.5), (14,11,6.6), (17,10,4.1)][variant]
    mesh("Facade", (0,0,wall_height/2), (width,depth,wall_height), [brick,plaster,brick][variant], .08)
    mesh("Foundation", (0,0,.20), (width+.2,depth+.2,.4), plaster)
    mesh("Roof parapet", (0,0,wall_height+.14), (width+.55,depth+.55,.32), roof)
    rows = 2 if variant == 1 else 1
    for row in range(rows):
        for x in range(-4, 5, 2):
            if x == 0 and row == 0:
                continue
            for side in [-1,1]:
                z = 1.85 + row * 3
                y = side * depth / 2
                mesh("Window reveal", (x,y,z), (1.56,.13,1.52), trim)
                mesh("Glazing", (x,y+side*.085,z), (1.36,.05,1.30), glass)
                mesh("Mullion", (x,y+side*.12,z), (.05,.07,1.32), steel)
                mesh("Sill", (x,y+side*.12,z-.73), (1.65,.32,.11), plaster)
    mesh("Entry", (0,-depth/2-.03,1.16), (1.22,.13,2.32), door)
    mesh("Entry canopy", (0,-depth/2-.55,2.61), (2.7,1.45,.18), roof)
    mesh("Step", (0,-depth/2-.30,.13), (1.78,.7,.26), plaster)
    if variant == 0:
        for side in [-1,1]:
            panel = mesh("Sloping roof", (0,side*depth/4,wall_height+.91), (width+.65,depth*.54,.13), roof)
            panel.rotation_euler.x = -side * .26
    else:
        mesh("Service plant", (width*.22,0,wall_height+.55), (2.8,2,.8), steel)
    export(f"building_{variant}")

paint = material("Pearlescent bronze", (.25,.095,.045), .23,.66)
rubber = material("Tyre rubber", (.02,.022,.024), .88)
chrome = material("Brushed alloy", (.45,.46,.48), .26,.8)
headlight = material("Headlight lens", (.79,.84,.81), .19,.35)
tail = material("Tail light lens", (.75,.045,.022), .20,.22)
mesh("Coachwork",(0,0,.72),(1.87,4.48,.68),paint,.26)
mesh("Lower valance",(0,0,.46),(1.84,4.38,.25),rubber,.12)
mesh("Window surround",(0,.22,1.16),(1.69,2.37,.63),glass,.27)
mesh("Roof",(0,.23,1.44),(1.51,1.76,.14),paint,.065)
mesh("Front grille",(0,2.215,.70),(.94,.09,.25),steel,.045)
for side in [-1,1]:
    x = side * .64
    mesh("Headlamp",(x,2.13,.84),(.47,.19,.19),headlight,.07)
    mesh("Tail lamp",(x,-2.19,.80),(.51,.12,.18),tail,.065)
    mesh("Mirror",(side*1.01,.87,1.10),(.30,.25,.15),paint,.07)
    for y in [-.5,.44]:
        mesh("Door handle",(side*.937,y,.92),(.04,.22,.055),chrome)
export("sedan")
for name, radius, thickness, mat in [("Tyre",.36,.235,rubber),("Rim",.22,.25,chrome)]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=radius, depth=thickness, rotation=(0,math.pi/2,0))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
export("wheel")

skin = material("Skin", (.28,.13,.077), .55)
jacket = material("Waxed olive cotton", (.118,.151,.085), .90)
jeans = material("Indigo denim", (.063,.091,.14), .93)
hair = material("Hair", (.026,.019,.016), .9)
sole = material("Sneaker sole", (.36,.34,.30), .86)
mesh("Jacket",(0,0,1.25),(.49,.32,.62),jacket,rounded=True)
mesh("Collar",(0,0,1.48),(.27,.245,.12),jacket,rounded=True)
mesh("Neck",(0,0,1.54),(.133,.14,.18),skin,rounded=True)
mesh("Head",(0,.017,1.68),(.206,.213,.268),skin,rounded=True)
mesh("Hair",(0,.003,1.752),(.209,.22,.15),hair,rounded=True)
mesh("Nose",(0,.118,1.677),(.054,.051,.069),skin,rounded=True)
for x in [-.102,.102]:
    mesh("Ear",(x,.012,1.671),(.035,.055,.073),skin,rounded=True)
mesh("Hip",(0,0,1.015),(.335,.255,.24),jeans,rounded=True)
export("pedestrian_body")
mesh("Upper leg",(0,0,-.20),(.173,.176,.51),jeans,rounded=True)
export("thigh")
mesh("Lower leg",(0,0,-.18),(.129,.149,.46),jeans,rounded=True)
mesh("Trainer",(0,.065,-.37),(.139,.272,.123),rubber,rounded=True)
mesh("Outsole",(0,.067,-.41),(.14,.272,.046),sole,rounded=True)
export("shin")
mesh("Upper sleeve",(0,0,-.139),(.151,.155,.386),jacket,rounded=True)
export("upper_arm")
mesh("Lower sleeve",(0,0,-.112),(.123,.141,.306),jacket,rounded=True)
mesh("Hand",(0,0,-.253),(.078,.098,.143),skin,rounded=True)
export("forearm")
