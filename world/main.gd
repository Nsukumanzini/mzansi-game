extends Node3D

const District := preload("res://world/district.gd")
const Pedestrian := preload("res://player/pedestrian.gd")
const Sedan := preload("res://player/sedan.gd")
const HUD := preload("res://ui/hud.gd")
const SAVE := "user://district.cfg"
const SPAWN := Vector3(3, .3, 13)

var district := District.new()
var pedestrian := Pedestrian.new()
var sedan := Sedan.new()
var hud := HUD.new()
var pivot := Node3D.new()
var arm := SpringArm3D.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var yaw := 0.0
var pitch := -.18
var vehicles: Array[VehicleBody3D] = []
var driving := false
var pause_open := false
var loading := true
var started := false
var frame_time := 1.0 / 60.0
var adaptation_time := 0.0
var quality := 1
var compatibility := false
var camera_idle := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var keys := {
		"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"run": KEY_SHIFT, "jump": KEY_SPACE, "interact": KEY_E, "pause_game": KEY_ESCAPE,
	}
	for action: String in keys:
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action, event)
	for pair in [["forward", KEY_UP], ["back", KEY_DOWN], ["left", KEY_LEFT], ["right", KEY_RIGHT]]:
		var event := InputEventKey.new()
		event.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], event)

	compatibility = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	make_lighting()
	district.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(district)
	pedestrian.process_mode = Node.PROCESS_MODE_PAUSABLE
	sedan.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pedestrian)
	add_child(sedan)
	vehicles.append(sedan)
	pedestrian.position = SPAWN
	sedan.position = Vector3(3, .13, 8)
	for at in [Vector3(-4, .12, -22), Vector3(22, .12, 4)]:
		var parked := Sedan.new()
		parked.process_mode = Node.PROCESS_MODE_PAUSABLE
		parked.position = at
		parked.rotation.y = PI / 2 if at.x > 10 else 0.0
		add_child(parked)
		vehicles.append(parked)
	add_child(pivot)
	pivot.add_child(arm)
	var probe := SphereShape3D.new()
	probe.radius = .19
	arm.shape = probe
	arm.spring_length = 3.5
	arm.margin = .22
	for vehicle in vehicles:
		arm.add_excluded_object(vehicle.get_rid())
	arm.add_excluded_object(pedestrian.get_rid())
	arm.add_child(camera)
	camera.current = true
	camera.fov = 65
	camera.far = 250

	add_child(hud)
	hud.pause_requested.connect(toggle_pause)
	hud.play_requested.connect(begin_game)
	hud.save_requested.connect(save)
	hud.quality_changed.connect(apply_quality)
	restore()
	arm.rotation.x = pitch
	pivot.position = pedestrian.position + Vector3.UP * 1.51
	arm.position.x = .30
	district.track(pedestrian.position)
	district.build_tile(district.center)

func make_lighting() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#477fae")
	sky_material.sky_horizon_color = Color("#b1c2cf")
	sky_material.ground_horizon_color = Color("#a6aaa5")
	sky_material.ground_bottom_color = Color("#4a4f43")
	sky_material.sun_angle_max = 15
	sky.sky_material = sky_material
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if not compatibility else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.06 if not compatibility else 1.0
	env.ambient_light_energy = .83 if not compatibility else .94
	env.fog_enabled = true
	env.fog_density = .0017 if not compatibility else .0012
	env.fog_sky_affect = .18
	env.fog_light_color = Color("#9faeae")
	world_env.environment = env
	add_child(world_env)
	sun.rotation_degrees = Vector3(-29, -48, 0)
	sun.light_color = Color("#ffe3bf")
	sun.light_energy = 1.26 if not compatibility else 1.1
	sun.directional_shadow_max_distance = 90
	add_child(sun)

func begin_game() -> void:
	if loading:
		return
	started = true
	hud.show_loading(false)
	if not hud.mobile:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_pause() -> void:
	if loading or not started:
		return
	pause_open = not pause_open
	get_tree().paused = pause_open
	hud.show_pause(pause_open)
	if not hud.mobile:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pause_open else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and started and not pause_open and not hud.mobile:
		look(event.relative)

func look(delta: Vector2) -> void:
	if not delta.is_zero_approx():
		camera_idle = 0.0
	yaw = wrapf(yaw - delta.x * .0035, -PI, PI)
	pitch = clampf(pitch - delta.y * .0035, -.85, .27)

func _physics_process(dt: float) -> void:
	if loading or not started or pause_open:
		return
	look(hud.pull_look())
	if Input.is_action_just_pressed("interact") or hud.pull_interact():
		interact()
	var motion := (Input.get_vector("left", "right", "forward", "back") + hud.motion).limit_length()
	var running := Input.is_action_pressed("run") or hud.sprint
	var action := Input.is_action_just_pressed("jump") or hud.pull_jump()
	var target := sedan.global_position if driving else pedestrian.global_position
	district.track(target)
	for vehicle in vehicles:
		vehicle.step(dt, motion, action or Input.is_action_pressed("jump") or hud.jump_held)
	if not driving:
		pedestrian.step(dt, motion, yaw, running, action)
	update_camera(dt, motion)
	hud.update_world(target, yaw, sedan.linear_velocity.length() * 3.6 if driving else 0.0,
		driving, driving or nearest_car() != null)

