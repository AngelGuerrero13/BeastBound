extends Control

## Rutas en el mismo orden que los marcadores. Cada escena se carga al confirmar su botón.
@export_file("*.tscn") var rutas_niveles: Array[String] = []

@onready var marcadores: Node = $"Encuadre/Tablero/Marcadores"

var indice_actual: int = 0
var escala_anterior: Window.ContentScaleMode
var ajuste_anterior: Window.ContentScaleStretch
var escala_activa := false


func _ready() -> void:
	for indice in marcadores.get_child_count():
		var boton := marcadores.get_child(indice) as Button
		var ruta := _ruta_nivel(indice)
		boton.disabled = ruta.is_empty() or not ResourceLoader.exists(ruta, "PackedScene")
		var icono := boton.get_node("Icono") as AnimatedSprite2D
		icono.self_modulate = Color(0.62, 0.62, 0.62) if boton.disabled else Color.WHITE
		boton.focus_entered.connect(_seleccionar.bind(indice))
		boton.pressed.connect(_abrir.bind(indice))
	visibility_changed.connect(_al_mostrar)
	_al_mostrar()


func _al_mostrar() -> void:
	if not is_visible_in_tree():
		return
	if not escala_activa:
		var ventana := get_window()
		escala_anterior = ventana.content_scale_mode
		ajuste_anterior = ventana.content_scale_stretch
		# El mapa se dibuja a la resolución de pantalla; los niveles conservan su escala.
		ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		ventana.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		escala_activa = true
	marcadores.get_child(indice_actual).grab_focus()


func _exit_tree() -> void:
	if escala_activa:
		var ventana := get_window()
		ventana.content_scale_mode = escala_anterior
		ventana.content_scale_stretch = ajuste_anterior


func _unhandled_input(event: InputEvent) -> void:
	for prefijo in ["p1", "p2", "p3", "p4"]:
		if event.is_action_pressed(prefijo + "_unirse"):
			get_viewport().set_input_as_handled()
			entrar_al_nivel()
			return


func _seleccionar(indice: int) -> void:
	indice_actual = indice


func _abrir(indice: int) -> void:
	_seleccionar(indice)
	entrar_al_nivel()


func _ruta_nivel(indice: int) -> String:
	if indice < 0 or indice >= rutas_niveles.size():
		return ""
	return rutas_niveles[indice]


func entrar_al_nivel() -> void:
	var destino := _ruta_nivel(indice_actual)
	if destino.is_empty():
		return
	Fundidos.pasar(_cargar_nivel.bind(destino))


func _cargar_nivel(destino: String) -> void:
	if Progreso.cambiar_nivel(destino) != OK:
		push_warning("No se pudo abrir " + destino)
