extends CharacterBody3D

const BODY := preload("res://assets/original/pedestrian_body.glb")
const THIGH := preload("res://assets/original/thigh.glb")
const SHIN := preload("res://assets/original/shin.glb")
const UPPER_ARM := preload("res://assets/original/upper_arm.glb")
const FOREARM := preload("res://assets/original/forearm.glb")

var model := Node3D.new()
var collision := CollisionShape3D.new()
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []
var shoulders: Array[Node3D] = []
var elbows: Array[Node3D] = []
var phase := 0.0
var stride := 0.0
var occupied := false

func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = .9
	add_child(collision)
	add_child(model)
	model.add_child(BODY.instantiate())
	for side in [-1, 1]:
		var hip := limb(model, THIGH, Vector3(side * .106, 1, 0))
		thighs.append(hip)
		knees.append(limb(hip, SHIN, Vector3(0, -.43, 0)))
		var shoulder := limb(model, UPPER_ARM, Vector3(side * .25, 1.43, 0))
		shoulder.rotation.z = side * .1
		shoulders.append(shoulder)
		elbows.append(limb(shoulder, FOREARM, Vector3(0, -.28, 0)))

func limb(parent: Node3D, mesh: PackedScene, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	joint.add_child(mesh.instantiate())
	parent.add_child(joint)
	return joint

func set_seated(seated: bool) -> void:
	occupied = seated
	visible = not seated
	velocity = Vector3.ZERO
	collision.set_deferred("disabled", seated)

func step(dt: float, motion: Vector2, heading: float, running: bool, jump: bool) -> void:
	if occupied:
		return
	var forward := Vector3(-sin(heading), 0, -cos(heading))
	var right := Vector3(cos(heading), 0, -sin(heading))
	var travel := right * motion.x - forward * motion.y
	var speed := 6.3 if running else 3.0
	velocity.x = move_toward(velocity.x, travel.x * speed, dt * 22)
	velocity.z = move_toward(velocity.z, travel.z * speed, dt * 22)
	if is_on_floor():
		velocity.y = 5.0 if jump else 0.0
	else:
		velocity.y -= 14.0 * dt
	move_and_slide()
	if travel.length_squared() > .01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-travel.x, -travel.z), minf(1, dt * 14))
	var pace := Vector2(velocity.x, velocity.z).length()
	stride = move_toward(stride, clampf(pace / 4.5, 0, 1) if is_on_floor() else 0.0, dt * 7)
	phase += dt * pace * 2.4
	model.position.y = .025 * stride * cos(phase * 2)
	for i in range(2):
		var wave := sin(phase + i * PI)
		thighs[i].rotation.x = .66 * stride * wave if is_on_floor() else -.47 + i * .35
		knees[i].rotation.x = -.70 * stride * maxf(0, -wave) if is_on_floor() else -.46
		shoulders[i].rotation.x = -.58 * stride * wave if is_on_floor() else -.40
		elbows[i].rotation.x = -.13 - stride * .56
