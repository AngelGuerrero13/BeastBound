extends CharacterBody2D

# --- SEÑALES ---
signal vida_cambiada(nueva_vida: int)
signal ha_muerto()

@export var es_jugador: bool = true

@export var prefijo_input: String = "p1"

# --- ESTADÍSTICAS BASE ---
@export var vida_maxima: int = 6
@export var vida: int = 6
@export var velocidad: float = 200.0
@export var dano: int = 1
## Ataques normales por segundo de los jugadores (2 = uno cada 0,5 s).
## Los enemigos usan Tiempo Recarga Normal.
@export var velocidad_ataque: float = 2.0
## Alcance que usan algunos enemigos para decidir si atacan. Los jugadores no lo usan.
@export var rango_ataque: float = 2.0
@export var sprite_mira_izquierda: bool = true
@export var desfase_horizontal_sprite: float = 0.0

# --- FÍSICAS Y SALTO (Beat 'em up) ---
@export var fuerza_salto: float = 400.0
@export var gravedad: float = 980.0

var altura: float = 0.0
var velocidad_vertical: float = 0.0
var en_suelo: bool = true
var _saltos_sin_voz := 1

# --- NODOS HIJOS ---
@onready var sprite: Sprite2D = $"Imagen Personaje"
@onready var barra_carga: TextureProgressBar = $"Barra Ataque Cargado"
@onready var sombra: Sprite2D = get_node_or_null("Sombra")

# UI Jugador
@export var retrato: Texture2D

# UI Enemigo
@onready var barra_vida_enemigo: TextureProgressBar = $"Barra Vida Enemigo"

# --- VARIABLES DE CONTROL DE ATAQUE ---
## Segundos entre ataques normales de los enemigos (los jugadores usan Velocidad Ataque).
@export var tiempo_recarga_normal: float = 0.5
## Segundos que hay que mantener el botón para el ataque cargado (Mago y Tirador).
@export var tiempo_requerido: float = 3.0

var puede_atacar_normal: bool = true
var esta_atacando: bool = false
var esta_cargando: bool = false
var tiempo_cargado: float = 0.0
var ya_disparo_cargado: bool = false
var esta_aturdido: bool = false

func _ready() -> void:

	if barra_carga:
		barra_carga.visible = false
		barra_carga.value = 0.0
		barra_carga.max_value = tiempo_requerido
		barra_carga.step = 0.01

	if es_jugador:
		add_to_group("Jugador")
		if barra_vida_enemigo: barra_vida_enemigo.visible = false
	else:

		if has_node("Barra Ataque Cargado"):
			$"Barra Ataque Cargado".visible = false

		if barra_vida_enemigo:
			barra_vida_enemigo.visible = true
			barra_vida_enemigo.max_value = vida_maxima
			barra_vida_enemigo.value = vida

	actualizar_offset_horizontal()

# BUCLE DE INPUTS (Ataques y UI)
func _process(delta: float) -> void:
	if not es_jugador:
		return
	manejar_ataque_normal()
	manejar_ataque_cargado(delta)

func manejar_ataque_normal() -> void:
	if esta_aturdido:
		return
	
	if Input.is_action_just_pressed(prefijo_input + "_ataque_normal") and puede_atacar_normal:
		puede_atacar_normal = false
		esta_atacando = true
		ejecutar_ataque_normal(obtener_enemigo_objetivo())

		await get_tree().create_timer(recarga_ataque_normal()).timeout
		puede_atacar_normal = true
		esta_atacando = false

## Segundos entre dos ataques normales del jugador, según Velocidad Ataque.
func recarga_ataque_normal() -> float:
	return 1.0 / velocidad_ataque if velocidad_ataque > 0.0 else tiempo_recarga_normal

func manejar_ataque_cargado(delta: float) -> void:
	if esta_aturdido:
		tiempo_cargado = 0.0
		if barra_carga:
			barra_carga.visible = false
			barra_carga.value = 0.0
		return
	
	if Input.is_action_pressed(prefijo_input + "_ataque_cargado"):
		esta_cargando = true
		if barra_carga: barra_carga.visible = true

		if not ya_disparo_cargado:
			tiempo_cargado += delta
			if barra_carga: barra_carga.value = tiempo_cargado

			if tiempo_cargado >= tiempo_requerido:
				ejecutar_ataque_cargado(obtener_enemigo_objetivo())
				ya_disparo_cargado = true
	else:
		esta_cargando = false
		tiempo_cargado = 0.0
		ya_disparo_cargado = false
		if barra_carga:
			barra_carga.visible = false
			barra_carga.value = 0.0

