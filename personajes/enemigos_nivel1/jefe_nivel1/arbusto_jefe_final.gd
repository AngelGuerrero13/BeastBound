
extends "res://personajes/enemigoBasico/enemigo_basico.gd"

# ==========================================
# ESTADOS DEL JEFE
# ==========================================

enum Estado {
	PATRULLANDO,
	DETECTANDO,
	ATACANDO,
	RECUPERANDO,
	MURIENDO
}

var estado: Estado = Estado.PATRULLANDO
var fase: int = 1
var ataque_actual: String = ""
var tiempo_estado: float = 0.0
var tiempo_impacto: float = 0.0
var impacto_realizado: bool = false

# ==========================================
# MOVIMIENTO
# ==========================================

@export_group("Movimiento del jefe")

@export var distancia_patruya: float = 40.0
@export var velocidad_patruya: float = 35.0
@export var rango_deteccion: float = 160.0

var posicion_inicial: Vector2
var destino_patruya: Vector2
var puntos_patruya: Array[Vector2] = []
var indice_patruya: int = 0

# ==========================================
# ATAQUES
# ==========================================

@export_group("Ataques del jefe")

@export var dano_raices: int = 2
@export var dano_espinas: int = 1
@export var dano_esporas: int = 1

@export var rango_raices: float = 55.0
@export var rango_esporas: float = 130.0

@export var escena_espina: PackedScene
@export var escena_esporas: PackedScene

@export var puede_atacar: bool = true

var direccion_ataque: Vector2 = Vector2.LEFT

# ==========================================
# NODOS
# ==========================================

@onready var detector: Area2D = $Area2D
@onready var animacion_arbusto: AnimatedSprite2D = $AnimacionArbusto
@onready var interfaz_jefe: CanvasLayer = $"Interfaz Jefe"
@onready var barra_jefe = $"Interfaz Jefe/Barra Vida Jefe"

# ==========================================
# INICIALIZACIÓN
# ==========================================

func _ready() -> void:

	es_jugador = false
	vida_maxima = 30
	vida = vida_maxima

	super._ready()

	posicion_inicial = global_position

	puntos_patruya = [
		posicion_inicial + Vector2(
			distancia_patruya, -distancia_patruya
		),
		posicion_inicial + Vector2(
			distancia_patruya, distancia_patruya
		),
		posicion_inicial + Vector2(
			-distancia_patruya, distancia_patruya
		),
		posicion_inicial + Vector2(
			-distancia_patruya, -distancia_patruya
		)
	]

	destino_patruya = puntos_patruya[0]

	# Ocultar la imagen heredada.
	if sprite:
		sprite.visible = false

	# Ocultar la barra de los enemigos normales.
	if barra_vida_enemigo:
		barra_vida_enemigo.visible = false

	animacion_arbusto.visible = true
	animacion_arbusto.speed_scale = 1.0

	configurar_animaciones()

	if not vida_cambiada.is_connected(_actualizar_barra_jefe):
		vida_cambiada.connect(_actualizar_barra_jefe)

	configurar_barra_jefe()

	interfaz_jefe.visible = false

	animacion_arbusto.play("reposo")

	print("Arbusto Jefe inicializado correctamente.")

	if escena_espina == null:
		push_warning("Falta asignar Escena Espina")

	if escena_esporas == null:
		push_warning("Falta asignar Escena Esporas")


# ==========================================
# BUCLE PRINCIPAL
# ==========================================

func _physics_process(delta: float) -> void:

	if vida <= 0 or estado == Estado.MURIENDO:
		velocity = Vector2.ZERO
		return

	gestionar_cooldowns(delta)
	revisar_fase()
	buscar_jugador()

	match estado:

		Estado.PATRULLANDO:

			if is_instance_valid(jugador_objetivo):
				estado = Estado.DETECTANDO
				velocity = Vector2.ZERO
				animacion_arbusto.play("reposo")
			else:
				patrullar()

		Estado.DETECTANDO:

			velocity = Vector2.ZERO

			if not is_instance_valid(jugador_objetivo):
				estado = Estado.PATRULLANDO

			else:
				mirar_hacia(
					jugador_objetivo.global_position
					- global_position
				)

				if puede_atacar and not esta_atacando:
					elegir_ataque()

		Estado.ATACANDO:

			velocity = Vector2.ZERO
			procesar_ataque(delta)

		Estado.RECUPERANDO:

			velocity = Vector2.ZERO
			tiempo_estado -= delta

			if tiempo_estado <= 0.0:
				esta_atacando = false
				puede_atacar = true

				if is_instance_valid(jugador_objetivo):
					estado = Estado.DETECTANDO
				else:
					estado = Estado.PATRULLANDO

	move_and_slide()

	# Evitar quedarse caminando contra una pared.
	if estado == Estado.PATRULLANDO:
		if get_slide_collision_count() > 0:
			elegir_destino_patruya()


# ==========================================
# DETECCIÓN DE JUGADORES
# ==========================================

