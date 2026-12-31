extends CharacterBody3D
@export var bank_angle := 35.0
@export var bank_speed := 3.0

@onready var model: Node3D = $ComPlaneV22
@export var max_speed := 60.0
@export var acceleration := 10.0
@export var drag := 3
@export var turn_speed := 25.0

@export var speed := 0.0

var throttle := 0.0

func _physics_process(delta: float) -> void:
	throttle = clamp(throttle + Input.get_axis("S", "W") * 0.5 * delta, 0.0, 1.0)
	var target_speed = throttle * max_speed
	if target_speed > speed:
		speed = move_toward(speed, target_speed, acceleration * delta)
	elif target_speed < speed:
		speed = move_toward(speed, target_speed, drag * delta)
		
	
	var turn := Input.get_axis("A", "D")
	rotate_y(deg_to_rad(-turn * turn_speed * delta))
	
	var target_roll := deg_to_rad(turn * bank_angle)
	model.rotation.z = lerp_angle(model.rotation.z, target_roll, bank_speed * delta)

	velocity = transform.basis.z * speed

	move_and_slide()
