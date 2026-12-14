extends SceneTree

const SELECCION := "res://ui/seleccion_personaje/seleccion_personaje.tscn"
const CARGA := "res://ui/carga.tscn"
const MAPA := "res://ui/Mapa/mapa_mundo.tscn"

func _initialize() -> void:
	call_deferred("_comprobar")


func _pulsar(accion: StringName) -> void:
	var eventos := InputMap.action_get_events(accion)
	assert(not eventos.is_empty(), "Falta configurar " + accion)
	var pulsacion = eventos[0].duplicate()
	pulsacion.pressed = true
	root.push_input(pulsacion)
	var suelta = eventos[0].duplicate()
	suelta.pressed = false
	root.push_input(suelta)


func _comprobar_reservas(seleccion: Control) -> void:
	var p1 = seleccion.paneles[0]
	var p2 = seleccion.paneles[1]
	var p3 = seleccion.paneles[2]
	var p4 = seleccion.paneles[3]
	_pulsar(&"p1_unirse")
	_pulsar(&"p2_unirse")
	_pulsar(&"p1_abajo")
	_pulsar(&"p2_abajo")
	assert(p1.indice_personaje_actual == 1 and p2.indice_personaje_actual == 1)

	_pulsar(&"p2_unirse")
	assert(p2.estado_actual == p2.Estado.LISTO and p2.imagen_pj.texture == p2.portadas[1])
	assert(p1.indice_personaje_actual == 2 and p1.imagen_pj.texture == p1.portadas[2])
	assert(p1.personajes_disponibles == [0, 2, 3])
	_pulsar(&"p1_arriba")
	assert(p1.indice_personaje_actual == 0, "Subir desde la nutria debe saltar al sapo reservado.")
	await create_timer(0.08).timeout
	assert(p1.imagen_pj.texture != p1.portadas[1] and p1.portada_siguiente.texture != p1.portadas[1])
	_pulsar(&"p1_abajo")
	assert(p1.indice_personaje_actual == 2, "Bajar desde el mapache también debe saltar al sapo.")
	_pulsar(&"p1_arriba")
	_pulsar(&"p3_unirse")
	assert(p3.personajes_disponibles == [0, 2, 3] and p3.indice_personaje_actual == 0)
	_pulsar(&"p1_unirse")
	assert(p3.indice_personaje_actual == 2)
	_pulsar(&"p4_unirse")
	assert(p4.personajes_disponibles == [2, 3] and p4.indice_personaje_actual == 2)

	_pulsar(&"p3_unirse")
	assert(p4.personajes_disponibles == [3] and p4.indice_personaje_actual == 3)
	assert(not p4.flecha_arriba.visible and not p4.flecha_abajo.visible)
	_pulsar(&"p4_arriba")
	_pulsar(&"p4_abajo")
	assert(p4.indice_personaje_actual == 3)
	_pulsar(&"p3_volver")
	assert(p4.personajes_disponibles == [2, 3] and p4.flecha_arriba.visible)
	_pulsar(&"p4_arriba")
	assert(p4.indice_personaje_actual == 2)
	_pulsar(&"p4_unirse")
	assert(p3.indice_personaje_actual == 3 and p3.personajes_disponibles == [3])
	_pulsar(&"p4_volver")
	assert(p3.personajes_disponibles == [2, 3])
	_pulsar(&"p1_volver")
	assert(not paused and p4.personajes_disponibles == [0, 2, 3])
	_pulsar(&"p1_unirse")
	_pulsar(&"p3_unirse")
	_pulsar(&"p4_unirse")
	assert(seleccion.jugadores_listos == {"p1": 0, "p2": 1, "p3": 3, "p4": 2})
	print("PASS: reservas de personajes, salto en ambos sentidos y cambio de selección con cuatro jugadores.")


