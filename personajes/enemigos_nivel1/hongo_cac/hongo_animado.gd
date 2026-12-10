extends "res://personajes/enemigos_nivel1/hongo_cac/hongo_CaC(nivel_1).gd"

@onready var figura: Node2D = $Movimiento
@onready var pasos: AnimationPlayer = $Movimiento/Animaciones
@onready var impacto: Node2D = $Movimiento/Impacto

var orientacion := "izquierda"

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
	orientacion = _direccion(marcha)
	pasos.play("caminar_" + orientacion)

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
	velocity = rumbo.normalized() * velocidad if not _al_alcance(rumbo) else Vector2.ZERO

func ejecutar_ataque_normal(objetivo) -> void:
	if not is_instance_valid(objetivo):
		return
	var rumbo := _hacia_jugador()
	if not rumbo.is_zero_approx():
		orientacion = _direccion(rumbo)
	velocity = Vector2.ZERO
	pasos.play("cabezazo_" + orientacion)

func _impactar() -> void:
	if vida <= 0 or not esta_atacando:
		return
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

func aturdir(duracion: float) -> void:
	_reposar()
	super(duracion)
