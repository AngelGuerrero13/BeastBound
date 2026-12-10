extends "res://personajes/enemigoBasico/enemigo_basico.gd"

@export_group("Configuración Cabezazo")
@export var tiempo_anticipacion: float = 0.35

@onready var zona_impacto: Area2D = $ZonaImpacto
@onready var hitbox_cabezazo: CollisionShape2D = $ZonaImpacto/HitboxCabezazo

## Distancia del cabezazo al centro; se coloca delante de hacia donde mira.
var _alcance_cabezazo: float

func _ready() -> void:
	super()
	_alcance_cabezazo = absf(zona_impacto.position.x)
	hitbox_cabezazo.set_deferred("disabled", true)

func ejecutar_ataque_normal(objetivo) -> void:
	if objetivo:
		voltear_hacia(objetivo.global_position.x - global_position.x)
	zona_impacto.position.x = _alcance_cabezazo * obtener_direccion_frente().x

	await get_tree().create_timer(tiempo_anticipacion).timeout
	
	if vida <= 0:
		return
	
	hitbox_cabezazo.set_deferred("disabled", false)
	
	await get_tree().physics_frame
	await get_tree().physics_frame

	for area in zona_impacto.get_overlapping_areas():
		var victima = area.get_parent()
		if victima != self and victima.is_in_group("Jugador") and victima.has_method("recibir_dano"):
			victima.recibir_dano(dano)
	
	await get_tree().create_timer(0.1).timeout
	hitbox_cabezazo.set_deferred("disabled", true)

func _on_area_deteccion_body_entered(body: Node2D) -> void:
	print("Detección vio a: ", body.name, " | grupo Jugador: ", body.is_in_group("Jugador"))
	if body.is_in_group("Jugador"):
		jugador_objetivo = body
