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
## Segundos que tarda en caer al suelo al morir.
@export var duracion_caida: float = 0.35

@onready var punto_disparo: Marker2D = get_node_or_null("Origen Disparo")
@onready var caja_golpe: Area2D = get_node_or_null("HitBox")

var _reloj_disparo := -1.0
var _tiempo_vuelo := 0.0
var _sprite_base_y := 0.0
var _origen_disparo_x := 10.0
var _barra_base_y := 0.0


var _altura_inicio: float
var _lado_entrada: float
var _entrando := true
var _muriendo := false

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

	$"Colision Sombra".disabled = true
	$HitBox.monitorable = false
	barra_vida_enemigo.modulate.a = 0.0
	$"Sonido Entrada".play()
	var vista := get_viewport_rect().size
	var pantalla := get_global_transform_with_canvas().origin
	_lado_entrada = 1.0 if pantalla.x >= vista.x * 0.5 else -1.0
	voltear_hacia(-_lado_entrada)
	_altura_inicio = maxf(altura_flote + 50.0, pantalla.y / get_canvas_transform().get_scale().y + 42.0)
	_entrada(0.0)
	var llegada := create_tween()
	llegada.tween_method(_entrada, 0.0, 1.0, 0.82)
	await llegada.finished
	_entrando = false
	$"Colision Sombra".set_deferred("disabled", false)
	$HitBox.set_deferred("monitorable", true)
	create_tween().tween_property(barra_vida_enemigo, "modulate:a", 1.0, 0.13)

func recibir_dano(cantidad: int) -> void:
	if not _entrando and not _muriendo:
		super(cantidad)

func _physics_process(delta: float) -> void:
	if _entrando or _muriendo:
		return
	_tiempo_vuelo += delta
	if vida > 0:
		altura = altura_flote + sin(_tiempo_vuelo * TAU * frecuencia_balanceo) * amplitud_balanceo
	_aplicar_altura()
	super(delta)
	if _reloj_disparo >= 0.0:
		sprite.frame = 8 + mini(7, int(_reloj_disparo * 8.0 / maxf(duracion_ataque, 0.001)))
		_reloj_disparo += delta
		if _reloj_disparo >= duracion_ataque:
			_reloj_disparo = -1.0
	else:
		sprite.frame = int(_tiempo_vuelo * 9.0) % 8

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
	var lado_real := 1.0 if mis_pies.x >= pies_jugador.x else -1.0
	var lado := lado_real
	var bordes := _bordes_camara()
	var destino_x := pies_jugador.x + lado * distancia_preferida
	if destino_x < bordes.x or destino_x > bordes.y:
		lado = -lado # no cabe por este lado: se pasa al otro
		destino_x = clampf(pies_jugador.x + lado * distancia_preferida, bordes.x, bordes.y)
	var rumbo := Vector2(destino_x, pies_jugador.y) - mis_pies
	var lejos := absf(mis_pies.x - pies_jugador.x)
	if lejos < distancia_minima:
		# Demasiado cerca: se aleja por su propio lado (no cruza por encima del jugador),
		# salvo que esté contra el borde de la cámara y solo pueda escapar por el otro.
		var huye := lado_real
		if (huye > 0.0 and mis_pies.x >= bordes.y) or (huye < 0.0 and mis_pies.x <= bordes.x):
			huye = -huye
		rumbo.x = huye * velocidad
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
	_reloj_disparo = 0.0
	proyectil.configurar(destino - origen, false, dano)

func morir() -> void:
	if _muriendo:
		return
	_muriendo = true
	velocity = Vector2.ZERO
	soltar_hueco()
	barra_vida_enemigo.hide()
	$HitBox.set_deferred("monitorable", false)
	$HitBox.set_deferred("monitoring", false)
	$"Colision Sombra".set_deferred("disabled", true)
	$Voz.silenciar()
	$"Sonido Derrota".play()

	var lado := obtener_direccion_frente().x
	var caida := create_tween()
	sprite.modulate = Color(2.5, 1.7, 1.25)
	# Último aleteo, barrena y choque contra el suelo.
	sprite.frame = 2
	var vuelo := duracion_caida * 0.24
	caida.tween_property(sprite, "position:y", sprite.position.y - 5.0, vuelo)
	caida.parallel().tween_property(sprite, "modulate", Color.WHITE, vuelo)
	caida.tween_callback(func(): sprite.frame = 6)
	caida.tween_property(sprite, "position:y", _sprite_base_y, duracion_caida - vuelo).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	caida.parallel().tween_property(sprite, "rotation", lado * PI, duracion_caida - vuelo)
	caida.parallel().tween_property(sprite, "scale", Vector2(0.89, 0.67), duracion_caida - vuelo)
	caida.parallel().tween_property(sombra, "scale", Vector2.ONE, duracion_caida - vuelo)
	caida.tween_callback($Estallido.iniciar)
	caida.tween_callback($Esquirlas.restart)
	caida.tween_property(sprite, "position:y", -2.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	caida.parallel().tween_property(sprite, "modulate", Color(2.1, 1.25, 0.75), 0.07)
	caida.tween_property(sprite, "position:y", 6.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	caida.parallel().tween_property(sprite, "scale:y", 0.44, 0.09)
	caida.tween_property(sprite, "modulate", Color(0.33, 0.12, 0.18, 0), 0.30)
	caida.parallel().tween_property(sombra, "modulate:a", 0.0, 0.30)
	await caida.finished
	super()


func _entrada(t: float) -> void:
	# La sombra anuncia el descenso. Frena con un aleteo y retoma el balanceo.
	var flote := altura_flote + sin(_tiempo_vuelo * TAU * frecuencia_balanceo) * amplitud_balanceo
	var descenso := smoothstep(0.12, 0.78, t)
	altura = lerpf(_altura_inicio, flote, descenso) - 9.0 * sin(PI * smoothstep(0.56, 1.0, t))
	_aplicar_altura()
	sombra.modulate.a = smoothstep(0.0, 0.38, t)
	sprite.position.x = _lado_entrada * 34.0 * (1.0 - smoothstep(0.12, 1.0, t))
	sprite.rotation = -_lado_entrada * 0.37 * sin(descenso * PI)
	sprite.frame = int(t * 16.0) % 8
