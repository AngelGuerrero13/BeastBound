@tool
extends AnimatedSprite2D

## El atlas de respiración tiene el doble de resolución que las demás animaciones.
@export var escala_normal := Vector2.ONE
@export var desplazamiento_normal := Vector2.ZERO


func _ready() -> void:
	animation_changed.connect(_ajustar_escala)
	_ajustar_escala()


func _ajustar_escala() -> void:
	var factor := 0.5 if animation == &"reposo" else 1.0
	scale = escala_normal * factor
	offset = desplazamiento_normal / factor
