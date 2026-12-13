extends "res://personajes/personajeBase/personaje_base.gd"

@export_group("Energía")
@export var energia_maxima: float = 100.0
@export var carga_por_golpe: float = 20.0
@export var costo_cargado: float = 50.0
@export var costo_definitiva: float = 100.0

@export_group("Habilidades")
@export var tiempo_anticipacion_golpe: float = 0.1
@export var multiplicador_dano_cargado: float = 2.0
@export var multiplicador_dano_definitiva: float = 5.0

var energia_actual: float = 0.0

@onready var zona_golpe: Area2D = $ZonaGolpe
@onready var zona_definitiva: Area2D = $ZonaDefinitiva

func _ready() -> void:
	super()
	_preparar_nutria()
	if barra_carga:
		barra_carga.max_value = energia_maxima
		actualizar_hud_carga()

func _physics_process(delta: float) -> void:
	super(delta)
	zona_golpe.position.x = abs(zona_golpe.position.x) * obtener_direccion_frente().x
	_actualizar_nutria()

func _process(delta: float) -> void:
	super(delta)
	if not es_jugador:
		return
	
	var accion = prefijo_input + "_ataque_definitivo"
	if InputMap.has_action(accion) and Input.is_action_just_pressed(accion) \
			and energia_actual >= costo_definitiva and not esta_atacando:
		gastar_energia(costo_definitiva)
		ejecutar_habilidad_definitiva()

# Ataque normal: da energía al acertar
func ejecutar_ataque_normal(_objetivo) -> void:
	_accion_visual(&"golpe")
	await get_tree().create_timer(minf(tiempo_anticipacion_golpe, recarga_ataque_normal() * 0.8)).timeout
	if vida <= 0:
		return
	if golpear_zona(zona_golpe, dano) > 0:
		acumular_energia(carga_por_golpe)

# Ataque cargado: se gasta energía, no se mantiene el botón
func manejar_ataque_cargado(_delta: float) -> void:
	var accion = prefijo_input + "_ataque_cargado"
	if Input.is_action_just_pressed(accion) and energia_actual >= costo_cargado and not esta_atacando:
		gastar_energia(costo_cargado)
		ejecutar_ataque_cargado(null)

func ejecutar_ataque_cargado(_objetivo) -> void:
	_accion_visual(&"cargado")
	golpear_zona(zona_golpe, int(dano * multiplicador_dano_cargado))

# Definitiva: daño en área alrededor del guerrero
func ejecutar_habilidad_definitiva() -> void:
	_accion_visual(&"definitiva")
	golpear_zona(zona_definitiva, int(dano * multiplicador_dano_definitiva))

func golpear_zona(zona: Area2D, danio: int) -> int:
	var golpeados := 0
	
	for area in zona.get_overlapping_areas():
		var c = area.get_parent()
		
		if c != self and c.has_method("recibir_dano") \
				and "es_jugador" in c and c.es_jugador != es_jugador:
			c.recibir_dano(danio)
			golpeados += 1
			
	return golpeados

func acumular_energia(cantidad: float) -> void:
	energia_actual = clamp(energia_actual + cantidad, 0.0, energia_maxima)
	actualizar_hud_carga()

func gastar_energia(cantidad: float) -> void:
	energia_actual = max(0.0, energia_actual - cantidad)
	actualizar_hud_carga()

func actualizar_hud_carga() -> void:
	if barra_carga:
		barra_carga.value = energia_actual
		barra_carga.visible = energia_actual > 0.0

const ANIM_NUTRIA: SpriteFrames = preload("res://personajes/clases_jugador/Guerrero/Nutria8.tres")
const PASOS := [&"paso_E", &"paso_SE", &"paso_S", &"paso_SO", &"paso_O", &"paso_NO", &"paso_N", &"paso_NE"]
var _nutria := AnimatedSprite2D.new()

func _preparar_nutria() -> void:
	_nutria.name = "Nutria"
	_nutria.sprite_frames = ANIM_NUTRIA
	_nutria.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = null
	sprite.add_child(_nutria)
	_nutria.play(&"reposo")
	_actualizar_nutria()

func _accion_visual(accion: StringName) -> void:
	_nutria.stop()
	_nutria.flip_h = sprite.flip_h
	_nutria.play(accion)

func _actualizar_nutria() -> void:
	# Las estocadas conservan la orientación que tenía el ataque al iniciarse.
	if _nutria.is_playing() and _nutria.animation in [&"golpe", &"cargado", &"definitiva", &"dano"]:
		return
	_nutria.flip_h = sprite.flip_h
	if not en_suelo:
		_nutria.animation = &"salto"
		_nutria.pause()
		var progreso := clampf((1.0 - velocidad_vertical / fuerza_salto) * 0.5, 0.0, 1.0)
		var total := ANIM_NUTRIA.get_frame_count(&"salto")
		_nutria.frame = mini(int(progreso * total), total - 1)
	elif velocity.is_zero_approx():
		_nutria.play(&"reposo")
	else:
		# Los ocho ciclos ya están orientados. El sprite base conserva el frente del golpe.
		_nutria.flip_h = false
		_nutria.play(PASOS[posmod(roundi(velocity.angle() / (PI / 4.0)), 8)])

func recibir_dano(cantidad: int) -> void:
	super(cantidad)
	if vida > 0 and cantidad > 0:
		_accion_visual(&"dano")

func morir() -> void:
	# Animar la caída sin retrasar la señal de muerte ni la eliminación del personaje.
	var caida := AnimatedSprite2D.new()
	caida.sprite_frames = ANIM_NUTRIA
	caida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	caida.flip_h = sprite.flip_h
	get_parent().add_child(caida)
	caida.global_transform = sprite.global_transform
	caida.animation_finished.connect(caida.queue_free)
	caida.play(&"caida")
	super()
