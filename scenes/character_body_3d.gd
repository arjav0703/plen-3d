extends CharacterBody3D
@export var bank_angle := 35.0
@export var bank_speed := 3.0

@onready var model: Node3D = $ComPlaneV22
@export var max_speed := 60.0
@export var acceleration := 10.0
@export var turn_speed := 25.0

var speed := 0.0

func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("S", "W")
	speed = clamp(speed + throttle * acceleration * delta, 0.0, max_speed)

	var turn := Input.get_axis("A", "D")
	rotate_y(deg_to_rad(-turn * turn_speed * delta))
	
	var target_roll := deg_to_rad(turn * bank_angle)
	model.rotation.z = lerp_angle(model.rotation.z, target_roll, bank_speed * delta)

	velocity = transform.basis.z * speed

	move_and_slide()
