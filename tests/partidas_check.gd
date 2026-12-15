extends SceneTree

# Ejecutar con una carpeta de datos aislada (test-appdata) y BEASTBOUND_SAVE_TESTS=1.
const SELECCION_PERSONAJE := "res://ui/seleccion_personaje/seleccion_personaje.tscn"
func _initialize() -> void:
	# Solo en una carpeta de datos aislada (contiene /test-appdata): protege partidas y ajustes reales.
	# En Linux/Flatpak se activa con un override.cfg temporal (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata") or OS.get_environment("BEASTBOUND_SAVE_TESTS") != "1":
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _esperar_fundido() -> void:
	var fundidos = root.get_node("Fundidos")
	if fundidos.ocupado:
		await fundidos.terminado


func _esperar_escena() -> void:
	await _esperar_fundido()
	await process_frame
	await process_frame


func _esperar_nivel(nombre: String) -> void:
	var limite := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limite:
		await process_frame
		if current_scene and current_scene.name == nombre and current_scene.can_process():
			break
	for i in 6:
		await process_frame
	assert(current_scene.name == nombre, "No se abrió " + nombre)


func _jugador_p1() -> Node2D:
	for jugador in get_nodes_in_group("Jugador"):
		if current_scene.is_ancestor_of(jugador) and jugador.prefijo_input == "p1":
			return jugador
	return null


