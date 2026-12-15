extends "res://personajes/proyectil_base.gd"

const CAPA_MUNDO := 1
const CAPA_JUGADORES := 2
const CAPA_ENEMIGOS := 4

@export var escena_veneno: PackedScene
@export_range(0.0, 150.0) var empuje: float = 46.0

@onready var visual: Node2D = $Visual
@onready var cuerpo: Node2D = $Visual/Cuerpo
@onready var estela: CPUParticles2D = $Visual/Estela
@onready var _punta: CircleShape2D = $"Colision Punta".shape

var _alcanzados: Dictionary[int, bool] = {}
var _barrido := RectangleShape2D.new()
var _origen_disparo: Vector2
var _desvanecimiento := 0.0


func _ready() -> void:
	cuerpo.scale = Vector2(0.54, 0.74)
	create_tween().tween_property(cuerpo, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func iniciar_vuelo(origen: Vector2, altura: float) -> void:
	_origen_disparo = origen
	var signo := 1.0 if direccion_vuelo.x > 0.0 else -1.0
	visual.scale.y = signo
	var altura_visual := signo * visual.position.y
	visual.position.y = altura_visual - altura * signo
	if altura > 0.0:
		create_tween().tween_property(visual, "position:y", altura_visual, 0.24)


func _physics_process(delta: float) -> void:
	if not cuerpo.visible:
		_desvanecimiento -= delta
		if _desvanecimiento <= 0.0:
			queue_free()
		return

	tiempo_vida -= delta
	var paso := minf(velocidad * delta, distancia_maxima - distancia_recorrida)
	if tiempo_vida <= 0.0 or paso <= 0.0:
		_desvanecer()
		return

	# Incluye la distancia del tirador a la punta en el primer barrido.
	var origen := _origen_disparo if distancia_recorrida == 0.0 else global_position
	var movimiento := global_position - origen + direccion_vuelo * paso
	var espacio := get_world_2d().direct_space_state
	var fraccion := _avance_hasta_muro(espacio, origen, movimiento)
	var destino := origen + movimiento * fraccion

	_danar_en_trayecto(espacio, origen, destino)
	global_position = destino
	distancia_recorrida += paso * fraccion
	if fraccion < 1.0 or distancia_recorrida >= distancia_maxima:
		_desvanecer(fraccion < 1.0)


func _avance_hasta_muro(espacio: PhysicsDirectSpaceState2D, origen: Vector2, movimiento: Vector2) -> float:
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = _punta
	consulta.transform = Transform2D(0.0, origen)
	consulta.collision_mask = CAPA_MUNDO
	# cast_motion ignora formas que ya se solapan, por ejemplo al disparar pegado a una pared.
	if distancia_recorrida == 0.0 and not espacio.intersect_shape(consulta, 1).is_empty():
		return 0.0
	consulta.motion = movimiento
	return espacio.cast_motion(consulta)[0]


func _danar_en_trayecto(espacio: PhysicsDirectSpaceState2D, origen: Vector2, destino: Vector2) -> void:
	var tramo := origen.distance_to(destino)
	if is_zero_approx(tramo):
		return

	_barrido.size = Vector2(tramo, _punta.radius * 2.0)
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = _barrido
	consulta.transform = Transform2D(direccion_vuelo.angle(), origen.lerp(destino, 0.5))
	consulta.collision_mask = CAPA_ENEMIGOS if disparado_por_jugador else CAPA_JUGADORES
	consulta.collide_with_areas = true
	for choque in espacio.intersect_shape(consulta, 64):
		var victima := _buscar_victima(choque.collider)
		if victima == null or victima.es_jugador == disparado_por_jugador:
			continue
		var id := victima.get_instance_id()
		if _alcanzados.has(id) or victima.is_queued_for_deletion() or victima.vida <= 0:
			continue

		_alcanzados[id] = true
		var vida_anterior: int = victima.vida
		avisar_lanzador(victima)
		victima.recibir_dano(dano)
		if victima.vida > 0 and victima.vida < vida_anterior and not victima.is_queued_for_deletion():
			_aplicar_veneno(victima)


func _buscar_victima(nodo: Node) -> Node2D:
	while nodo != null:
		if nodo is Node2D and "es_jugador" in nodo and "vida" in nodo and nodo.has_method("recibir_dano"):
			return nodo
		nodo = nodo.get_parent()
	return null


func _aplicar_veneno(victima: Node2D) -> void:
	if escena_veneno == null:
		return
	var efecto := victima.get_node_or_null("Veneno Tirador")
	if efecto == null:
		efecto = escena_veneno.instantiate()
		victima.add_child(efecto)
	efecto.lanzador = lanzador
	efecto.aplicar(direccion_vuelo, empuje)


func _desvanecer(choco: bool = false) -> void:
	_desvanecimiento = estela.lifetime
	cuerpo.hide()
	estela.emitting = false
	if choco:
		$Visual/Destello.emitting = true
