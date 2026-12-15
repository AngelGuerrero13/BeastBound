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
## Si está desactivado, ningún ataque lo mueve de su sitio (muñecos de prueba).
@export var se_puede_empujar: bool = true

# --- ENERGÍA (jugadores) ---
## Acertar ataques normales llena a la vez dos reservas: la del ataque cargado y la de
## la definitiva. La definitiva no vuelve a cargar hasta que pasa su recarga.
@export_group("Energía")
@export var energia_maxima: float = 100.0
## Energía que da cada ataque normal que acierta a un enemigo.
@export var carga_por_golpe: float = 20.0
@export var costo_cargado: float = 50.0
@export var costo_definitiva: float = 100.0
## Segundos tras usar la definitiva en los que no carga (anillo gris del HUD).
@export var recarga_definitiva: float = 10.0
@export_group("")

var energia_actual: float = 0.0 # la del ataque cargado
var energia_definitiva: float = 0.0
var espera_definitiva: float = 0.0 # segundos de recarga que faltan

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
@onready var apoyo_visual: Node2D = get_node_or_null("Apoyo Visual")

# UI Jugador
@export var retrato: Texture2D
## Anillo de color que se llena alrededor del retrato con la definitiva.
@export var anillo_definitiva: Texture2D

# UI Enemigo
@onready var barra_vida_enemigo: TextureProgressBar = $"Barra Vida Enemigo"

# --- VARIABLES DE CONTROL DE ATAQUE ---
## Segundos entre ataques normales de los enemigos (los jugadores usan Velocidad Ataque).
@export var tiempo_recarga_normal: float = 0.5
## Segundos que hay que mantener el botón para usar el ataque cargado, si hay energía
## (el Tanque usa Tiempo Maximo Carga).
@export var tiempo_requerido: float = 3.0

var puede_atacar_normal: bool = true
var esta_atacando: bool = false
var esta_cargando: bool = false
var tiempo_cargado: float = 0.0
var ya_disparo_cargado: bool = false
var esta_aturdido: bool = false

func _ready() -> void:

	# La carga se ve en la tabla del HUD, no sobre la cabeza.
	if barra_carga:
		barra_carga.visible = false

	if es_jugador:
		add_to_group("Jugador")
		if apoyo_visual != null:
			# El apoyo permanece en el suelo mientras el dibujo sube al saltar.
			apoyo_visual.position.y = $"Colision Sombra".position.y
			sprite.reparent(apoyo_visual)
			if sombra != null:
				sombra.show_behind_parent = true
				sombra.reparent(apoyo_visual)
		if barra_vida_enemigo: barra_vida_enemigo.visible = false
	else:

		if barra_vida_enemigo:
			barra_vida_enemigo.visible = true
			barra_vida_enemigo.max_value = vida_maxima
			barra_vida_enemigo.value = vida

	actualizar_offset_horizontal()

# BUCLE DE INPUTS (Ataques y UI)
func _process(delta: float) -> void:
	if not es_jugador:
		return
	espera_definitiva = maxf(0.0, espera_definitiva - delta)
	manejar_ataque_normal()
	manejar_ataque_cargado(delta)

func manejar_ataque_normal() -> void:
	if esta_aturdido or esta_cargando:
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

## Con energía suficiente, se mantiene el botón hasta completar el tiempo. La energía
## se gasta al lanzarlo: soltar antes lo cancela sin perderla.
func manejar_ataque_cargado(delta: float) -> void:
	if esta_aturdido:
		tiempo_cargado = 0.0
		return
	
	if Input.is_action_pressed(prefijo_input + "_ataque_cargado") and (esta_cargando or puede_empezar_carga()):
		esta_cargando = true

		if not ya_disparo_cargado:
			tiempo_cargado += delta

			if tiempo_cargado >= tiempo_requerido:
				gastar_energia(costo_cargado)
				ejecutar_ataque_cargado(obtener_enemigo_objetivo())
				ya_disparo_cargado = true
	else:
		esta_cargando = false
		tiempo_cargado = 0.0
		ya_disparo_cargado = false

func puede_empezar_carga() -> bool:
	return energia_actual >= costo_cargado and not esta_atacando and not esta_aturdido

