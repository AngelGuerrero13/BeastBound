extends SceneTree

## Los cuatro personajes ganan energía al acertar ataques normales y la gastan en el
## ataque cargado (manteniendo el botón) y en la definitiva, que tiene recarga. Usa los botones reales.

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


func _espera(segundos: float) -> void:
	await create_timer(segundos).timeout


func _pulsar(accion: String, segundos: float = 0.05) -> void:
	await process_frame # al empezar el fotograma, para que los nodos vean "recién pulsado"
	Input.action_press(accion)
	await _espera(segundos)
	Input.action_release(accion)
	await process_frame
	await process_frame


func _comprobar() -> void:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 0, "p2": 1, "p3": 2, "p4": 3}
	change_scene_to_file("res://niveles/tutorial/tutorial.tscn")
	await _espera(0.5)
	var muneco: Node2D = null
	for nodo in current_scene.get_node("Zona Practica").get_children():
		if nodo.has_method("recibir_dano"):
			if muneco == null:
				muneco = nodo
			else:
				nodo.queue_free()
	var jugadores := get_nodes_in_group("Jugador").filter(func(j): return j.es_jugador)
	_exigir(jugadores.size() == 4 and muneco != null, "Faltan personajes o el muñeco.")
	for jugador in jugadores:
		for otro in jugadores:
			otro.global_position = Vector2(60, 170) # fuera de la línea de tiro
		await _probar(jugador, muneco)
	if fallos == 0:
		print("PASS: los 4 personajes cargan con ataques normales, mantienen el cargado y recargan la definitiva.")
	quit(1 if fallos else 0)


