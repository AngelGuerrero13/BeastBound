extends Node2D

## Bloqueo de cámara (lo conecta nivel_base.gd con Camara Nivel).
## La cámara se desliza hasta centro_x y se queda fija ahí.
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
## Distancia horizontal entre columnas del grupo.
@export var separacion_spawn: float = 80.0
## Distancia vertical entre filas cuando un grupo tiene más enemigos que columnas.
@export var separacion_filas: float = 28.0
@export var columnas_spawn: int = 3
@export var variacion_spawn: float = 15.0
@export var tiempo_entre_spawns: float = 0.4

@export_group("Aparición en pantalla")
## Los enemigos aparecen dentro de la pantalla del combate, a esta distancia de sus bordes.
@export var margen_pantalla: float = 24.0
## Sus pies quedan dentro del suelo (entre las paredes de "Limites Nivel"), a esta distancia de los bordes.
@export var margen_suelo: float = 6.0

@export_group("Final de Zona")
@export_file("*.tscn") var escena_jefe: String = ""
@export var duracion_vamos: float = 5.0

@export_group("Cámara")
## Las oleadas bloquean la cámara mientras quedan enemigos. Con una
## "Zona Oleada N" (en "Zonas Oleada") la oleada empieza cuando un jugador la
## toca y la cámara se centra en su CentroCamara; sin zona, empieza por tiempo
## y la cámara se centra en el punto de spawn de la oleada.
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
@onready var cartel_vamos: Control = get_node_or_null("Interfaz Vamos/Cartel Vamos")
@onready var fundido: ColorRect = get_node_or_null("CanvasLayer/Fundido")

var oleada_actual: int = 1
var enemigos_vivos: int = 0
var total_oleadas: int = 2
var cambiando_escena: bool = false
## Combates que mantienen la cámara bloqueada (oleada por tiempo y/o ZonaCombate).
var combates_activos: int = 0
var oleada_bloquea_camara: bool = false
var oleada_en_curso: bool = false
## X donde está bloqueada la cámara mientras hay combate (NAN si no hay).
var _centro_combate: float = NAN
## Zona Oleada N de cada oleada (número -> ZonaCombate).
var zonas_oleada: Dictionary = {}

func _ready() -> void:
	timer.timeout.connect(iniciar_oleada)
	total_oleadas = _contar_oleadas()

	# Emboscadas: las de Oleada 0 avisan cuando un jugador las cruza; las demás
	# acorralan al jugador durante su oleada.
	if emboscadas:
		for e in emboscadas.get_children():
			if e.has_signal("activada"):
				e.activada.connect(_on_emboscada_activada)
	
	# Zonas de combate (zona_combate.tscn) en cualquier parte del gestor
	for zona in find_children("*", "Area2D", true, false):
		if zona.has_signal("zona_activada"):
			zona.zona_activada.connect(_on_zona_combate_activada)
			if zona.oleada > 0:
				zonas_oleada[zona.oleada] = zona

	_preparar_oleada()

	if cartel_vamos == null:
		push_warning("GestorOleadas: falta 'Interfaz Vamos/Cartel Vamos'; no se mostrará el aviso de avanzar.")

	# La salida empieza apagada (el cartel se oculta solo en su _ready)
	if zona_salida:
		zona_salida.set_deferred("monitoring", false)
		zona_salida.body_entered.connect(_on_salida_body_entered)
		zona_salida.body_exited.connect(_on_salida_body_exited)
	if fundido:
		fundido.modulate.a = 0.0

## La última oleada con enemigos asignados marca el final del nivel.
func _contar_oleadas() -> int:
	var ultima := 1
	for n in range(1, 6):
		if obtener_lista_oleada(n).any(func(e): return e != null):
			ultima = n
	return ultima

func obtener_lista_oleada_actual() -> Array[PackedScene]:
	return obtener_lista_oleada(oleada_actual)

func obtener_lista_oleada(numero: int) -> Array[PackedScene]:
	match numero:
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
		(fila - (filas - 1) / 2.0) * separacion_filas
	)
	offset += Vector2(
		randf_range(-variacion_spawn, variacion_spawn),
		randf_range(-variacion_spawn, variacion_spawn)
	)
	return centro + offset