## Tiene la energía necesaria y terminó la recarga de la definitiva.
func definitiva_lista() -> bool:
	return es_jugador and espera_definitiva <= 0.0 and energia_definitiva >= costo_definitiva

## El jugador acaba de pulsar la definitiva y puede usarla.
func definitiva_solicitada() -> bool:
	return definitiva_lista() and not (esta_atacando or esta_cargando or esta_aturdido) \
		and Input.is_action_just_pressed(prefijo_input + "_ataque_definitivo")

func acumular_energia(cantidad: float) -> void:
	energia_actual = clampf(energia_actual + cantidad, 0.0, energia_maxima)
	if espera_definitiva <= 0.0:
		energia_definitiva = clampf(energia_definitiva + cantidad, 0.0, costo_definitiva)

func gastar_energia(cantidad: float) -> void:
	energia_actual = maxf(0.0, energia_actual - cantidad)

## Vacía la definitiva y empieza su recarga.
func gastar_definitiva() -> void:
	energia_definitiva = 0.0
	espera_definitiva = recarga_definitiva

# Lo que muestra el HUD, de 0 a 1.
## Llena = listo. Mientras se mantiene el botón se vacía; al llegar a 0 sale el ataque.
func progreso_cargado() -> float:
	if esta_cargando and not ya_disparo_cargado and tiempo_requerido > 0.0:
		return clampf(1.0 - tiempo_cargado / tiempo_requerido, 0.0, 1.0)
	return clampf(energia_actual / costo_cargado, 0.0, 1.0) if costo_cargado > 0.0 else 1.0

## 1 = definitiva lista.
func progreso_definitiva() -> float:
	return clampf(energia_definitiva / costo_definitiva, 0.0, 1.0) if costo_definitiva > 0.0 else 1.0

## Anillo gris: se llena durante la recarga. 1 = terminada, la definitiva vuelve a cargar.
func progreso_recarga() -> float:
	return clampf(1.0 - espera_definitiva / recarga_definitiva, 0.0, 1.0) if recarga_definitiva > 0.0 else 1.0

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
		if apoyo_visual != null:
			sprite.position.y -= apoyo_visual.position.y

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

## Le dice al golpeado quién lo atacó (el jefe se vuelve contra su último atacante).
func avisar_atacante(objetivo: Node) -> void:
	if is_instance_valid(objetivo) and objetivo.has_method("registrar_atacante"):
		objetivo.registrar_atacante(self)


func ejecutar_ataque_normal(objetivo) -> void:
	if objetivo:
		# NUEVO: Si el objetivo detectado es la Hurtbox (Area2D), obtenemos a su padre (el Personaje)
		if objetivo is Area2D:
			objetivo = objetivo.get_parent()
			
		print(name, " realiza un ataque básico a ", objetivo.name, " por ", dano, " de daño.")
		if objetivo.has_method("recibir_dano"):
			avisar_atacante(objetivo)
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
			avisar_atacante(objetivo)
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

## Áreas tocadas por un golpe cuerpo a cuerpo, una sola por personaje. Si toca el
## cuerpo y el núcleo de Talus a la vez, cuenta el núcleo.
func areas_golpeadas(zona: Area2D) -> Array[Area2D]:
	var por_victima := {}
	for area in zona.get_overlapping_areas():
		var victima := area.get_parent()
		if not por_victima.has(victima) or area.name == &"Nucleo":
			por_victima[victima] = area
	var areas: Array[Area2D] = []
	areas.assign(por_victima.values())
	return areas

## Daña a través del área si esta reparte su propio daño; si no, a su personaje.
func danar_area(area: Area2D, cantidad: int) -> void:
	if area.has_method("recibir_dano"):
		area.recibir_dano(cantidad)
	else:
		area.get_parent().recibir_dano(cantidad)

## Bordes izquierdo y derecho (X) de lo que se ve, con un margen hacia dentro.
func bordes_de_vista(margen: float) -> Vector2:
	var camara := get_viewport().get_camera_2d()
	if camara == null:
		return Vector2(-INF, INF)
	var mitad := get_viewport().get_visible_rect().size.x * 0.5 / camara.zoom.x - margen
	var centro := camara.get_screen_center_position().x
	return Vector2(centro - mitad, centro + mitad)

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
