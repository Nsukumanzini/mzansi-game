extends SceneTree

const MAIN := preload("res://world/main.tscn")
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, explanation: String) -> void:
	if not condition:
		push_error(explanation)
		failed = true

func tick(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame

func run() -> void:
	var game := MAIN.instantiate()
	root.add_child(game)
	await tick(30)
	check(not game.loading and game.district.loaded.size() == 9, "Initial nine tiles stream in")
	game.begin_game()
	await tick(45)
	check(game.pedestrian.is_on_floor(), "Pedestrian lands on the district collision surface")
	check(game.pedestrian.playback.get_current_node() == &"Ground", "Idle settles into the locomotion blend")
	var start: Vector3 = game.pedestrian.position
	Input.action_press("forward")
	await tick(25)
	check(absf(game.pedestrian.ground_speed - 3.0) < .2, "Locomotion blend follows measured walking speed")
	Input.action_release("forward")
	check(game.pedestrian.position.z < start.z - .6, "Forward input moves the pedestrian")
	await tick(8)
	Input.action_press("jump")
	await tick(8)
	Input.action_release("jump")
	check(game.pedestrian.position.y > .2, "Jump elevates the pedestrian")
	check(game.pedestrian.motion_state == &"Takeoff", "Jump starts the takeoff clip")
	await tick(14)
	check(game.pedestrian.playback.get_current_node() == &"Airborne", "Takeoff transitions to airborne")
	await tick(25)
	check(game.pedestrian.playback.get_current_node() == &"Land", "Ground contact plays the landing clip")
	await tick(24)
	check(game.pedestrian.playback.get_current_node() == &"Ground", "Landing returns to locomotion")
	game.pedestrian.position = Vector3(3, .05, 27)
	await tick(20)
	var walk_fov: float = game.camera.fov
	Input.action_press("forward")
	Input.action_press("run")
	await tick(24)
	Input.action_release("forward")
	Input.action_release("run")
	check(game.pedestrian.ground_speed > 5.8 and game.camera.fov > walk_fov + 2.0,
		"Sprint speed blends animation and broadens camera framing")
	var blocker_before: Vector3 = Vector3(24, .03, 31)
	game.pedestrian.position = blocker_before
	Input.action_press("forward")
	await tick(80)
	Input.action_release("forward")
	check(game.pedestrian.position.z > 27, "Building collision stops pedestrian")
	game.pedestrian.position = Vector3(5, .05, 8)
	await tick(12)
	var approach_length: float = game.arm.spring_length
	game.interact()
	check(game.driving, "Nearby vehicle can be entered")
	await tick(2)
	check(game.arm.spring_length > approach_length and game.arm.spring_length < 5.5,
		"Vehicle entry smoothly extends the spring arm")
	if game.driving:
		var car_start: Vector3 = game.sedan.position
		Input.action_press("forward")
		await tick(70)
		Input.action_release("forward")
		check(car_start.distance_to(game.sedan.position) > 1, "Vehicle accelerates")
		Input.action_press("jump")
		await tick(160)
		Input.action_release("jump")
		check(game.sedan.linear_velocity.length() < 2.5, "Vehicle brake slows down")
		game.interact()
		check(not game.driving and game.pedestrian.visible, "Stationary vehicle can be exited")
	game.toggle_pause()
	check(paused and game.hud.overlay.visible, "Pause stops gameplay and opens the menu")
	game.apply_quality(2)
	game.save()
	var data := ConfigFile.new()
	check(data.load(game.SAVE) == OK and data.get_value("graphics", "quality", -1) == 2, "Local save persists graphics settings")
	game.toggle_pause()
	game.pedestrian.position = Vector3(210, .05, 210)
	await tick(35)
	check(game.district.loaded.size() == 4 and game.district.loaded.has(Vector2i(2, 2)),
		"Streaming loads corner tiles and unloads obsolete tiles")
	# Instantiate each district tile to catch asset, geometry and resource errors.
	for x in range(-2, 3):
		for z in range(-2, 3):
			game.district.build_tile(Vector2i(x, z))
	check(game.district.loaded.size() == 25, "All 25 tiles instantiate")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE))
	game.queue_free()
	await process_frame
	if not failed:
		print("Smoke checks passed")
	quit(1 if failed else 0)
