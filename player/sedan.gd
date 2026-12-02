extends VehicleBody3D

const BODY := preload("res://assets/original/sedan.glb")
const WHEEL := preload("res://assets/original/wheel.glb")
var occupied := false

func _ready() -> void:
	mass = 1150
	continuous_cd = true
	var collision := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.79, .72, 4.38)
	collision.shape = hull
	collision.position.y = .74
	add_child(collision)
	var body := BODY.instantiate() as Node3D
	body.rotation.y = PI
	add_child(body)
	for x in [-1, 1]:
		for z in [-1, 1]:
			var wheel := VehicleWheel3D.new()
			wheel.position = Vector3(x * .91, .48, z * 1.42)
			wheel.wheel_radius = .36
			wheel.wheel_rest_length = .16
			wheel.suspension_stiffness = 36.0
			wheel.suspension_max_force = 10000.0
			wheel.wheel_friction_slip = 3.2
			wheel.use_as_steering = z == 1
			wheel.use_as_traction = z == -1
			wheel.add_child(WHEEL.instantiate())
			add_child(wheel)

func step(dt: float, motion: Vector2, handbrake: bool) -> void:
	var speed := linear_velocity.length()
	var desired_steer := -motion.x * lerpf(.44, .13, clampf(speed / 24, 0, 1))
	steering = move_toward(steering, desired_steer if occupied else 0.0, 2.6 * dt)
	engine_force = -motion.y * 1550.0 if occupied and speed < 33 and not handbrake else 0.0
	brake = 18.0 if not occupied or handbrake else (1.2 if absf(motion.y) < .1 else 0.0)
