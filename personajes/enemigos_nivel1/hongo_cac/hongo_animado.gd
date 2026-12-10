extends "res://personajes/enemigos_nivel1/hongo_cac/hongo_CaC(nivel_1).gd"

@export var voces_esfuerzo: Array[AudioStream]

@onready var figura: Node2D = $Movimiento
@onready var pasos: AnimationPlayer = $Movimiento/Animaciones
@onready var impacto: Node2D = $Movimiento/Impacto
@onready var voz: AudioStreamPlayer2D = $"Voz del hongo"
@onready var voz_esfuerzo: AudioStreamPlayer2D = $"Voz de ataque"
@onready var sonido_ataque: AudioStreamPlayer2D = $"Sonido Ataque"
@onready var reaccion: AnimationPlayer = $"Movimiento/Reacción Daño"
@onready var sonido_dano: AudioStreamPlayer2D = $"Voz de daño"
@onready var sonido_muerte: AudioStreamPlayer2D = $"Voz de muerte"
@onready var sonido_impacto: AudioStreamPlayer2D = $"Sonido Impacto"

var orientacion := "izquierda"
var ultima_voz_esfuerzo := -1
var repitio_voz_esfuerzo := false

## Tras cada cabezazo se aleja hasta esta distancia y espera a poder atacar otra vez.
@export var distancia_espera: float = 80.0
## Velocidad al retroceder (más lenta que al avanzar, para que se note el paso atrás).
@export var velocidad_retroceso: float = 70.0
## Al retroceder no se acerca más que esto al borde de la cámara.
@export var margen_pantalla: float = 24.0

var _retrocediendo := false
var _muriendo := false

func _ready() -> void:
	super()
	sprite.hide()
	figura.show()
	_reposar()

func _physics_process(delta: float) -> void:
	super(delta)
	if esta_atacando or vida <= 0:
		return
	var marcha := get_real_velocity()
	if marcha.length_squared() < 1.0:
		if pasos.is_playing():
			_reposar()
		return
	orientacion = _direccion(-marcha if _retrocediendo else marcha)
	pasos.play("caminar_" + orientacion)

func _on_area_deteccion_body_entered(body: Node2D) -> void:
	var tenia_objetivo := is_instance_valid(jugador_objetivo)
	super(body)
	if vida > 0 and not esta_atacando and not tenia_objetivo and jugador_objetivo == body and habilidad_disponible("voz_alerta"):
		voz.pitch_scale = randf_range(0.94, 1.06)
		voz.play()
		aplicar_cooldown("voz_alerta", 2.5)

func _reposar() -> void:
	pasos.play("caminar_" + orientacion)
	pasos.seek(0, true)
	pasos.pause()

func _direccion(vector: Vector2) -> String:
	if absf(vector.x) <= 0.01:
		return orientacion
	return "derecha" if vector.x > 0.0 else "izquierda"

func _hacia_jugador() -> Vector2:
	var cuerpo := jugador_objetivo.get_node_or_null("Colision Sombra") as Node2D
	var destino := cuerpo.global_position if cuerpo else jugador_objetivo.global_position
	# Apunta al suelo bajo el jugador.
	return destino - figura.global_position

# El golpe lateral necesita que los pies del objetivo estén en su franja de impacto.
func _al_alcance(rumbo: Vector2) -> bool:
	return rumbo.length() <= rango_ataque and absf(rumbo.y) <= 8.0

func decidir_ataque(_distancia: float) -> String:
	if puede_atacar_normal and _al_alcance(_hacia_jugador()):
		return "ataque_normal"
	return ""

func mover_hacia_objetivo(_distancia: float) -> void:
	var rumbo := _hacia_jugador()
	_retrocediendo = false
	if not puede_atacar_normal:
		soltar_hueco()
		# Recargando: se separa del jugador en vez de quedarse pegado a él.
		if rumbo.length() < distancia_espera:
			_retrocediendo = true
			var huida := Vector2(-signf(rumbo.x) if absf(rumbo.x) > 0.5 else 1.0, 0.0)
			velocity = huida * velocidad_retroceso
			if not _puede_retroceder(huida.x):
				velocity = Vector2.ZERO
		else:
			velocity = Vector2.ZERO
		return
	velocity = _hacia_hueco(rango_ataque * 0.8, figura.global_position) if not _al_alcance(rumbo) or _hueco.y > 0 else Vector2.ZERO

