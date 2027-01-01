extends CharacterBody3D

@export var max_speed := 60.0
@export var acceleration := 8.0
@export var takeoff_speed := 33.0
@export var brake_power := 6.0
@export var rudder_speed := 8.0
@export var mouse_sensitivity := 0.1
@export var max_pitch := 30.0
@export var max_roll := 60.0
@export var control_smoothing := 1
@export var invert_y := false

@onready var pull_up_alarm: AudioStreamPlayer = $"Audio Node/Pull Up Alarm"
@onready var model: Node3D = $ComPlaneV22


var speed := 0.0
var throttle := 0.0
var pitch := 0.0
var roll := 0.0
var target_pitch := 0.0
var target_roll := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var dir := 1.0 if invert_y else -1.0
		target_roll += deg_to_rad(event.relative.x * mouse_sensitivity)
		target_pitch += deg_to_rad(event.relative.y * mouse_sensitivity * dir)
		var r := deg_to_rad(max_roll)
		var p := deg_to_rad(max_pitch)
		target_roll = clamp(target_roll, -r, r)
		target_pitch = clamp(target_pitch, -p, p)

func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var lever := Input.get_axis("S", "W")
	throttle = clamp(throttle + lever * 0.3 * delta, 0.0, 1.0)

	var air_drag := acceleration * pow(speed / max_speed, 2)
	speed += (throttle * acceleration - air_drag - 4.0 * sin(pitch)) * delta
	if grounded:
		speed -= 0.3 * delta  # rolling friction
		if lever < 0.0 and throttle == 0.0:
			speed -= brake_power * delta  # brake
	speed = max(speed, 0.0)

	if grounded:
		target_roll = 0.0
		var lowest := 0.0
		var highest := deg_to_rad(12.0) if speed > takeoff_speed * 0.85 else 0.0
		target_pitch = clamp(target_pitch, lowest, highest)
	elif speed < takeoff_speed * 0.85:
		target_pitch = move_toward(target_pitch, deg_to_rad(-20.0), delta)  # stall

	pitch = lerp(pitch, target_pitch, control_smoothing * delta)
	roll = lerp(roll, target_roll, control_smoothing * delta)

	# bank and wheel
	var rudder := Input.get_axis("A", "D")
	var yaw_rate := rudder * deg_to_rad(rudder_speed)
	if grounded:
		yaw_rate *= clamp(speed / 8.0, 0.0, 1.0)
	else:
		yaw_rate += 9.8 * tan(roll) / max(speed, takeoff_speed)

	rotation = Vector3(-pitch, rotation.y - yaw_rate * delta, 0.0)
	model.rotation.z = roll

	#stall
	velocity = transform.basis.z * speed
	if grounded and (speed < takeoff_speed or pitch < deg_to_rad(2.0)):
		velocity.y = -1.0
	elif speed < takeoff_speed:
		velocity.y -= (1.0 - speed / takeoff_speed) * 30.0
		
	if self.global_position.y < 0:
		global_position.y = 0

	move_and_slide()
