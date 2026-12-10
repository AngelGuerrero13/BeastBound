extends Node2D

@export_range(0.0, 60.0, 0.5) var duracion_crater := 12.0

@onready var estallido: AnimatedSprite2D = $Estallido
@onready var crater: Sprite2D = $Crater


func _ready() -> void:
	estallido.animation_finished.connect(estallido.hide, CONNECT_ONE_SHOT)
	estallido.play()
	$"Sonido Estallido".play()
	var disipacion := create_tween()
	disipacion.tween_interval(duracion_crater)
	disipacion.tween_property(crater, "modulate:a", 0.0, 1.8)
	disipacion.tween_callback(queue_free)
