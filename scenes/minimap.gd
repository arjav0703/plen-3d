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

	#var env := Environment.new()
	#env.background_mode = Environment.BG_COLOR
	##env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	##env.ambient_light_color = Color.WHITE
	#cam.environment = env

	arrow.polygon = PackedVector2Array([Vector2(0, -10), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)])
	arrow.color = Color.YELLOW

func _process(_delta: float) -> void:
	var pos := plane.global_position
	var f := plane.global_transform.basis.z

	cam.global_position = Vector3(pos.x, pos.y + height, pos.z)
	var yaw := 0.0 if north_up else atan2(-f.x, -f.z)
	cam.global_rotation = Vector3(-PI / 2.0, yaw, 0.0)

	arrow.position = size / 2.0
	arrow.rotation = atan2(f.x, -f.z) if north_up else 0.0
