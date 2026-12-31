extends CharacterBody3D


var throttlespeed = 0
var turnspeed = 5
const JUMP_VELOCITY = 4.5


func _physics_process(delta: float) -> void:
	
	var turn = Input.get_axis("A", "D")
	if turn:
		velocity.x = turn * -turnspeed
		rotate_y(deg_to_rad(0.1* turnspeed))
	else:
		velocity.x = 0
		
	var throttle = Input.get_axis("S", "W")
	if throttle > 1:
		throttlespeed =+ 1
	elif throttle < 1:
		throttlespeed =- 1
	else:
		pass
		
		
	velocity.z = throttlespeed
	print(throttlespeed)

	move_and_slide()
