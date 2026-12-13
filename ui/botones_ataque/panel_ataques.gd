extends PanelContainer

## Cuadro "Ataques": muestra el botón de cada ataque según el último control usado
## (teclado y ratón, Xbox, PlayStation o Switch), como en la selección de personaje.

## Nodo dentro de Ataques -> final del nombre de su acción en el mapa de controles.
const ACCIONES := {"Normal": "_ataque_normal", "Cargado": "_ataque_cargado", "Definitiva": "_ataque_definitivo"}
## Inclinación mínima del stick: el roce de un mando apoyado no cambia los iconos.
const STICK_MINIMO := 0.5
## Teclas y botones miden 16 px de alto: al doble igualan al ratón y cabe su letra a tamaño exacto.
const ESCALA_BOTON := 2.0

@onready var ataques: HBoxContainer = $Ataques

func _ready() -> void:
	Input.joy_connection_changed.connect(_al_cambiar_conexion)
	_mostrar_inicial()

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		_mostrar_teclado()
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) >= STICK_MINIMO):
		_mostrar_mando(event.device)

func _al_cambiar_conexion(_dispositivo: int, _conectado: bool) -> void:
	_mostrar_inicial()

func _mostrar_inicial() -> void:
	var mandos := Input.get_connected_joypads()
	if mandos.is_empty():
		_mostrar_teclado()
	else:
		_mostrar_mando(mandos[0])

func _mostrar_mando(dispositivo: int) -> void:
	var tipo := tipo_mando(Input.get_joy_name(dispositivo))
	for ataque: String in ACCIONES:
		_poner_icono(ataque, tipo + " " + ataque.to_lower())

## Lee los controles actuales, así respeta las teclas cambiadas en Ajustes.
func _mostrar_teclado() -> void:
	# En el teclado juegan P1 y P2; si P1 no participa, se muestran las teclas de P2.
	var activos: Dictionary = Ajustes.jugadores_seleccionados
	var prefijo := "p2" if activos.has("p2") and not activos.has("p1") else "p1"
	for ataque: String in ACCIONES:
		var entrada := _entrada_teclado(prefijo + ACCIONES[ataque])
		if entrada == null:
			ataques.get_node(ataque).hide() # sin tecla asignada
		elif entrada is InputEventMouseButton and entrada.button_index == MOUSE_BUTTON_LEFT:
			_poner_icono(ataque, "clic izquierdo")
		elif entrada is InputEventMouseButton and entrada.button_index == MOUSE_BUTTON_RIGHT:
			_poner_icono(ataque, "clic derecho")
		elif entrada is InputEventKey and KEY_CTRL in [entrada.keycode, entrada.physical_keycode]:
			_poner_icono(ataque, "ctrl")
		else:
			var tecla := _nombre_entrada(entrada)
			_poner_icono(ataque, "tecla corta" if tecla.length() == 1 else "tecla", tecla)

func _entrada_teclado(accion: String) -> InputEvent:
	for entrada in InputMap.action_get_events(accion):
		if entrada is InputEventKey or entrada is InputEventMouseButton:
			return entrada
	return null

func _nombre_entrada(entrada: InputEvent) -> String:
	if entrada is InputEventMouseButton:
		return "M%d" % entrada.button_index
	return OS.get_keycode_string(entrada.keycode if entrada.keycode else entrada.physical_keycode)

func _poner_icono(ataque: String, animacion: String, tecla := "") -> void:
	var grupo: Control = ataques.get_node(ataque)
	var texto: Label = grupo.get_node("Boton/Texto Tecla")
	grupo.show()
	var icono: AnimatedSprite2D = grupo.get_node("Boton/Icono")
	var escala := 1.0 if animacion.begins_with("clic") else ESCALA_BOTON
	var ancho := ceilf(icono.sprite_frames.get_frame_texture(animacion, 0).get_width() * escala)
	icono.scale = Vector2(escala, escala)
	icono.play(animacion)
	# El hueco se ajusta al dibujo, siempre en píxeles enteros.
	var hueco: Control = grupo.get_node("Boton")
	hueco.custom_minimum_size.x = ancho
	icono.position.x = ancho * 0.5
	texto.text = tecla
	texto.visible = tecla != ""

static func tipo_mando(nombre_mando: String) -> String:
	var nombre := nombre_mando.to_lower()
	for marca in ["ps3", "ps4", "ps5", "sony", "playstation", "dualshock", "dualsense"]:
		if marca in nombre:
			return "ps"
	for marca in ["nintendo", "switch", "joy-con", "pro controller"]:
		if marca in nombre:
			return "switch"
	return "xbox"
