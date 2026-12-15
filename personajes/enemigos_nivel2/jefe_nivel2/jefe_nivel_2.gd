
extends "res://personajes/enemigoBasico/enemigo_basico.gd"

signal talus_derrotado
signal talus_transformado
signal talus_emergido

enum Fase {
	ENTERRADO,
	DESPERTANDO,
	PIEDRA,
	TRANSFORMACION,
	SUMERGIDO_LAVA,
	EMERGIENDO_LAVA,
	LAVA,
	DERROTADO
}

var estado: String = "enterrado"
var fase_actual = Fase.ENTERRADO

@onready var imagen_personaje: AnimatedSprite2D = $AnimacionTalus

@export var textura_piedra: Texture2D
@export var textura_lava: Texture2D

@export_group("Patrullaje Talus")
@export var ancho_patruya: float = 200.0
@export var alto_patruya: float = 140.0
@export var velocidad_patruya: float = 35.0
@export var probabilidad_vertical: float = 0.30
@export var pausa_patruya: float = 0.5
@export_group("Proyectiles de magma")
@export var escena_magma: PackedScene
@export var cantidad_magma: int = 6
@export var distancia_minima_magma: float = 35.0
@export var distancia_maxima_magma: float = 120.0
@export_group("Fase Piedra")
@export var vida_piedra: int = 100
@export var dano_piedra: int = 3
@export var reduccion_dano_cuerpo: float = 0.90
@export var velocidad_piedra: float = 30.0
@export var umbral_transformacion: float = 0.40

@export_group("Fase Lava")
@export var dano_lava: int = 5
@export var reduccion_dano_lava: float = 0.95
@export var velocidad_fase_2: float = 30.0

@export_group("Deteccion Talus")
@export var distancia_deteccion: float = 120.0
@export var distancia_abandono: float = 180.0

@export_group("Ataques Talus")
@export var alcance_golpe: float = 45.0
@export var alcance_erupcion: float = 120.0
@export var cooldown_golpe_piedra: float = 1.5
@export var cooldown_golpe_lava: float = 1.0
@export var cooldown_erupcion: float = 5.0

@export_group("Reaparicion Talus")
@export var punto_reaparicion_lava: Marker2D

@export_group("Rastro de lava")
@export var distancia_entre_charcos: float = 35.0

var direccion: int = 1
var posicion_inicial: Vector2
var destino_patruya: Vector2
var esperando_patruya: bool = false

var escena_zona_lava = preload("res://personajes/enemigos_nivel2/jefe_nivel2/ZonaLava.tscn")
var ultima_posicion_lava: Vector2

var tiempo_golpe_talus: float = 0.0
var tiempo_erupcion_talus: float = 0.0

var ataque_actual_talus: String = ""
var impacto_realizado: bool = false


# ==================================================
# INICIALIZACION
# ==================================================

func _ready() -> void:
	vida_maxima = vida_piedra
	vida = vida_maxima
	dano = dano_piedra
	velocidad = velocidad_piedra

	super._ready()

	fase_actual = Fase.ENTERRADO
	estado = "enterrado"
	velocity = Vector2.ZERO
	esta_atacando = false

	jugador_objetivo = null

	reproducir_animacion_talus("enterrado")

	if barra_vida_enemigo:
		barra_vida_enemigo.max_value = vida_maxima
		barra_vida_enemigo.value = vida
		barra_vida_enemigo.hide()

	posicion_inicial = global_position
	destino_patruya = global_position
	ultima_posicion_lava = global_position

	elegir_destino_patruya()


# ==================================================
# RECEPCION DE DANO
# ==================================================

func recibir_dano(cantidad: int) -> void:
	recibir_dano_talus(float(cantidad), false)


