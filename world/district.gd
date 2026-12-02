extends Node3D

const TILE := 100
const RADIUS := 2
const ROAD_HALF := 7
const BUILDINGS := [
	preload("res://assets/original/building_0.glb"),
	preload("res://assets/original/building_1.glb"),
	preload("res://assets/original/building_2.glb"),
]
const STREET := preload("res://assets/original/kganya_frontage.glb")
const BENCH := preload("res://assets/vendor/painted_wooden_bench/painted_wooden_bench.gltf")
const LAMP := preload("res://assets/vendor/street_lamp_01/street_lamp_01.gltf")
const TREE := preload("res://assets/vendor/quiver_tree_01/quiver_tree_01.gltf")

var asphalt := StandardMaterial3D.new()
var paving := StandardMaterial3D.new()
var paint := StandardMaterial3D.new()
var verge := StandardMaterial3D.new()
var loaded := {}
var pending: Array[Vector2i] = []
var center := Vector2i(99, 99)
var stream_radius := 1
var compatibility := false

func _ready() -> void:
	compatibility = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	surface_material(asphalt, "asphalt_02", 1.35)
	asphalt.normal_scale = .42 if compatibility else .68
	asphalt.albedo_color = Color("#d7d4cd")
	asphalt.roughness = .94
	surface_material(paving, "concrete_wall_006", 1.7)
	paint.albedo_color = Color("#d9c18e")
	verge.albedo_color = Color("#6f7951")
	collider(self, Vector3(0, -.5, 0), Vector3(500, 1, 500))
	for side in [-1, 1]:
		collider(self, Vector3(side * 250, 2, 0), Vector3(1, 5, 500))
		collider(self, Vector3(0, 2, side * 250), Vector3(500, 5, 1))

func surface_material(material: StandardMaterial3D, source: String, repeats: float) -> void:
	var root := "res://assets/vendor/%s/" % source
	material.albedo_texture = load(root + "albedo.jpg")
	material.normal_enabled = true
	material.normal_texture = load(root + "normal.jpg")
	material.roughness_texture = load(root + "roughness.jpg")
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.uv1_scale = Vector3(repeats, repeats, 1)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func collider(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	parent.add_child(body)

# One mesh per surface material per tile, with metre-based UVs.
func pavement(parent: Node3D, rects: Array, material: Material, height: float) -> void:
	if rects.is_empty():
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for rect: Rect2 in rects:
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]
		for index in [0, 1, 2, 0, 2, 3]:
			var point: Vector2 = corners[index]
			surface.set_normal(Vector3.UP)
			surface.set_uv(point / 4)
			surface.add_vertex(Vector3(point.x, height, point.y))
	var visual := MeshInstance3D.new()
	visual.mesh = surface.commit()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)

func place(parent: Node3D, asset: PackedScene, at: Vector3, angle := 0.0, distance := 0.0) -> Node3D:
	var instance := asset.instantiate() as Node3D
	instance.position = at
	instance.rotation.y = angle
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		node.visibility_range_end = distance
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance

func tile_at(at: Vector3) -> Vector2i:
	return Vector2i(floori((at.x + 50) / TILE), floori((at.z + 50) / TILE)).clampi(-RADIUS, RADIUS)

func track(at: Vector3) -> void:
	var next := tile_at(at)
	if next == center:
		return
	center = next
	pending.clear()
	for x in range(maxi(-RADIUS, center.x - stream_radius), mini(RADIUS, center.x + stream_radius) + 1):
		for z in range(maxi(-RADIUS, center.y - stream_radius), mini(RADIUS, center.y + stream_radius) + 1):
			var key := Vector2i(x, z)
			if not loaded.has(key):
				pending.append(key)
	pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center))
	for key: Vector2i in loaded.keys():
		if absi(key.x - center.x) > stream_radius or absi(key.y - center.y) > stream_radius:
			loaded[key].queue_free()
			loaded.erase(key)

func _process(_dt: float) -> void:
	if not pending.is_empty():
		build_tile(pending.pop_front())

