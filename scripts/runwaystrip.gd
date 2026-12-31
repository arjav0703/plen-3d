@tool
extends MultiMeshInstance3D

@export var runway_length := 2000.0
@export var dash_length := 2.0
@export var gap := 5.0
@export var dash_width := 0.2

func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(dash_width, 0.02, dash_length)

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.9, 0.9, 0.9)
	box.material = paint

	var step := dash_length + gap
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = int(runway_length / step)

	for i in mm.instance_count:
		var z := -(i * step + dash_length / 2.0)
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, 0, z)))

	multimesh = mm
