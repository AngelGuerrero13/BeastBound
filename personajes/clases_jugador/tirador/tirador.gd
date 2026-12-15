extends "res://personajes/personajeBase/personaje_base.gd"

@export_group("Combate Tirador")
@export var escena_flecha: PackedScene
@export var angulo_flechas_cargado: float = 15.0
@export var multiplicador_dano_cargado: float = 1.0

@export_group("Definitiva")
@export var escena_definitiva: PackedScene

@onready var punto_disparo: Marker2D = $"Origen Disparo"
@onready var origen_definitiva: Marker2D = $"Origen Definitiva"

@onready var animacion_raton: AnimatedSprite2D = $"Imagen Personaje/Animacion Raton"
@onready var reaccion_dano: AnimatedSprite2D = $"Imagen Personaje/Reaccion Dano"


@onready var rastro_polvo: CPUParticles2D = $"Rastro Polvo"
@onready var voz_salto: AudioStreamPlayer2D = $"Imagen Personaje/Voz Salto"
@onready var voz_disparo: AudioStreamPlayer2D = $"Imagen Personaje/Voz Disparo"
@onready var voz_dano: AudioStreamPlayer2D = $"Imagen Personaje/Voz Dano"
@onready var sonido_tension: AudioStreamPlayer2D = $"Imagen Personaje/Tension Definitiva"
@onready var sonido_definitiva: AudioStreamPlayer2D = $"Imagen Personaje/Suelta Definitiva"


const CUADRO_SUELTA := 6
const CUADRO_SUELTA_DEFINITIVA := 9
var _disparo_pendiente := false
var carga_en_tiro := false
var arco_en_uso := false


func _ready() -> void:
	super()
	animacion_raton.frame_changed.connect(_en_cuadro_del_arco)
	animacion_raton.animation_finished.connect(_terminar_tiro)
	reaccion_dano.animation_finished.connect(_terminar_reaccion_dano)


func _process(delta: float) -> void:
	if definitiva_solicitada():
		lanzar_definitiva()
	if arco_en_uso and animacion_raton.animation == &"definitiva":
		return
	super(delta)


## La energía se gasta al soltar la flecha: si lo aturden antes, no la pierde.
func lanzar_definitiva() -> void:
	if not es_jugador or escena_definitiva == null:
		return
	if arco_en_uso or esta_atacando or esta_cargando or esta_aturdido or vida <= 0:
		return

	_empezar_animacion_arco(&"definitiva")
	sonido_tension.play()


func _physics_process(delta: float) -> void:
	var estaba_en_suelo := en_suelo
	var estaba_corriendo := rastro_polvo.emitting
	super(delta)

	var movimiento := get_real_velocity()
	var corriendo := (en_suelo and not arco_en_uso and not esta_aturdido
		and vida > 0 and movimiento.length_squared() > 1.0)
	rastro_polvo.emitting = corriendo
	if corriendo:
		var detras := -movimiento.normalized()
		rastro_polvo.position = Vector2(0, 7) + detras * 5.0
		rastro_polvo.direction = (detras + Vector2(0, -0.25)).normalized()

	if arco_en_uso:
		if esta_aturdido:
			_terminar_tiro()
		return

	_actualizar_animacion(not estaba_en_suelo and en_suelo, estaba_corriendo and not corriendo)


func _actualizar_animacion(aterrizo: bool = false, se_detuvo: bool = false) -> void:
	if not en_suelo:
		if animacion_raton.animation != &"saltar":
			animacion_raton.play(&"saltar")
			animacion_raton.pause()
		# La velocidad vertical recorre las poses desde el impulso hasta la caída.
		var progreso := (1.0 - velocidad_vertical / maxf(fuerza_salto, 1.0)) * 0.5
		var total := animacion_raton.sprite_frames.get_frame_count(&"saltar")
		animacion_raton.frame = clampi(floori(progreso * total), 0, total - 1)
		return

	if aterrizo:
		animacion_raton.play(&"aterrizar")
		return
	if animacion_raton.animation == &"aterrizar" and animacion_raton.is_playing():
		return

	var desplazandose := get_real_velocity().length_squared() > 1.0
	if desplazandose:
		animacion_raton.play(&"caminar")
	elif se_detuvo:
		animacion_raton.play(&"frenar")
	elif animacion_raton.animation != &"frenar" or not animacion_raton.is_playing():
		animacion_raton.play(&"reposo")


