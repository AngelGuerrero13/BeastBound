extends Node2D

signal impacto

@export_group("Configuracion del magma")
@export var dano_magma: int = 2
@export var tiempo_vuelo: float = 2.0
@export var altura_maxima: float = 100.0
@export var radio_impacto: float = 18.0

@onready var magma: AnimatedSprite2D = $Magma
@onready var indicador: Polygon2D = $IndicadorCaida
@onready var area_impacto: Area2D = $AreaImpacto

var posicion_origen: Vector2
var posicion_destino: Vector2
var tiempo_transcurrido: float = 0.0
var en_vuelo: bool = false
var impacto_realizado: bool = false


func _ready() -> void:
	crear_indicador()
	
func lanzar(origen: Vector2, destino: Vector2) -> void:
	posicion_origen = origen
	posicion_destino = destino

	global_position = destino
	magma.global_position = origen

	tiempo_transcurrido = 0.0
	impacto_realizado = false
	en_vuelo = true

	indicador.show()
	magma.rotation = 0.0
	magma.play("vuelo_magma")

func crear_indicador() -> void:
	var puntos = PackedVector2Array()

	for i in range(32):
		var angulo = TAU * float(i) / 32.0

		puntos.append(Vector2(
			cos(angulo) * radio_impacto,
			sin(angulo) * radio_impacto
		))

	indicador.polygon = puntos
	indicador.color = Color(1.0, 0.25, 0.05, 0.45)
	indicador.z_index = -1 # en el suelo, bajo los personajes
	magma.z_index = 5
func _physics_process(delta: float) -> void:
	if not en_vuelo:
		return

	tiempo_transcurrido += delta

	var progreso: float = clampf(
		tiempo_transcurrido / tiempo_vuelo,
		0.0,
		1.0
	)

	var posicion_horizontal = posicion_origen.lerp(
		posicion_destino,
		progreso
	)

	var altura = 4.0 * altura_maxima * progreso * (1.0 - progreso)

	magma.global_position = posicion_horizontal + Vector2(0, -altura)


	indicador.color.a = 0.35 + sin(tiempo_transcurrido * 12.0) * 0.20

	if progreso >= 1.0:
		impactar()
func impactar() -> void:
	if impacto_realizado:
		return

	impacto_realizado = true
	impacto.emit()
	en_vuelo = false

	indicador.hide()

	magma.global_position = posicion_destino
	magma.rotation = 0.0

	aplicar_dano_magma()

	magma.play("impacto_magma")
	await magma.animation_finished

	magma.play("desvanecer_magma")
	await magma.animation_finished

	queue_free()
func aplicar_dano_magma() -> void:
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if not is_instance_valid(jugador):
			continue

		if not jugador is Node2D:
			continue

		# La marca esta en el suelo: se compara con los pies del jugador.
		var pies: Node2D = jugador.get_node_or_null("Colision Sombra")
		if pies == null:
			pies = jugador

		var distancia = pies.global_position.distance_to(posicion_destino)

		if distancia <= radio_impacto:
			if jugador.has_method("recibir_dano"):
				jugador.recibir_dano(dano_magma)
