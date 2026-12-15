extends Node2D

@export var numero_nivel: int = 1
@export_file("*.tscn") var siguiente_nivel: String = ""
## Tramo del mismo nivel al que se entra con un fundido breve.
@export var siguiente_tramo: PackedScene
@export_range(0.0, 64.0, 1.0) var anticipacion_horizontal: float = 24.0
@export_range(1.0, 30.0, 0.5) var suavizado_camara: float = 12.0
## Distancia que la cámara puede mostrar más allá del borde izquierdo del nivel.
@export_range(0, 256, 1) var margen_vista_izquierda: int = 0

@onready var camara: Camera2D = $"Camara Nivel"
@onready var spawner_jugadores = get_node_or_null("PuntosSpawn")
@export var suelo: TileMapLayer

var jugador_seguido: Node2D
var cambiando_nivel := false
## Ya hubo algún jugador con vida (para no dar la derrota antes de que aparezcan).
var _hubo_jugadores := false

func _ready() -> void:
	if spawner_jugadores:
		spawner_jugadores.generar_jugadores()
	else:
		push_warning("Nivel '%s': falta el nodo PuntosSpawn; no se generan jugadores." % name)

	var posicion_inicial_x = 0.0
	var lista_jugadores = get_tree().get_nodes_in_group("Jugador")
	
	if lista_jugadores.size() > 0:
		posicion_inicial_x = lista_jugadores[0].global_position.x
		
	set_meta("inicio_avance", posicion_inicial_x)
	
	if suelo == null:
		suelo = find_child("Suelo Pasto", true, false) as TileMapLayer

	if suelo and suelo.tile_set and suelo.get_used_rect().has_area():
		var area: Rect2i = suelo.get_used_rect()
		var tamano_tile: Vector2i = suelo.tile_set.tile_size
		camara.limit_left = roundi(suelo.to_global(Vector2(area.position * tamano_tile)).x)
		camara.limit_right = roundi(suelo.to_global(Vector2(area.end * tamano_tile)).x)
	elif not _limitar_camara_con_paredes():
		push_warning("Nivel '%s': falta asignar la capa de suelo o las paredes laterales." % name)
	camara.limit_left -= margen_vista_izquierda
	
	camara.position_smoothing_speed = suavizado_camara
	if "anticipacion_horizontal" in camara:
		camara.anticipacion_horizontal = anticipacion_horizontal
	_conectar_gestor_oleadas()

	process_priority = 10
	camara.process_priority = 20
	for heredada in find_children("*", "Camera2D", true, false):
		if heredada != camara:
			heredada.enabled = false
	_actualizar_objetivo()
	camara.enabled = process_mode != Node.PROCESS_MODE_DISABLED
	if camara.enabled:
		camara.make_current()
		camara.reset_smoothing()

# GestorOleadas avisa cuándo empieza y termina un combate; la cámara se
# bloquea en la arena y se suelta al despejarla.
func _conectar_gestor_oleadas() -> void:
	var gestor := get_node_or_null("GestorOleadas")
	if gestor == null or not gestor.has_signal("combate_iniciado"):
		return
	if not camara.has_method("bloquear"):
		push_warning("Nivel '%s': Camara Nivel no tiene camara_nivel.gd; no habrá bloqueo de arena." % name)
		return
	gestor.combate_iniciado.connect(camara.bloquear)
	gestor.combate_terminado.connect(camara.desbloquear)

# Sin suelo (por ejemplo, la arena del jefe), la cámara usa el borde interior
# de las paredes laterales de "Limites Nivel".
func _limitar_camara_con_paredes() -> bool:
	var izquierda := get_node_or_null("Limites Nivel/Paredes Laterales/Colision Izquierda") as CollisionShape2D
	var derecha := get_node_or_null("Limites Nivel/Paredes Laterales/Colision Derecha") as CollisionShape2D
	if izquierda == null or derecha == null:
		return false
	camara.limit_left = roundi(_borde_pared(izquierda, 1.0))
	camara.limit_right = roundi(_borde_pared(derecha, -1.0))
	return true

func _borde_pared(pared: CollisionShape2D, lado: float) -> float:
	var mitad := 0.0
	if pared.shape is RectangleShape2D:
		mitad = pared.shape.size.x * 0.5 * absf(pared.global_scale.x)
	return pared.global_position.x + mitad * lado

func _salir_del_nivel(cuerpo: Node2D) -> void:
	if not cuerpo.is_in_group("Jugador") or not cuerpo.es_jugador or cuerpo.vida <= 0:
		return
	avanzar_al_siguiente()

func avanzar_al_siguiente() -> void:
	if cambiando_nivel or (siguiente_tramo == null and siguiente_nivel.is_empty()):
		return
	cambiando_nivel = true
	# Cambiar fuera del paso de fisica del Area2D.
	call_deferred("_cambiar_nivel")

func _cambiar_nivel() -> void:
	if siguiente_tramo:
		if Fundidos.ocupado:
			await Fundidos.terminado
		Fundidos.pasar(_abrir_siguiente_escena)
	else:
		_abrir_siguiente_escena()

func _abrir_siguiente_escena() -> void:
	var resultado: Error
	if siguiente_tramo:
		resultado = Progreso.cambiar_tramo(siguiente_tramo)
	else:
		resultado = Progreso.cambiar_nivel(siguiente_nivel)
	if resultado != OK:
		cambiando_nivel = false
		push_error("No se pudo abrir el siguiente nivel: %s" % error_string(resultado))

func _process(_delta: float) -> void:
	_actualizar_objetivo()
	# Un nivel cargado en segundo plano nace en pausa con la cámara apagada;
	# al empezar a procesarse se enciende.
	if not camara.enabled:
		camara.enabled = true
		camara.reset_smoothing()
	if not camara.is_current():
		camara.make_current()

func _actualizar_objetivo() -> void:
	var primero: Node2D = null
	var vivos: Array[Node2D] = []
	for candidato in get_tree().get_nodes_in_group("Jugador"):
		if not candidato is Node2D or not is_ancestor_of(candidato) or candidato.is_queued_for_deletion():
			continue
		# También desactivar las cámaras de jugadores incorporados después.
		for heredada in candidato.find_children("*", "Camera2D", true, false):
			heredada.enabled = false
		if "es_jugador" in candidato and not candidato.es_jugador:
			continue
		if "vida" in candidato and candidato.vida <= 0:
			continue
		vivos.append(candidato)
		if primero == null or candidato.global_position.x > primero.global_position.x:
			primero = candidato
	if not vivos.is_empty():
		_hubo_jugadores = true
	elif _hubo_jugadores and not cambiando_nivel:
		_mostrar_derrota()
	# jugador_seguido sigue siendo el más adelantado (lo usan otros scripts y las pruebas).
	jugador_seguido = primero
	# La cámara pertenece al nivel: sobrevive al jugador que estaba siguiendo.
	if camara.has_method("seguir"):
		camara.seguir(vivos)
	elif jugador_seguido != null:
		camara.global_position = jugador_seguido.global_position + Vector2(anticipacion_horizontal, 0)

## Cayeron todos los jugadores: pantalla con Reiniciar nivel y Menú principal.
func _mostrar_derrota() -> void:
	var derrota := get_node_or_null("Pantalla Derrota")
	if derrota and derrota.has_method("mostrar"):
		derrota.mostrar()
