extends "res://personajes/personajeBase/personaje_base.gd"

@export var tiempo_anticipacion_golpe := 0.15
@export var velocidad_embestida := 400.0
@export var duracion_embestida_maxima := 0.25
@export var tiempo_maximo_carga := 1.0
@export var duracion_escudo := 4.0
@export var velocidad_escudo := 80.0
@export var duracion_aturdimiento := 1.5

var esta_embistiendo := false
var escudo_activo := false
var _espera_escudo: SceneTreeTimer
var direccion_embestida := Vector2.ZERO
var dano_embestida := 1
var golpeados: Array = []

@onready var frente: Node2D = $Frente
@onready var zona_golpe: Area2D = $Frente/ZonaGolpe
@onready var escudo: Area2D = $Frente/EscudoReinhardt

func _ready() -> void:
	super()
	tiempo_requerido = tiempo_maximo_carga
	poner_escudo(false)
	escudo.area_entered.connect(_on_escudo_area_entered)
	_preparar_animaciones()

func _process(delta: float) -> void:
	super(delta)
	if definitiva_solicitada() and not (esta_embistiendo or escudo_activo):
		gastar_definitiva()
		activar_escudo()

func _physics_process(delta: float) -> void:
	super(delta)
	frente.scale.x = obtener_direccion_frente().x
	_actualizar_animacion(delta)
	
	if esta_embistiendo:
		for area in zona_golpe.get_overlapping_areas():
			var c = area.get_parent()
			if es_enemigo(c) and not golpeados.has(c):
				golpeados.append(c)
				c.recibir_dano(dano_embestida)
				if c.has_method("aturdir"):
					c.aturdir(duracion_aturdimiento)

func manejar_movimiento() -> void:
	if esta_embistiendo:
		velocity = direccion_embestida * velocidad_embestida
		return
	var normal = velocidad
	if escudo_activo: velocidad = velocidad_escudo
	super()
	velocidad = normal

func manejar_ataque_normal() -> void:
	if not (esta_cargando or esta_embistiendo or escudo_activo):
		super()

func ejecutar_ataque_normal(_o) -> void:
	await get_tree().create_timer(minf(tiempo_anticipacion_golpe, recarga_ataque_normal() * 0.8)).timeout
	
	var acerto := false
	for area in zona_golpe.get_overlapping_areas():
		var c = area.get_parent()
		if es_enemigo(c): 
			c.recibir_dano(dano)
			acerto = true
	if acerto:
		acumular_energia(carga_por_golpe)

## Con energía suficiente, se mantiene para cargar y se suelta para embestir.
func manejar_ataque_cargado(delta: float) -> void:
	if esta_embistiendo: return
	var presionado = Input.is_action_pressed(prefijo_input + "_ataque_cargado")
	if presionado and not escudo_activo and (esta_cargando or puede_empezar_carga()):
		esta_cargando = true
		tiempo_cargado = min(tiempo_cargado + delta, tiempo_maximo_carga)
		var dir = Input.get_vector(prefijo_input + "_izquierda", prefijo_input + "_derecha",
			prefijo_input + "_arriba", prefijo_input + "_abajo")
		if dir != Vector2.ZERO:
			direccion_embestida = dir
			voltear_hacia(dir.x)
	elif esta_cargando:
		esta_cargando = false
		gastar_energia(costo_cargado)
		ejecutar_ataque_cargado(null)

func ejecutar_ataque_cargado(_o) -> void:
	var porcentaje = clamp(tiempo_cargado / tiempo_maximo_carga, 0.2, 1.0)
	tiempo_cargado = 0.0
	if direccion_embestida == Vector2.ZERO:
		direccion_embestida = obtener_direccion_frente()
	direccion_embestida = direccion_embestida.normalized()
	dano_embestida = max(1, int(ceil(dano * 2 * porcentaje)))
	golpeados.clear()
	esta_embistiendo = true
	await get_tree().create_timer(duracion_embestida_maxima * porcentaje).timeout
	esta_embistiendo = false
	direccion_embestida = Vector2.ZERO

# Escudo
func activar_escudo() -> void:
	escudo_activo = true
	_tiempo_barrera = 0.0
	poner_escudo(true)
	_espera_escudo = get_tree().create_timer(duracion_escudo)
	await _espera_escudo.timeout
	escudo_activo = false
	poner_escudo(false)
	espera_definitiva = recarga_definitiva # la recarga cuenta desde que se quita el escudo

