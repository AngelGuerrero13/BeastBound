extends Control

const SELECCION_PARTIDAS := "res://ui/seleccion_partidas.tscn"
const SELECCION_PERSONAJES := "res://ui/seleccion_personaje/seleccion_personaje.tscn"
const MAPA := "res://ui/Mapa/mapa_mundo.tscn"

@export var modo_pausa := false
@export_range(1.0, 30.0, 0.5) var duracion_introduccion := 7.0

@onready var botones: VBoxContainer = $"Centro Menu/Margen Interior/Botones Menu"
@onready var modal: ColorRect = $"Ventanas Menu"
@onready var contenido: VBoxContainer = $"Ventanas Menu/Centro Ventana/Panel Ventana/Margen Interior/Contenido Ventana"
@onready var mensaje: Label = $"Estado Partida"

var boton_anterior: Control
var ventana_actual := ""
@onready var panel_ajustes = contenido.get_node("Ajustes")
@onready var libro_ajustes = $"Libro Ajustes"
var introduccion_activa := false
var mostrando_menu := false
var progreso_introduccion := 0.0
var animacion_introduccion: Tween
var animacion_menu: Tween


func _ready() -> void:
	panel_ajustes.cerrar_solicitado.connect(_terminar_cierre_modal)
	libro_ajustes.cerrar_solicitado.connect(_terminar_cierre_modal)
	contenido.get_node("Creditos/Boton Volver").pressed.connect(_cerrar_modal)
	_boton_menu("Jugar").pressed.connect(_jugar)
	_boton_menu("Ajustes").pressed.connect(_ajustes)
	_boton_menu("Creditos").pressed.connect(_creditos)
	_boton_menu("Salir").pressed.connect(_salir)
	_boton_menu("GuardarPartida").pressed.connect(_guardar_partida)
	_boton_menu("GuardarPartida").visible = modo_pausa
	var reiniciar := botones.get_node("Boton Reiniciar Nivel") as BaseButton
	reiniciar.pressed.connect(_reiniciar_nivel)
	var escena_actual := get_tree().current_scene
	var en_nivel := modo_pausa and Progreso.puede_reiniciar_nivel()
	var en_mapa := modo_pausa and escena_actual != null and escena_actual.scene_file_path == MAPA
	reiniciar.visible = en_nivel
	var personajes := _boton_menu("Personajes")
	var mapa := _boton_menu("Mapa")
	var mostrar_personajes := en_nivel or en_mapa
	personajes.get_parent().visible = mostrar_personajes
	mapa.get_parent().visible = en_nivel
	personajes.pressed.connect(_salir_al_selector.bind(SELECCION_PERSONAJES))
	mapa.pressed.connect(_salir_al_selector.bind(MAPA))
	if mostrar_personajes:
		var salir := _boton_menu("Salir")
		var ajustes := _boton_menu("Ajustes")
		salir.focus_neighbor_right = salir.get_path_to(personajes)
		ajustes.focus_neighbor_left = ajustes.get_path_to(mapa if en_nivel else personajes)
		if en_mapa:
			personajes.focus_neighbor_right = personajes.get_path_to(ajustes)
	if modo_pausa:
		$Fondo.hide()
		$"Sombra Pantalla".show()
		_boton_menu("Jugar").get_node("Texto Boton").text = "Continuar"
		_boton_menu("Jugar").get_node("Texto Boton").offset_left = 0.0
		_boton_menu("Jugar").get_node("Icono Jugar").hide()
		_boton_menu("Salir").call("usar_frames", "inicio")
		_boton_menu("Salir").get_parent().get_node("Etiqueta Boton").text = "MENU"
		$"Ayuda Introduccion".hide()
		_boton_menu("Jugar").grab_focus()
		return
	resized.connect(_ajustar_imagen_introduccion)
	if Ajustes.introduccion_vista:
		progreso_introduccion = 1.0
		_ajustar_imagen_introduccion()
		$"Ayuda Introduccion".hide()
		_boton_menu("Jugar").grab_focus()
	else:
		_iniciar_introduccion()


func _boton_menu(nombre: String) -> BaseButton:
	return botones.find_child("Boton " + nombre.replace("GuardarPartida", "Guardar Partida"), true, false) as BaseButton


func _opciones_menu() -> Array[BaseButton]:
	var opciones: Array[BaseButton] = []
	for nodo in botones.find_children("*", "BaseButton", true, false):
		opciones.append(nodo as BaseButton)
	return opciones