# Spawnea un grupo de escenas en cuadrícula. "al_morir" se llama por cada enemigo muerto.
func spawnear_grupo(escenas: Array, centro: Vector2, al_morir: Callable) -> void:
	var total = escenas.size()
	# Desplaza el grupo entero para que quepa en la pantalla del combate.
	var columnas: int = max(1, min(columnas_spawn, total))
	var media_anchura := (columnas - 1) / 2.0 * separacion_spawn + variacion_spawn
	var rango := _rango_x_pantalla()
	if rango.y - rango.x >= media_anchura * 2.0:
		centro.x = clampf(centro.x, rango.x + media_anchura, rango.y - media_anchura)
	elif is_finite(rango.x):
		centro.x = (rango.x + rango.y) * 0.5
	for i in range(total):
		var posicion = calcular_posicion_spawn(centro, i, total)
		spawnear_enemigo(escenas[i], posicion, al_morir)
		await get_tree().create_timer(tiempo_entre_spawns).timeout

func spawnear_enemigo(escena: PackedScene, posicion: Vector2, al_morir: Callable) -> void:
	var enemigo_instancia = escena.instantiate()
	# Antes de add_child: en su _ready guardan el centro de su patrulla.
	enemigo_instancia.position = to_local(posicion)
	add_child(enemigo_instancia)
	_meter_en_pantalla(enemigo_instancia)
	enemigo_instancia.ha_muerto.connect(al_morir)

## Corrige la posición de un enemigo recién creado: dentro de la pantalla del
## combate y con los pies (su "Colision Sombra") dentro del suelo.
func _meter_en_pantalla(enemigo: Node2D) -> void:
	var rango_x := _rango_x_pantalla()
	enemigo.global_position.x = clampf(enemigo.global_position.x, rango_x.x, rango_x.y)
	var rango_y := _rango_pies()
	var sombra := enemigo.get_node_or_null("Colision Sombra") as Node2D
	var pies := sombra.global_position.y if sombra else enemigo.global_position.y
	enemigo.global_position.y += clampf(pies, rango_y.x, rango_y.y) - pies

## Zona X visible: la del combate en curso (adonde va la cámara) o, sin combate, la actual.
func _rango_x_pantalla() -> Vector2:
	var camara := get_viewport().get_camera_2d()
	if camara == null:
		return Vector2(-INF, INF)
	var ancho := get_viewport().get_visible_rect().size.x / camara.zoom.x
	var centro := _centro_combate if combates_activos > 0 and not is_nan(_centro_combate) \
		else camara.get_screen_center_position().x
	var izquierda := clampf(centro - ancho * 0.5, camara.limit_left, maxf(camara.limit_left, camara.limit_right - ancho))
	return Vector2(izquierda + margen_pantalla, izquierda + ancho - margen_pantalla)

## Altura (Y) entre la que pueden quedar los pies: el borde interior de las
## paredes superior e inferior de "Limites Nivel".
func _rango_pies() -> Vector2:
	var nivel := get_parent()
	var arriba := _borde_pared(nivel.get_node_or_null("Limites Nivel/Pared Superior/Colision Superior"), 1.0)
	var abajo := _borde_pared(nivel.get_node_or_null("Limites Nivel/Pared Inferior/Colision Inferior"), -1.0)
	if is_nan(arriba) or is_nan(abajo) or arriba >= abajo:
		return Vector2(-INF, INF)
	return Vector2(arriba + margen_suelo, abajo - margen_suelo)

func _borde_pared(forma: Node, lado: float) -> float:
	if not forma is CollisionShape2D or not forma.shape is RectangleShape2D:
		return NAN
	return forma.global_position.y + forma.shape.size.y * 0.5 * absf(forma.global_scale.y) * lado

# ---------------- OLEADAS ----------------

## Deja lista la oleada actual: espera a que un jugador toque su zona o,
## si no tiene zona, arranca el temporizador.
func _preparar_oleada() -> void:
	var zona: Area2D = zonas_oleada.get(oleada_actual)
	if zona == null:
		print("Prepárate... la oleada ", oleada_actual, " está por comenzar.")
		timer.start()
		return
	print("La oleada ", oleada_actual, " empieza al llegar a ", zona.name, ".")
	# El jugador pudo cruzarla antes de que fuera su turno.
	zona.usada = false
	if zona.tiene_jugador_dentro():
		zona.usada = true
		iniciar_oleada(zona)