## HUD: el anillo se vacía mientras dura el escudo; después empieza la recarga.
func progreso_definitiva() -> float:
	if escudo_activo:
		return clampf(_espera_escudo.time_left / duracion_escudo, 0.0, 1.0)
	return super()

func progreso_recarga() -> float:
	return 1.0 if escudo_activo else super()

func poner_escudo(activo: bool) -> void:
	escudo.visible = activo
	escudo.get_node("CollisionShape2D").set_deferred("disabled", not activo)

func recibir_dano(cantidad: int) -> void:
	if not escudo_activo:
		_tiempo_dano = 0.375
		super(cantidad)

func _on_escudo_area_entered(area: Area2D) -> void:
	if escudo_activo and "disparado_por_jugador" in area and area.disparado_por_jugador != es_jugador:
		area.queue_free()

func es_enemigo(c: Node) -> bool:
	return c != self and c.has_method("recibir_dano") and "es_jugador" in c and c.es_jugador != es_jugador

const ANIM_TANQUE: SpriteFrames = preload("res://personajes/clases_jugador/tanque/Mapache.tres")
const ANIM_BARRERA: SpriteFrames = preload("res://personajes/clases_jugador/tanque/Barrera.tres")
const PASOS := [&"paso_E", &"paso_SE", &"paso_S", &"paso_SO", &"paso_O", &"paso_NO", &"paso_N", &"paso_NE"]
var _pose: StringName
var _reloj := 0.0
var _tiempo_barrera := 0.0
var _tiempo_dano := 0.0
@onready var _barrera: Sprite2D = $Frente/EscudoReinhardt/Sprite2D

func _actualizar_animacion(delta: float) -> void:
	var pose := &"reposo"
	var tiempo := -1.0
	var espejo := sprite.flip_h
	_tiempo_dano = maxf(0.0, _tiempo_dano - delta)
	if escudo_activo:
		_tiempo_barrera += delta
		var abrir := _tiempo_barrera < 0.5
		var ciclo := &"despliegue" if abrir else &"defensa"
		var reloj := _tiempo_barrera if abrir else _tiempo_barrera - 0.5
		_barrera.texture = _fotograma(ANIM_BARRERA, ciclo, reloj)
	if esta_embistiendo:
		pose = &"embestida"
	elif esta_cargando:
		pose = &"carga"
		tiempo = tiempo_cargado / tiempo_maximo_carga
	elif esta_atacando:
		pose = &"golpe"
	elif _tiempo_dano > 0.0:
		pose = &"dano"
	elif escudo_activo:
		if _tiempo_barrera < 0.5 or velocity.is_zero_approx():
			pose = &"despliegue"
			tiempo = _tiempo_barrera
		else:
			pose = &"defensa"
	elif not en_suelo:
		pose = &"salto"
		tiempo = clampf((1.0 - velocidad_vertical / fuerza_salto) * 0.5, 0.0, 1.0) * ANIM_TANQUE.get_frame_count(pose) / ANIM_TANQUE.get_animation_speed(pose)
	elif not velocity.is_zero_approx():
		pose = PASOS[posmod(roundi(velocity.angle() / (PI / 4.0)), 8)]
		# Las ocho vistas ya incluyen su orientación. Mantener flip_h para la lógica de Frente.
		espejo = false
	if pose != _pose:
		_pose = pose
		_reloj = 0.0
	else:
		_reloj += delta
	_visual.flip_h = espejo
	_visual.texture = _fotograma(ANIM_TANQUE, pose, tiempo if tiempo >= 0.0 else _reloj)

func _fotograma(frames: SpriteFrames, pose: StringName, segundos: float) -> Texture2D:
	var n := frames.get_frame_count(pose)
	var i := int(segundos * frames.get_animation_speed(pose))
	return frames.get_frame_texture(pose, i % n if frames.get_animation_loop(pose) else mini(i, n - 1))

var _visual := Sprite2D.new()

func _preparar_animaciones() -> void:
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.add_child(_visual)
	sprite.texture = null
	_barrera.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_barrera.scale = Vector2(-1, 1)
	_actualizar_animacion(0.0)

func morir() -> void:
	# La caída se reproduce aparte para conservar la eliminación inmediata del Tanque.
	var caida := AnimatedSprite2D.new()
	caida.sprite_frames = ANIM_TANQUE
	caida.flip_h = sprite.flip_h
	caida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_parent().add_child(caida)
	caida.global_transform = sprite.global_transform
	caida.animation_finished.connect(caida.queue_free)
	caida.play(&"caida")
	super()
