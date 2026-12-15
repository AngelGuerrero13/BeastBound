extends "res://personajes/proyectil_base.gd"

@export var velocidad_flecha: float = 320.0
## La flecha vuela a la altura del arco. También acierta a enemigos bajos (araña,
## hongo explosivo) que estén hasta esta distancia por debajo de ella.
@export var alcance_abajo: float = 12.0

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
	var desde := global_position
	if distancia_recorrida == 0.0 and is_instance_valid(tirador):
		# Nace delante del arco: revisa también el hueco hasta el tirador, o un
		# enemigo pegado a él quedaría detrás de la flecha sin recibirla.
		desde.x = tirador.global_position.x

	if _golpear_en_linea(desde, destino, true):
		return
	var abajo := Vector2(0.0, alcance_abajo)
	if _golpear_en_linea(desde + abajo, destino + abajo, false):
		return

	distancia_recorrida += global_position.distance_to(destino)
	global_position = destino
	if distancia_recorrida >= distancia_maxima:
		queue_free()

## Impacta con lo primero que haya en la línea. Devuelve true si la flecha se gastó.
## La línea baja no cuenta las áreas con daño propio (cuerpo y núcleo de Talus):
## en ellas importa el punto exacto al que se apunta.
func _golpear_en_linea(desde: Vector2, hasta: Vector2, principal: bool) -> bool:
	var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, collision_mask)
	consulta.collide_with_areas = true
	consulta.hit_from_inside = true
	var excluidos: Array[RID] = [get_rid()]
	if is_instance_valid(tirador):
		excluidos.append(tirador.get_rid())

	var espacio := get_world_2d().direct_space_state
	while true:
		consulta.exclude = excluidos
		var choque := espacio.intersect_ray(consulta)
		if choque.is_empty():
			return false
		if not choque.collider is Area2D:
			queue_free()
			return true

		if principal or not choque.collider.has_method("recibir_dano"):
			_on_area_entered(choque.collider)
			if is_queued_for_deletion():
				return true

		# Un área sin daño no detiene la flecha ni oculta al blanco que tiene detrás.
		excluidos.append(choque.rid)
	return false


func _on_area_entered(area: Area2D) -> void:
	if not is_queued_for_deletion():
		super._on_area_entered(area)
