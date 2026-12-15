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
@onready var voz_salto: AudioStreamPlayer2D = $"Sonidos/Salto"
@onready var voz_golpe: AudioStreamPlayer2D = $"Sonidos/Golpe"
@onready var voz_embestida: AudioStreamPlayer2D = $"Sonidos/Embestida"
@onready var voz_escudo: AudioStreamPlayer2D = $"Sonidos/Escudo"
@onready var voz_dano: AudioStreamPlayer2D = $"Sonidos/Dano"

func _ready() -> void:
	super()
	tiempo_requerido = tiempo_maximo_carga
	poner_escudo(false)
	escudo.area_entered.connect(_on_escudo_area_entered)
	if apoyo_visual != null:
		_barrera.reparent(apoyo_visual)
	_preparar_animaciones()

func _process(delta: float) -> void:
	super(delta)
	if definitiva_solicitada() and not esta_embistiendo:
		gastar_definitiva()
		activar_escudo()

func _physics_process(delta: float) -> void:
	super(delta)
	frente.scale.x = obtener_direccion_frente().x
	if escudo_activo and apoyo_visual != null:
		_barrera.global_position = escudo.global_position
		_barrera.scale.x = -frente.scale.x
	_actualizar_animacion(delta)
	
	if esta_embistiendo:
		for area in zona_golpe.get_overlapping_areas():
			var c = area.get_parent()
			if es_enemigo(c) and not golpeados.has(c):
				golpeados.append(c)
				avisar_atacante(c)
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
	if is_queued_for_deletion():
		return
	voz_golpe.play()
	
	var acerto := false
	for area in zona_golpe.get_overlapping_areas():
		var c = area.get_parent()
		if es_enemigo(c): 
			avisar_atacante(c)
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
	voz_embestida.play()
	await get_tree().create_timer(duracion_embestida_maxima * porcentaje).timeout
	esta_embistiendo = false
	direccion_embestida = Vector2.ZERO

# Escudo
func activar_escudo() -> void:
	escudo_activo = true
	_tiempo_barrera = 0.0
	poner_escudo(true)
	voz_escudo.play()
	_espera_escudo = get_tree().create_timer(duracion_escudo)
	await _espera_escudo.timeout
	escudo_activo = false
	poner_escudo(false)
	espera_definitiva = recarga_definitiva # la recarga cuenta desde que se quita el escudo

func definitiva_lista() -> bool:
	return not escudo_activo and super()

## HUD: el anillo se vacía mientras dura el escudo; después empieza la recarga.
func progreso_definitiva() -> float:
	if escudo_activo:
		return clampf(_espera_escudo.time_left / duracion_escudo, 0.0, 1.0)
	return super()

func progreso_recarga() -> float:
	return 1.0 if escudo_activo else super()

func poner_escudo(activo: bool) -> void:
	escudo.visible = activo
	_barrera.visible = activo
	escudo.get_node("CollisionShape2D").set_deferred("disabled", not activo)

func saltar() -> void:
	var desde_suelo := en_suelo
	super()
	if desde_suelo:
		reproducir_voz_de_salto(voz_salto)

func recibir_dano(cantidad: int) -> void:
	if escudo_activo or is_queued_for_deletion():
		return
	var vida_anterior := vida
	super(cantidad)
	if vida > 0 and vida < vida_anterior:
		_tiempo_dano = 0.375
		if not voz_dano.playing:
			voz_dano.play()

func _on_escudo_area_entered(area: Area2D) -> void:
	if escudo_activo and "disparado_por_jugador" in area and area.disparado_por_jugador != es_jugador:
		area.queue_free()

func es_enemigo(c: Node) -> bool:
	return c != self and c.has_method("recibir_dano") and "es_jugador" in c and c.es_jugador != es_jugador

const ANIM_TANQUE: SpriteFrames = preload("res://personajes/clases_jugador/tanque/Mapache.tres")
const ANIM_BARRERA: SpriteFrames = preload("res://personajes/clases_jugador/tanque/Barrera.tres")
const ESCENA_CAIDA := preload("res://personajes/clases_jugador/tanque/caida_mapache.tscn")
const PASOS := [&"paso_E", &"paso_SE", &"paso_S", &"paso_SO", &"paso_O"]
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
		if velocity.y < 0.0:
			pose = &"paso_E" if obtener_direccion_frente().x > 0.0 else &"paso_O"
		else:
			pose = PASOS[roundi(absf(velocity.angle()) / (PI / 4.0))]
		# Las texturas de carrera ya están orientadas.
		espejo = false
	if pose != _pose:
		_pose = pose
		# Solo la hoja de respiración tiene resolución doble.
		_visual.scale = Vector2(0.5, 0.5) if pose == &"reposo" else Vector2.ONE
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
	if is_queued_for_deletion():
		return
	# El cuerpo sale del combate de inmediato. La caída termina aunque se pause la derrota.
	var caida := ESCENA_CAIDA.instantiate() as Node2D
	var padre := get_parent()
	var transformacion := sprite.global_transform
	var orientacion := -1.0 if sprite.flip_h else 1.0
	var altura_caida := altura
	padre.add_child(caida)
	caida.global_transform = transformacion
	caida.scale.x *= orientacion
	if altura_caida > 0.0:
		var duracion := clampf(sqrt(2.0 * altura_caida / maxf(gravedad, 1.0)), 0.04, 0.28)
		caida.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(
			caida, "global_position:y", caida.global_position.y + altura_caida, duracion)
	var animacion := caida.get_node("Animacion Caida") as AnimationPlayer
	animacion.animation_finished.connect(func(_nombre): caida.queue_free(), CONNECT_ONE_SHOT)
	animacion.play(&"morir")
	super()