func buscar_jugador() -> void:

	var jugador_cercano: Node2D = null
	var distancia_menor: float = rango_deteccion

	for candidato in get_tree().get_nodes_in_group("Jugador"):

		if not is_instance_valid(candidato):
			continue

		if not candidato is Node2D:
			continue

		if candidato.is_queued_for_deletion():
			continue

		if "vida" in candidato and candidato.vida <= 0:
			continue

		var distancia: float = global_position.distance_to(
			candidato.global_position
		)

		if distancia <= distancia_menor:
			distancia_menor = distancia
			jugador_cercano = candidato

	jugador_objetivo = jugador_cercano

	if is_instance_valid(jugador_objetivo):
		interfaz_jefe.visible = true


# Compatibilidad con las señales antiguas.

func _cuando_entra_jugador(cuerpo: Node2D) -> void:
	if cuerpo.is_in_group("Jugador"):
		buscar_jugador()


func _cuando_sale_jugador(cuerpo: Node2D) -> void:
	if cuerpo == jugador_objetivo:
		buscar_jugador()


# ==========================================
# PATRULLA
# ==========================================

func patrullar() -> void:

	animacion_arbusto.play("patrullar")

	if global_position.distance_to(destino_patruya) <= 3.0:
		elegir_destino_patruya()

	var direccion_movimiento: Vector2 = (
		destino_patruya - global_position
	).normalized()

	velocity = direccion_movimiento * velocidad_patruya

	mirar_hacia(direccion_movimiento)


func elegir_destino_patruya() -> void:

	indice_patruya = (
		indice_patruya + 1
	) % puntos_patruya.size()

	destino_patruya = puntos_patruya[indice_patruya]


func mirar_hacia(direccion: Vector2) -> void:

	if abs(direccion.x) < 0.01:
		return

	animacion_arbusto.flip_h = (
		(direccion.x > 0.0) == sprite_mira_izquierda
	)


# ==========================================
# CONFIGURACIÓN DE ANIMACIONES
# ==========================================

func configurar_animaciones() -> void:

	var frames = animacion_arbusto.sprite_frames

	frames.set_animation_loop("reposo", true)
	frames.set_animation_loop("patrullar", true)

	frames.set_animation_loop("ataque espinas", false)
	frames.set_animation_loop("ataque raices", false)
	frames.set_animation_loop("ataque esporas", false)


func obtener_duracion_animacion(nombre: String) -> float:

	var frames = animacion_arbusto.sprite_frames
	var fps: float = frames.get_animation_speed(nombre)

	var duracion: float = 0.0

	for i in range(frames.get_frame_count(nombre)):
		duracion += frames.get_frame_duration(nombre, i)

	return duracion / maxf(fps, 0.01)


# ==========================================
# SELECCIÓN DE ATAQUE
# ==========================================

func elegir_ataque() -> void:

	if not jefe_activo():
		return

	if not is_instance_valid(jugador_objetivo):
		return

	var distancia: float = global_position.distance_to(
		jugador_objetivo.global_position
	)

	var ataques: Array[String] = []

	if escena_espina != null:
		ataques.append("espinas")

	if distancia <= rango_raices:
		ataques.append("raices")

	if distancia <= rango_esporas and escena_esporas != null:
		ataques.append("esporas")

	if ataques.is_empty():
		animacion_arbusto.play("reposo")
		return

	direccion_ataque = (
		jugador_objetivo.global_position - global_position
	).normalized()

	if direccion_ataque == Vector2.ZERO:
		direccion_ataque = Vector2.LEFT

	mirar_hacia(direccion_ataque)

	var elegido: String = ataques.pick_random()

	iniciar_ataque_jefe(elegido)


# ==========================================
# CONTROL DE ATAQUES
# ==========================================

func iniciar_ataque_jefe(ataque: String) -> void:

	estado = Estado.ATACANDO

	esta_atacando = true
	puede_atacar = false
	impacto_realizado = false
	ataque_actual = ataque

	velocity = Vector2.ZERO

	var nombre_animacion: String = "ataque " + ataque

	animacion_arbusto.stop()
	animacion_arbusto.play(nombre_animacion)

	tiempo_estado = obtener_duracion_animacion(
		nombre_animacion
	)

	# El ataque ocurre aproximadamente
	# a la mitad de la animación.

	tiempo_impacto = tiempo_estado * 0.5

	print("El Arbusto prepara: ", ataque)


func procesar_ataque(delta: float) -> void:

	tiempo_estado -= delta
	tiempo_impacto -= delta

	if ataque_actual != "espinas":

		if not impacto_realizado and tiempo_impacto <= 0.0:

			impacto_realizado = true

			match ataque_actual:

				"raices":
					ataque_raices()

				"esporas":
					lanzar_esporas()

	if tiempo_estado <= 0.0:
		iniciar_recuperacion()

func iniciar_recuperacion() -> void:

	estado = Estado.RECUPERANDO

	animacion_arbusto.play("reposo")

	match fase:

		1:
			tiempo_estado = 1.5

		2:
			tiempo_estado = 1.1

		3:
			tiempo_estado = 0.8