func _physics_process(delta: float) -> void:
	manejar_movimiento()
	manejar_gravedad_y_salto(delta)
	move_and_slide()

func manejar_movimiento() -> void:

	if not es_jugador:
		return

	if esta_atacando or esta_cargando or esta_aturdido:
		velocity = Vector2.ZERO
		return

	var input_dir = Input.get_vector(
		prefijo_input + "_izquierda",
		prefijo_input + "_derecha",
		prefijo_input + "_arriba",
		prefijo_input + "_abajo"
	)
	velocity = input_dir * velocidad

	voltear_hacia(input_dir.x)

func actualizar_offset_horizontal() -> void:
	if sprite == null or desfase_horizontal_sprite == 0.0:
		return
	if sprite.flip_h:
		sprite.position.x = -desfase_horizontal_sprite
	else:
		sprite.position.x = desfase_horizontal_sprite

func voltear_hacia(dir_x: float) -> void:
	if sprite == null or dir_x == 0.0:
		return
	var hacia_derecha = dir_x > 0.0
	sprite.flip_h = (hacia_derecha == sprite_mira_izquierda)
	actualizar_offset_horizontal()

func obtener_direccion_frente() -> Vector2:
	if sprite == null:
		return Vector2.RIGHT
	var mira_derecha = (sprite.flip_h == sprite_mira_izquierda)
	return Vector2.RIGHT if mira_derecha else Vector2.LEFT

func manejar_gravedad_y_salto(delta: float) -> void:
	if not en_suelo:
		velocidad_vertical -= gravedad * delta
		altura += velocidad_vertical * delta

		if altura <= 0.0:
			altura = 0.0
			velocidad_vertical = 0.0
			en_suelo = true
	else:
		if es_jugador and not esta_aturdido and Input.is_action_just_pressed(prefijo_input + "_salto"):
			saltar()

	if sprite:
		sprite.position.y = -altura

	if sombra:
		var escala_sombra = max(0.5, 1.0 - (altura / 350.0))
		sombra.scale = Vector2(escala_sombra, escala_sombra)

func saltar() -> void:
	if en_suelo:
		velocidad_vertical = fuerza_salto
		en_suelo = false
		print(name, " ha saltado.")

## Alterna un salto con voz con uno o dos silenciosos por personaje.
func reproducir_voz_de_salto(voz: AudioStreamPlayer2D) -> void:
	if _saltos_sin_voz > 0:
		_saltos_sin_voz -= 1
		return
	voz.play()
	_saltos_sin_voz = randi_range(1, 2)


# SISTEMA DE COMBATE Y SALUD

func ejecutar_ataque_normal(objetivo) -> void:
	if objetivo:
		# NUEVO: Si el objetivo detectado es la Hurtbox (Area2D), obtenemos a su padre (el Personaje)
		if objetivo is Area2D:
			objetivo = objetivo.get_parent()
			
		print(name, " realiza un ataque básico a ", objetivo.name, " por ", dano, " de daño.")
		if objetivo.has_method("recibir_dano"):
			objetivo.recibir_dano(dano)
	else:
		print(name, " ataca al aire.")

func ejecutar_ataque_cargado(objetivo) -> void:
	if not es_jugador:
		return

	if objetivo:
		if objetivo is Area2D:
			objetivo = objetivo.get_parent()
			
		var dano_cargado = dano * 2
		print(name, " realiza un ataque CARGADO a ", objetivo.name, " por ", dano_cargado, " de daño.")
		if objetivo.has_method("recibir_dano"):
			objetivo.recibir_dano(dano_cargado)
	else:
		print(name, " realiza ataque cargado al aire.")

func obtener_enemigo_objetivo() -> Node2D:
	return null

func recibir_dano(cantidad: int) -> void:
	vida -= cantidad
	vida_cambiada.emit(vida)
	print(name, " recibió ", cantidad, " de daño. Vida restante: ", vida)

	if not es_jugador and barra_vida_enemigo:
		barra_vida_enemigo.value = vida

	if vida <= 0:
		morir()

func es_enemigo(c: Node) -> bool:
	return c != self and c.has_method("recibir_dano") \
		and "es_jugador" in c and c.es_jugador != es_jugador

func aturdir(duracion: float) -> void:
	esta_aturdido = true
	velocity = Vector2.ZERO
	esta_cargando = false
	tiempo_cargado = 0.0
	await get_tree().create_timer(duracion).timeout
	if vida > 0:
		esta_aturdido = false

func morir() -> void:
	print(name, " ha muerto.")
	ha_muerto.emit()
	queue_free()
