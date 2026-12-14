extends Area2D

@onready var talus = get_parent()

func recibir_dano(cantidad: int) -> void:
	talus.recibir_dano_talus(float(cantidad), false)
