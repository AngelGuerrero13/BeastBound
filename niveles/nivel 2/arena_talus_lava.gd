extends "res://niveles/plantilla_niveles/nivel_base/nivel_base.gd"

@onready var talus: CharacterBody2D = $"GestorJefe/Jefe Talus"
@onready var pared_poza: StaticBody2D = $"Limites Nivel/Pared Poza Talus"


func _ready() -> void:
	# Talus empieza dentro de su poza. Sale una vez y después respeta el borde.
	talus.add_collision_exception_with(pared_poza)
	super._ready()


func _al_salir_de_la_poza(cuerpo: Node2D) -> void:
	if cuerpo == talus:
		talus.call_deferred("remove_collision_exception_with", pared_poza)
