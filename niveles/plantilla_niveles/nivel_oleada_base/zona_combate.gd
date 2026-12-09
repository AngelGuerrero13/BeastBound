extends Area2D
## Arena de combate reutilizable. Cuando un jugador vivo la cruza, GestorOleadas
## bloquea la cámara en ella, genera sus enemigos y la suelta al despejarla.

signal zona_activada(zona: Area2D)

@export var enemigos: Array[PackedScene] = []
## Centro X donde se fija la cámara. Vacío = la posición de esta zona.
@export var centro_camara: Marker2D
## Puntos de aparición. Vacío = por fuera de los bordes de la pantalla,
## alternando izquierda y derecha.
@export var puntos_spawn: Array[Marker2D] = []

var usada: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func centro_x() -> float:
	return centro_camara.global_position.x if centro_camara else global_position.x


func _on_body_entered(body: Node2D) -> void:
	if usada or not body.is_in_group("Jugador"):
		return
	if "es_jugador" in body and not body.es_jugador:
		return
	if "vida" in body and body.vida <= 0:
		return
	usada = true
	zona_activada.emit.call_deferred(self)
