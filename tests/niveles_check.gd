extends SceneTree

# Niveles independientes (sin Mundo): herencia de plantillas, HUD, cámara, paso
# Tutorial -> Nivel 1 -> arena del jefe -> Nivel 2 con carga asíncrona, estadísticas
# conservadas, guardado/carga por nivel, ejecución directa (F6) y mapa selector.

const TUTORIAL := "res://niveles/tutorial/tutorial.tscn"
const NIVEL_1 := "res://niveles/nivel 1/nivel_oleda_1.tscn"
const ARENA_1 := "res://niveles/nivel 1/JefeZona/jefe_nivel_1.tscn"
const ARENA_TALUS := "res://niveles/nivel 2/arena_talus_piedra.tscn"
const NIVEL_2 := "res://niveles/nivel 2/nivel_oleada_2.tscn"
const ARENA_LAVA := "res://niveles/nivel 2/arena_talus_lava.tscn"
const PLANTILLA_OLEADAS := "res://niveles/plantilla_niveles/nivel_oleada_base/nivel_oleda.tscn"
const PLANTILLA_JEFE := "res://niveles/plantilla_niveles/nivel_jefe_base/nivel_jefe_base.tscn"


func _initialize() -> void:
	# Solo en una carpeta de datos aislada (contiene /test-appdata): protege partidas y ajustes reales.
	# En Linux/Flatpak se activa con un override.cfg temporal (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _esperar_nivel(nombre: String) -> void:
	var limite := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limite:
		await process_frame
		if current_scene and current_scene.name == nombre and current_scene.can_process():
			break
	for i in 6:
		await process_frame
	assert(current_scene.name == nombre and current_scene.can_process(), "No se abrió " + nombre)


func _esperar_fase(talus: Node, fase: int) -> void:
	var limite := Time.get_ticks_msec() + 8000
	while talus.fase_actual != fase and Time.get_ticks_msec() < limite:
		await physics_frame
	assert(talus.fase_actual == fase, "Talus no llegó a la fase %d." % fase)

func _esperar_salida(salida: Area2D) -> void:
	var limite := Time.get_ticks_msec() + 8000
	while not salida.monitoring and Time.get_ticks_msec() < limite:
		await physics_frame
	assert(salida.monitoring, "La salida no se abrió al vencer a Talus.")

func _jugador(prefijo: String) -> Node2D:
	for jugador in get_nodes_in_group("Jugador"):
		if current_scene.is_ancestor_of(jugador) and jugador.prefijo_input == prefijo and not jugador.is_queued_for_deletion():
			return jugador
	return null


func _hud_enlazado(jugador: Node) -> bool:
	var huds := current_scene.find_children("Interfaz Global", "", true, false)
	if huds.size() != 1:
		return false
	for hud in huds[0].huds:
		if hud.visible and hud.jugador_vinculado == jugador:
			return true
	return false


func _escena_base(ruta: String) -> String:
	var estado := (load(ruta) as PackedScene).get_state()
	var base := estado.get_node_instance(0)
	return base.resource_path if base else ""