func build_tile(key: Vector2i) -> void:
	if loaded.has(key):
		return
	var tile := Node3D.new()
	tile.name = "Block_%d_%d" % [key.x, key.y]
	tile.position = Vector3(key.x * TILE, 0, key.y * TILE)
	loaded[key] = tile
	add_child(tile)
	var roads := [Rect2(-50, -ROAD_HALF, 100, ROAD_HALF * 2),
		Rect2(-ROAD_HALF, -50, ROAD_HALF * 2, 50 - ROAD_HALF),
		Rect2(-ROAD_HALF, ROAD_HALF, ROAD_HALF * 2, 50 - ROAD_HALF)]
	var sidewalks: Array = []
	var grass: Array = []
	var stripes: Array = []
	for side_x in [-1, 1]:
		for side_z in [-1, 1]:
			var start := Vector2(7 if side_x > 0 else -50, 7 if side_z > 0 else -50)
			sidewalks.append(Rect2(start, Vector2(43, 43)))
			grass.append(Rect2(start + Vector2(3, 3), Vector2(37, 37)))
	for mark in range(-46, 47, 7):
		if absi(mark) > 10:
			stripes.append(Rect2(mark, -.085, 3, .17))
			stripes.append(Rect2(-.085, mark, .17, 3))
	for offset in range(-5, 6):
		stripes.append(Rect2(offset - .29, 7.3, .58, 2.4))
		stripes.append(Rect2(7.3, offset - .29, 2.4, .58))
	pavement(tile, roads, asphalt, .002)
	pavement(tile, sidewalks, paving, .015)
	pavement(tile, grass, verge, .024)
	pavement(tile, stripes, paint, .031)
	for x in [-1, 1]:
		for z in [-1, 1]:
			var variant := posmod(key.x * 3 + key.y * 5 + x * 2 + z, 3)
			var at := Vector3(x * 24, 0, z * 23)
			var angle := PI if z > 0 else 0.0
			place(tile, BUILDINGS[variant], at, angle)
			var dimensions: Vector3 = [Vector3(13, 4.4, 10), Vector3(14, 7, 11), Vector3(17, 4.5, 10)][variant]
			collider(tile, at + Vector3.UP * dimensions.y / 2, dimensions)
			if not compatibility:
				var blocker := OccluderInstance3D.new()
				var box := BoxOccluder3D.new()
				box.size = dimensions - Vector3(.3, 1, .3)
				blocker.occluder = box
				blocker.position = at + Vector3.UP * box.size.y / 2
				tile.add_child(blocker)
			var tree := place(tile, TREE, Vector3(x * 37, 0, z * 18), angle, 165)
			tree.scale *= 1.39
			collider(tile, tree.position + Vector3.UP * 1.5, Vector3(.36, 3, .36))
			place(tile, BENCH, Vector3(x * 13, .025, z * 13), angle, 65)
			place(tile, LAMP, Vector3(x * 32, .025, z * 8.4), angle, 115)
	if key == Vector2i.ZERO:
		finish_kganya_street(tile)
	if key == Vector2i.ZERO or posmod(key.x + key.y, 4) == 0:
		add_sign(tile, key)

func add_sign(tile: Node3D, key: Vector2i) -> void:
	var names := ["MOKOENA ST", "UMOYA AVE", "KGANYA RD", "NDLOVU ST", "SIZWE WAY"]
	var sign := Label3D.new()
	sign.text = names[key.x + RADIUS] + "  •  " + names[key.y + RADIUS]
	sign.font_size = 45
	sign.pixel_size = .005
	sign.modulate = Color("#f2e5c6")
	sign.outline_modulate = Color("#122930")
	sign.outline_size = 13
	sign.position = Vector3(13, 2.36, 12.8)
	sign.visibility_range_end = 46
	tile.add_child(sign)

func finish_kganya_street(tile: Node3D) -> void:
	place(tile, STREET, Vector3.ZERO, 0.0, 95.0)
	for side in [-1, 1]:
		for z in [-11, 11]:
			for x in [17, 30]:
				collider(tile, Vector3(x * side, .57, z), Vector3(8, 1.14, .30))
	if compatibility:
		return
	var probe := ReflectionProbe.new()
	probe.name = "KganyaReflections"
	probe.position = Vector3(0, 3.75, 5)
	probe.size = Vector3(64, 14, 68)
	probe.intensity = .70
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 65.0
	tile.add_child(probe)
