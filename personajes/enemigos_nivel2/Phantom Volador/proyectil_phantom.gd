extends "res://personajes/proyectil_base.gd"

## Orbe que lanza el Phantom Volador. De proyectil_base.gd hereda el daño al
## HitBox del jugador y su destrucción: al acertar, al recorrer distancia_maxima
## o al agotar tiempo_vida. Aquí además se destruye al salir de la pantalla,
## así ningún proyectil queda vivo en memoria.

@export var velocidad_giro: float = 6.0

@onready var imagen: Sprite2D = get_node_or_null("Imagen Proyectil")

func _physics_process(delta: float) -> void:
	super(delta)
	if imagen:
		imagen.rotation += velocidad_giro * delta

func _on_screen_exited() -> void:
	queue_free()