func manejar_movimiento() -> void:
	if arco_en_uso:
		velocity = Vector2.ZERO
		return
	super()


func voltear_hacia(dir_x: float) -> void:
	super(dir_x)
	animacion_raton.flip_h = sprite.flip_h
	if not reaccion_dano.visible:
		reaccion_dano.flip_h = sprite.flip_h


func saltar() -> void:
	if not en_suelo:
		return
	super()
	reproducir_voz_de_salto(voz_salto)


func recibir_dano(cantidad: int) -> void:
	var vida_anterior := vida
	super(cantidad)
	if vida <= 0 or vida >= vida_anterior:
		return

	# La reacción visual deja avanzar la animación que controla el disparo.
	if not reaccion_dano.visible:
		reaccion_dano.flip_h = sprite.flip_h
	animacion_raton.hide()
	reaccion_dano.show()
	reaccion_dano.stop()
	reaccion_dano.play(&"recibir_dano")
	if not voz_dano.playing:
		voz_dano.play()


func _terminar_reaccion_dano() -> void:
	reaccion_dano.hide()
	animacion_raton.show()


func ejecutar_ataque_normal(_objetivo) -> void:
	_preparar_tiro(false)


## El arco tarda más que la recarga: sin esto se gastaría la energía sin disparar.
func puede_empezar_carga() -> bool:
	return super() and not arco_en_uso


func ejecutar_ataque_cargado(_objetivo) -> void:
	if es_jugador:
		_preparar_tiro(true)


func _preparar_tiro(cargado: bool) -> void:
	if arco_en_uso or esta_aturdido or vida <= 0:
		return
	carga_en_tiro = cargado
	_empezar_animacion_arco(&"atacar")


func _empezar_animacion_arco(animacion: StringName) -> void:
	arco_en_uso = true
	_disparo_pendiente = true
	rastro_polvo.emitting = false
	velocity = Vector2.ZERO
	animacion_raton.play(animacion)


func _en_cuadro_del_arco() -> void:
	if not _disparo_pendiente or vida <= 0 or esta_aturdido:
		return

	var es_definitiva := animacion_raton.animation == &"definitiva"
	var cuadro_suelta := CUADRO_SUELTA_DEFINITIVA if es_definitiva else CUADRO_SUELTA
	if animacion_raton.frame != cuadro_suelta:
		return

	_disparo_pendiente = false
	var frente := obtener_direccion_frente()
	if es_definitiva:
		_disparar_definitiva(frente)
		return

	voz_disparo.play()
	if not carga_en_tiro:
		disparar_flecha(frente, dano, true)
		return

	var dano_flecha := int(dano * multiplicador_dano_cargado)
	var angulo := deg_to_rad(angulo_flechas_cargado)
	disparar_flecha(frente, dano_flecha)
	disparar_flecha(frente.rotated(angulo), dano_flecha)
	disparar_flecha(frente.rotated(-angulo), dano_flecha)


func _terminar_tiro() -> void:
	if not arco_en_uso:
		return
	if _disparo_pendiente and animacion_raton.animation == &"definitiva":
		sonido_tension.stop()
	arco_en_uso = false
	_disparo_pendiente = false
	_actualizar_animacion()


func _disparar_definitiva(frente: Vector2) -> void:
	gastar_definitiva()
	sonido_definitiva.play()
	var flecha = escena_definitiva.instantiate()
	flecha.configurar(frente, es_jugador)
	flecha.lanzador = self
	get_tree().current_scene.add_child(flecha)
	var posicion := origen_definitiva.position * Vector2(frente.x, 1.0)
	flecha.global_position = to_global(posicion + Vector2(sprite.position.x, 0.0))
	flecha.iniciar_vuelo(global_position, altura)


func disparar_flecha(dir: Vector2, dano_flecha: int, da_energia: bool = false) -> void:
	if not escena_flecha:
		print("Error: falta asignar la escena de la flecha en el Inspector del Tirador.")
		return
	
	var flecha = escena_flecha.instantiate()
	get_tree().current_scene.add_child(flecha)
	
	var frente = obtener_direccion_frente()
	flecha.global_position = punto_disparo.global_position + Vector2(sprite.position.x + absf(punto_disparo.position.x) * (frente.x - 1.0), -altura)
	flecha.configurar_flecha(self, dir, dano_flecha, es_jugador)
	if da_energia:
		flecha.enemigo_golpeado.connect(acumular_energia.bind(carga_por_golpe), CONNECT_ONE_SHOT)
