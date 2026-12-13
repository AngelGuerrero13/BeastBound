extends Node2D

@export_file("*.tscn") var siguiente_nivel: String = "" 

@onready var camara: Camera2D = $"Camara Tutorial"
@onready var boton: Button = $"Interfaz Tutorial/Boton Avanzar"
@onready var mensaje: Label = $"Interfaz Tutorial/Estado Tutorial"
@onready var temporizador: Timer = $"Tiempo Practica"

@onready var spawner_jugadores = $PuntosSpawn

func _ready() -> void:
	spawner_jugadores.generar_jugadores()
	if boton:
		boton.disabled = true
		boton.hide()
		
	if temporizador and not temporizador.timeout.is_connected(_habilitar_salida):
		temporizador.timeout.connect(_habilitar_salida)

	if temporizador and temporizador.is_stopped():
		temporizador.start()
	# Mismo orden que en los niveles: jugadores, luego el nivel y al final la cámara.
	process_priority = 10
	camara.process_priority = 20

func _process(_delta: float) -> void:
	if not camara.is_current():
		camara.make_current()
	_actualizar_objetivo()
	if temporizador and not temporizador.is_stopped():
		var segundos := ceili(temporizador.time_left)
		mensaje.text = "Practica tus habilidades: %02d:%02d" % [floori(segundos / 60.0), segundos % 60]

## La cámara sigue el punto medio de todos los jugadores vivos (camara_nivel.gd).
func _actualizar_objetivo() -> void:
	var vivos: Array[Node2D] = []
	for j in get_tree().get_nodes_in_group("Jugador"):
		if is_ancestor_of(j) and not j.is_queued_for_deletion() and j.vida > 0:
			vivos.append(j)
	camara.seguir(vivos)

func _habilitar_salida() -> void:
	if temporizador:
		temporizador.stop()
	if boton:
		boton.disabled = false
		boton.show()
	if mensaje:
		mensaje.text = "Puedes seguir practicando o avanzar al Nivel 1."


func _avanzar() -> void:
	if boton.disabled:
		return
	boton.disabled = true
	call_deferred("_cambiar_nivel")

func _cambiar_nivel() -> void:
	# Carga asíncrona del Nivel 1 conservando las estadísticas de los jugadores.
	var resultado := Progreso.cambiar_nivel(siguiente_nivel)
	if resultado != OK:
		boton.disabled = false
		mensaje.text = "No se pudo abrir el Nivel 1. Intenta de nuevo."
		push_error("No se pudo abrir el siguiente nivel: %s" % error_string(resultado))