func _probar(jugador: Node2D, muneco: Node2D) -> void:
	var clase: String = jugador.scene_file_path.get_file().get_basename()
	var p: String = jugador.prefijo_input
	var a_distancia := clase in ["mago", "tirador"]
	jugador.global_position = Vector2(200, 130)
	jugador.voltear_hacia(1.0)
	jugador.energia_actual = 0.0
	jugador.energia_definitiva = 0.0

	# Al aire no da energía y, sin energía, ni el cargado ni la definitiva funcionan.
	muneco.global_position = Vector2(440, 30)
	await _espera(0.2)
	await _pulsar(p + "_ataque_normal")
	await _espera(1.7)
	_exigir(jugador.energia_actual == 0.0, clase + ": fallar no debe dar energía.")
	Input.action_press(p + "_ataque_cargado")
	await _espera(0.2)
	_exigir(not jugador.esta_cargando, clase + ": sin energía no se puede cargar.")
	Input.action_release(p + "_ataque_cargado")
	await _pulsar(p + "_ataque_definitivo")
	_exigir(not jugador.esta_atacando and not jugador.get("escudo_activo"), clase + ": sin energía no hay definitiva.")

	# Cada ataque normal que acierta da energía una sola vez.
	var objetivo := Vector2(60 if a_distancia else 22, 0)
	for i in 5:
		await _golpear(jugador, muneco, objetivo)
		_exigir(is_equal_approx(jugador.energia_actual, 20.0 * (i + 1)), "%s: tras %d golpes tiene %s." % [clase, i + 1, jugador.energia_actual])
	_exigir(jugador.progreso_cargado() == 1.0 and jugador.progreso_definitiva() == 1.0, clase + ": con 5 golpes, todo listo.")

	# Cargado: soltar antes lo cancela (el tanque suelta para embestir).
	if clase != "tanque":
		var vida_antes: int = muneco.vida
		await _pulsar(p + "_ataque_cargado", jugador.tiempo_requerido * 0.5)
		await _espera(0.3)
		_exigir(jugador.energia_actual == 100.0 and muneco.vida == vida_antes, clase + ": soltar antes no gasta ni ataca.")
	muneco.recuperacion.stop()
	muneco.vida = muneco.vida_maxima
	Input.action_press(p + "_ataque_cargado")
	await _espera(jugador.tiempo_requerido * 0.5)
	_exigir(jugador.esta_cargando and jugador.energia_actual == 100.0, clase + ": manteniendo, aún no gasta.")
	_exigir(absf(jugador.progreso_cargado() - 0.5) < 0.15, clase + ": la barra se vacía al mantener.")
	await _pulsar(p + "_ataque_normal")
	_exigir(not jugador.esta_atacando, clase + ": cargando no hay ataque normal.")
	await _espera(jugador.tiempo_requerido * 0.5 + 0.2)
	Input.action_release(p + "_ataque_cargado")
	await _espera(1.5)
	_exigir(jugador.energia_actual == 50.0, "%s: el cargado cuesta 50 y no da energía (queda %s)." % [clase, jugador.energia_actual])
	_exigir(muneco.vida < muneco.vida_maxima, clase + ": el cargado debe hacer daño.")
	_exigir(not jugador.esta_cargando, clase + ": al soltar deja de cargar.")

	# Definitiva: el cargado no la ha gastado.
	_exigir(jugador.progreso_definitiva() == 1.0, clase + ": el cargado no gasta la definitiva.")
	muneco.vida = muneco.vida_maxima
	muneco.global_position = jugador.global_position + objetivo
	await _espera(0.1)
	var herido: Node2D = get_nodes_in_group("Jugador").filter(func(j): return j != jugador)[0]
	herido.vida = 1
	await _pulsar(p + "_ataque_definitivo")
	match clase:
		"guerrero":
			_exigir(muneco.vida < muneco.vida_maxima, "La definitiva del guerrero hace daño.")
		"mago":
			await _espera(0.8)
			_exigir(herido.vida > 1, "La definitiva del mago cura.")
		"tanque":
			_exigir(jugador.escudo_activo and jugador.progreso_recarga() == 1.0, "Con el escudo aún no se ve la recarga.")
			await _espera(jugador.duracion_escudo)
			_exigir(not jugador.escudo_activo, "El escudo termina.")
		"tirador":
			_exigir(jugador.energia_definitiva == 100.0, "El tirador no gasta la energía hasta soltar la flecha.")
			await _espera(1.4)
			_exigir(muneco.vida < muneco.vida_maxima and muneco.has_node("Veneno Tirador"), "La flecha definitiva daña y envenena.")
	herido.vida = herido.vida_maxima

	# Recarga: se llena el anillo gris y solo carga el ataque cargado.
	var hud: Node = current_scene.get_node("Interfaz Global/Interfaces").get_children().filter(func(h): return h.jugador_vinculado == jugador)[0]
	await _espera(0.2)
	_exigir(jugador.espera_definitiva > jugador.recarga_definitiva - 2.0, clase + ": empieza la recarga.")
	_exigir(hud.anillo_recarga.visible and hud.anillo_recarga.value < 0.2, clase + ": se ve el anillo gris.")
	_exigir(hud.anillo_definitiva.value == 0.0, clase + ": la definitiva queda vacía.")
	jugador.energia_actual = 0.0
	await _golpear(jugador, muneco, objetivo)
	_exigir(jugador.energia_definitiva == 0.0 and jugador.energia_actual == 20.0, clase + ": en recarga solo carga el cargado.")
	jugador.energia_definitiva = 100.0
	await _pulsar(p + "_ataque_definitivo")
	_exigir(jugador.energia_definitiva == 100.0, clase + ": en recarga no se puede usar.")
	jugador.energia_definitiva = 0.0
	if OS.has_environment("RECARGA_CAPTURA") and clase == "guerrero":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("RECARGA_CAPTURA"))

	# Terminada la recarga, vuelve a cargar al acertar.
	jugador.espera_definitiva = 0.1
	await _espera(0.3)
	_exigir(not hud.anillo_recarga.visible, clase + ": al terminar, se oculta el anillo gris.")
	await _golpear(jugador, muneco, objetivo)
	_exigir(jugador.energia_definitiva == 20.0, clase + ": tras la recarga vuelve a cargar.")


func _golpear(jugador: Node2D, muneco: Node2D, objetivo: Vector2) -> void:
	muneco.global_position = jugador.global_position + objetivo
	await _espera(0.1)
	await _pulsar(jugador.prefijo_input + "_ataque_normal")
	await _espera(1.3)