## Retroceder hacia dir_x no lo saca de la vista de la cámara.
func _puede_retroceder(dir_x: float) -> bool:
	var camara := get_viewport().get_camera_2d()
	if camara == null:
		return true
	var mitad := get_viewport().get_visible_rect().size.x * 0.5 / camara.zoom.x
	var centro := camara.get_screen_center_position().x
	if dir_x < 0.0:
		return global_position.x > centro - mitad + margen_pantalla
	return global_position.x < centro + mitad - margen_pantalla

func ejecutar_ataque_normal(objetivo) -> void:
	if not is_instance_valid(objetivo):
		return
	var rumbo := _hacia_jugador()
	if not rumbo.is_zero_approx():
		orientacion = _direccion(rumbo)
	velocity = Vector2.ZERO
	pasos.play("cabezazo_" + orientacion)

func _sonar_esfuerzo() -> void:
	if vida <= 0 or not esta_atacando or voces_esfuerzo.is_empty():
		return
	var cantidad := voces_esfuerzo.size()
	var elegida := ultima_voz_esfuerzo
	if elegida < 0:
		elegida = randi_range(0, cantidad - 1)
	elif cantidad > 1 and (repitio_voz_esfuerzo or randf() < 0.7):
		# Favorece otra voz y corta cualquier racha de dos iguales.
		elegida = (elegida + randi_range(1, cantidad - 1)) % cantidad
	repitio_voz_esfuerzo = elegida == ultima_voz_esfuerzo
	ultima_voz_esfuerzo = elegida
	voz.stop()
	voz_esfuerzo.stream = voces_esfuerzo[elegida]
	voz_esfuerzo.pitch_scale = randf_range(0.96, 1.04)
	voz_esfuerzo.play()

func _sonar_cabezazo() -> void:
	if vida > 0 and esta_atacando:
		sonido_ataque.play()

func _impactar() -> void:
	if vida <= 0 or not esta_atacando:
		return
	sonido_impacto.global_position = impacto.global_position
	sonido_impacto.play()
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = hitbox_cabezazo.shape
	consulta.transform = Transform2D(0.0, impacto.global_position).scaled_local(Vector2(1.95, 1.95))
	consulta.collision_mask = zona_impacto.collision_mask
	consulta.collide_with_areas = true
	consulta.collide_with_bodies = true
	var golpeados := {}
	for contacto in get_world_2d().direct_space_state.intersect_shape(consulta):
		var jugador: Node = contacto.collider
		if jugador is Area2D:
			jugador = jugador.get_parent()
		if jugador.is_in_group("Jugador") and jugador.has_method("recibir_dano") and not golpeados.has(jugador):
			golpeados[jugador] = true
			jugador.recibir_dano(dano)

func recibir_dano(cantidad: int) -> void:
	if vida <= 0:
		return
	super(cantidad)
	if cantidad <= 0 or vida <= 0:
		return

	sonido_dano.pitch_scale = randf_range(0.94, 1.06)
	reaccion.stop(true)
	reaccion.play("dano_" + orientacion)
	reaccion.advance(0.0)
	sonido_dano.play()


func morir() -> void:
	if _muriendo:
		return
	_muriendo = true
	vida = 0
	esta_atacando = false
	velocity = Vector2.ZERO
	set_physics_process(false)
	soltar_hueco()
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	$HitBox.set_deferred("collision_layer", 0)
	$HitBox.set_deferred("monitoring", false)
	$HitBox.set_deferred("monitorable", false)
	$AreaDeteccion.set_deferred("monitoring", false)
	barra_vida_enemigo.hide()

	_reposar()
	voz.stop()
	voz_esfuerzo.stop()
	sonido_ataque.stop()
	sonido_dano.stop()
	reaccion.stop(true)
	reaccion.play("muerte_" + orientacion)
	reaccion.advance(0.0)
	sonido_muerte.play()
	await reaccion.animation_finished
	super()


func aturdir(duracion: float) -> void:
	if vida <= 0:
		return
	_reposar()
	super(duracion)
