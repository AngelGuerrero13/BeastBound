extends Control

signal jugador_salio(prefijo)
signal jugador_listo(prefijo, esta_listo, indice_personaje)

# --- ESTADOS Y DATOS ---
enum Estado { ESPERANDO, SELECCIONANDO, LISTO }
var estado_actual = Estado.ESPERANDO
var indice_personaje_actual = 0

var prefijo_input = ""
var device_id = -1

const PERSONAJES := [
	"Mapache\nTanque",
	"Croakus\nMago",
	"Nutria\nGuerrero",
	"Ratón\nTirador",
]
@export var portadas: Array[Texture2D]

const TIEMPO_GIRO := 0.24
var personajes_disponibles: Array[int] = []
var posicion_ruleta := 0.0
var destino_ruleta := 0
var giro: Tween

# Contenedor del botón
@onready var contenedor_unirse = $ContenedorUnirse
@onready var animacion_boton = $ContenedorUnirse/IconoBoton/AnimacionBotones

@onready var contenedor_listo = $ContenedorListo
@onready var animacion_listo = $ContenedorListo/IconoBoton/AnimacionBotones

# Elementos del personaje
@onready var vista_personaje = $VistaPersonaje
@onready var ruleta: Control = $VistaPersonaje/Ruleta
@onready var imagen_pj: TextureRect = $VistaPersonaje/Ruleta/Portada
@onready var portada_siguiente: TextureRect = $"VistaPersonaje/Ruleta/Portada siguiente"
@onready var nombre_pj = $VistaPersonaje/MarcoNombre/Nombre
@onready var efecto_listo: Control = $"Efecto Listo"
@onready var animacion_confirmacion: AnimationPlayer = $"Animacion Listo"
@onready var sonido_confirmacion: AudioStreamPlayer = $"Sonido Listo"
@onready var flecha_arriba = $VistaPersonaje/FlechaArriba
@onready var flecha_abajo = $VistaPersonaje/FlechaAbajo

func _ready():
	animacion_boton.play("teclado")
	animacion_listo.play("teclado")
	Input.joy_connection_changed.connect(_al_cambiar_conexion_mando)
	actualizar_disponibles([])

func iniciar_jugador(prefijo: String, device: int):
	prefijo_input = prefijo
	device_id = device
	estado_actual = Estado.SELECCIONANDO
	
	if device != -1:
		_actualizar_icono(device)
		
	else:
		animacion_boton.play("teclado")
		animacion_listo.play("teclado")
		
	actualizar_ui()