func iniciar_oleada(zona: Area2D = null) -> void:
	timer.stop()
	if oleada_en_curso:
		return
	print("¡Inicia la oleada ", oleada_actual, "!")

	var escenas_validas: Array[PackedScene] = []
	for escena in obtener_lista_oleada_actual():
		if escena != null:
			escenas_validas.append(escena)
	
	if escenas_validas.is_empty():
		print("Error: No hay enemigos configurados para la oleada ", oleada_actual)
		_avanzar_oleada()
		return
	
	oleada_en_curso = true
	enemigos_vivos = escenas_validas.size()
	var punto_spawn := obtener_punto_spawn_actual().global_position
	oleada_bloquea_camara = bloquear_camara_en_oleadas
	# Emboscadas de esta oleada: se cuentan ya, para que no termine antes de que lleguen.
	var acorralan := _emboscadas_de_oleada(oleada_actual)
	for e in acorralan:
		enemigos_vivos += e.enemigos_validos().size()
	if oleada_bloquea_camara:
		_iniciar_combate(zona.centro_x() if zona else punto_spawn.x)
	spawnear_grupo(escenas_validas, punto_spawn, _on_enemigo_muerto)
	for e in acorralan:
		_lanzar_emboscada_de_oleada(e)

func _emboscadas_de_oleada(numero: int) -> Array:
	if emboscadas == null:
		return []
	return emboscadas.get_children().filter(func(e):
		return "oleada" in e and e.oleada == numero and not e.usada \
			and e.punto_spawn != null and not e.enemigos_validos().is_empty())

func _lanzar_emboscada_de_oleada(e: Node) -> void:
	e.usada = true
	await get_tree().create_timer(e.retraso).timeout
	print("¡Emboscada! ", e.name, " acorrala al jugador.")
	spawnear_grupo(e.enemigos_validos(), e.punto_spawn.global_position, _on_enemigo_muerto)

func _on_enemigo_muerto() -> void:
	enemigos_vivos -= 1
	if enemigos_vivos <= 0 and oleada_en_curso:
		oleada_en_curso = false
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
		print("Oleada despejada.")
		_preparar_oleada()

# ---------------- EMBOSCADAS ----------------

## Emboscada por contacto: funciona como un combate. La cámara se bloquea donde
## está (o se queda en el combate en curso), los enemigos aparecen en pantalla
## por el lado de su PuntoSpawn y, al despejarla, se suelta y sale "¡Vamos!".
## No cuentan para avanzar de oleada.
func _on_emboscada_activada(escenas: Array, posicion: Vector2) -> void:
	var validas: Array = escenas.filter(func(e): return e != null)
	if validas.is_empty():
		return
	print("¡Emboscada!")
	_iniciar_combate(NAN)
	var restantes := {"n": validas.size()}
	var al_morir := func():
		restantes["n"] -= 1
		if restantes["n"] <= 0:
			_terminar_combate()
	spawnear_grupo(validas, posicion, al_morir)

# ---------------- ZONAS DE COMBATE (bloqueo de cámara) ----------------

func _on_zona_combate_activada(zona: Area2D) -> void:
	if zona.oleada > total_oleadas:
		return # zona heredada sin oleada: el nivel ya terminó en una anterior
	if zona.oleada > 0:
		if zona.oleada == oleada_actual:
			iniciar_oleada(zona)
		else:
			zona.usada = false # aún no es su turno; se revisa en _preparar_oleada
		return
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

## centro_x = NAN: se bloquea donde está la cámara. Si ya hay un combate, el
## nuevo se suma a él sin mover la cámara.
func _iniciar_combate(centro_x: float) -> void:
	if combates_activos > 0 and not is_nan(_centro_combate):
		centro_x = _centro_combate
	elif is_nan(centro_x):
		var camara := get_viewport().get_camera_2d()
		centro_x = camara.get_screen_center_position().x if camara else 0.0
	_centro_combate = centro_x
	combates_activos += 1
	combate_iniciado.emit(centro_x)

func _terminar_combate() -> void:
	combates_activos = maxi(combates_activos - 1, 0)
	if combates_activos == 0:
		_centro_combate = NAN
		combate_terminado.emit()
		mostrar_vamos()

# ---------------- FINAL DE ZONA ----------------

func zona_despejada() -> void:
	if zona_salida:
		zona_salida.set_deferred("monitoring", true)
	mostrar_vamos()

## Muestra el cartel de avanzar (Interfaz Vamos/Cartel Vamos).
func mostrar_vamos() -> void:
	if cartel_vamos and cartel_vamos.has_method("mostrar"):
		cartel_vamos.mostrar(duracion_vamos)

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
	var nivel = get_parent()
	if nivel.get("siguiente_tramo") is PackedScene:
		nivel.avanzar_al_siguiente()
		return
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
