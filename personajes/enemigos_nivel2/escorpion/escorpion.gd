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

var _paso_visual := 0.0
var _reloj_tenazas := -1.0

var punto_origen: Vector2
var direccion_patrulla: float = 1.0

func _ready() -> void:
	super()
	punto_origen = global_position
	hitbox_aguijon.set_deferred("disabled", true)

func _physics_process(delta: float) -> void:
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
