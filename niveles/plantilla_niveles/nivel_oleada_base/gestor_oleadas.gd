extends Node2D

## Bloqueo de cámara (lo conecta nivel_base.gd con Camara Nivel).
## centro_x = NAN: bloquear donde esté la cámara ahora.
signal combate_iniciado(centro_x: float)
signal combate_terminado

@export var hongo_cac: PackedScene
@export var hongo_explosivo: PackedScene
@export var hongo_tanque: PackedScene
@export var hongo_tirador: PackedScene

@export var oleada_1_enemigos: Array[PackedScene] = []
@export var oleada_2_enemigos: Array[PackedScene] = []
@export var oleada_3_enemigos: Array[PackedScene] = []
@export var oleada_4_enemigos: Array[PackedScene] = []
@export var oleada_5_enemigos: Array[PackedScene] = []

@export_group("Separación de Spawn")
@export var separacion_spawn: float = 80.0
@export var columnas_spawn: int = 3
@export var variacion_spawn: float = 15.0
@export var tiempo_entre_spawns: float = 0.4

@export_group("Final de Zona")
@export_file("*.tscn") var escena_jefe: String = ""
@export var duracion_vamos: float = 5.0

@export_group("Cámara")
## Las oleadas por tiempo también bloquean la cámara donde estén los jugadores.
@export var bloquear_camara_en_oleadas: bool = true

@onready var timer = $TimerOleada

@onready var punto_spawn_1 = $"PuntosSpawn/Oleada 1 Salida"
@onready var punto_spawn_2 = $"PuntosSpawn/Oleada 2 Entrada Bosque"
@onready var punto_spawn_3 = $"PuntosSpawn/Oleada 3 Bosque Frondoso"
@onready var punto_spawn_4 = $"PuntosSpawn/Oleada 4 Salida Bosque"
@onready var punto_spawn_5 = $"PuntosSpawn/Oleada 5 Bosque Abierto"

# Nodos opcionales
@onready var emboscadas: Node = get_node_or_null("Emboscadas")
@onready var zona_salida: Area2D = get_node_or_null("ZonaSalida")
@onready var label_vamos: Label = get_node_or_null("CanvasLayer/LabelVamos")
@onready var fundido: ColorRect = get_node_or_null("CanvasLayer/Fundido")

var oleada_actual: int = 1
var enemigos_vivos: int = 0
var total_oleadas: int = 1
var cambiando_escena: bool = false
## Combates que mantienen la cámara bloqueada (oleada por tiempo y/o ZonaCombate).
var combates_activos: int = 0
var oleada_bloquea_camara: bool = false

func _ready() -> void:
	timer.timeout.connect(iniciar_oleada)
	timer.start()
	print("Prepárate... la oleada ", oleada_actual, " está por comenzar.")
	
	# Emboscadas: cada hijo de "Emboscadas" avisa cuando un jugador lo cruza
	if emboscadas:
		for e in emboscadas.get_children():
			if e.has_signal("activada"):
				e.activada.connect(_on_emboscada_activada)
	
	# Zonas de combate (zona_combate.tscn) en cualquier parte del gestor
	for zona in find_children("*", "Area2D", true, false):
		if zona.has_signal("zona_activada"):
			zona.zona_activada.connect(_on_zona_combate_activada)

	if label_vamos == null:
		label_vamos = _crear_label_vamos()

	# La salida empieza apagada y oculta el mensaje
	if zona_salida:
		zona_salida.set_deferred("monitoring", false)
		zona_salida.body_entered.connect(_on_salida_body_entered)
		zona_salida.body_exited.connect(_on_salida_body_exited)
	if label_vamos:
		label_vamos.visible = false
	if fundido:
		fundido.modulate.a = 0.0

func obtener_lista_oleada_actual() -> Array[PackedScene]:
	match oleada_actual:
		1: return oleada_1_enemigos
		2: return oleada_2_enemigos
		3: return oleada_3_enemigos
		4: return oleada_4_enemigos
		5: return oleada_5_enemigos
		_: return []

func obtener_punto_spawn_actual() -> Marker2D:
	match oleada_actual:
		1: return punto_spawn_1
		2: return punto_spawn_2
		3: return punto_spawn_3
		4: return punto_spawn_4
		5: return punto_spawn_5
		_: return punto_spawn_1