func _iniciar_introduccion() -> void:
	introduccion_activa = true
	$"Centro Menu".hide()
	for boton in _opciones_menu():
		boton.disabled = true
	_ajustar_imagen_introduccion()
	animacion_introduccion = create_tween()
	animacion_introduccion.tween_interval(0.5)
	animacion_introduccion.tween_method(_actualizar_introduccion, 0.0, 1.0, duracion_introduccion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animacion_introduccion.tween_callback(_mostrar_menu)


func _actualizar_introduccion(progreso: float) -> void:
	progreso_introduccion = progreso
	_ajustar_imagen_introduccion()


func _ajustar_imagen_introduccion() -> void:
	var imagen: TextureRect = $"Fondo/Imagen Granja"
	var alto := maxf(size.y, size.x * imagen.texture.get_height() / float(imagen.texture.get_width()))
	imagen.size = Vector2(size.x, alto)
	imagen.position = Vector2(0, -(alto - size.y) * progreso_introduccion)


func _mostrar_menu() -> void:
	if mostrando_menu:
		return
	mostrando_menu = true
	_actualizar_introduccion(1.0)
	$"Ayuda Introduccion".hide()
	animacion_menu = create_tween().set_parallel(true)
	for nodo in [$"Centro Menu"]:
		nodo.modulate.a = 0.0
		nodo.show()
		animacion_menu.tween_property(nodo, "modulate:a", 1.0, 0.65)
	animacion_menu.chain().tween_callback(_habilitar_menu)


func _habilitar_menu() -> void:
	introduccion_activa = false
	Ajustes.introduccion_vista = true
	for boton in _opciones_menu():
		boton.disabled = false
	_boton_menu("Jugar").grab_focus()


func _input(event: InputEvent) -> void:
	if not introduccion_activa:
		return
	var clic: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if clic or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not mostrando_menu:
			animacion_introduccion.kill()
			_mostrar_menu()


func _unhandled_input(event: InputEvent) -> void:
	if Fundidos.ocupado:
		get_viewport().set_input_as_handled()
		return
	# En la pausa, Start (o Escape) también la cierra, igual que Volver.
	if (event.is_action_pressed("ui_cancel") or (modo_pausa and event.is_action_pressed("pausa"))) and not event.is_echo():
		get_viewport().set_input_as_handled()
		if modal.visible or libro_ajustes.visible:
			_cerrar_modal()
		elif modo_pausa:
			_jugar()


func _jugar() -> void:
	if modo_pausa:
		Fundidos.pasar(hide, Fundidos.Tipo.ACCION, Ajustes.reanudar)
	else:
		_cambiar_escena(SELECCION_PARTIDAS)


func _salir_al_selector(ruta: String) -> void:
	_cambiar_escena(ruta, true)


func _reiniciar_nivel() -> void:
	Fundidos.pasar(_reiniciar_con_fundido)


func _reiniciar_con_fundido() -> void:
	var resultado := Progreso.reiniciar_nivel()
	if resultado != OK:
		mensaje.text = "NO SE PUDO REINICIAR EL NIVEL. ERROR: %s" % resultado


func _guardar_partida() -> void:
	Fundidos.pasar(_guardar_y_avisar, Fundidos.Tipo.ACCION)


func _guardar_y_avisar() -> void:
	var resultado := Partidas.guardar_actual()
	if resultado == OK:
		mensaje.text = "PARTIDA %d GUARDADA." % Partidas.espacio_activo
	elif resultado == ERR_UNCONFIGURED:
		mensaje.text = "ABRE UNA PARTIDA DESDE JUGAR PARA PODER GUARDARLA."
	elif resultado == ERR_UNAVAILABLE:
		mensaje.text = "NO PUEDES GUARDAR SIN UN PERSONAJE CON VIDA."
	else:
		mensaje.text = "NO SE PUDO GUARDAR LA PARTIDA. INTENTA DE NUEVO."


func _cambiar_escena(ruta: String, guardar_equipo := false) -> void:
	Fundidos.pasar(_abrir_escena.bind(ruta, guardar_equipo))


func _abrir_escena(ruta: String, guardar_equipo: bool) -> void:
	# Las estadísticas de la sesión acompañan al equipo al cambiar de selector.
	if guardar_equipo:
		Progreso.guardar_jugadores()
	var resultado := Ajustes.cambiar_escena(ruta)
	if resultado != OK:
		mensaje.text = "NO SE PUDO ABRIR LA ESCENA. ERROR: %s" % resultado
		_boton_menu("Jugar").grab_focus()


func _abrir_modal(ventana: String) -> void:
	boton_anterior = get_viewport().gui_get_focus_owner()
	ventana_actual = ventana
	for panel in contenido.get_children():
		panel.visible = panel.name == ventana
	# El teclado queda dentro de la ventana, sin activar botones del fondo.
	for boton in _opciones_menu():
		boton.focus_mode = Control.FOCUS_NONE
	modal.show()


func _cerrar_modal() -> void:
	if ventana_actual == "Libro Ajustes":
		libro_ajustes.guardar_y_cerrar()
	elif ventana_actual == "Ajustes":
		panel_ajustes.guardar_y_cerrar()
	else:
		_terminar_cierre_modal()


func _terminar_cierre_modal() -> void:
	Fundidos.pasar(_ocultar_modal, Fundidos.Tipo.VENTANA)


func _ocultar_modal() -> void:
	modal.hide()
	libro_ajustes.hide()
	ventana_actual = ""
	for boton in _opciones_menu():
		boton.focus_mode = Control.FOCUS_ALL
	if is_instance_valid(boton_anterior):
		boton_anterior.grab_focus()


func _ajustes() -> void:
	Fundidos.pasar(_mostrar_ajustes, Fundidos.Tipo.VENTANA)


func _mostrar_ajustes() -> void:
	if modo_pausa:
		_abrir_modal("Ajustes")
		panel_ajustes.abrir()
	else:
		boton_anterior = get_viewport().gui_get_focus_owner()
		ventana_actual = "Libro Ajustes"
		for boton in _opciones_menu():
			boton.focus_mode = Control.FOCUS_NONE
		libro_ajustes.show()
		libro_ajustes.abrir()


func _creditos() -> void:
	Fundidos.pasar(_mostrar_creditos, Fundidos.Tipo.VENTANA)


func _mostrar_creditos() -> void:
	_abrir_modal("Creditos")
	contenido.get_node("Creditos/Boton Volver").grab_focus()


func _salir() -> void:
	if modo_pausa:
		# Volver directamente al menú también al probar el nivel con F6.
		Ajustes.introduccion_vista = true
		_cambiar_escena(Ajustes.MENU)
	else:
		Fundidos.pasar(get_tree().quit)
