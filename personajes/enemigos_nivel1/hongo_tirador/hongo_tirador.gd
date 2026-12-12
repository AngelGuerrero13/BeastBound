extends "res://personajes/enemigoBasico/enemigo_basico.gd"

@export_group("Combate a Distancia")
@export var escena_espora: PackedScene
@export var distancia_huida: float = 150.0
@export var distancia_disparo_max: float = 350.0
@export var tiempo_recarga_espora: float = 2.5

@onready var punto_disparo: Marker2D = $"Origen Disparo"
## Animaciones de la escena: quieto, caminar y disparar (la espora sale en su cuadro 3).
@onready var animaciones: AnimationPlayer = $"Animaciones Personaje"

func _ready() -> void:
	super()
	diccionario_cooldowns["disparo_espora"] = 0.0
	animaciones.play("quieto")

func _physics_process(delta: float) -> void:
	super(delta)
	if esta_atacando or vida <= 0:
		return
	var anim := "caminar" if get_real_velocity().length_squared() > 1.0 else "quieto"
	if animaciones.current_animation != anim:
		animaciones.play(anim)

## Distancia mínima al borde de la pantalla: no huye más allá ni dispara desde fuera.
@export var margen_pantalla: float = 20.0

## Quiere huir pero el borde de la pantalla se lo impide: dispara aunque esté cerca.
var _acorralado := false

func mover_hacia_objetivo(distancia: float) -> void:
	var dir = (jugador_objetivo.global_position - global_position).normalized()
	_acorralado = false

	if not _en_pantalla():
		velocity = dir * velocidad # entra a la vista antes de disparar
	elif distancia < distancia_huida:
		velocity = -dir * velocidad
	elif distancia > distancia_disparo_max:
		velocity = dir * velocidad
	else:
		velocity = Vector2.ZERO

	# Con la cámara bloqueada el jugador no puede salir: no huir fuera de la vista.
	var bordes := _bordes_pantalla(margen_pantalla)
	if global_position.x <= bordes.x and velocity.x < 0.0:
		velocity.x = 0.0
		_acorralado = distancia < distancia_huida
	elif global_position.x >= bordes.y and velocity.x > 0.0:
		velocity.x = 0.0
		_acorralado = distancia < distancia_huida

	voltear_hacia(dir.x)

## Bordes izquierdo y derecho de la vista, ya con el margen aplicado.
func _bordes_pantalla(margen: float) -> Vector2:
	var camara := get_viewport().get_camera_2d()
	if camara == null:
		return Vector2(-INF, INF)
	var mitad := get_viewport().get_visible_rect().size.x * 0.5 / camara.zoom.x
	var centro := camara.get_screen_center_position().x
	return Vector2(centro - mitad + margen, centro + mitad - margen)

## Cuenta como visible un poco antes del límite hasta el que huye, para no
## quedar oscilando en el borde (entrar, huir, salir, entrar...).
func _en_pantalla() -> bool:
	var bordes := _bordes_pantalla(margen_pantalla * 0.5)
	return global_position.x >= bordes.x and global_position.x <= bordes.y

func decidir_ataque(distancia: float) -> String:
	if not _en_pantalla() or not habilidad_disponible("disparo_espora"):
		return ""
	if _acorralado or (distancia >= distancia_huida and distancia <= distancia_disparo_max):
		return "disparo_espora"
	return ""

func iniciar_ataque(ataque: String) -> void:
	if ataque == "disparo_espora":
		esta_atacando = true
		aplicar_cooldown("disparo_espora", tiempo_recarga_espora)
		
		velocity = Vector2.ZERO
		voltear_hacia(jugador_objetivo.global_position.x - global_position.x)
		# La animación llama a _lanzar_espora() en el cuadro en que sale el disparo.
		animaciones.play("disparar")
		await get_tree().create_timer(animaciones.get_animation("disparar").length).timeout
		esta_atacando = false
	else:
		super.iniciar_ataque(ataque)

## Llamada desde la pista de método de la animación "disparar".
func _lanzar_espora() -> void:
	if escena_espora == null or vida <= 0:
		return
	var dir := obtener_direccion_frente()
	var espora = escena_espora.instantiate()
	get_tree().current_scene.add_child(espora)
	espora.global_position = global_position + Vector2(absf(punto_disparo.position.x) * dir.x, punto_disparo.position.y)
	espora.configurar(dir, false, dano)

func aturdir(duracion: float) -> void:
	animaciones.play("quieto")
	super(duracion)