func calcular_posicion_spawn(centro: Vector2, indice: int, total: int) -> Vector2:
	var columnas = max(1, min(columnas_spawn, total))
	var filas = int(ceil(float(total) / columnas))
	
	var col = indice % columnas
	var fila = indice / columnas
	
	var offset = Vector2(
		(col - (columnas - 1) / 2.0) * separacion_spawn,
		(fila - (filas - 1) / 2.0) * separacion_spawn
	)
	offset += Vector2(
		randf_range(-variacion_spawn, variacion_spawn),
		randf_range(-variacion_spawn, variacion_spawn)
	)
	return centro + offset

# Spawnea un grupo de escenas en cuadrícula. "al_morir" se llama por cada enemigo muerto.
func spawnear_grupo(escenas: Array, centro: Vector2, al_morir: Callable) -> void:
	var total = escenas.size()
	for i in range(total):
		var posicion = calcular_posicion_spawn(centro, i, total)
		spawnear_enemigo(escenas[i], posicion, al_morir)
		await get_tree().create_timer(tiempo_entre_spawns).timeout

func spawnear_enemigo(escena: PackedScene, posicion: Vector2, al_morir: Callable) -> void:
	var enemigo_instancia = escena.instantiate()
	add_child(enemigo_instancia)
	enemigo_instancia.global_position = posicion
	enemigo_instancia.ha_muerto.connect(al_morir)

# ---------------- OLEADAS ----------------

func iniciar_oleada() -> void:
	timer.stop()
	print("¡Inicia la oleada ", oleada_actual, "!")
	
	var escenas_validas: Array[PackedScene] = []
	for escena in obtener_lista_oleada_actual():
		if escena != null:
			escenas_validas.append(escena)
	
	if escenas_validas.is_empty():
		print("Error: No hay enemigos configurados para la oleada ", oleada_actual)
		_avanzar_oleada()
		return
	
	enemigos_vivos = escenas_validas.size()
	oleada_bloquea_camara = bloquear_camara_en_oleadas
	if oleada_bloquea_camara:
		_iniciar_combate(NAN)
	spawnear_grupo(escenas_validas, obtener_punto_spawn_actual().global_position, _on_enemigo_muerto)

func _on_enemigo_muerto() -> void:
	enemigos_vivos -= 1
	if enemigos_vivos <= 0:
		if oleada_bloquea_camara:
			oleada_bloquea_camara = false
			_terminar_combate()
		_avanzar_oleada()

func _avanzar_oleada() -> void:
	oleada_actual += 1
	
	if oleada_actual > total_oleadas:
		print("¡Has sobrevivido a todas las oleadas! ¡Nivel completado!")
		zona_despejada()
	else:
		print("Oleada despejada. Siguiente oleada en 5 segundos...")
		timer.start()

# ---------------- EMBOSCADAS ----------------

func _on_emboscada_activada(escenas: Array, posicion: Vector2) -> void:
	var validas: Array = escenas.filter(func(e): return e != null)
	if validas.is_empty():
		return
	print("¡Emboscada!")
	# Estos enemigos no cuentan para avanzar de oleada
	spawnear_grupo(validas, posicion, func(): pass)

# ---------------- ZONAS DE COMBATE (bloqueo de cámara) ----------------

func _on_zona_combate_activada(zona: Area2D) -> void:
	var validas: Array = zona.enemigos.filter(func(e): return e != null)
	if validas.is_empty():
		return
	print("¡Arena bloqueada: ", zona.name, "!")
	_iniciar_combate(zona.centro_x())

	var restantes := {"n": validas.size()}
	var al_morir := func():
		restantes["n"] -= 1
		if restantes["n"] <= 0:
			_terminar_combate()

	for i in validas.size():
		spawnear_enemigo(validas[i], _posicion_spawn_zona(zona, i), al_morir)
		await get_tree().create_timer(tiempo_entre_spawns).timeout