func _input(event):
	if estado_actual == Estado.ESPERANDO or prefijo_input == "":
		return
		
	if event is InputEventKey and device_id == -1:
		animacion_boton.play("teclado")
		animacion_listo.play("teclado")
	elif (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.device == device_id:
		_actualizar_icono(event.device)

	match estado_actual:
		Estado.SELECCIONANDO:
			if event.is_action_pressed(prefijo_input + "_arriba"):
				_girar_ruleta(-1)
				
			elif event.is_action_pressed(prefijo_input + "_abajo"):
				_girar_ruleta(1)
				
			elif event.is_action_pressed(prefijo_input + "_unirse"):
				if not personajes_disponibles.has(indice_personaje_actual):
					return
				_confirmar_personaje()
				
			elif event.is_action_pressed(prefijo_input + "_volver"):
				get_viewport().set_input_as_handled()
				estado_actual = Estado.ESPERANDO
				jugador_salio.emit(prefijo_input)
				prefijo_input = ""
				actualizar_ui()
				
		Estado.LISTO:
			if event.is_action_pressed(prefijo_input + "_volver"):
				get_viewport().set_input_as_handled()
				volver_a_elegir()


func volver_a_elegir(notificar := true) -> void:
	if estado_actual != Estado.LISTO:
		return
	estado_actual = Estado.SELECCIONANDO
	if notificar:
		jugador_listo.emit(prefijo_input, false, 0)
	actualizar_ui()


func _confirmar_personaje() -> void:
	estado_actual = Estado.LISTO
	actualizar_ui()
	efecto_listo.show()
	animacion_confirmacion.play(&"Confirmar")
	animacion_confirmacion.advance(0.0)
	sonido_confirmacion.play()
	jugador_listo.emit(prefijo_input, true, indice_personaje_actual)


# --- FUNCIONES DE INTERFAZ Y MANDOS ---
func actualizar_disponibles(personajes_reservados: Array) -> void:
	# La tarjeta confirmada se conserva en el panel de quien la eligió.
	if estado_actual == Estado.LISTO:
		return
	var disponibles: Array[int] = []
	for indice in PERSONAJES.size():
		if indice not in personajes_reservados:
			disponibles.append(indice)
	if disponibles == personajes_disponibles:
		return
	personajes_disponibles = disponibles
	if not personajes_disponibles.is_empty() and indice_personaje_actual not in personajes_disponibles:
		# Avanza en el orden de la rueda desde la tarjeta que acaba de reservarse.
		for paso in range(1, PERSONAJES.size()):
			var candidato := posmod(indice_personaje_actual + paso, PERSONAJES.size())
			if candidato in personajes_disponibles:
				indice_personaje_actual = candidato
				break
	actualizar_ui()


func _girar_ruleta(direccion: int) -> void:
	if personajes_disponibles.size() <= 1:
		return
	destino_ruleta += direccion
	indice_personaje_actual = personajes_disponibles[posmod(destino_ruleta, personajes_disponibles.size())]
	nombre_pj.text = PERSONAJES[indice_personaje_actual]
	if giro:
		giro.kill()
	giro = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	giro.tween_method(_dibujar_ruleta, posicion_ruleta, float(destino_ruleta), TIEMPO_GIRO)


func _dibujar_ruleta(posicion: float) -> void:
	posicion_ruleta = posicion
	var anterior := floori(posicion)
	var alto := ruleta.size.y
	imagen_pj.position.y = -(posicion - anterior) * alto
	portada_siguiente.position.y = imagen_pj.position.y + alto
	if estado_actual == Estado.LISTO:
		_asignar_portada(imagen_pj, indice_personaje_actual)
		portada_siguiente.hide()
	elif not personajes_disponibles.is_empty():
		var cantidad := personajes_disponibles.size()
		_asignar_portada(imagen_pj, personajes_disponibles[posmod(anterior, cantidad)])
		_asignar_portada(portada_siguiente, personajes_disponibles[posmod(anterior + 1, cantidad)])
		portada_siguiente.visible = cantidad > 1


func _asignar_portada(nodo: TextureRect, indice: int) -> void:
	var portada := portadas[indice]
	if nodo.texture != portada:
		nodo.texture = portada
	nodo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if portada.get_width() < 116 else CanvasItem.TEXTURE_FILTER_LINEAR


func actualizar_ui():
	if giro:
		giro.kill()
		giro = null
	destino_ruleta = maxi(0, personajes_disponibles.find(indice_personaje_actual))
	_dibujar_ruleta(float(destino_ruleta))
	contenedor_unirse.hide()
	vista_personaje.hide()
	contenedor_listo.hide()
	if estado_actual != Estado.LISTO and efecto_listo.visible:
		animacion_confirmacion.play(&"RESET")
		animacion_confirmacion.advance(0.0)
		sonido_confirmacion.stop()
		efecto_listo.hide()
	
	if estado_actual == Estado.ESPERANDO:
		contenedor_unirse.show()
		
	elif estado_actual == Estado.LISTO or not personajes_disponibles.is_empty():
		vista_personaje.show()
		nombre_pj.text = PERSONAJES[indice_personaje_actual]

		var eligiendo: bool = estado_actual == Estado.SELECCIONANDO
		contenedor_listo.visible = eligiendo
		flecha_arriba.visible = eligiendo and personajes_disponibles.size() > 1
		flecha_abajo.visible = flecha_arriba.visible


func _actualizar_icono(id_dispositivo: int):
	var nombre_mando = Input.get_joy_name(id_dispositivo).to_lower()
	if "ps4" in nombre_mando or "ps5" in nombre_mando or "sony" in nombre_mando or "dualshock" in nombre_mando or "dualsense" in nombre_mando:
		animacion_boton.play("ps")
		animacion_listo.play("ps")
	elif "nintendo" in nombre_mando or "switch" in nombre_mando or "joy-con" in nombre_mando or "pro controller" in nombre_mando:
		animacion_boton.play("switch")
		animacion_listo.play("switch")
	else:
		animacion_boton.play("xbox")
		animacion_listo.play("xbox")

func _al_cambiar_conexion_mando(device: int, connected: bool):
	if connected:
		_actualizar_icono(device)
	else:
		if Input.get_connected_joypads().size() == 0:
			animacion_boton.play("teclado")
