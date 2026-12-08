extends Node2D

@onready var mago = $"Sapo Mago"
@onready var vida: Label = $Vida

func _ready() -> void:
	mago.vida_cambiada.connect(_mostrar_vida)
	$Reiniciar.pressed.connect(get_tree().reload_current_scene)
	_mostrar_vida(mago.vida)

func _mostrar_vida(cantidad: int) -> void:
	vida.text = "Vida del sapo: %d / %d" % [maxi(cantidad, 0), mago.vida_maxima]