func update_camera(dt: float, motion: Vector2) -> void:
	camera_idle += dt
	var sprint := smoothstep(3.1, Pedestrian.SPRINT_SPEED, pedestrian.ground_speed)
	var speed := sedan.linear_velocity.length() if driving else 0.0
	if driving and camera_idle > 1.8 and motion.y < -.25 and speed > 3.0:
		var direction := sedan.global_transform.basis.z
		yaw = lerp_angle(yaw, atan2(-direction.x, -direction.z), 1.0 - exp(-dt * 2.4))
	var target := sedan.global_position if driving else pedestrian.global_position
	var follow := 1.0 - exp(-dt * 7.5)
	var framing := 1.0 - exp(-dt * 4.8)
	var distance := lerpf(5.9, 7.6, smoothstep(2.0, 24.0, speed)) if driving else lerpf(3.5, 4.45, sprint)
	var height := 1.88 if driving else lerpf(1.51, 1.60, sprint)
	var shoulder := 0.0 if driving else lerpf(.31, .14, sprint)
	var field_of_view := lerpf(72, 80, smoothstep(4.0, 24.0, speed)) if driving else lerpf(65, 74, sprint)
	pivot.position = pivot.position.lerp(target + Vector3.UP * height, follow)
	pivot.rotation.y = lerp_angle(pivot.rotation.y, yaw, 1.0 - exp(-dt * 23))
	arm.rotation.x = lerpf(arm.rotation.x, clampf(pitch, -.66, .18) if driving else pitch,
		1.0 - exp(-dt * 19))
	arm.position.x = lerpf(arm.position.x, shoulder, framing)
	arm.spring_length = lerpf(arm.spring_length, distance, framing)
	camera.fov = lerpf(camera.fov, field_of_view, framing)

func nearest_car() -> VehicleBody3D:
	var nearest: VehicleBody3D
	var distance := 3.1
	for vehicle in vehicles:
		var gap := pedestrian.position.distance_to(vehicle.position)
		if gap < distance:
			nearest = vehicle
			distance = gap
	return nearest

func interact() -> void:
	if driving:
		if sedan.linear_velocity.length() > 2.5:
			hud.notice("Stop the vehicle before exiting")
			return
		var state := get_world_3d().direct_space_state
		var capsule := CapsuleShape3D.new()
		capsule.radius = .36
		capsule.height = 1.8
		var clearance := PhysicsShapeQueryParameters3D.new()
		clearance.shape = capsule
		clearance.exclude = [sedan.get_rid(), pedestrian.get_rid()]
		for side in [-1, 1]:
			var at := sedan.position + sedan.basis.x * float(side) * 1.68
			var ground := state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2,
				at - Vector3.UP * 3, 1, clearance.exclude))
			if ground.is_empty():
				continue
			at.y = ground.position.y + .07
			clearance.transform.origin = at + Vector3.UP * .9
			if state.intersect_shape(clearance, 1).is_empty():
				pedestrian.position = at
				set_driving(false)
				return
		hud.notice("There is no room to exit here")
	else:
		var candidate := nearest_car()
		if candidate and candidate.linear_velocity.length() <= 2.5:
			sedan = candidate
			set_driving(true)

func set_driving(active: bool) -> void:
	driving = active
	camera_idle = 0.0
	sedan.occupied = active
	pedestrian.set_seated(active)

func _process(dt: float) -> void:
	if loading and district.pending.is_empty():
		loading = false
		hud.enable_play()
	if compatibility or loading or pause_open or not started or DisplayServer.get_name() == "headless":
		return
	frame_time = lerpf(frame_time, dt, .04)
	adaptation_time += dt
	if adaptation_time < 1.3:
		return
	adaptation_time = 0
	var viewport := get_viewport()
	var target := .031 if hud.mobile else .021
	var cap: float = [.76, .92, 1.0][quality]
	if frame_time > target:
		viewport.scaling_3d_scale = maxf(.56, viewport.scaling_3d_scale - .07)
	elif frame_time < target * .78:
		viewport.scaling_3d_scale = minf(cap, viewport.scaling_3d_scale + .04)

func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	sun.shadow_enabled = quality > 0 or not compatibility
	sun.directional_shadow_max_distance = [38, 75, 120][quality]
	var viewport := get_viewport()
	viewport.mesh_lod_threshold = [3.5, 2.0, 1.0][quality]
	if not compatibility:
		viewport.scaling_3d_scale = [.76, .92, 1.0][quality]
		viewport.msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	hud.select_quality(quality)

func restore() -> void:
	var data := ConfigFile.new()
	if data.load(SAVE) == OK:
		var at: Variant = data.get_value("player", "position", SPAWN)
		if at is Vector3 and at.is_finite() and absf(at.x) < 249 and absf(at.z) < 249 and at.y >= 0 and at.y < 40:
			pedestrian.position = at
	apply_quality(int(data.get_value("graphics", "quality", 0 if compatibility else 1)))

func save() -> void:
	var data := ConfigFile.new()
	# In a vehicle, retain the last on-foot location for a safe restore.
	var at := pedestrian.position
	data.set_value("player", "position", at)
	data.set_value("graphics", "quality", quality)
	var result := data.save(SAVE + ".tmp")
	if result == OK:
		result = DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"),
			ProjectSettings.globalize_path(SAVE))
	hud.notice("Progress saved" if result == OK else "Save failed")
