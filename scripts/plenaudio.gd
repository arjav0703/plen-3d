extends Node

@onready var plane: CharacterBody3D = get_parent()
@onready var model: Node = plane.get_node("ComPlaneV22")
@onready var ground_y := plane.global_position.y
var last_alt := 0.0


signal takeoff
var airborne := false

func ontakeoff() -> void:
	$"DingDong".play()

func _ready() -> void:
	$Engine.play()
	takeoff.connect(ontakeoff)
	model.connect("ongearchange", $Gear.play)

func _physics_process(_delta: float) -> void:
	var t: float = plane.get("throttle")
	$Engine.pitch_scale = lerp(0.7, 1.6, t)
	$Engine.volume_db = lerp(-15.0, 0.0, t)
	
	var speed: float = plane.get("speed")
	if plane.is_on_floor():
		if speed < 1.0:
			airborne = false
	elif not airborne and speed >= plane.takeoff_speed:
		airborne = true
		takeoff.emit()
		

	var alt := plane.global_position.y - ground_y
	var flying := not plane.is_on_floor() and alt > 2.0
	var sinking := plane.velocity.y < -0.5

	alert($Stall, flying and plane.get("speed") < plane.get("takeoff_speed"))
	alert($"Pull Up", flying and alt < 60.0 and plane.velocity.y < -12.0)

	if sinking:
		if last_alt > 54.0 and alt <= 54.0:
			$"50".play()
		if last_alt > 44.0 and alt <= 44.0:
			$"40".play()
		if last_alt > 34.0 and alt <= 34.0:
			$"30".play()
		if last_alt > 24.0 and alt <= 24.0:
			$"20".play()
		if last_alt > 15.0 and alt <= 15.0:
			$"10".play()
		if last_alt > 3.0 and alt <= 3.0:
			$"Retard".play()
			$"Retard".play()
	last_alt = alt

func alert(player: AudioStreamPlayer, active: bool) -> void:
	if active and not player.playing:
		player.play()
	elif not active:
		player.stop()