func recibir_dano_talus(cantidad: float, es_nucleo: bool) -> void:
	if cantidad <= 0:
		return

	if fase_actual == Fase.ENTERRADO:
		despertar_talus()
		return

	if fase_actual != Fase.PIEDRA and fase_actual != Fase.LAVA:
		return

	var dano_final: float = cantidad

	if not es_nucleo:
		if fase_actual == Fase.PIEDRA:
			dano_final *= (1.0 - reduccion_dano_cuerpo)
		elif fase_actual == Fase.LAVA:
			dano_final *= (1.0 - reduccion_dano_lava)

	var dano_entero: int = maxi(1, roundi(dano_final))

	vida = maxi(vida - dano_entero, 0)

	# Talus no puede morir en la primera fase.
	if fase_actual == Fase.PIEDRA:
		vida = maxi(vida, 1)

	vida_cambiada.emit(vida)

	if barra_vida_enemigo:
		barra_vida_enemigo.value = vida

	if fase_actual == Fase.PIEDRA:
		if vida <= vida_maxima * umbral_transformacion:
			transformar_en_lava()

	elif fase_actual == Fase.LAVA:
		if vida <= 0:
			derrotar_talus()
func lanzar_proyectiles_magma() -> void:
	if escena_magma == null:
		push_warning("No se asigno la escena de magma")
		return

	var origen = _pies() + Vector2(0, -30)
	var centro = _pies()
	var angulo_inicial = randf_range(0.0, TAU)

	for i in range(cantidad_magma):
		var angulo = angulo_inicial + TAU * float(i) / cantidad_magma

		var distancia = randf_range(
			distancia_minima_magma,
			distancia_maxima_magma
		)

		var direccion = Vector2(cos(angulo), sin(angulo))
		var destino = centro + direccion * distancia

		var proyectil = escena_magma.instantiate()

		get_parent().add_child(proyectil)

		proyectil.lanzar(origen, destino)

# ==================================================
# DESPERTAR DE PIEDRA
# ==================================================

func despertar_talus() -> void:
	if fase_actual != Fase.ENTERRADO:
		return

	fase_actual = Fase.DESPERTANDO
	estado = "despertando"
	esta_atacando = true
	velocity = Vector2.ZERO

	print("Talus esta despertando")

	if imagen_personaje.sprite_frames.has_animation("despertar"):
		imagen_personaje.play("despertar")
		await imagen_personaje.animation_finished
	else:
		await get_tree().create_timer(2.0).timeout

	if not is_inside_tree():
		return

	fase_actual = Fase.PIEDRA
	estado = "patrullando"
	esta_atacando = false

	if barra_vida_enemigo:
		barra_vida_enemigo.show()

	posicion_inicial = global_position
	esperando_patruya = false

	elegir_destino_patruya()

	jugador_objetivo = _jugador_cercano()

	reproducir_animacion_talus("reposo_piedra")

	print("Talus ha despertado")


# ==================================================
# TRANSFORMACION A LAVA
# ==================================================

func transformar_en_lava() -> void:
	if fase_actual != Fase.PIEDRA:
		return

	fase_actual = Fase.TRANSFORMACION
	estado = "transformacion"
	esta_atacando = true
	velocity = Vector2.ZERO

	jugador_objetivo = null
	soltar_hueco()

	ataque_actual_talus = ""
	impacto_realizado = false

	if barra_vida_enemigo:
		barra_vida_enemigo.hide()

	print("Talus se hunde en la lava")

	if imagen_personaje.sprite_frames.has_animation("transformacion_lava"):
		imagen_personaje.play("transformacion_lava")
		await imagen_personaje.animation_finished

	if not is_inside_tree():
		return

	preparar_fase_lava()


# ==================================================
# REAPARICION AL FINAL DEL NIVEL
# ==================================================

func preparar_fase_lava() -> void:
	fase_actual = Fase.SUMERGIDO_LAVA
	estado = "sumergido_lava"
	esta_atacando = false
	velocity = Vector2.ZERO

	dano = dano_lava
	velocidad = velocidad_fase_2

	# Se conserva la vida restante.
	# No se modifica vida ni vida_maxima.

	if is_instance_valid(punto_reaparicion_lava):
		global_position = punto_reaparicion_lava.global_position
	else:
		push_warning("Talus no tiene punto de reaparicion asignado")

	posicion_inicial = global_position
	destino_patruya = global_position
	ultima_posicion_lava = global_position

	jugador_objetivo = null
	esperando_patruya = false

	tiempo_golpe_talus = 0.0
	tiempo_erupcion_talus = 0.0

	if barra_vida_enemigo:
		barra_vida_enemigo.hide()

	if imagen_personaje.sprite_frames.has_animation("sumergido_lava"):
		imagen_personaje.play("sumergido_lava")

	elif imagen_personaje.sprite_frames.has_animation("aparicion_lava"):
		imagen_personaje.animation = "aparicion_lava"
		imagen_personaje.stop()
		imagen_personaje.set_frame_and_progress(0, 0.0)

	print("Talus espera sumergido")
	print("Vida restante: ", vida)

	talus_transformado.emit()


