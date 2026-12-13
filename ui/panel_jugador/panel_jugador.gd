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
	"Sapo\nMago",
	"Nutria\nGuerrero",
	"Ratón\nTirador",
]
@export var portadas: Array[Texture2D]

const TIEMPO_GIRO := 0.24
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
@onready var mensaje_listo: Label = $ContenedorListo/MensajeListo
@onready var icono_listo: Control = $ContenedorListo/IconoBoton
@onready var flecha_arriba = $VistaPersonaje/FlechaArriba
@onready var flecha_abajo = $VistaPersonaje/FlechaAbajo

func _ready():
	animacion_boton.play("teclado")
	animacion_listo.play("teclado")
	Input.joy_connection_changed.connect(_al_cambiar_conexion_mando)
	actualizar_ui()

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
				estado_actual = Estado.LISTO
				jugador_listo.emit(prefijo_input, true, indice_personaje_actual)
				actualizar_ui()
				
			elif event.is_action_pressed(prefijo_input + "_volver"):
				estado_actual = Estado.ESPERANDO
				jugador_salio.emit(prefijo_input)
				prefijo_input = ""
				actualizar_ui()
				
		Estado.LISTO:
			if event.is_action_pressed(prefijo_input + "_volver"):
				estado_actual = Estado.SELECCIONANDO
				jugador_listo.emit(prefijo_input, false, 0)
				actualizar_ui()

# --- FUNCIONES DE INTERFAZ Y MANDOS ---
func _girar_ruleta(direccion: int) -> void:
	destino_ruleta += direccion
	indice_personaje_actual = posmod(destino_ruleta, PERSONAJES.size())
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
	_asignar_portada(imagen_pj, posmod(anterior, PERSONAJES.size()))
	_asignar_portada(portada_siguiente, posmod(anterior + 1, PERSONAJES.size()))


func _asignar_portada(nodo: TextureRect, indice: int) -> void:
	var portada := portadas[indice]
	if nodo.texture != portada:
		nodo.texture = portada
	nodo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if portada.get_width() < 116 else CanvasItem.TEXTURE_FILTER_LINEAR


func actualizar_ui():
	if giro:
		giro.kill()
		giro = null
	destino_ruleta = indice_personaje_actual
	_dibujar_ruleta(float(destino_ruleta))
	contenedor_unirse.hide()
	vista_personaje.hide()
	contenedor_listo.hide()
	
	if estado_actual == Estado.ESPERANDO:
		contenedor_unirse.show()
		
	elif estado_actual == Estado.SELECCIONANDO or estado_actual == Estado.LISTO:
		vista_personaje.show()
		nombre_pj.text = PERSONAJES[indice_personaje_actual]

		var eligiendo: bool = estado_actual == Estado.SELECCIONANDO
		contenedor_listo.show()
		mensaje_listo.text = "Confirmar" if eligiendo else "Listo"
		icono_listo.visible = eligiendo
		flecha_arriba.visible = eligiendo
		flecha_abajo.visible = eligiendo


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
