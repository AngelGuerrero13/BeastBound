extends "res://personajes/enemigos_nivel1/hongo_cac/hongo_CaC(nivel_1).gd"

# El escorpión es un hongo_CaC más rápido: el "cabezazo" heredado son sus
# tenazas (ataque normal, usa HitboxCabezazo y tiempo_anticipacion) y suma
# un aguijón con veneno como ataque especial con cooldown.

@export_group("Patrullaje")
@export var distancia_patrulla: float = 120.0
@export var velocidad_patrulla: float = 90.0

@export_group("Ataque Aguijón y Veneno")
@export var dano_aguijon: int = 1
@export var duracion_veneno: float = 4.0
@export var dano_veneno_por_segundo: int = 1
@export var cooldown_aguijon: float = 5.0
@export var tiempo_anticipacion_aguijon: float = 0.4

@onready var hitbox_aguijon: CollisionShape2D = $ZonaImpacto/HitboxAguijon

const NOMBRE_TIMER_VENENO := "VenenoEscorpion"

var _salio_polvo := false
var _paso_visual := 0.0
var _reloj_tenazas := -1.0

var punto_origen: Vector2
var direccion_patrulla: float = 1.0

var _entrando := true
var _muriendo := false

func _ready() -> void:
	super()
	punto_origen = global_position
	hitbox_aguijon.set_deferred("disabled", true)

	$"Colision Sombra".disabled = true
	$HitBox.monitorable = false
	barra_vida_enemigo.modulate.a = 0.0
	$"Sonido Entrada".play()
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
	# Sin jugador a la vista: patrulla. Si lo ve, ataca o muere, usa la IA de enemigo_basico.
	if (not jugador_objetivo or not is_instance_valid(jugador_objetivo)) and not esta_atacando and vida > 0:
		gestionar_cooldowns(delta)
		patrullar()
		move_and_slide()
		_animar_escorpion(delta)
		return

	super(delta)
	_animar_escorpion(delta)

func _animar_escorpion(delta: float) -> void:
	if _reloj_tenazas >= 0.0:
		# El quinto fotograma coincide con el impacto del ataque heredado.
		var fase := _reloj_tenazas * 4.0 / maxf(tiempo_anticipacion, 0.001)
		if fase < 8.0:
			sprite.frame = 8 + int(fase)
			_reloj_tenazas += delta
			return
		_reloj_tenazas = -1.0
	if esta_atacando or velocity.is_zero_approx():
		_paso_visual = 0.0
	else:
		_paso_visual = fmod(_paso_visual + delta * 9.0, 8.0)
	sprite.frame = int(_paso_visual)

func patrullar() -> void:
	# No patrulla fuera de la pantalla.
	var bordes := bordes_de_vista(20.0)
	if global_position.x <= bordes.x:
		direccion_patrulla = 1.0
	elif global_position.x >= bordes.y:
		direccion_patrulla = -1.0

	velocity.x = direccion_patrulla * velocidad_patrulla
	velocity.y = 0.0
	voltear_hacia(direccion_patrulla)

	# Cambia de dirección en los límites de la patrulla o al chocar con una pared
	if global_position.x >= punto_origen.x + distancia_patrulla:
		direccion_patrulla = -1.0
	elif global_position.x <= punto_origen.x - distancia_patrulla:
		direccion_patrulla = 1.0
	elif is_on_wall():
		direccion_patrulla *= -1.0

# Prioriza el aguijón cuando está disponible; si no, tenazas.
# Solo ataca con el jugador a su lado, en su misma fila (pies a la misma altura):
# encima o debajo las hitbox horizontales no le darían.
func decidir_ataque(_distancia: float) -> String:
	if en_alcance_melee():
		if habilidad_disponible("aguijon"):
			return "aguijon"
		elif puede_atacar_normal:
			return "ataque_normal"
	return ""

func iniciar_ataque(ataque: String) -> void:
	if ataque != "aguijon":
		super(ataque) # tenazas: flujo estándar de enemigo_basico
		return

	esta_atacando = true
	aplicar_cooldown("aguijon", cooldown_aguijon)
	ejecutar_ataque_aguijon(jugador_objetivo)

	await get_tree().create_timer(duracion_ataque).timeout
	esta_atacando = false