# ==========================================
# ATAQUE DE ESPINAS
# ==========================================
func lanzar_espinas() -> void:

	if escena_espina == null or not jefe_activo():
		return

	var cantidad: int = 3

	if fase == 2:
		cantidad = 5
	elif fase == 3:
		cantidad = 7

	for i in range(cantidad):

		var espina = escena_espina.instantiate()

		var angulo: float = deg_to_rad(
			(i - (cantidad - 1) / 2.0) * 12.0
		)

		espina.direccion = direccion_ataque.rotated(angulo)
		espina.dano = dano_espinas

		get_parent().add_child(espina)

		espina.global_position = $SalidaEspinas.global_position

	print("Espinas lanzadas: ", cantidad)

# ==========================================
# ATAQUE DE RAÍCES
# ==========================================

func ataque_raices() -> void:

	if not jefe_activo():
		return

	for jugador in get_tree().get_nodes_in_group("Jugador"):

		if not is_instance_valid(jugador):
			continue

		if not jugador is Node2D:
			continue

		if not jugador.has_method("recibir_dano"):
			continue

		if "vida" in jugador and jugador.vida <= 0:
			continue

		var distancia: float = global_position.distance_to(
			jugador.global_position
		)

		if distancia <= rango_raices:

			# Permitir esquivar las raíces saltando.
			if "altura" in jugador:
				if jugador.altura > 15.0:
					continue

			jugador.recibir_dano(dano_raices)

	print("Ataque de raíces ejecutado.")


# ==========================================
# ATAQUE DE ESPORAS
# ==========================================

func lanzar_esporas() -> void:

	if escena_esporas == null or not jefe_activo():
		return

	var cantidad: int = 1

	if fase == 2:
		cantidad = 3
	elif fase == 3:
		cantidad = 5

	for i in range(cantidad):

		var espora = escena_esporas.instantiate()

		var angulo: float = deg_to_rad(
			(i - (cantidad - 1) / 2.0) * 18.0
		)

		espora.direccion = direccion_ataque.rotated(angulo)
		espora.dano = dano_esporas

		get_parent().add_child(espora)

		espora.global_position = (
			global_position + direccion_ataque * 25.0
		)

	print("Esporas lanzadas: ", cantidad)


# ==========================================
# FASES
# ==========================================

func revisar_fase() -> void:

	var porcentaje: float = float(vida) / float(vida_maxima)

	if porcentaje <= 0.25 and fase < 3:

		fase = 3
		print("FASE 3: Arbusto enfurecido")

	elif porcentaje <= 0.60 and fase < 2:

		fase = 2
		print("FASE 2: Arbusto agresivo")


# ==========================================
# VIDA Y DAÑO
# ==========================================

func configurar_barra_jefe() -> void:

	if interfaz_jefe.has_method("configurar"):
		interfaz_jefe.call("configurar", vida_maxima, vida)

	if barra_jefe is Range:
		barra_jefe.max_value = vida_maxima
		barra_jefe.value = vida


func _actualizar_barra_jefe(nueva_vida: int) -> void:

	if interfaz_jefe.has_method("actualizar_vida"):
		interfaz_jefe.call("actualizar_vida", nueva_vida)

	if barra_jefe is Range:
		barra_jefe.value = nueva_vida


func recibir_dano(cantidad: int) -> void:

	if not jefe_activo() or cantidad <= 0:
		return

	vida = maxi(0, vida - cantidad)

	interfaz_jefe.visible = true

	vida_cambiada.emit(vida)

	print("Arbusto recibió ", cantidad, " de daño.")
	print("Vida restante: ", vida)

	if vida <= 0:
		morir()
	else:
		revisar_fase()


# ==========================================
# MUERTE DEL JEFE
# ==========================================

func morir() -> void:

	if estado == Estado.MURIENDO:
		return

	estado = Estado.MURIENDO

	puede_atacar = false
	esta_atacando = false
	velocity = Vector2.ZERO

	animacion_arbusto.stop()

	collision_layer = 0
	collision_mask = 0

	$HitBox.set_deferred("monitoring", false)
	$HitBox.set_deferred("monitorable", false)

	print("¡El Arbusto Jefe ha sido derrotado!")

	var tween = create_tween()

	tween.tween_property(
		animacion_arbusto,
		"modulate:a",
		0.0,
		1.5
	)

	await tween.finished

	interfaz_jefe.visible = false

	ha_muerto.emit()

	queue_free()


func jefe_activo() -> bool:

	return (
		is_inside_tree()
		and vida > 0
		and estado != Estado.MURIENDO
	)


func _on_animacion_arbusto_frame_changed() -> void:

	if estado != Estado.ATACANDO:
		return

	if impacto_realizado:
		return

	if animacion_arbusto.animation == "ataque espinas":

		if animacion_arbusto.frame == 3:

			impacto_realizado = true
			lanzar_espinas()