func _posicion_spawn_zona(zona: Area2D, indice: int) -> Vector2:
	if not zona.puntos_spawn.is_empty():
		var punto: Marker2D = zona.puntos_spawn[indice % zona.puntos_spawn.size()]
		if punto:
			return calcular_posicion_spawn(punto.global_position, 0, 1)
	# Sin puntos: justo fuera de pantalla, alternando lados.
	var mitad := 160.0
	var camara := get_viewport().get_camera_2d()
	if camara:
		mitad = get_viewport().get_visible_rect().size.x * 0.5 / camara.zoom.x
	var lado := 1.0 if indice % 2 == 0 else -1.0
	var centro := Vector2(zona.centro_x() + lado * (mitad + 24.0), zona.global_position.y)
	return calcular_posicion_spawn(centro, 0, 1)

func _iniciar_combate(centro_x: float) -> void:
	combates_activos += 1
	combate_iniciado.emit(centro_x)

func _terminar_combate() -> void:
	combates_activos = maxi(combates_activos - 1, 0)
	if combates_activos == 0:
		combate_terminado.emit()
		mostrar_vamos()

# ---------------- FINAL DE ZONA ----------------

func zona_despejada() -> void:
	if zona_salida:
		zona_salida.set_deferred("monitoring", true)
	mostrar_vamos()

func mostrar_vamos() -> void:
	if label_vamos == null:
		return
	label_vamos.text = "¡VAMOS! >>"
	label_vamos.visible = true
	label_vamos.modulate.a = 1.0
	
	if _tween_vamos and _tween_vamos.is_valid():
		_tween_vamos.kill()
	var tween = create_tween()
	_tween_vamos = tween
	var parpadeos = int(duracion_vamos / 0.8)
	for i in range(parpadeos):
		tween.tween_property(label_vamos, "modulate:a", 0.2, 0.4)
		tween.tween_property(label_vamos, "modulate:a", 1.0, 0.4)
	tween.tween_callback(func(): label_vamos.visible = false)

var _tween_vamos: Tween

# Si la escena no trae CanvasLayer/LabelVamos, se crea uno a la derecha de la pantalla.
func _crear_label_vamos() -> Label:
	var capa := get_node_or_null("CanvasLayer") as CanvasLayer
	if capa == null:
		capa = CanvasLayer.new()
		capa.name = "CanvasLayer"
		add_child(capa)
	var label := Label.new()
	label.name = "LabelVamos"
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_left = -140
	label.offset_right = -16
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	capa.add_child(label)
	return label

var jugadores_en_zona: Array[Node2D] = []

func _on_salida_body_entered(body: Node2D) -> void:
	print("Entró: ", body.name, " | grupos: ", body.get_groups())
	if cambiando_escena or not body.is_in_group("Jugador"):
		return
		
	if not body in jugadores_en_zona:
		jugadores_en_zona.append(body)
		
	_verificar_transicion()

func _on_salida_body_exited(body: Node2D) -> void:
	if body.is_in_group("Jugador") and body in jugadores_en_zona:
		jugadores_en_zona.erase(body)

func _verificar_transicion() -> void:
	if cambiando_escena:
		return

	var nivel := get_parent()
	var dentro := zona_salida.get_overlapping_bodies()
	var hay_jugador_vivo := false

	for j in get_tree().get_nodes_in_group("Jugador"):
		if not nivel.is_ancestor_of(j):
			continue
		if not is_instance_valid(j) or j.is_queued_for_deletion():
			continue
		if not j.is_inside_tree() or not j is PhysicsBody2D:
			continue
		if "es_jugador" in j and not j.es_jugador:
			continue
		if "vida" in j and j.vida <= 0:
			continue

		hay_jugador_vivo = true
		if not j in dentro:
			return

	if hay_jugador_vivo:
		ir_al_jefe()

func ir_al_jefe() -> void:
	if escena_jefe == "":
		push_error("ERROR: Falta asignar la escena del jefe.")
		return
		
	cambiando_escena = true
	
	if fundido:
		var tween = create_tween()
		tween.tween_property(fundido, "modulate:a", 1.0, 0.8)
		await tween.finished
	
	# Carga asíncrona conservando vida, daño y energía de los jugadores.
	if Progreso.cambiar_nivel(escena_jefe) != OK:
		cambiando_escena = false
		push_error("No se pudo abrir la escena del jefe: %s" % escena_jefe)
