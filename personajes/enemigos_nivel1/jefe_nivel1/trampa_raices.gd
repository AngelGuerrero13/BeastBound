
extends Node2D

@export var dano: int = 1
@export var tiempo_aviso: float = 2.0
@export var altura_esquive: float = 15.0

@onready var animacion: AnimatedSprite2D = $AnimacionRaices
@onready var area: Area2D = $AreaRaices
@onready var aviso: Polygon2D = $AvisoRaices

var ataque_activo: bool = false
var jugadores_golpeados: Array[int] = []


func _ready() -> void:
	animacion.hide()
	animacion.stop()

	configurar_aviso()
	await ejecutar_ataque()

func configurar_aviso() -> void:
	var puntos := PackedVector2Array()

	for i in range(48):
		var angulo: float = TAU * i / 48.0
		puntos.append(Vector2(
			cos(angulo) * 11.0,
			sin(angulo) * 5.0
		))

	aviso.polygon = puntos
	aviso.position = Vector2.ZERO
	aviso.color = Color(1.0, 0.1, 0.05, 0.85)
	aviso.modulate = Color.WHITE
	aviso.z_index = 1
	aviso.show()

func ejecutar_ataque() -> void:
	# Advertencia antes de atacar.
	var tween := create_tween()

	tween.tween_property(
		aviso, "modulate:a", 0.35, tiempo_aviso * 0.5
	)

	tween.tween_property(
		aviso, "modulate:a", 1.0, tiempo_aviso * 0.5
	)

	await tween.finished

	aviso.hide()

	# Las raíces salen del suelo.
	animacion.show()
	animacion.play("emerger")

	await animacion.animation_finished

	# Latigazo espinoso.
	ataque_activo = true
	animacion.play("atacar")

	await animacion.animation_finished

	ataque_activo = false

	# Las raíces regresan bajo tierra.
	animacion.play("hundirse")

	await animacion.animation_finished

	queue_free()


func _physics_process(_delta: float) -> void:
	if not ataque_activo:
		return

	for jugador in area.get_overlapping_bodies():
		if not is_instance_valid(jugador):
			continue

		if not jugador.is_in_group("Jugador"):
			continue

		if not jugador.has_method("recibir_dano"):
			continue

		if "vida" in jugador and jugador.vida <= 0:
			continue

		if "altura" in jugador:
			if jugador.altura > altura_esquive:
				continue

		var id: int = jugador.get_instance_id()

		if jugadores_golpeados.has(id):
			continue

		jugadores_golpeados.append(id)
		jugador.recibir_dano(dano)
