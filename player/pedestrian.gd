extends CharacterBody3D

const HUMAN := preload("res://assets/original/pedestrian.glb")
const WALK_SPEED := 3.0
const SPRINT_SPEED := 6.3

var model := Node3D.new()
var collision := CollisionShape3D.new()
var animation_tree := AnimationTree.new()
var playback: AnimationNodeStateMachinePlayback
var occupied := false
var ground_speed := 0.0
var motion_state: StringName = &"Ground"
var state_time := 0.0

func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = .9
	add_child(collision)
	add_child(model)
	var human := HUMAN.instantiate() as Node3D
	# MakeHuman faces model-forward (+Z), while the controller faces -Z.
	human.rotation.y = PI
	model.add_child(human)
	var player := human.find_child("AnimationPlayer", true, false) as AnimationPlayer
	configure_animation(player)

func animation_clip(name: StringName) -> AnimationNodeAnimation:
	var clip := AnimationNodeAnimation.new()
	clip.animation = name
	return clip

func configure_animation(player: AnimationPlayer) -> void:
	for name in [&"Idle", &"Walk", &"Sprint", &"Airborne"]:
		player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = SPRINT_SPEED
	locomotion.sync = true
	locomotion.add_blend_point(animation_clip(&"Idle"), 0.0, -1, &"Idle")
	locomotion.add_blend_point(animation_clip(&"Walk"), WALK_SPEED, -1, &"Walk")
	locomotion.add_blend_point(animation_clip(&"Sprint"), SPRINT_SPEED, -1, &"Sprint")
	var states := AnimationNodeStateMachine.new()
	states.add_node(&"Ground", locomotion, Vector2(170, 100))
	states.add_node(&"Takeoff", animation_clip(&"Takeoff"), Vector2(345, 100))
	states.add_node(&"Airborne", animation_clip(&"Airborne"), Vector2(510, 100))
	states.add_node(&"Land", animation_clip(&"Land"), Vector2(340, 230))
	for connection in [
		[&"Ground", &"Takeoff", .07], [&"Ground", &"Airborne", .12],
		[&"Takeoff", &"Airborne", .10], [&"Takeoff", &"Land", .08],
		[&"Airborne", &"Land", .08], [&"Land", &"Ground", .14],
		[&"Land", &"Takeoff", .06], [&"Land", &"Airborne", .10],
	]:
		var transition := AnimationNodeStateMachineTransition.new()
		transition.xfade_time = connection[2]
		states.add_transition(connection[0], connection[1], transition)
	add_child(animation_tree)
	animation_tree.anim_player = animation_tree.get_path_to(player)
	animation_tree.tree_root = states
	animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	animation_tree.active = true
	playback = animation_tree.get("parameters/playback")
	playback.start(motion_state)

func set_seated(seated: bool) -> void:
	occupied = seated
	visible = not seated
	velocity = Vector3.ZERO
	ground_speed = 0.0
	collision.set_deferred("disabled", seated)
	animation_tree.active = not seated
	if not seated:
		motion_state = &"Ground"
		state_time = 0.0
		playback.start(motion_state)

func step(dt: float, motion: Vector2, heading: float, running: bool, jump: bool) -> void:
	if occupied:
		return
	var forward := Vector3(-sin(heading), 0, -cos(heading))
	var right := Vector3(cos(heading), 0, -sin(heading))
	var travel := right * motion.x - forward * motion.y
	var speed := SPRINT_SPEED if running else WALK_SPEED
	velocity.x = move_toward(velocity.x, travel.x * speed, dt * 22)
	velocity.z = move_toward(velocity.z, travel.z * speed, dt * 22)
	var was_grounded := is_on_floor()
	if was_grounded:
		velocity.y = 5.0 if jump else 0.0
	else:
		velocity.y -= 14.0 * dt
	move_and_slide()
	if travel.length_squared() > .01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-travel.x, -travel.z), minf(1, dt * 14))
	var measured := get_real_velocity()
	ground_speed = move_toward(ground_speed,
		clampf(Vector2(measured.x, measured.z).length(), 0, SPRINT_SPEED), dt * 24)
	animation_tree.set("parameters/Ground/blend_position", ground_speed)
	update_motion_state(dt, was_grounded, jump)

func update_motion_state(dt: float, was_grounded: bool, jump: bool) -> void:
	state_time += dt
	var next := motion_state
	if was_grounded and jump and not is_on_floor():
		next = &"Takeoff"
	elif not was_grounded and is_on_floor():
		next = &"Land"
	elif not is_on_floor() and (motion_state != &"Takeoff" or state_time >= .16):
		next = &"Airborne"
	elif is_on_floor() and motion_state == &"Land" and state_time >= .27:
		next = &"Ground"
	if next != motion_state:
		motion_state = next
		state_time = 0.0
		playback.travel(next)
