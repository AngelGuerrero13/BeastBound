extends "res://personajes/enemigoBasico/enemigo_basico.gd"

@export var velocidad_embestida: float = 600.0 
@export var distancia_activacion_embestida: float = 170.0
@export var tiempo_recarga_embestida: float = 4.0
@export var duracion_aturdimiento: float = 1.0
@export var multiplicador_dano_embestida: float = 2.0

var esta_embistiendo: bool = false
var direccion_embestida: Vector2 = Vector2.ZERO
var jugadores_golpeados: Array = []

@onready var _animaciones: AnimationPlayer = $"Animaciones Personaje"
@onready var _golpe: AudioStreamPlayer2D = $Golpe
@onready var _preparacion: AudioStreamPlayer2D = $Preparacion
@onready var _embestida: AudioStreamPlayer2D = $Embestida
@onready var hitbox_frontal: CollisionShape2D = $AreaEmbestida/HitboxFrontal

## Distancia del golpe de embestida al centro; va delante de la dirección de carga.
var _alcance_embestida: float

func _ready() -> void:
	super()
	if hitbox_frontal:
		_alcance_embestida = absf(hitbox_frontal.position.x)
		hitbox_frontal.set_deferred("disabled", true)

func _physics_process(delta: float) -> void:
	super(delta)
	# Las acciones terminan su secuencia aunque el enemigo esté quieto.
	if esta_embistiendo or (_animaciones.is_playing() and _animaciones.current_animation != &"Marcha"):
		return
	if not velocity.is_zero_approx():
		if _animaciones.current_animation != &"Marcha":
			_animaciones.play(&"Marcha")
	else:
		if _animaciones.is_playing():
			_animaciones.stop()
		sprite.frame = 8 # Pose original del PNG.

func decidir_ataque(distancia: float) -> String:
	if esta_embistiendo:
		return ""
	
	if en_alcance_melee() and puede_atacar_normal:
		return "ataque_normal"
	
	if distancia <= distancia_activacion_embestida and not en_alcance_melee() and habilidad_disponible("embestida"):
		return "embestida"
		
	return ""

func iniciar_ataque(ataque: String) -> void:
	if ataque == "embestida":
		iniciar_embestida()
	elif ataque == "ataque_normal":
		iniciar_ataque_lento()

func mover_hacia_objetivo(distancia: float) -> void:
	if esta_embistiendo:
		velocity = direccion_embestida * velocidad_embestida
	else:
		super(distancia)

func iniciar_embestida() -> void:
	esta_embistiendo = true
	_animaciones.play(&"Preparacion")
	_preparacion.play()
	jugadores_golpeados.clear()
	aplicar_cooldown("embestida", tiempo_recarga_embestida)
	
	direccion_embestida = Vector2.ZERO
	await get_tree().create_timer(0.4).timeout
	
	if is_instance_valid(jugador_objetivo):
		direccion_embestida = (jugador_objetivo.global_position - global_position).normalized()
	else:
		direccion_embestida = obtener_direccion_frente()
	
	voltear_hacia(direccion_embestida.x)
	_animaciones.play(&"Embestida")
	_embestida.play()

	if hitbox_frontal:
		hitbox_frontal.position.x = _alcance_embestida * obtener_direccion_frente().x
		hitbox_frontal.set_deferred("disabled", false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for cuerpo in $AreaEmbestida.get_overlapping_bodies():
		_on_area_embestida_body_entered(cuerpo)
	
	await get_tree().create_timer(0.5).timeout
	if hitbox_frontal: hitbox_frontal.set_deferred("disabled", true)
	
	esta_embistiendo = false

func iniciar_ataque_lento() -> void:
	# Si hay otro golpe inmediato, recuperar el brazo durante la primera pose del siguiente.
	var encadenado := _animaciones.current_animation == &"Golpe" and sprite.frame == 14
	_animaciones.stop()
	_animaciones.play(&"Golpe")
	if encadenado:
		_animaciones.advance(0.0)
		sprite.frame = 15
	_golpe.play()
	esta_atacando = true
	puede_atacar_normal = false
	
	await get_tree().create_timer(0.6).timeout
	
	if is_instance_valid(jugador_objetivo) and _pies().distance_to(_pies_de(jugador_objetivo)) <= distancia_ataque_melee + 15.0:
		ejecutar_ataque_normal(jugador_objetivo)
	
	esta_atacando = false
	var tiempo_restante = max(0.0, tiempo_recarga_normal - 0.6)
	await get_tree().create_timer(tiempo_restante).timeout
	puede_atacar_normal = true

func _on_area_embestida_body_entered(body: Node2D) -> void:
	if body == self or body in jugadores_golpeados:
		return
	if esta_embistiendo and body.is_in_group("Jugador") and body.has_method("recibir_dano"):
		jugadores_golpeados.append(body)
		body.recibir_dano(int(dano * multiplicador_dano_embestida))
		if body.has_method("aturdir"):
			body.aturdir(duracion_aturdimiento)

## Durante la embestida va directo al jugador sin apartarse.
func usa_separacion() -> bool:
	return not esta_embistiendo
