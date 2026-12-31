extends CanvasLayer

@export var plane: CharacterBody3D

@onready var info: Label = $Info

func _process(_delta: float) -> void:
	var speed: float = plane.get("speed")
	var altitude := plane.global_position.y
	var forward := -plane.global_transform.basis.z
	var heading := wrapf(rad_to_deg(atan2(forward.x, -forward.z)), 0.0, 360.0)

	var text := "SPD  %d km/h\nALT  %d m\nHDG  %03d°" % [speed * 3.6, altitude, int(heading)]
	
	var thr = plane.get("throttle")
	if thr != null:
		text += "\nTHR  %d%%" % roundi(thr * 100.0)

	var model := plane.find_child("ComPlaneV22", true, false)
	if model and model.get("geardown") != null:
		text += "\nGEAR  " + ("DOWN" if model.get("geardown") else "UP")

	info.text = text