func _comprobar() -> void:
	assert(change_scene_to_file(SELECCION) == OK)
	await process_frame
	await process_frame
	var seleccion = current_scene
	assert(not seleccion.has_node("TimerInicio"))
	assert(ResourceLoader.load_threaded_get_status(MAPA) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "La carga debe empezar en la pantalla de carga, no durante la selección.")

	await _comprobar_reservas(seleccion)
	assert(seleccion.inicio_pendiente and seleccion.mensaje_inicio.visible)
	assert(seleccion.mensaje_inicio.text == "Cargando mapa...")
	assert(not seleccion.is_processing_input())
	for panel in seleccion.paneles:
		assert(not panel.is_processing_input())
	var limite := Time.get_ticks_msec() + 30000
	while (current_scene == null or current_scene.scene_file_path != CARGA) and Time.get_ticks_msec() < limite:
		await process_frame
	assert(current_scene != null and current_scene.scene_file_path == CARGA, "La selección debe abrir primero la pantalla de carga.")
	var carga = current_scene
	assert(carga.progreso == 0 and carga.porcentaje.text == "0 %", "La pantalla debe empezar mostrando 0 %.")
	# Esperar que el contenedor distribuya sus etiquetas antes de medirlas.
	await process_frame
	var panel_carga: Control = carga.get_node("Panel Carga")
	var rectangulo_carga := panel_carga.get_global_rect()
	var titulo_carga: Label = panel_carga.get_node("Estado/Linea Carga/Cargando")
	var posicion_titulo := titulo_carga.global_position
	var borde_derecho_porcentaje: Vector2 = carga.porcentaje.get_global_rect().end
	var porcentaje_anterior := -1
	var vio_cien := false
	var vio_intermedio := false
	var valores_intermedios: Dictionary = {}
	var textos_carga: Dictionary = {}
	var mapa_preparado: CanvasItem
	var cancelar := InputEventAction.new()
	cancelar.action = "ui_cancel"
	cancelar.pressed = true
	root.get_node("Ajustes")._unhandled_input(cancelar)
	assert(not paused, "Escape no debe pausar la pantalla de carga.")
	while current_scene == carga and Time.get_ticks_msec() < limite:
		assert(panel_carga.get_global_rect() == rectangulo_carga, "El recuadro debe mantener su tamaño y posición durante toda la carga.")
		assert(titulo_carga.text == "Cargando" and titulo_carga.global_position == posicion_titulo)
		assert(carga.puntos.get_global_rect().position.x >= titulo_carga.get_global_rect().end.x + 3.0, "Los puntos deben ir después de Cargando.")
		assert(rectangulo_carga.encloses(carga.puntos.get_global_rect()), "Los puntos deben quedar dentro del recuadro.")
		assert(carga.porcentaje.get_global_rect().end == borde_derecho_porcentaje, "El porcentaje debe mantener su anclaje.")
		assert(carga.progreso >= porcentaje_anterior and carga.progreso <= 100, "El porcentaje debe avanzar sin retroceder ni pasar de 100.")
		porcentaje_anterior = carga.progreso
		if carga.progreso > 0 and carga.progreso < 99:
			vio_intermedio = true
			valores_intermedios[carga.progreso] = true
			textos_carga[carga.puntos.visible_characters] = true
		if carga.progreso == 100:
			vio_cien = true
			assert(carga.porcentaje.is_visible_in_tree() and carga.porcentaje.text == "100 %")
			mapa_preparado = carga.escena_preparada
			assert(is_instance_valid(mapa_preparado) and mapa_preparado.is_node_ready(), "El mapa debe estar listo antes de anunciar el 100 %.")
			assert(not mapa_preparado.visible, "El mapa debe seguir oculto mientras se muestra el 100 %.")
			assert(mapa_preparado.process_mode == Node.PROCESS_MODE_DISABLED)
		await process_frame
	assert(vio_intermedio, "El porcentaje debe aumentar gradualmente desde 0 antes de llegar a 100.")
	assert(valores_intermedios.size() >= 20, "El avance debe repartirse en muchos valores visibles.")
	assert(textos_carga.size() >= 2, "El texto debe seguir animándose durante la carga.")
	assert(vio_cien, "El 100 % debe aparecer en la imagen antes de mostrar el mapa.")
	assert(current_scene != null and current_scene.scene_file_path == MAPA, "Debe abrirse el mapa al terminar la carga.")
	assert(current_scene == mapa_preparado, "Debe mostrarse el mismo mapa que se preparó durante la carga.")
	assert(mapa_preparado.visible and mapa_preparado.process_mode == Node.PROCESS_MODE_INHERIT)
	assert(root.get_node("Ajustes").jugadores_seleccionados == {"p1": 0, "p2": 1, "p3": 3, "p4": 2})
	# Repetir con el recurso en memoria: tampoco debe saltar directamente al 100 %.
	var mapa_en_cache := load(MAPA) as PackedScene
	assert(change_scene_to_file(CARGA) == OK)
	while (current_scene == null or current_scene.scene_file_path != CARGA) and Time.get_ticks_msec() < limite:
		await process_frame
	carga = current_scene
	assert(carga != null and carga.progreso == 0 and carga.porcentaje.text == "0 %")
	vio_intermedio = false
	vio_cien = false
	while current_scene == carga and Time.get_ticks_msec() < limite:
		if carga.progreso > 0 and carga.progreso < 99:
			vio_intermedio = true
		if carga.progreso == 100:
			vio_cien = true
		await process_frame
	assert(mapa_en_cache != null and vio_intermedio and vio_cien, "Incluso en caché debe mostrar 0, valores intermedios y 100 antes del mapa.")
	assert(current_scene.scene_file_path == MAPA)
	assert(change_scene_to_file(SELECCION) == OK)
	await process_frame
	await process_frame
	_pulsar(&"p1_unirse")
	_pulsar(&"p1_unirse")
	assert(root.get_node("Ajustes").jugadores_seleccionados == {"p1": 0}, "La selección individual debe seguir funcionando.")
	print("PASS: carga desde 0, avance gradual, 100 antes del mapa, caché y personajes conservados.")
	quit()
