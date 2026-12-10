extends Area2D
## Arena de combate reutilizable. Cuando un jugador vivo la toca, GestorOleadas
## mueve la cámara a su CentroCamara, la bloquea ahí, genera los enemigos y la
## suelta al despejarla.

signal zona_activada(zona: Area2D)

## Número de oleada del GestorOleadas que arranca esta zona (Oleada 1 = 1).
## 0 = arena independiente con los enemigos de la lista "Enemigos".
@export_range(0, 5) var oleada: int = 0
@export var enemigos: Array[PackedScene] = []
## Centro X donde se fija la cámara. Vacío = la posición de esta zona.
@export var centro_camara: Marker2D
## Puntos de aparición. Vacío = por fuera de los bordes de la pantalla,
## alternando izquierda y derecha. Con "Oleada" se usa su punto de spawn.
@export var puntos_spawn: Array[Marker2D] = []

var usada: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func centro_x() -> float:
	return centro_camara.global_position.x if centro_camara else global_position.x


static func es_jugador_vivo(body: Node) -> bool:
	if not body.is_in_group("Jugador"):
		return false
	if "es_jugador" in body and not body.es_jugador:
		return false
	if "vida" in body and body.vida <= 0:
		return false
	return true


## Hay un jugador vivo dentro ahora mismo (por si llegó antes de que tocara su oleada).
func tiene_jugador_dentro() -> bool:
	for body in get_overlapping_bodies():
		if es_jugador_vivo(body):
			return true
	return false


func _on_body_entered(body: Node2D) -> void:
	if usada or not es_jugador_vivo(body):
		return
	usada = true
	zona_activada.emit.call_deferred(self)
