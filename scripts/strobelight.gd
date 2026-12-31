extends OmniLight3D

var time := 0.0

func _process(delta: float) -> void:
	time = fmod(time + delta, 1)
	visible = time < 0.08
