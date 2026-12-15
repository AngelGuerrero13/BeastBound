extends SceneTree

const SELECCION := "res://ui/seleccion_personaje/seleccion_personaje.tscn"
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


func _esperar_numero(seleccion: Control, numero: String) -> void:
	var limite := Time.get_ticks_msec() + 7000
	while current_scene == seleccion and Time.get_ticks_msec() < limite:
		if seleccion.cuenta_atras.visible and seleccion.numero_cuenta.text == numero:
			return
		await process_frame
	assert(false, "No apareció " + numero)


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
	assert(p2.efecto_listo.visible and p2.animacion_confirmacion.current_animation == &"Confirmar")
	assert(p2.sonido_confirmacion.playing and p2.sonido_confirmacion.stream != null)
	assert(not p1.efecto_listo.visible, "Solo el jugador que confirma recibe el sello.")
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
	assert(not p3.efecto_listo.visible and not p3.sonido_confirmacion.playing)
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

	await _comprobar_reservas(seleccion)
	assert(seleccion.estado_inicio == seleccion.Inicio.SELLANDO and current_scene == seleccion)
	assert(seleccion.paneles[3].animacion_confirmacion.current_animation == &"Confirmar",
		"La última tarjeta debe verse antes de cargar.")
	assert(not seleccion.mensaje_inicio.visible)
	assert(seleccion.is_processing_input(), "El selector debe escuchar Escape durante el inicio.")
	for panel in seleccion.paneles:
		assert(not panel.is_processing_input())
	await _esperar_numero(seleccion, "5")
	await _esperar_numero(seleccion, "2")
	var reservas := {}
	var equipo_anterior: Dictionary = root.get_node("Ajustes").jugadores_seleccionados.duplicate()
	for panel in seleccion.paneles:
		reservas[panel.prefijo_input] = panel.indice_personaje_actual
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	assert(current_scene == seleccion and not paused and root.get_node("Ajustes").capa_pausa == null)
	assert(not seleccion.cuenta_atras.visible and seleccion.jugadores_listos.is_empty())
	assert(not seleccion.animacion_cuenta.is_playing())
	for panel in seleccion.paneles:
		assert(panel.estado_actual == panel.Estado.SELECCIONANDO and panel.is_processing_input())
		assert(panel.indice_personaje_actual == reservas[panel.prefijo_input])
		assert(not panel.efecto_listo.visible)
	await create_timer(2.25).timeout
	assert(current_scene == seleccion, "Una cuenta cancelada no debe iniciar después.")
	assert(root.get_node("Ajustes").jugadores_seleccionados == equipo_anterior)
	# P1 puede cambiar de héroe y confirmar después de cancelar.
	_pulsar(&"p1_abajo")
	assert(seleccion.paneles[0].indice_personaje_actual == 1)
	_pulsar(&"p1_arriba")
	var progreso: Node = root.get_node("Progreso")
	progreso.jugadores = {"p1": {"vida": 3}, "p2": {"vida": 2}}
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 0, "p2": 2}
	for prefijo in ["p1", "p2", "p3", "p4"]:
		_pulsar(StringName(prefijo + "_unirse"))
	await _esperar_numero(seleccion, "5")
	await _esperar_numero(seleccion, "4")
	await _esperar_numero(seleccion, "3")
	await _esperar_numero(seleccion, "2")
	await _esperar_numero(seleccion, "1")
	await _esperar_numero(seleccion, "¡VAMOS!")
	assert(seleccion.estado_inicio == seleccion.Inicio.SALIDA)
	root.push_input(escape)
	assert(not paused and seleccion.estado_inicio == seleccion.Inicio.SALIDA)
	await _comprobar_llegada_directa(seleccion)
	assert(root.get_node("Ajustes").jugadores_seleccionados == {"p1": 0, "p2": 1, "p3": 3, "p4": 2})
	assert(progreso.jugadores == {"p1": {"vida": 3}},
		"Solo se conservan las estadísticas de los jugadores que mantienen su personaje.")

	assert(change_scene_to_file(SELECCION) == OK)
	await process_frame
	await process_frame
	_pulsar(&"p1_unirse")
	_pulsar(&"p1_unirse")
	seleccion = current_scene
	assert(seleccion.estado_inicio == seleccion.Inicio.SELLANDO and seleccion.paneles[0].efecto_listo.visible)
	assert(seleccion.paneles[0].sonido_confirmacion.playing)
	await _esperar_numero(seleccion, "5")
	_pulsar(&"p1_volver")
	assert(seleccion.estado_inicio == seleccion.Inicio.ELECCION and seleccion.jugadores_listos.is_empty())
	_pulsar(&"p1_unirse")
	await _esperar_numero(seleccion, "¡VAMOS!")
	await _comprobar_llegada_directa(seleccion)
	assert(root.get_node("Ajustes").jugadores_seleccionados == {"p1": 0}, "La selección individual debe seguir funcionando.")
	print("PASS: cuenta de 5 segundos, ¡VAMOS!, cancelación y fundido directo al mapa con uno y cuatro jugadores.")
	quit()


func _comprobar_llegada_directa(seleccion: Control) -> void:
	var fundidos: CanvasLayer = root.get_node("Fundidos")
	var limite := Time.get_ticks_msec() + 4000
	while current_scene == seleccion and not fundidos.ocupado and Time.get_ticks_msec() < limite:
		await process_frame
	assert(current_scene == seleccion and fundidos.ocupado and fundidos.velo.visible,
		"El fundido debe empezar sobre la selección al terminar ¡VAMOS!.")
	# La siguiente escena, cualquiera que sea, debe ser el mapa.
	while (current_scene == seleccion or current_scene == null) and Time.get_ticks_msec() < limite:
		await process_frame
	assert(current_scene != null and current_scene.scene_file_path == MAPA,
		"La siguiente escena debe ser el mapa, sin pasar por una pantalla de carga.")
	assert(fundidos.ocupado and fundidos.velo.visible and fundidos.velo.modulate.a > 0.85,
		"El mapa debe aparecer cubierto por el fundido.")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	assert(not paused, "No se debe poder pausar el mapa durante el fundido.")
	await fundidos.terminado
	assert(not fundidos.velo.visible and current_scene.scene_file_path == MAPA)
	assert(root.gui_get_focus_owner() == current_scene.marcadores.get_child(current_scene.indice_actual),
		"El mapa debe quedar listo para elegir un nivel.")
