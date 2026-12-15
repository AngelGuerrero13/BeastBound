extends "res://personajes/proyectil_base.gd"

@export var velocidad_flecha: float = 320.0

var tirador: CollisionObject2D
@onready var animacion: AnimatedSprite2D = get_node_or_null("Imagen Flecha")

func _ready() -> void:
	if animacion:
		animacion.play("volar")

func configurar_flecha(nuevo_tirador: CollisionObject2D, dir: Vector2, dano_modificado: int, es_de_jugador: bool = true) -> void:
	tirador = nuevo_tirador
	lanzador = nuevo_tirador
	super.configurar(dir, es_de_jugador, dano_modificado)
	velocidad = velocidad_flecha

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return

	tiempo_vida -= delta
	if tiempo_vida <= 0.0:
		queue_free()
		return

	var destino := global_position + direccion_vuelo * velocidad * delta
	var consulta := PhysicsRayQueryParameters2D.create(global_position, destino, collision_mask)
	consulta.collide_with_areas = true
	var excluidos: Array[RID] = [get_rid()]
	if is_instance_valid(tirador):
		excluidos.append(tirador.get_rid())

	var espacio := get_world_2d().direct_space_state
	while true:
		consulta.exclude = excluidos
		var choque := espacio.intersect_ray(consulta)
		if choque.is_empty():
			break
		if not choque.collider is Area2D:
			queue_free()
			return

		_on_area_entered(choque.collider)
		if is_queued_for_deletion():
			return

		# Un área sin daño no detiene la flecha ni oculta al blanco que tiene detrás.
		excluidos.append(choque.rid)

	distancia_recorrida += global_position.distance_to(destino)
	global_position = destino
	if distancia_recorrida >= distancia_maxima:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not is_queued_for_deletion():
		super._on_area_entered(area)
