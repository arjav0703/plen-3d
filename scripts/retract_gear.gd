extends Node3D
@export var geardown = true
@export var gear_angle := 90.0
@export var gear_time := 3.5

signal ongearchange

@onready var front_gear: Node3D = $"ComPlaneV2/ComPlaneV2_FrontLandingGear"
@onready var front_wheel: Node3D = $"ComPlaneV2/ComPlaneV2_FrontLandingGear_Tires"

@onready var left_gear: Node3D = $"ComPlaneV2/ComPlaneV2_LeftLandingGear"
@onready var left_wheel: Node3D = $"ComPlaneV2/ComPlaneV2_LeftLandingGear_Tires"

@onready var right_gear: Node3D = $"ComPlaneV2/ComPlaneV2_RightLandingGear"
@onready var right_wheel: Node3D = $"ComPlaneV2/ComPlaneV2_RightLandingGear_Tires"


@onready var down_angle: float = front_gear.rotation_degrees.x

var gear_tween: Tween

func _ready() -> void:
	front_wheel.reparent(front_gear)
	left_wheel.reparent(left_gear)
	right_wheel.reparent(right_gear)

	ongearchange.connect(_retract_gears)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("G"):
		geardown = !geardown
		ongearchange.emit()

func _retract_gears() -> void:
	if gear_tween:
		gear_tween.kill()

	var target := down_angle if geardown else down_angle + gear_angle

	gear_tween = create_tween().set_parallel(true)
	gear_tween.tween_property(front_gear, "rotation_degrees:x", target, gear_time)
	gear_tween.tween_property(left_gear, "rotation_degrees:y", -target, gear_time)
	gear_tween.tween_property(right_gear, "rotation_degrees:y", target, gear_time)
