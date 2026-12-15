extends SceneTree

## El HUD muestra retrato, anillo, corazones y carga de cada personaje.
## Con ventana y HUD_CAPTURA=ruta.png guarda una captura.

var fallos := 0


func _initialize() -> void:
	# Solo en una carpeta de datos aislada (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _exigir(condicion: bool, mensaje: String) -> void:
	if not condicion:
		fallos += 1
		printerr("FALLO: ", mensaje)


## Dentro de la tabla, sin pisar la barra y sin solaparse.
func _corazones_en_tabla(hud: Control) -> bool:
	var visibles: Array = hud.corazones_ui.get_children().filter(func(c): return c.visible)
	for c in visibles:
		var zona: Rect2 = c.get_global_rect()
		if not hud.marco_vida.get_global_rect().encloses(zona) or zona.end.y > hud.barra_cargado.global_position.y:
			return false
		for otro in visibles:
			if otro != c and zona.intersects(otro.get_global_rect()):
				return false
	return true


func _comprobar() -> void:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 0, "p2": 1, "p3": 2, "p4": 3}
	change_scene_to_file("res://niveles/tutorial/tutorial.tscn")
	for i in 15:
		await process_frame
	var por_clase := {}
	var vistos := []
	for hud in current_scene.get_node("Interfaz Global/Interfaces").get_children():
		var jugador = hud.jugador_vinculado
		_exigir(hud.visible and jugador != null, "Cada jugador necesita su HUD.")
		if jugador == null:
			continue
		por_clase[jugador.scene_file_path.get_file().get_basename()] = hud
		_exigir(hud.retrato.texture == jugador.retrato, "El retrato no es el del personaje.")
		_exigir(hud.anillo_definitiva.texture_progress == jugador.anillo_definitiva, "El anillo no es el del personaje.")
		_exigir(not jugador.barra_carga.visible, "Sin barra sobre la cabeza.")
		_exigir(not vistos.has(jugador.retrato), "Retrato repetido.")
		vistos.append(jugador.retrato)
		var visibles: Array = hud.corazones_ui.get_children().filter(func(c): return c.visible)
		_exigir(visibles.size() == ceili(jugador.vida_maxima / 2.0), "Número de corazones incorrecto.")
		_exigir(_corazones_en_tabla(hud), "Los corazones se salen de la tabla o pisan la barra.")
		_exigir(visibles.all(func(c): return c.texture == hud.textura_corazon_lleno), "Con la vida completa, todos llenos.")
		_exigir(hud.get_global_rect().end.x <= 640.0, "El HUD se sale de la pantalla.")
	_exigir(por_clase.size() == 4, "Faltan personajes: %s" % [por_clase.keys()])
	if fallos:
		quit(1)
		return

	var guerrero = por_clase.guerrero.jugador_vinculado
	guerrero.acumular_energia(25.0)
	var mago = por_clase.mago.jugador_vinculado
	var tanque = por_clase.tanque.jugador_vinculado
	var tirador = por_clase.tirador.jugador_vinculado
	await process_frame
	await process_frame
	_exigir(is_equal_approx(por_clase.guerrero.anillo_definitiva.value, 0.25), "Energía del guerrero en el anillo.")
	_exigir(is_equal_approx(por_clase.guerrero.barra_cargado.value, 0.5), "Energía del guerrero en la barra.")
	for clase in ["mago", "tanque", "tirador"]:
		_exigir(por_clase[clase].anillo_definitiva.value == 0.0 and por_clase[clase].barra_cargado.value == 0.0, "Sin atacar no hay energía: " + clase)

	mago.acumular_energia(30.0)
	tanque.duracion_escudo = 1.0
	tirador.acumular_energia(50.0)
	tanque.activar_escudo()
	tirador.recibir_dano(tirador.vida - 3) # quedan un corazón y medio
	Input.action_press(tirador.prefijo_input + "_ataque_cargado")
	await create_timer(0.6).timeout
	await process_frame
	_exigir(is_equal_approx(por_clase.mago.anillo_definitiva.value, 0.3) and is_equal_approx(por_clase.mago.barra_cargado.value, 0.6), "Energía del mago.")
	_exigir(absf(por_clase.tanque.anillo_definitiva.value - 0.4) < 0.1, "El anillo se vacía durante el escudo.")
	_exigir(absf(por_clase.tirador.barra_cargado.value - (1.0 - 0.6 / tirador.tiempo_requerido)) < 0.08, "La barra se vacía al mantener el cargado.")
	var corazones: HFlowContainer = por_clase.tirador.corazones_ui
	_exigir(corazones.get_child(1).texture == por_clase.tirador.textura_corazon_mitad, "Medio corazón.")
	_exigir(corazones.get_child(2).texture == por_clase.tirador.textura_corazon_vacio, "Corazón vacío.")
	_exigir(not tirador.barra_carga.visible, "Cargando, tampoco aparece sobre la cabeza.")
	if OS.has_environment("HUD_CAPTURA"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("HUD_CAPTURA"))
	Input.action_release(tirador.prefijo_input + "_ataque_cargado")
	await create_timer(1.7).timeout
	await process_frame
	_exigir(por_clase.tanque.anillo_definitiva.value == 0.0, "Sin escudo, el anillo muestra la energía.")
	_exigir(por_clase.tirador.barra_cargado.value == 1.0, "Al soltar antes de tiempo no se pierde la energía.")

	_exigir(not tirador.barra_carga.visible and not guerrero.barra_carga.visible, "Sin barra sobre la cabeza.")
	# La carga completa avisa una sola vez y solo en el retrato del dueño.
	var hud_tirador = por_clase.tirador
	var hud_tanque = por_clase.tanque
	tirador.acumular_energia(tirador.costo_definitiva)
	await process_frame
	await process_frame
	_exigir(hud_tirador.aviso_definitiva.visible, "El tirador ve la definitiva lista.")
	_exigir(not por_clase.mago.aviso_definitiva.visible and not por_clase.guerrero.aviso_definitiva.visible
		and not hud_tanque.aviso_definitiva.visible, "Solo se avisa al jugador que llenó la definitiva.")
	var primer_destello: Tween = hud_tirador.animacion_aviso
	_exigir(hud_tirador.anillo_definitiva.tint_progress.r > 1.5, "Se ve el destello inicial del anillo.")
	mago.acumular_energia(mago.costo_definitiva)
	guerrero.acumular_energia(guerrero.costo_definitiva)
	tanque.espera_definitiva = 0.0
	tanque.acumular_energia(tanque.costo_definitiva)
	await create_timer(0.65).timeout
	for hud in por_clase.values():
		_exigir(hud.aviso_definitiva.visible and is_zero_approx(hud.eco_anillo.modulate.a)
			and is_zero_approx(hud.chispas.modulate.a) and hud.animacion_pulso.is_running(),
			"Los cuatro HUD pasan del destello inicial al pulso.")
	var brillo_inicial: float = hud_tirador.anillo_definitiva.tint_progress.r
	await create_timer(1.0).timeout
	var brillo_bajo: float = hud_tirador.anillo_definitiva.tint_progress.r
	_exigir(brillo_bajo < brillo_inicial - 0.15, "El anillo baja de brillo gradualmente.")
	await create_timer(1.25).timeout
	_exigir(hud_tirador.anillo_definitiva.tint_progress.r > brillo_bajo + 0.15,
		"El brillo vuelve a subir por sí solo.")
	_exigir(hud_tirador.animacion_aviso == primer_destello, "El destello no se repite mientras esté lista.")
	tirador.gastar_definitiva()
	tanque.gastar_definitiva()
	tanque.activar_escudo()
	await process_frame
	await process_frame
	_exigir(not hud_tirador.aviso_definitiva.visible and hud_tirador.anillo_recarga.visible,
		"Al usar la definitiva se oculta el aviso y aparece la recarga.")
	_exigir(not hud_tirador.animacion_pulso.is_valid() and hud_tirador.anillo_definitiva.tint_progress == Color.WHITE,
		"Usar la definitiva detiene el pulso y restaura el color del anillo.")
	_exigir(not hud_tanque.aviso_definitiva.visible and not hud_tanque.anillo_recarga.visible,
		"El anillo del escudo activo no activa el aviso ni muestra la recarga.")
	_exigir(por_clase.guerrero.aviso_definitiva.visible and por_clase.mago.aviso_definitiva.visible,
		"Usar una definitiva no borra el aviso de otro jugador.")
	tirador.espera_definitiva = 0.0
	tirador.acumular_energia(tirador.costo_definitiva)
	await process_frame
	await process_frame
	_exigir(hud_tirador.aviso_definitiva.visible and hud_tirador.animacion_aviso != primer_destello,
		"El destello vuelve al cargar la siguiente definitiva.")

	# Un corazón por cada 2 de vida máxima, también al cambiarla durante la partida.
	var hud_mago = por_clase.mago
	for caso in [[10, 5], [11, 6], [12, 6], [13, 7], [16, 8], [22, 11], [9999, hud_mago.limite_corazones], [6, 3]]:
		mago.vida_maxima = caso[0]
		mago.vida = caso[0]
		for i in 4:
			await process_frame
		_exigir(hud_mago.corazones_ui.get_children().filter(func(c): return c.visible).size() == caso[1], "Con %d de vida van %d corazones." % caso)
		_exigir(_corazones_en_tabla(hud_mago), "Con %d de vida, los corazones no caben en la tabla." % caso[0])
	_exigir(hud_mago.marco_vida.size.y == hud_mago.alto_tabla, "Con una fila, la tabla recupera su alto.")
	mago.vida_maxima = 16
	mago.vida = 16
	mago.recibir_dano(5)
	var rana: Array = hud_mago.corazones_ui.get_children()
	_exigir(rana[4].texture == hud_mago.textura_corazon_lleno and rana[5].texture == hud_mago.textura_corazon_mitad and rana[6].texture == hud_mago.textura_corazon_vacio, "Con 11 de 16, cinco corazones y medio.")

	tirador.morir()
	await process_frame
	await process_frame
	_exigir(por_clase.tirador.modulate != Color.WHITE, "El HUD del caído se oscurece.")
	_exigir(not hud_tirador.aviso_definitiva.visible, "El aviso se apaga al morir.")
	if fallos == 0:
		print("PASS: el HUD muestra retrato, corazones, ataque cargado y definitiva de los 4 personajes.")
	quit(1 if fallos else 0)