# ==================================================
# EMERGER DE LA LAVA
# ==================================================

func emerger_talus() -> void:
	if fase_actual != Fase.SUMERGIDO_LAVA:
		return

	fase_actual = Fase.EMERGIENDO_LAVA
	estado = "emergiendo_lava"
	esta_atacando = true
	velocity = Vector2.ZERO

	if imagen_personaje.sprite_frames.has_animation("aparicion_lava"):
		imagen_personaje.play("aparicion_lava")
		await imagen_personaje.animation_finished

	if not is_inside_tree():
		return

	fase_actual = Fase.LAVA
	estado = "patrullando"
	esta_atacando = false

	if barra_vida_enemigo:
		barra_vida_enemigo.value = vida
		barra_vida_enemigo.show()

	jugador_objetivo = _jugador_cercano()

	esperando_patruya = false
	elegir_destino_patruya()

	reproducir_animacion_talus("reposo_lava")

	print("Talus ha emergido de la lava")
	print("Vida restante: ", vida)

	talus_emergido.emit()


# ==================================================
# PROCESAMIENTO PRINCIPAL
# ==================================================

func _physics_process(_delta: float) -> void:

	match fase_actual:
		Fase.ENTERRADO, Fase.DESPERTANDO, Fase.TRANSFORMACION, Fase.EMERGIENDO_LAVA, Fase.DERROTADO:
			velocity = Vector2.ZERO
			return

		Fase.SUMERGIDO_LAVA:
			velocity = Vector2.ZERO

			var jugador = _jugador_cercano()

			if jugador != null:
				jugador_objetivo = jugador
				emerger_talus()

			return

	tiempo_golpe_talus = maxf(0.0, tiempo_golpe_talus - _delta)
	tiempo_erupcion_talus = maxf(0.0, tiempo_erupcion_talus - _delta)
	
	if esta_atacando or vida <= 0:
		velocity = Vector2.ZERO
		return

	# Comprobar si el objetivo se ha alejado.

	if _es_objetivo_valido(jugador_objetivo):
		var distancia_objetivo = _pies().distance_to(
			_pies_de(jugador_objetivo)
		)

		if distancia_objetivo > distancia_abandono:
			jugador_objetivo = null
			soltar_hueco()
			esperando_patruya = false
			elegir_destino_patruya()
		else:
			_reelegir_objetivo(_delta)

	if not _es_objetivo_valido(jugador_objetivo):
		jugador_objetivo = _jugador_cercano()
		soltar_hueco()

	# Perseguir y atacar.

	if _es_objetivo_valido(jugador_objetivo):
		estado = "persiguiendo"

		var distancia = _pies().distance_to(
			_pies_de(jugador_objetivo)
		)
		if fase_actual == Fase.LAVA:
			if distancia <= alcance_erupcion:
				if tiempo_erupcion_talus <= 0.0:
					iniciar_erupcion_talus()
					return

		if distancia <= alcance_golpe:
			velocity = Vector2.ZERO

			if tiempo_golpe_talus <= 0.0:
				if fase_actual == Fase.PIEDRA:
					iniciar_ataque_piedra()

				elif fase_actual == Fase.LAVA:
					iniciar_ataque_lava()
		else:
			mover_hacia_objetivo(distancia)
	else:
		estado = "patrullando"
		patrullar_talus()

	move_and_slide()

	actualizar_animacion_talus()

	if fase_actual == Fase.LAVA:
		dejar_rastro_lava()


# ==================================================
# DETECCION DE JUGADORES
# ==================================================
func aplicar_golpe_talus() -> void:
	for jugador in get_tree().get_nodes_in_group("Jugador"):

		if not _es_objetivo_valido(jugador):
			continue

		var distancia = _pies().distance_to(_pies_de(jugador))

		if distancia > alcance_golpe:
			continue

		if jugador.has_method("recibir_dano"):
			jugador.recibir_dano(dano)

