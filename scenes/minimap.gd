extends SubViewportContainer

@export var plane: Node3D
@export var map_size := 2000.0
@export var height := 1500.0
@export var north_up := false

@onready var cam: Camera3D = $SubViewport/Camera3D
@onready var arrow: Polygon2D = $Arrow

func _ready() -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = map_size
	cam.far = height + 2000.0
	cam.current = true

	var env := Environment.new()  # no fog on the map
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	cam.environment = env

	arrow.polygon = PackedVector2Array([Vector2(0, -10), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)])
	arrow.color = Color.YELLOW
	
	cam.set_cull_mask_value(20, false)
	_hide_sky_fog.call_deferred(get_tree().current_scene)

func _process(_delta: float) -> void:
	var pos := plane.global_position
	var f := plane.global_transform.basis.z

	cam.global_position = Vector3(pos.x, pos.y + height, pos.z)
	var yaw := 0.0 if north_up else atan2(-f.x, -f.z)
	cam.global_rotation = Vector3(-PI / 2.0, yaw, 0.0)

	arrow.position = size / 2.0
	arrow.rotation = atan2(f.x, -f.z) if north_up else 0.0
	

func _hide_sky_fog(node: Node) -> void:
	if node is VisualInstance3D and "fog" in String(node.name).to_lower():
		node.layers = 1 << 19
		print("Hidden from minimap: ", node.name)
	for child in node.get_children(true):
		_hide_sky_fog(child)