func _comprobar() -> void:
	var partidas = root.get_node("Partidas")
	# Solo borrar los archivos de esta prueba en la carpeta aislada verificada arriba.
	for espacio in range(1, 4):
		var ruta := "user://partidas/partida_%d.cfg" % espacio
		if FileAccess.file_exists(ruta):
			DirAccess.remove_absolute(ruta)
	assert(partidas.crear(0) == ERR_INVALID_PARAMETER)
	assert(partidas.crear(4) == ERR_INVALID_PARAMETER)
	assert(partidas.crear(1, "   ") == ERR_INVALID_PARAMETER)
	assert(partidas.crear(1, "x".repeat(25)) == ERR_INVALID_PARAMETER)
	assert(partidas.guardar_actual() == ERR_UNCONFIGURED)
	assert(partidas.eliminar(0) == ERR_INVALID_PARAMETER)
	assert(partidas.eliminar(4) == ERR_INVALID_PARAMETER)
	assert(partidas.eliminar(1) == ERR_DOES_NOT_EXIST)
	# Los botones deben existir al instanciar, antes de ejecutar _ready.
	var seleccion = load("res://ui/seleccion_partidas.tscn").instantiate()
	for indice in range(1, 4):
		var cartel: Control = seleccion.get_node("Carteles/Cartel %d" % indice)
		assert(cartel.get_node("Boton Partida") is Button)
		assert(cartel.get_node("Boton Eliminar") is Button)
		assert(cartel.get_node("Nombre Nuevo") is LineEdit)
		assert(not cartel.has_node("Barra Avance"))
		assert(cartel.get_node("Tabla") is TextureRect)
		assert(cartel.find_children("*", "TileMapLayer", true, false).is_empty())
	assert(seleccion.get_node("Fondo").texture != null)
	assert(seleccion.get_node("Confirmar Borrado/Panel Borrado/Boton Cancelar") is Button)
	assert(seleccion.get_node("Confirmar Borrado/Panel Borrado/Boton Eliminar") is Button)
	seleccion.free()
	var menu_editable = load("res://ui/menu_principal.tscn").instantiate()
	assert(menu_editable.get_node("Centro Menu/Margen Interior/Botones Menu/Boton Guardar Partida") is Button)
	var boton_guardar: Button = menu_editable.get_node("Centro Menu/Margen Interior/Botones Menu/Boton Guardar Partida")
	assert(boton_guardar.text == "GUARDAR PARTIDA")
	assert(boton_guardar.get_theme_stylebox("normal") is StyleBoxTexture)
	assert(boton_guardar.get_theme_stylebox("normal").texture.atlas.resource_path.ends_with("cartel_sin_cuerdas.png"))
	assert(menu_editable.get_node("Fondo/Imagen Granja").texture.resource_path == "res://ui/Valle pixelado al atardecer.png")
	for boton in menu_editable.get_node("Centro Menu/Margen Interior/Botones Menu").find_children("*", "TextureButton", true, false):
		assert(boton.texture_normal != null and boton.texture_pressed != null, "Los sprites del menú deben verse en el editor.")
	menu_editable.free()
	assert(change_scene_to_file("res://ui/menu_principal.tscn") == OK)
	await _esperar_escena()
	current_scene._jugar()
	await _esperar_escena()
	assert(current_scene.scene_file_path == "res://ui/seleccion_partidas.tscn")
	assert(current_scene.espacios.get_child_count() == 3)
	for cartel in current_scene.espacios.get_children():
		assert(cartel.get_node("Boton Partida").text == "CREAR")
		assert(cartel.get_node("Boton Partida").get_theme_stylebox("normal").texture.resource_path.ends_with("boton_crear_pixel.png"))
		assert(cartel.get_node("Boton Eliminar").get_theme_stylebox("normal").texture.resource_path.ends_with("boton_eliminar_pixel.png"))
		assert(not cartel.get_node("Nombre Equipo").visible)
		assert(not cartel.get_node("Boton Eliminar").visible)
		assert(not cartel.get_node("Detalle Partida").visible)
		assert(cartel.get_node("Nombre Nuevo").size.x == 204.0)
		assert(cartel.get_node("Boton Eliminar").position.x > cartel.get_node("Nombre Nuevo").get_rect().end.x)
		if cartel.get_node("Boton Eliminar").visible:
			assert(not cartel.get_node("Boton Eliminar").get_rect().intersects(cartel.get_node("Boton Partida").get_rect()))
		assert(cartel.get_node("Nombre Equipo").position.x >= 80, "El título debe quedar lejos de la cuerda izquierda.")
		assert(cartel.get_node("Nombre Nuevo").get_global_rect().end.y <= cartel.get_global_rect().end.y - 8, "El campo debe conservar margen inferior dentro de la madera.")
		assert(cartel.get_node("Boton Partida").get_global_rect().position.x >= cartel.get_node("Nombre Nuevo").get_global_rect().end.x + 5, "El campo y el botón necesitan separación.")
		assert(current_scene.get_global_rect().encloses(cartel.get_global_rect()), "Los carteles deben caber en la pantalla.")
		for nombre_control in ["Boton Partida", "Boton Eliminar", "Nombre Nuevo"]:
			assert(current_scene.get_global_rect().encloses(cartel.get_node(nombre_control).get_global_rect()))
			assert(cartel.get_global_rect().encloses(cartel.get_node(nombre_control).get_global_rect()), "Los controles deben caber dentro de su cartel.")
	current_scene._seleccionar(1)
	assert(not partidas.existe(1), "El nombre vacío no debe crear un guardado.")
	var posicion_guardada := Vector2.ZERO
	for espacio in range(1, 4):
		var cartel: Control = current_scene.espacios.get_child(espacio - 1)
		cartel.get_node("Nombre Nuevo").text = " Equipo %d " % espacio
		if espacio == 2:
			cartel.get_node("Nombre Nuevo").text_submitted.emit(cartel.get_node("Nombre Nuevo").text)
		else:
			cartel.get_node("Boton Partida").pressed.emit()
		await _esperar_escena()
		# Crear abre la selección de personaje; el tutorial se carga como escena independiente.
		assert(current_scene.scene_file_path == SELECCION_PERSONAJE)
		assert(partidas.espacio_activo == espacio)
		assert(not partidas.leer(espacio).tutorial_pendiente)
		root.get_node("Progreso").reiniciar()
		assert(root.get_node("Progreso").cambiar_nivel(partidas.TUTORIAL) == OK)
		await _esperar_nivel("Tutorial")
		var salida: Button = current_scene.get_node("Interfaz Tutorial/Boton Avanzar")
		var reloj: Timer = current_scene.get_node("Tiempo Practica")
		assert(not salida.visible and salida.disabled)
		assert(reloj.wait_time == 60.0 and reloj.time_left > 58.0)
		current_scene._avanzar()
		assert(current_scene.scene_file_path == partidas.TUTORIAL, "No se puede avanzar antes del minuto.")
		paused = true
		var tiempo_pausado := reloj.time_left
		await create_timer(0.05).timeout
		assert(is_equal_approx(reloj.time_left, tiempo_pausado), "Pausar detiene el minuto de practica.")
		paused = false
		assert(partidas.guardar_actual() == OK)
		assert(partidas.leer(espacio).jugadores.is_empty(), "No trasladar posiciones del granero al Nivel 1.")
		if espacio == 2:
			# Salir sin terminar tampoco repite el tutorial al cargar una partida existente.
			assert(change_scene_to_file("res://ui/seleccion_partidas.tscn") == OK)
			await _esperar_escena()
			current_scene.espacios.get_child(espacio - 1).get_node("Boton Partida").pressed.emit()
			await _esperar_escena()
			assert(current_scene.scene_file_path == SELECCION_PERSONAJE)
			assert(root.get_node("Progreso").cambiar_nivel(partidas.leer(espacio).escena) == OK)
		else:
			reloj.timeout.emit()
			assert(salida.visible and not salida.disabled)
			assert(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(salida.get_global_rect()))
			salida.pressed.emit()
		await _esperar_nivel("NivelOleda1")
		assert(current_scene.scene_file_path == partidas.ESCENAS_NIVEL[1])
		assert(partidas.espacio_activo == espacio)
		current_scene.process_mode = Node.PROCESS_MODE_DISABLED
		var jugador = _jugador_p1()
		jugador.global_position += Vector2(espacio * 32, 0)
		jugador.vida = espacio + 1
		if espacio == 1:
			posicion_guardada = jugador.global_position
		var ajustes = root.get_node("Ajustes")
		ajustes._pausar()
		assert(paused)
		var menu = ajustes.capa_pausa.get_child(0)
		for boton in menu._opciones_menu():
			assert(menu.get_global_rect().encloses(boton.get_global_rect()), "Un botón de pausa queda fuera de la pantalla.")
		menu._guardar_partida()
		await _esperar_fundido()
		assert(menu.mensaje.text == "PARTIDA %d GUARDADA." % espacio)
		assert(partidas.leer(espacio).jugadores[0].vida == espacio + 1)
		assert(partidas.leer(espacio).nombre == "Equipo %d" % espacio)
		assert(partidas.leer(espacio).nivel == 1 and partidas.leer(espacio).escena == partidas.ESCENAS_NIVEL[1])
		assert(partidas.leer(espacio).jugadores[0].prefijo == "p1")
		var guardado: Dictionary = partidas.leer(espacio)
		assert(partidas.crear(espacio) == ERR_ALREADY_EXISTS)
		assert(partidas.leer(espacio) == guardado)
		menu._salir()
		await _esperar_escena()
		assert(not paused)
		current_scene._jugar()
		await _esperar_escena()
	assert(not FileAccess.file_exists("user://partidas/partida_4.cfg"))
	for cartel in current_scene.espacios.get_children():
		assert(cartel.get_node("Boton Partida").text == "JUGAR")
		assert(cartel.get_node("Boton Partida").get_theme_stylebox("normal").texture.resource_path.ends_with("boton_jugar_pixel.png"))
		assert(cartel.get_node("Boton Partida").tooltip_text.is_empty())
		assert(cartel.get_node("Nombre Equipo").visible)
		assert(cartel.get_node("Boton Eliminar").visible)
		assert(not cartel.get_node("Nombre Nuevo").visible)
	current_scene.espacios.get_child(0).get_node("Boton Partida").pressed.emit()
	await _esperar_escena()
	assert(current_scene.scene_file_path == SELECCION_PERSONAJE)
	# Entrar al nivel guardado restaura la posición y la vida de cada jugador.
	root.get_node("Progreso").reiniciar()
	assert(root.get_node("Progreso").cambiar_nivel(partidas.leer(1).escena) == OK)
	await _esperar_nivel("NivelOleda1")
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	var jugador = _jugador_p1()
	assert(jugador.global_position == posicion_guardada)
	assert(jugador.vida == 2)
	jugador.global_position.x = current_scene.camara.limit_right - 10
	assert(partidas.guardar_actual() == OK)
	var avance_maximo: int = partidas.leer(1).avance
	assert(avance_maximo >= 99)
	jugador.global_position = posicion_guardada
	assert(partidas.guardar_actual() == OK)
	assert(partidas.leer(1).avance == avance_maximo, "Retroceder no pierde el avance alcanzado.")
	# Un guardado anterior sin los tres campos nuevos sigue siendo válido.
	var antiguo := ConfigFile.new()
	assert(antiguo.load("user://partidas/partida_2.cfg") == OK)
	for campo in ["nombre", "nivel", "avance", "tutorial_pendiente"]:
		antiguo.erase_section_key("partida", campo)
	assert(antiguo.save("user://partidas/partida_2.cfg") == OK)
	assert(partidas.leer(2).nombre == "Equipo 2")
	assert(partidas.leer(2).nivel == 1 and partidas.leer(2).avance == 0)
	assert(not partidas.leer(2).tutorial_pendiente, "Las partidas anteriores no deben entrar al tutorial.")
	# La muerte no puede reemplazar el último guardado válido.
	jugador.vida = 0
	assert(partidas.guardar_actual() == ERR_UNAVAILABLE)
	assert(partidas.leer(1).jugadores[0].vida == 2)
	assert(partidas.leer(2).jugadores[0].vida == 3)
	assert(partidas.leer(3).jugadores[0].vida == 4)
	var corrupto := ConfigFile.new()
	corrupto.set_value("partida", "version", 999)
	assert(corrupto.save("user://partidas/partida_3.cfg") == OK)
	assert(partidas.leer(3).is_empty())
	assert(partidas.crear(3) == ERR_ALREADY_EXISTS)
	assert(partidas.abrir(3) == ERR_FILE_CORRUPT)
	assert(change_scene_to_file("res://ui/seleccion_partidas.tscn") == OK)
	await _esperar_escena()
	assert(current_scene.espacios.get_child(2).get_node("Boton Partida").disabled)
	assert(current_scene.espacios.get_child(2).get_node("Detalle Partida").text == "ARCHIVO DAÑADO")
	var cancelar := InputEventAction.new()
	cancelar.action = "ui_cancel"
	cancelar.pressed = true
	var primera: Dictionary = partidas.leer(1)
	var segunda: Dictionary = partidas.leer(2)
	current_scene.espacios.get_child(0).get_node("Boton Eliminar").pressed.emit()
	await _esperar_fundido()
	assert(current_scene.confirmacion.visible)
	assert(current_scene.get_viewport().gui_get_focus_owner().name == "Boton Cancelar")
	assert(partidas.leer(1) == primera, "La X debe pedir confirmación antes de borrar.")
	current_scene._seleccionar(2)
	assert(current_scene.scene_file_path == "res://ui/seleccion_partidas.tscn")
	current_scene._unhandled_input(cancelar)
	await _esperar_fundido()
	assert(not current_scene.confirmacion.visible and partidas.leer(1) == primera)
	# También se puede liberar un espacio cuyo archivo esté dañado.
	current_scene.espacios.get_child(2).get_node("Boton Eliminar").pressed.emit()
	await _esperar_fundido()
	current_scene.get_node("Confirmar Borrado/Panel Borrado/Boton Eliminar").pressed.emit()
	await _esperar_fundido()
	assert(not partidas.existe(3))
	assert(current_scene.espacios.get_child(2).get_node("Boton Partida").text == "CREAR")
	assert(not current_scene.espacios.get_child(2).get_node("Boton Eliminar").visible)
	assert(current_scene.espacios.get_child(2).get_node("Nombre Nuevo").visible)
	assert(partidas.leer(1) == primera and partidas.leer(2) == segunda)
	partidas.espacio_activo = 1
	partidas.estado_pendiente = primera
	current_scene.espacios.get_child(0).get_node("Boton Eliminar").pressed.emit()
	await _esperar_fundido()
	current_scene.get_node("Confirmar Borrado/Panel Borrado/Boton Eliminar").pressed.emit()
	await _esperar_fundido()
	assert(not partidas.existe(1))
	assert(partidas.espacio_activo == 0 and partidas.estado_pendiente.is_empty())
	assert(partidas.leer(2) == segunda, "Eliminar una partida no debe alterar las demás.")
	assert(partidas.crear(1, "Equipo nuevo") == OK)
	assert(partidas.leer(1).nombre == "Equipo nuevo")
	current_scene._unhandled_input(cancelar)
	await _esperar_escena()
	assert(current_scene.scene_file_path == "res://ui/menu_principal.tscn")
	assert(not paused)
	for espacio in range(1, 4):
		DirAccess.remove_absolute("user://partidas/partida_%d.cfg" % espacio)
	print("PASS: carteles editables, creación, carga, progreso, borrado confirmado, cancelación y conservación de otras partidas.")
	quit()