func _jugador_cercano() -> Node2D:
	var mejor: Node2D = null
	var mejor_puntaje: float = INF

	for jugador in get_tree().get_nodes_in_group("Jugador"):

		if not _es_objetivo_valido(jugador):
			continue

		if _pies().distance_to(_pies_de(jugador)) > distancia_deteccion:
			continue

		var puntaje := _puntaje_objetivo(jugador)

		if puntaje < mejor_puntaje:
			mejor = jugador
			mejor_puntaje = puntaje

	return mejor


func _on_area_deteccion_body_entered(body: Node2D) -> void:
	if fase_actual != Fase.PIEDRA and fase_actual != Fase.LAVA:
		return

	if not body.is_in_group("Jugador"):
		return

	if not _es_objetivo_valido(body):
		return

	if not _es_objetivo_valido(jugador_objetivo):
		jugador_objetivo = body


func _on_area_deteccion_body_exited(_body: Node2D) -> void:
	# La distancia de abandono se controla
	# desde _physics_process().
	pass


# ==================================================
# PATRULLAJE
# ==================================================

func elegir_destino_patruya() -> void:
	var mitad_ancho = ancho_patruya / 2.0
	var mitad_alto = alto_patruya / 2.0

	if randf() < probabilidad_vertical:
		destino_patruya = Vector2(
			global_position.x,
			posicion_inicial.y + randf_range(
				-mitad_alto, mitad_alto
			)
		)

	else:
		destino_patruya = Vector2(
			posicion_inicial.x + randf_range(
				-mitad_ancho, mitad_ancho
			),
			global_position.y
		)


func patrullar_talus() -> void:
	if esperando_patruya:
		velocity = Vector2.ZERO
		return

	var distancia = global_position.distance_to(
		destino_patruya
	)

	if distancia <= 3.0:
		velocity = Vector2.ZERO
		esperar_y_cambiar_destino()
		return

	var direccion_movimiento = (
		destino_patruya - global_position
	).normalized()

	velocity = direccion_movimiento * velocidad_patruya

	if absf(direccion_movimiento.x) > 0.01:
		voltear_hacia(direccion_movimiento.x)


func esperar_y_cambiar_destino() -> void:
	if esperando_patruya:
		return

	esperando_patruya = true

	await get_tree().create_timer(pausa_patruya).timeout

	if not is_inside_tree():
		return

	esperando_patruya = false

	if fase_actual != Fase.PIEDRA and fase_actual != Fase.LAVA:
		return

	if _es_objetivo_valido(jugador_objetivo):
		return

	elegir_destino_patruya()


# ==================================================
# ANIMACIONES
# ==================================================

func voltear_hacia(dir_x: float) -> void:
	if dir_x == 0.0:
		return

	super.voltear_hacia(dir_x)

	imagen_personaje.flip_h = sprite.flip_h


func reproducir_animacion_talus(nombre: String) -> void:
	if not imagen_personaje.sprite_frames.has_animation(nombre):
		return

	if imagen_personaje.animation != nombre or not imagen_personaje.is_playing():
		imagen_personaje.play(nombre)


func actualizar_animacion_talus() -> void:
	if esta_atacando:
		return

	match fase_actual:

		Fase.PIEDRA:
			if velocity.is_zero_approx():
				reproducir_animacion_talus("reposo_piedra")
			else:
				reproducir_animacion_talus("caminar")

		Fase.LAVA:
			if velocity.is_zero_approx():
				reproducir_animacion_talus("reposo_lava")
			else:
				reproducir_animacion_talus("caminar_lava")


# ==================================================
# RASTRO DE LAVA
# ==================================================

func dejar_rastro_lava() -> void:
	if fase_actual != Fase.LAVA:
		return

	if global_position.distance_to(ultima_posicion_lava) < distancia_entre_charcos:
		return

	var charco = escena_zona_lava.instantiate()

	get_parent().add_child(charco)

	charco.global_position = global_position

	ultima_posicion_lava = global_position


