extends "res://personajes/enemigoBasico/enemigo_basico.gd"

## Enemigo volador del Nivel 2: flota a una altura fija (ignora la gravedad), con su
## sombra en el suelo, se mantiene a distancia del jugador y le dispara desde el aire.

@export var escena_proyectil: PackedScene

@export_group("Vuelo")
## Altura a la que flota sobre su sombra.
@export var altura_flote: float = 40.0
## Cuánto sube y baja al flotar, y cuántas veces por segundo.
@export var amplitud_balanceo: float = 4.0
@export var frecuencia_balanceo: float = 0.8
## Distancia horizontal a la que intenta quedarse del jugador.
@export var distancia_preferida: float = 110.0
## Si el jugador se acerca más que esto, se aleja volando.
@export var distancia_minima: float = 70.0
## Espacio que deja con el borde de la cámara.
@export var margen_pantalla: float = 24.0

@onready var punto_disparo: Marker2D = get_node_or_null("Origen Disparo")
@onready var caja_golpe: Area2D = get_node_or_null("HitBox")

var _tiempo_vuelo := 0.0
var _sprite_base_y := 0.0
var _origen_disparo_x := 10.0
var _barra_base_y := 0.0

func _ready() -> void:
	super()
	en_suelo = false
	_sprite_base_y = sprite.position.y if sprite else 0.0
	if barra_vida_enemigo:
		_barra_base_y = barra_vida_enemigo.position.y
	if punto_disparo:
		_origen_disparo_x = absf(punto_disparo.position.x) if punto_disparo.position.x != 0.0 else 10.0
	_tiempo_vuelo = randf() * TAU # cada Phantom se balancea a su ritmo
	_aplicar_altura()

func _physics_process(delta: float) -> void:
	_tiempo_vuelo += delta
	if vida > 0:
		altura = altura_flote + sin(_tiempo_vuelo * TAU * frecuencia_balanceo) * amplitud_balanceo
	_aplicar_altura()
	super(delta)

## Sube la imagen, la barra de vida y el punto de disparo; la sombra y la colisión de pies quedan en el suelo.
func _aplicar_altura() -> void:
	if sprite:
		sprite.position.y = _sprite_base_y - altura
	if sombra:
		var escala_sombra := maxf(0.5, 1.0 - altura / 120.0)
		sombra.scale = Vector2(escala_sombra, escala_sombra)
	if barra_vida_enemigo:
		barra_vida_enemigo.position.y = _barra_base_y - altura
	if punto_disparo:
		punto_disparo.position = Vector2(_origen_disparo_x * obtener_direccion_frente().x, _sprite_base_y - altura)

## Vuela a un punto a distancia_preferida del jugador, por el lado en que está,
## sin salir de la cámara. Siempre mira al jugador.
func mover_hacia_objetivo(_distancia: float) -> void:
	var pies_jugador := _pies_de(jugador_objetivo)
	var mis_pies := _pies()
	var lado := 1.0 if mis_pies.x >= pies_jugador.x else -1.0
	var bordes := _bordes_camara()
	var destino_x := pies_jugador.x + lado * distancia_preferida
	if destino_x < bordes.x or destino_x > bordes.y:
		lado = -lado # no cabe por este lado: se pasa al otro
		destino_x = clampf(pies_jugador.x + lado * distancia_preferida, bordes.x, bordes.y)
	var rumbo := Vector2(destino_x, pies_jugador.y) - mis_pies
	var lejos := absf(mis_pies.x - pies_jugador.x)
	if lejos < distancia_minima:
		rumbo.x = lado * velocidad # demasiado cerca: se aleja ya
	if rumbo.length() < 6.0:
		velocity = Vector2.ZERO
	else:
		velocity = rumbo.normalized() * velocidad * clampf(rumbo.length() / 30.0, 0.3, 1.0)
	voltear_hacia(pies_jugador.x - mis_pies.x)

func _bordes_camara() -> Vector2:
	var camara := get_viewport().get_camera_2d()
	if camara == null:
		return Vector2(-INF, INF)
	var mitad := get_viewport().get_visible_rect().size.x * 0.5 / camara.zoom.x
	var centro := camara.get_screen_center_position().x
	return Vector2(centro - mitad + margen_pantalla, centro + mitad - margen_pantalla)

func _en_pantalla() -> bool:
	var bordes := _bordes_camara()
	return global_position.x >= bordes.x - 8.0 and global_position.x <= bordes.y + 8.0

## Dispara si está dentro de la vista y a distancia de tiro (rango_ataque).
func decidir_ataque(_distancia: float) -> String:
	if not puede_atacar_normal or not _en_pantalla():
		return ""
	var d := _pies().distance_to(_pies_de(jugador_objetivo))
	if d >= distancia_minima * 0.6 and d <= rango_ataque:
		return "ataque_normal"
	return ""

## Lanza el proyectil desde la altura a la que vuela hacia el cuerpo del jugador.
## El cooldown y la pausa del ataque los maneja iniciar_ataque() de la clase base.
func ejecutar_ataque_normal(objetivo) -> void:
	if escena_proyectil == null or not is_instance_valid(objetivo):
		return
	voltear_hacia(objetivo.global_position.x - global_position.x)
	_aplicar_altura()
	var origen := punto_disparo.global_position if punto_disparo else sprite.global_position
	var cuerpo := objetivo.get_node_or_null("HitBox/Colision Cuerpo") as Node2D
	var destino: Vector2 = cuerpo.global_position if cuerpo else objetivo.global_position
	var proyectil = escena_proyectil.instantiate()
	get_tree().current_scene.add_child(proyectil)
	proyectil.global_position = origen
	proyectil.configurar(destino - origen, false, dano)

## Al morir cae al suelo antes de desaparecer.
func morir() -> void:
	altura = 0.0
	_aplicar_altura()
	super()
