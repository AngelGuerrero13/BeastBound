extends "res://personajes/personajeBase/personaje_base.gd"

@export_group("Combate Tirador")
@export var escena_flecha: PackedScene
@export var angulo_flechas_cargado: float = 15.0
@export var multiplicador_dano_cargado: float = 1.0

@onready var punto_disparo: Marker2D = $"Origen Disparo"

@onready var animacion_raton: AnimatedSprite2D = $"Imagen Personaje/Animacion Raton"
@onready var reaccion_dano: AnimatedSprite2D = $"Imagen Personaje/Reaccion Dano"


@onready var rastro_polvo: CPUParticles2D = $"Rastro Polvo"
@onready var voz_salto: AudioStreamPlayer2D = $"Imagen Personaje/Voz Salto"
@onready var voz_disparo: AudioStreamPlayer2D = $"Imagen Personaje/Voz Disparo"
@onready var voz_dano: AudioStreamPlayer2D = $"Imagen Personaje/Voz Dano"


const CUADRO_SUELTA := 6
var carga_en_tiro := false
var arco_en_uso := false


func _ready() -> void:
	super()
	animacion_raton.frame_changed.connect(_en_cuadro_del_arco)
	animacion_raton.animation_finished.connect(_terminar_tiro)
	reaccion_dano.animation_finished.connect(_terminar_reaccion_dano)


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
	voz_salto.play()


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
	arco_en_uso = true
	rastro_polvo.emitting = false
	carga_en_tiro = cargado
	velocity = Vector2.ZERO
	animacion_raton.play("atacar")


func _en_cuadro_del_arco() -> void:
	if not arco_en_uso or animacion_raton.frame != CUADRO_SUELTA or vida <= 0 or esta_aturdido:
		return

	voz_disparo.play()
	var frente := obtener_direccion_frente()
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
	arco_en_uso = false
	_actualizar_animacion()


func disparar_flecha(dir: Vector2, dano_flecha: int, da_energia: bool = false) -> void:
	if not escena_flecha:
		print("Error: falta asignar la escena de la flecha en el Inspector del Tirador.")
		return
	
	var flecha = escena_flecha.instantiate()
	get_tree().current_scene.add_child(flecha)
	
	var frente = obtener_direccion_frente()
	flecha.global_position = punto_disparo.global_position + sprite.position + Vector2(absf(punto_disparo.position.x) * (frente.x - 1.0), 0.0)
	flecha.configurar_flecha(self, dir, dano_flecha, es_jugador)
	if da_energia:
		flecha.enemigo_golpeado.connect(acumular_energia.bind(carga_por_golpe), CONNECT_ONE_SHOT)