# ==================================================
# MUERTE DEFINITIVA
# ==================================================

func morir() -> void:
	if fase_actual == Fase.PIEDRA:
		vida = maxi(vida, 1)
		transformar_en_lava()

	elif fase_actual == Fase.LAVA:
		derrotar_talus()

func iniciar_ataque_piedra() -> void:
	if fase_actual != Fase.PIEDRA:
		return

	if esta_atacando:
		return

	if tiempo_golpe_talus > 0.0:
		return

	if not _es_objetivo_valido(jugador_objetivo):
		return

	estado = "atacando"
	esta_atacando = true
	velocity = Vector2.ZERO

	ataque_actual_talus = "ataque_piedra"
	impacto_realizado = false

	var dir_x = jugador_objetivo.global_position.x - global_position.x
	voltear_hacia(dir_x)

	imagen_personaje.stop()
	imagen_personaje.play("ataque_piedra")
func iniciar_ataque_lava() -> void:
	if fase_actual != Fase.LAVA:
		return

	if esta_atacando:
		return

	if tiempo_golpe_talus > 0.0:
		return

	if not _es_objetivo_valido(jugador_objetivo):
		return

	estado = "atacando"
	esta_atacando = true
	velocity = Vector2.ZERO

	ataque_actual_talus = "ataque_lava"
	impacto_realizado = false

	var dir_x = jugador_objetivo.global_position.x - global_position.x
	voltear_hacia(dir_x)

	imagen_personaje.stop()
	imagen_personaje.play("ataque_lava")
func iniciar_erupcion_talus() -> void:
	if fase_actual != Fase.LAVA:
		return

	if esta_atacando:
		return

	if tiempo_erupcion_talus > 0.0:
		return

	if not _es_objetivo_valido(jugador_objetivo):
		return

	estado = "atacando"
	esta_atacando = true
	velocity = Vector2.ZERO

	ataque_actual_talus = "lanzar_lava"
	impacto_realizado = false

	imagen_personaje.stop()
	imagen_personaje.play("lanzar_lava")

func derrotar_talus() -> void:
	if fase_actual != Fase.LAVA:
		return

	fase_actual = Fase.DERROTADO
	estado = "derrotado"
	esta_atacando = true
	velocity = Vector2.ZERO

	jugador_objetivo = null
	soltar_hueco()

	if barra_vida_enemigo:
		barra_vida_enemigo.hide()

	if imagen_personaje.sprite_frames.has_animation("muerte"):
		imagen_personaje.play("muerte")
		await imagen_personaje.animation_finished

	if not is_inside_tree():
		return

	print("Talus derrotado definitivamente")

	talus_derrotado.emit()

	queue_free()
func _on_animacion_talus_frame_changed() -> void:
	if impacto_realizado:
		return

	if not esta_atacando:
		return

	if imagen_personaje.animation != ataque_actual_talus:
		return

	match fase_actual:
		Fase.PIEDRA:
			if ataque_actual_talus == "ataque_piedra":
				if imagen_personaje.frame == 7:
					impacto_realizado = true
					aplicar_golpe_talus()
					print("Impacto de piedra")

		Fase.LAVA:
			if ataque_actual_talus == "ataque_lava":
				if imagen_personaje.frame == 6:
					impacto_realizado = true
					aplicar_golpe_talus()
					print("Impacto de lava")

			elif ataque_actual_talus == "lanzar_lava":
				if imagen_personaje.frame == 6:
					impacto_realizado = true
					lanzar_proyectiles_magma()
					print("Erupcion de Talus")
					
func _on_animacion_talus_animation_finished() -> void:
	if ataque_actual_talus == "":
		return

	if imagen_personaje.animation != ataque_actual_talus:
		return

	match ataque_actual_talus:
		"ataque_piedra":
			tiempo_golpe_talus = cooldown_golpe_piedra

		"ataque_lava":
			tiempo_golpe_talus = cooldown_golpe_lava

		"lanzar_lava":
			tiempo_erupcion_talus = cooldown_erupcion

		_:
			return

	esta_atacando = false
	ataque_actual_talus = ""
	impacto_realizado = false
	estado = "reposo"

	actualizar_animacion_talus()
