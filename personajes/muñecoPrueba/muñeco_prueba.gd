extends "res://personajes/personajeBase/personaje_base.gd"

## Espantapájaros para practicar: recibe golpes de los jugadores, pero no ataca ni muere.

@onready var animaciones: AnimationPlayer = $"Animaciones Personaje"
## Su Wait Time son los segundos sin recibir golpes hasta recuperar toda la vida.
@onready var recuperacion: Timer = $"Tiempo Recuperacion"

func _ready() -> void:
	super()
	recuperacion.timeout.connect(_recuperar_vida)

func recibir_dano(cantidad: int) -> void:
	super(cantidad)
	_inclinar_al_lado_contrario()
	animaciones.stop()
	animaciones.play("golpe")
	recuperacion.start()

## Sin vida sigue en pie con la barra vacía y reaccionando a los golpes, hasta recuperarse.
func morir() -> void:
	vida = 0

func _recuperar_vida() -> void:
	vida = vida_maxima
	vida_cambiada.emit(vida)
	barra_vida_enemigo.value = vida

## El dibujo del golpe se inclina a la izquierda; se refleja si el jugador más cercano está a ese lado.
func _inclinar_al_lado_contrario() -> void:
	var cercano: Node2D = null
	for jugador: Node2D in get_tree().get_nodes_in_group("Jugador"):
		if cercano == null or global_position.distance_squared_to(jugador.global_position) \
				< global_position.distance_squared_to(cercano.global_position):
			cercano = jugador
	if cercano:
		# Con scale también se refleja el offset que mantiene fijo el poste.
		sprite.scale.x = -1.0 if cercano.global_position.x < global_position.x else 1.0
