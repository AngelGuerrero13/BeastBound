extends "res://personajes/enemigoBasico/enemigo_basico.gd"

@export var escena_proyectil: PackedScene
@export var altura_flote: float = 50.0 # Altura extra para mantenerse en el aire sobre el jugador

# 1. CORREGIDO: Nombre exacto de tu nodo Marker2D en la escena
@onready var punto_disparo: Marker2D = get_node_or_null("Origen Disparo")
@onready var offset_disparo_x: float = punto_disparo.position.x if punto_disparo else 0.0

# 2. IGNORAR GRAVEDAD: Anulamos la función del padre sin tocar _physics_process
func manejar_gravedad_y_salto(_delta: float) -> void:
	pass

# 3. IA DE VUELO: Dejamos que super() voltee el sprite y aplicamos movimiento libre en 2D
func manejar_movimiento() -> void:
	super()
	
	if jugador_objetivo and is_instance_valid(jugador_objetivo):
		# Mantiene el Origen Disparo siempre delante del Phantom al girar
		if punto_disparo and offset_disparo_x != 0.0:
			var lado = 1.0 if jugador_objetivo.global_position.x >= global_position.x else -1.0
			punto_disparo.position.x = abs(offset_disparo_x) * lado
			
		var distancia = global_position.distance_to(jugador_objetivo.global_position)
		# Se acerca hasta entrar bien dentro del rango de disparo (85%) y luego flota en el sitio
		if distancia > rango_ataque * 0.85:
			var destino = jugador_objetivo.global_position + Vector2(0, -altura_flote)
			velocity = global_position.direction_to(destino) * velocidad
		else:
			velocity = Vector2.ZERO
	else:
		velocity = Vector2.ZERO

# 4. ATAQUE A DISTANCIA: Instancia el proyectil usando el 'dano' y cooldown heredados
func ejecutar_ataque_normal(objetivo) -> void:
	puede_atacar_normal = false
	
	if escena_proyectil and is_instance_valid(objetivo):
		var proyectil = escena_proyectil.instantiate()
		var origen = punto_disparo.global_position if punto_disparo else global_position
		
		proyectil.global_position = origen
		proyectil.direccion = origen.direction_to(objetivo.global_position)
		proyectil.dano = dano
		
		# Se agrega a la escena principal para que el proyectil sea independiente del enemigo
		get_tree().current_scene.add_child(proyectil)
		
	await get_tree().create_timer(tiempo_recarga_normal).timeout
	puede_atacar_normal = true
