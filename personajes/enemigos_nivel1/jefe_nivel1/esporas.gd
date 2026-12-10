
extends Area2D

# CONFIGURACIÓN
@export var velocidad: float = 35.0
@export var dano: int = 1
@export var tiempo_vida: float = 8.0
@export var intervalo_dano: float = 1.0

var direccion: Vector2 = Vector2.LEFT
var tiempo_transcurrido: float = 0.0

var cooldowns_jugadores: Dictionary = {}

@onready var animacion: AnimatedSprite2D = $AnimacionEsporas


func _ready() -> void:

	animacion.sprite_frames.set_animation_loop("nube", true)
	animacion.play("nube")

	monitoring = true
	monitorable = true


func _physics_process(delta: float) -> void:

	tiempo_transcurrido += delta

	if tiempo_transcurrido >= tiempo_vida:
		queue_free()
		return

	# Desplazamiento lento de la nube.
	global_position += direccion.normalized() * velocidad * delta

	# Reducir progresivamente la velocidad.
	velocidad = move_toward(velocidad, 8.0, 5.0 * delta)

	# Actualizar tiempos de daño individuales.
	for id in cooldowns_jugadores.keys():

		cooldowns_jugadores[id] -= delta

		if cooldowns_jugadores[id] <= 0.0:
			cooldowns_jugadores.erase(id)

	# Detectar cuerpos de jugadores.
	for cuerpo in get_overlapping_bodies():
		aplicar_dano(cuerpo)

	# Detectar HitBox de jugadores.
	for area in get_overlapping_areas():

		var personaje = area.get_parent()

		aplicar_dano(personaje)

	# Desvanecer la nube durante su último segundo.
	if tiempo_transcurrido >= tiempo_vida - 1.0:

		modulate.a = clampf(
			tiempo_vida - tiempo_transcurrido,
			0.0,
			1.0
		)


func aplicar_dano(personaje: Node) -> void:

	if not is_instance_valid(personaje):
		return

	if personaje.is_queued_for_deletion():
		return

	if not personaje.is_in_group("Jugador"):
		return

	if not personaje.has_method("recibir_dano"):
		return

	if "vida" in personaje and personaje.vida <= 0:
		return

	var id = personaje.get_instance_id()

	if cooldowns_jugadores.has(id):
		return

	cooldowns_jugadores[id] = intervalo_dano

	personaje.recibir_dano(dano)

	print("Esporas dañaron a ", personaje.name,
		" por ", dano, " de daño.")