## Gira la zona de impacto hacia el jugador para los dos ataques. Las hitbox están
## dibujadas mirando a la derecha: scale.x = -1 las refleja a la izquierda.
func _orientar_zona(objetivo) -> void:
	var dir := obtener_direccion_frente().x
	if objetivo and is_instance_valid(objetivo):
		var dx: float = objetivo.global_position.x - global_position.x
		if absf(dx) > 0.5:
			dir = signf(dx)
			voltear_hacia(dir)
	zona_impacto.scale.x = dir
	zona_impacto.position.x = _alcance_cabezazo * dir

# Tenazas: el cabezazo heredado del hongo, con la zona orientada.
func ejecutar_ataque_normal(objetivo) -> void:
	_orientar_zona(objetivo)
	_reloj_tenazas = 0.0
	super(objetivo)

func ejecutar_ataque_aguijon(objetivo) -> void:
	_orientar_zona(objetivo)

	await get_tree().create_timer(tiempo_anticipacion_aguijon).timeout
	if vida <= 0:
		return

	hitbox_aguijon.set_deferred("disabled", false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if vida <= 0:
		return

	for area in zona_impacto.get_overlapping_areas():
		var victima = area.get_parent()
		if victima != self and victima.is_in_group("Jugador") and victima.has_method("recibir_dano"):
			victima.recibir_dano(dano_aguijon)
			aplicar_veneno(victima)

	await get_tree().create_timer(0.1).timeout
	hitbox_aguijon.set_deferred("disabled", true)

func aplicar_veneno(victima: Node) -> void:
	if not is_instance_valid(victima):
		return
	# Si el jugador tiene su propio sistema de veneno, se usa ese.
	if victima.has_method("aplicar_veneno"):
		victima.aplicar_veneno(duracion_veneno, dano_veneno_por_segundo)
		return

	var ticks := int(duracion_veneno)
	if ticks <= 0:
		return

	# Si ya está envenenado, solo se refresca la duración (no se acumula).
	var timer: Timer = victima.get_node_or_null(NOMBRE_TIMER_VENENO)
	if timer:
		timer.set_meta("ticks", ticks)
		return

	# El Timer vive en la víctima: el veneno sigue aunque el escorpión muera.
	timer = Timer.new()
	timer.name = NOMBRE_TIMER_VENENO
	timer.wait_time = 1.0
	timer.set_meta("ticks", ticks)
	var dano_tick := dano_veneno_por_segundo
	timer.timeout.connect(func():
		if "vida" in victima and victima.vida <= 0:
			timer.queue_free()
			return
		victima.recibir_dano(dano_tick)
		var restantes: int = timer.get_meta("ticks") - 1
		timer.set_meta("ticks", restantes)
		if restantes <= 0:
			timer.queue_free()
	)
	victima.add_child(timer)
	timer.start()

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

	hitbox_aguijon.set_deferred("disabled", true)
	hitbox_cabezazo.set_deferred("disabled", true)
	zona_impacto.set_deferred("monitoring", false)
	var lado := obtener_direccion_frente().x
	var caida := create_tween()
	sprite.modulate = Color(2.5, 1.7, 1.25)
	# Levanta las pinzas, pierde el apoyo y cae de espaldas.
	sprite.frame = 10
	caida.tween_property(sprite, "position", Vector2(-5 * lado, -12), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	caida.parallel().tween_property(sprite, "rotation", -0.55 * lado, 0.16)
	caida.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.11)
	caida.tween_property(sprite, "position", Vector2(-9 * lado, 6), 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	caida.parallel().tween_property(sprite, "rotation", -PI * lado, 0.23)
	caida.parallel().tween_property(sprite, "scale:y", 0.74, 0.23)
	$Estallido.position.x = -9 * lado
	$Esquirlas.position.x = -9 * lado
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
	# El corte sigue la línea del suelo mientras el cuerpo asciende.
	$Grieta.visible = t < 1.0
	$Grieta.scale = Vector2.ONE * smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(0.69, 1.0, t))
	if t >= 0.26 and not _salio_polvo:
		_salio_polvo = true
		$Esquirlas.restart()
	var avance := smoothstep(0.21, 0.78, t)
	sprite.position.y = lerpf(45.0, 1.0, avance) - 3.0 * sin(PI * smoothstep(0.55, 1.0, t))
	sprite.material.set_shader_parameter("suelo", 23.0 - sprite.position.y if t < 1.0 else 50.0)
	sprite.frame = int(t * 16.0) % 8
