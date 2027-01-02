extends Node3D

@export var lightson := false
@export var fade_time := 1.0
@export var max_energy := 25.0

signal onlightchange

var tween: Tween

@onready var lights: Array[SpotLight3D] = [
	$"Landing light",
	$"Landing light2",
	$"Landing light3",
]

@onready var switch_sound: AudioStreamPlayer = $"Switch"

func _ready() -> void:
	for light in lights:
		light.light_energy = max_energy if lightson else 0.0
	onlightchange.connect(toggle_lights)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("L"):
		lightson = !lightson
		switch_sound.play()
		onlightchange.emit()

func toggle_lights() -> void:
	var energy := max_energy if lightson else 0.0

	if tween:
		tween.kill()
	tween = create_tween().set_parallel(true)
	for light in lights:
		tween.tween_property(light, "light_energy", energy, fade_time)