func _comprobar() -> void:
	# --- Estructura editable ---
	assert(not FileAccess.file_exists("res://niveles/mundo.tscn"), "Mundo ya no forma parte del proyecto.")
	assert(_escena_base(NIVEL_1) == PLANTILLA_OLEADAS)
	assert(_escena_base(NIVEL_2) == PLANTILLA_OLEADAS)
	assert(_escena_base(ARENA_1) == PLANTILLA_JEFE)
	var primero: Node = load(NIVEL_1).instantiate()
	var segundo: Node = load(NIVEL_2).instantiate()
	var arena: Node = load(ARENA_1).instantiate()
	var entrada_2: Node = load(ARENA_TALUS).instantiate()
	var final_2: Node = load(ARENA_LAVA).instantiate()
	for nivel in [primero, segundo, arena, entrada_2, final_2]:
		assert(nivel.has_node("PuntosSpawn") and nivel.has_node("Camara Nivel") and nivel.has_node("Interfaz Global"))
	for nivel in [primero, segundo]:
		assert(nivel.has_node("GestorOleadas/ZonaSalida") and nivel.has_node("GestorOleadas/TimerOleada"))
	assert(segundo.get_script().resource_path == "res://niveles/nivel 2/nivel_oleada_2.gd" and segundo.numero_nivel == 2)
	var suelo_1: TileMapLayer = primero.get_node("Fondo/Suelo Pasto")
	var suelo_2: TileMapLayer = segundo.get_node("Fondo/Suelo Roca")
	assert(suelo_1.tile_set.tile_size == suelo_2.tile_set.tile_size)
	assert(not suelo_2.get_used_cells().is_empty())
	assert(arena.get_node("GestorJefe").jefe == arena.get_node("GestorJefe/Jefe Arbusto"))
	assert(arena.get_node("GestorJefe").siguiente_nivel == ARENA_TALUS)
	assert(entrada_2.numero_nivel == 2 and entrada_2.siguiente_tramo.resource_path == NIVEL_2)
	assert(entrada_2.has_node("GestorJefe/Jefe Talus") and not entrada_2.has_node("GestorOleadas"))
	assert(not entrada_2.get_node("GestorJefe/Jefe Talus").empieza_en_lava)
	assert(final_2.get_node("GestorJefe/Jefe Talus").empieza_en_lava)
	var suelo_entrada: TileMapLayer = entrada_2.get_node("Fondo/Suelo Roca")
	assert(suelo_entrada.get_used_rect() == Rect2i(0, 1, 32, 11))
	assert(suelo_entrada.tile_set == suelo_2.tile_set)
	assert(segundo.siguiente_tramo.resource_path == ARENA_LAVA and final_2.numero_nivel == 2)
	var suelo_final: TileMapLayer = final_2.get_node("Fondo/Suelo Roca")
	assert(suelo_final.get_used_rect() == suelo_entrada.get_used_rect())
	for nivel in [primero, segundo, arena, entrada_2, final_2]:
		nivel.free()

	var progreso = root.get_node("Progreso")
	var partidas = root.get_node("Partidas")
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 1}
	progreso.reiniciar()
	partidas.estado_pendiente = {}
	if partidas.existe(1):
		assert(partidas.eliminar(1) == OK)

	# --- Tutorial -> Nivel 1, conservando la vida ---
	var arranque := Node.new()
	root.add_child(arranque)
	current_scene = arranque
	assert(progreso.cambiar_nivel(TUTORIAL) == OK)
	await _esperar_nivel("Tutorial")
	var mago := _jugador("p1")
	assert(mago != null and _hud_enlazado(mago))
	assert(current_scene.get_node("Camara Tutorial").is_current())
	mago.recibir_dano(2)
	var vida_tutorial: int = mago.vida
	current_scene._habilitar_salida()
	current_scene._avanzar()
	await _esperar_nivel("NivelOleda1")
	mago = _jugador("p1")
	assert(mago.vida == vida_tutorial, "Cambiar de nivel debe conservar la vida.")
	assert(_hud_enlazado(mago))
	assert(current_scene.camara.is_current() and current_scene.jugador_seguido == mago)
	assert(get_nodes_in_group("Jugador").size() == 1, "Sin Mundo no deben quedar jugadores de otros niveles.")

	# --- Guardar en el Nivel 1 y volver a cargar ---
	assert(partidas.crear(1, "Paso Nivel 2") == OK)
	assert(partidas.abrir(1) == OK)
	partidas.estado_pendiente = {}
	mago.vida = 3
	mago.global_position = Vector2(4780, 100)
	assert(partidas.guardar_actual() == OK)
	var guardado: Dictionary = partidas.leer(1)
	assert(guardado.escena == NIVEL_1 and guardado.nivel == 1 and guardado.avance >= 99)
	assert(guardado.jugadores.size() == 1 and guardado.jugadores[0].prefijo == "p1")
	progreso.reiniciar()
	assert(partidas.abrir(1) == OK)
	assert(progreso.cambiar_nivel(guardado.escena) == OK)
	await _esperar_nivel("NivelOleda1")
	mago = _jugador("p1")
	assert(mago.vida == 3 and mago.global_position.is_equal_approx(Vector2(4780, 100)))
	assert(partidas.estado_pendiente.is_empty(), "La partida se aplica una sola vez.")

	# --- Nivel 1 -> arena del jefe -> Nivel 2 ---
	current_scene.get_node("GestorOleadas").ir_al_jefe()
	await _esperar_nivel("JefeNivel1")
	mago = _jugador("p1")
	assert(mago.vida == 3 and _hud_enlazado(mago))
	var jefe = current_scene.get_node("GestorJefe/Jefe Arbusto")
	var aviso: Label = current_scene.get_node("GestorJefe/Interfaz Salida/Aviso Salida")
	assert(not aviso.visible)
	jefe.recibir_dano(1000)
	var limite := Time.get_ticks_msec() + 5000
	while is_instance_valid(jefe) and Time.get_ticks_msec() < limite:
		await physics_frame
	assert(not is_instance_valid(jefe) and aviso.visible)
	assert(1 in progreso.niveles_completados)
	mago.global_position = current_scene.get_node("GestorJefe/ZonaSalida").global_position
	await _esperar_nivel("Arena Talus Piedra")
	mago = _jugador("p1")
	assert(mago.vida == 3 and _hud_enlazado(mago))
	assert(current_scene.camara.limit_left == 0 and current_scene.camara.limit_right == 512)
	var talus = current_scene.get_node("GestorJefe/Jefe Talus")
	var salida_talus: Area2D = current_scene.get_node("GestorJefe/ZonaSalida")
	await _esperar_fase(talus, talus.Fase.ENTERRADO)
	assert(not salida_talus.monitoring, "No se puede avanzar sin vencer a Talus.")
	talus.recibir_dano(1)
	await _esperar_fase(talus, talus.Fase.PIEDRA)
	talus.recibir_dano_talus(1000.0, true)
	assert(talus.vida == talus.vida_al_transformarse())
	await _esperar_salida(salida_talus)
	assert(not 2 in progreso.niveles_completados, "La fase de piedra no completa el Nivel 2.")
	mago.vida = 3
	var pantallas_de_carga: Array[Node] = []
	var registrar_carga := func(nodo: Node) -> void:
		if nodo.scene_file_path == "res://ui/carga.tscn":
			pantallas_de_carga.append(nodo)
	node_added.connect(registrar_carga)
	mago.global_position = salida_talus.global_position
	await _esperar_nivel("NivelOleada2")
	assert(pantallas_de_carga.is_empty(), "El paso a las oleadas debe usar solo el fundido.")
	mago = _jugador("p1")
	assert(mago.vida == 3, "El Nivel 2 debe recibir la vida de la arena.")
	assert(mago.global_position.is_equal_approx(current_scene.get_node("PuntosSpawn").get_child(0).global_position))
	assert(_hud_enlazado(mago) and current_scene.camara.is_current())
	assert(partidas.guardar_actual() == OK)
	assert(partidas.leer(1).escena == NIVEL_2 and partidas.leer(1).nivel == 2 and partidas.leer(1).avance == 0)
	assert(partidas.eliminar(1) == OK)

	# --- Última oleada -> salida física -> arena de lava ---
	var gestor = current_scene.get_node("GestorOleadas")
	var salida: Area2D = gestor.zona_salida
	assert(not salida.monitoring)
	gestor.oleada_actual = gestor.total_oleadas
	var zona_final: Node2D = gestor.zonas_oleada[gestor.oleada_actual]
	mago.global_position = zona_final.global_position
	limite = Time.get_ticks_msec() + 5000
	while not salida.monitoring and Time.get_ticks_msec() < limite:
		await physics_frame
		for enemigo in gestor.get_children():
			if "vida" in enemigo and enemigo.vida > 0:
				enemigo.recibir_dano(enemigo.vida)
	assert(salida.monitoring and gestor.oleada_actual > gestor.total_oleadas)
	mago.vida = 3
	mago.energia_actual = 40
	mago.global_position = salida.global_position
	await _esperar_nivel("Arena Talus Lava")
	node_added.disconnect(registrar_carga)
	assert(pantallas_de_carga.is_empty(), "El paso a la arena de lava debe usar solo el fundido.")
	mago = _jugador("p1")
	assert(mago.vida == 3 and is_equal_approx(mago.energia_actual, 40.0))
	assert(_hud_enlazado(mago) and current_scene.camara.limit_right == 512)
	var fundidos = root.get_node("Fundidos")
	if fundidos.ocupado:
		await fundidos.terminado

	# --- Talus de lava -> Nivel 2 completado -> mapa ---
	talus = current_scene.get_node("GestorJefe/Jefe Talus")
	salida_talus = current_scene.get_node("GestorJefe/ZonaSalida")
	assert(talus.vida == talus.vida_al_transformarse())
	assert(not salida_talus.monitoring)
	assert(talus.fase_actual == talus.Fase.SUMERGIDO_LAVA and not talus.imagen_personaje.visible)
	mago.global_position = talus.global_position + Vector2(-110, 0)
	await _esperar_fase(talus, talus.Fase.LAVA)
	talus.recibir_dano_talus(1000.0, true)
	await _esperar_salida(salida_talus)
	assert(2 in progreso.niveles_completados)
	mago.global_position = salida_talus.global_position
	await _esperar_nivel("MapaMundo")

	# --- Ejecutar el Nivel 1 directamente (F6) ---
	progreso.reiniciar()
	assert(change_scene_to_file(NIVEL_1) == OK)
	await _esperar_nivel("NivelOleda1")
	mago = _jugador("p1")
	assert(mago != null and mago.vida == mago.vida_maxima and _hud_enlazado(mago))

	# --- Mapa selector -> Nivel 2 ---
	assert(change_scene_to_file("res://ui/Mapa/mapa_mundo.tscn") == OK)
	await process_frame
	await process_frame
	current_scene.indice_actual = 2
	current_scene.entrar_al_nivel()
	await _esperar_nivel("Arena Talus Piedra")
	assert(_jugador("p1") != null)
	print("PASS: Tutorial, Nivel 1 y los tres tramos del Nivel 2 con las dos fases de Talus, con estado conservado y fundidos sin pantalla de carga entre tramos.")
	quit()
