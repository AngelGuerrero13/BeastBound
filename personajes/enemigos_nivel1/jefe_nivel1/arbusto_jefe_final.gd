
extends "res://personajes/enemigoBasico/enemigo_basico.gd"

# ==========================================
# ESTADOS DEL JEFE
# ==========================================

enum Estado {
	PATRULLANDO,
	DETECTANDO,
	ATACANDO,
	RECUPERANDO,
	RECIBIENDO_DANO,
	MURIENDO
}

var estado: Estado = Estado.PATRULLANDO
var fase: int = 1
var ataque_actual: String = ""
var ultimo_ataque: String = ""
var tiempo_estado: float = 0.0
var tiempo_impacto: float = 0.0
var impacto_realizado: bool = false

## Se activa al ver a un jugador o al recibir daño. Desde entonces el jefe
## persigue con la mirada a cualquier jugador de la arena, sin límite de rango.
var en_combate: bool = false

## Jugador que lo golpeó por última vez. El jefe lo persigue durante
## "Tiempo Foco Atacante"; mientras tanto ignora a otros atacantes.
var ultimo_atacante: Node2D = null
var tiempo_foco: float = 0.0

# ==========================================
# MOVIMIENTO
# ==========================================

@export_group("Movimiento del jefe")

@export var distancia_patruya: float = 40.0
@export var velocidad_patruya: float = 35.0
@export var rango_deteccion: float = 160.0
## Segundos que el jefe se centra en su último atacante antes de volver
## a elegir al jugador más cercano. Otro atacante no lo distrae en ese tiempo.
@export var tiempo_foco_atacante: float = 3.0
## Velocidad al acercarse a su objetivo entre ataques (en combate).
@export var velocidad_combate: float = 45.0
## Se acerca hasta esta distancia (base del arbusto a los pies del jugador).
## Por debajo de "Rango Raices" puede usar sus raíces.
@export var distancia_combate: float = 45.0
## Si el jugador queda más cerca que esto, retrocede un poco.
@export var distancia_minima_combate: float = 28.0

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

## Alcance horizontal de las raíces, en píxeles de pantalla.
@export var rango_raices: float = 55.0
## Alto de la zona de raíces respecto a su ancho (1 = círculo). Se aplana
## porque la zona está dibujada en el suelo, vista en perspectiva.
@export_range(0.2, 1.0, 0.05) var aplanado_raices: float = 0.55
## Segundos que la zona de raíces se ve en el suelo antes de que empiece
## el golpe: es el tiempo que tienen los jugadores para salir o saltar.
@export var tiempo_aviso_raices: float = 0.6
@export var rango_esporas: float = 130.0

@export var escena_espina: PackedScene
@export var escena_esporas: PackedScene

@export var puede_atacar: bool = true

## Pausa de alerta al detectar por primera vez a un jugador, antes del primer ataque.
@export var tiempo_alerta: float = 0.7

var direccion_ataque: Vector2 = Vector2.LEFT

## Segundos de preparación que le quedan al ataque actual (solo raíces).
var tiempo_preparacion: float = 0.0
var tween_aviso: Tween

# ==========================================
# REACCIÓN AL DAÑO
# ==========================================

@export_group("Reacción al daño")

## Tinte del arbusto en el instante del golpe.
@export var color_golpe: Color = Color(1.0, 0.35, 0.35)
## Segundos que tarda en volver a su color y forma normales.
@export var duracion_golpe: float = 0.18
## Cuánto se aplasta al recibir un golpe (0.1 = un 10 %).
@export_range(0.0, 0.5, 0.01) var aplastamiento_golpe: float = 0.12

var tween_golpe: Tween
var escala_arbusto: Vector2
var estado_anterior: Estado
var tiempo_estado_anterior: float = 0.0
# ==========================================
# NODOS
# ==========================================

@onready var detector: Area2D = $Area2D
@onready var animacion_arbusto: AnimatedSprite2D = $AnimacionArbusto
@onready var interfaz_jefe: CanvasLayer = $"Interfaz Jefe"
@onready var barra_jefe = $"Interfaz Jefe/Barra Vida Jefe"
@onready var aviso_raices: Polygon2D = $"Aviso Raices"

# ==========================================
# INICIALIZACIÓN
# ==========================================

func _ready() -> void:

	es_jugador = false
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
	escala_arbusto = animacion_arbusto.scale

	dibujar_aviso_raices()
	aviso_raices.visible = false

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
	tiempo_foco = maxf(0.0, tiempo_foco - delta)
	revisar_fase()
	buscar_jugador()

	match estado:

		Estado.PATRULLANDO:

			if is_instance_valid(jugador_objetivo):
				estado = Estado.DETECTANDO
				velocity = Vector2.ZERO
				animacion_arbusto.play("reposo")
				tiempo_estado = tiempo_alerta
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

				# Alerta: solo la primera vez que detecta a alguien.
				tiempo_estado -= delta

				if tiempo_estado <= 0.0 and puede_atacar and not esta_atacando:
					elegir_ataque()

		Estado.ATACANDO:

			velocity = Vector2.ZERO
			procesar_ataque(delta)

		Estado.RECUPERANDO:

			# Entre ataques camina hacia su objetivo; al atacar se queda quieto.
			tiempo_estado -= delta
			acercarse_al_objetivo()

			if tiempo_estado <= 0.0:
				esta_atacando = false
				puede_atacar = true
				tiempo_estado = 0.0

				if is_instance_valid(jugador_objetivo):
					estado = Estado.DETECTANDO
				else:
					estado = Estado.PATRULLANDO
		Estado.RECIBIENDO_DANO:

			velocity = Vector2.ZERO
			tiempo_estado -= delta

			if tiempo_estado <= 0.0:
				estado = estado_anterior
				tiempo_estado = tiempo_estado_anterior
				animacion_arbusto.play("reposo")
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
	var distancia_menor: float = INF if en_combate else rango_deteccion

	for candidato in get_tree().get_nodes_in_group("Jugador"):

		if not _es_objetivo_valido(candidato):
			continue

		var distancia: float = distancia_a(candidato)

		if distancia <= distancia_menor:
			distancia_menor = distancia
			jugador_cercano = candidato

	# Su último atacante tiene prioridad mientras dura el foco.
	if tiempo_foco > 0.0 and _es_objetivo_valido(ultimo_atacante):
		jugador_cercano = ultimo_atacante

	jugador_objetivo = jugador_cercano

	if is_instance_valid(jugador_objetivo):
		en_combate = true


## Distancia desde la base del arbusto (el origen de la escena) hasta los pies
## del jugador. Todos los rangos del jefe se miden así.
func distancia_a(objetivo: Node2D) -> float:

	return global_position.distance_to(_pies_de(objetivo))


## La llaman los ataques de los jugadores (personaje_base, proyectiles y
## veneno) justo antes de hacer daño.
func registrar_atacante(atacante: Node2D) -> void:

	if not jefe_activo() or not is_instance_valid(atacante):
		return

	if not atacante.is_in_group("Jugador"):
		return

	# Durante el foco no cambia de objetivo.
	if tiempo_foco > 0.0 and _es_objetivo_valido(ultimo_atacante):
		return

	ultimo_atacante = atacante
	tiempo_foco = tiempo_foco_atacante
	en_combate = true
	jugador_objetivo = atacante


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


## Movimiento en combate: avanza hasta "Distancia Combate" del objetivo,
## retrocede si está demasiado encima y nunca sale de la cámara.
func acercarse_al_objetivo() -> void:

	if not _es_objetivo_valido(jugador_objetivo):
		velocity = Vector2.ZERO
		animacion_arbusto.play("reposo")
		return

	var hacia: Vector2 = _pies_de(jugador_objetivo) - global_position
	var distancia: float = hacia.length()

	if distancia > distancia_combate:
		velocity = hacia.normalized() * velocidad_combate
	elif distancia < distancia_minima_combate and distancia > 0.01:
		velocity = -hacia.normalized() * velocidad_combate * 0.6
	else:
		velocity = Vector2.ZERO

	_no_salir_de_camara()

	mirar_hacia(hacia)
	animacion_arbusto.play("reposo" if velocity == Vector2.ZERO else "patrullar")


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

	frames.set_animation_loop("recibir daño", false)
	frames.set_animation_loop("muerte", false)

	frames.set_animation_speed("recibir daño", 18.0)
	frames.set_animation_speed("muerte", 5.0)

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

	var pesos: Dictionary = pesos_ataques(jugador_objetivo)

	# No repetir el mismo ataque dos veces seguidas si hay otro posible.
	if pesos.size() > 1 and pesos.has(ultimo_ataque):
		pesos.erase(ultimo_ataque)

	if pesos.is_empty():
		animacion_arbusto.play("reposo")
		return

	apuntar_al_objetivo()

	var elegido: String = elegir_con_pesos(pesos)
	ultimo_ataque = elegido

	iniciar_ataque_jefe(elegido)


## Ataques posibles y su probabilidad según la distancia: de cerca prefiere
## raíces, a media distancia esporas y de lejos solo espinas.
func pesos_ataques(objetivo: Node2D) -> Dictionary:

	var pesos: Dictionary = {}
	var distancia: float = distancia_a(objetivo)

	if en_zona_raices(objetivo):
		pesos["raices"] = 3.0
		if escena_esporas != null:
			pesos["esporas"] = 2.0
		if escena_espina != null:
			pesos["espinas"] = 1.0
	elif distancia <= rango_esporas:
		if escena_esporas != null:
			pesos["esporas"] = 2.0
		if escena_espina != null:
			pesos["espinas"] = 2.0
	elif escena_espina != null:
		pesos["espinas"] = 1.0

	return pesos


func elegir_con_pesos(pesos: Dictionary) -> String:

	var total: float = 0.0
	for peso in pesos.values():
		total += peso

	var tirada: float = randf() * total
	for ataque in pesos:
		tirada -= pesos[ataque]
		if tirada <= 0.0:
			return ataque

	return pesos.keys().back()


## Apunta desde la boca del arbusto al cuerpo del objetivo y lo mira.
## Se llama al elegir el ataque y otra vez al soltarlo, por si el jugador se movió.
func apuntar_al_objetivo() -> void:

	if not _es_objetivo_valido(jugador_objetivo):
		return

	var direccion: Vector2 = (
		jugador_objetivo.global_position
		- $SalidaEspinas.global_position
	).normalized()

	if direccion != Vector2.ZERO:
		direccion_ataque = direccion

	mirar_hacia(direccion_ataque)


## Es un jefe: el aturdimiento del tanque no lo detiene ni le cambia el estado.
func aturdir(_duracion: float) -> void:
	pass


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

	# La barra de vida aparece con su primer ataque.
	_mostrar_barra_jefe()

	var nombre_animacion: String = "ataque " + ataque

	animacion_arbusto.stop()
	animacion_arbusto.play(nombre_animacion)

	tiempo_estado = obtener_duracion_animacion(
		nombre_animacion
	)

	# El ataque ocurre aproximadamente
	# a la mitad de la animación.

	tiempo_impacto = tiempo_estado * 0.5

	tiempo_preparacion = 0.0

	if ataque == "raices":
		preparar_raices()

	print("El Arbusto prepara: ", ataque)


func procesar_ataque(delta: float) -> void:

	# Durante el aviso de raíces el arbusto espera quieto en el primer
	# fotograma; el golpe empieza cuando se acaba.
	if tiempo_preparacion > 0.0:

		tiempo_preparacion -= delta

		if tiempo_preparacion <= 0.0:
			animacion_arbusto.offset = Vector2.ZERO
			animacion_arbusto.play()
		else:
			# Temblor de aviso.
			animacion_arbusto.offset.x = randf_range(-1.0, 1.0)

		return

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

	ocultar_aviso_raices()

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

	apuntar_al_objetivo()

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

		if not _es_objetivo_valido(jugador):
			continue

		if not jugador.has_method("recibir_dano"):
			continue

		if en_zona_raices(jugador):

			# Permitir esquivar las raíces saltando.
			if "altura" in jugador:
				if jugador.altura > 15.0:
					continue

			jugador.recibir_dano(dano_raices)

	# Destello de la zona en el momento del golpe.
	if tween_aviso:
		tween_aviso.kill()

	aviso_raices.modulate.a = 1.0

	tween_aviso = create_tween()
	tween_aviso.tween_property(aviso_raices, "modulate:a", 0.0, 0.25)
	tween_aviso.tween_callback(ocultar_aviso_raices)

	print("Ataque de raíces ejecutado.")


## Elipse en el suelo, centrada en la base del arbusto. Es la misma zona que
## usa ataque_raices(), así que lo que se ve es exactamente lo que golpea.
func en_zona_raices(objetivo: Node2D) -> bool:

	var d: Vector2 = _pies_de(objetivo) - aviso_raices.global_position
	var rx: float = rango_raices
	var ry: float = rango_raices * aplanado_raices

	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0


## Rehace la elipse del nodo "Aviso Raices" con el rango actual. El nodo está
## escalado junto con el jefe, así que se pasa a sus coordenadas locales.
func dibujar_aviso_raices() -> void:

	var escala: Vector2 = aviso_raices.global_scale.abs()
	var rx: float = rango_raices / escala.x
	var ry: float = rango_raices * aplanado_raices / escala.y
	var puntos := PackedVector2Array()

	for i in range(32):
		var angulo: float = TAU * i / 32.0
		puntos.append(Vector2(cos(angulo) * rx, sin(angulo) * ry))

	aviso_raices.polygon = puntos


func preparar_raices() -> void:

	tiempo_preparacion = tiempo_aviso_raices

	# Congelado en el primer fotograma hasta que termine el aviso.
	animacion_arbusto.pause()
	animacion_arbusto.frame = 0

	if tween_aviso:
		tween_aviso.kill()

	aviso_raices.visible = true
	aviso_raices.modulate.a = 0.3

	# La zona late cada vez más rápido mientras se acerca el golpe.
	tween_aviso = create_tween()
	var pulsos: Array[float] = [0.35, 0.25, 0.15]
	var duracion_total: float = 0.0

	for duracion in pulsos:
		duracion_total += duracion

	var factor: float = tiempo_aviso_raices / maxf(duracion_total, 0.01)

	for duracion in pulsos:
		tween_aviso.tween_property(
			aviso_raices, "modulate:a", 0.85, duracion * factor * 0.5
		)
		tween_aviso.tween_property(
			aviso_raices, "modulate:a", 0.35, duracion * factor * 0.5
		)


func ocultar_aviso_raices() -> void:

	if tween_aviso:
		tween_aviso.kill()

	aviso_raices.visible = false
	animacion_arbusto.offset = Vector2.ZERO


# ==========================================
# ATAQUE DE ESPORAS
# ==========================================

func lanzar_esporas() -> void:

	if escena_esporas == null or not jefe_activo():
		return

	apuntar_al_objetivo()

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
			$SalidaEspinas.global_position
			+ direccion_ataque * 25.0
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

	_mostrar_barra_jefe()

	reaccionar_al_golpe()

	# Si le atacan desde lejos, entra en combate igualmente.
	if not en_combate and vida > 0:
		en_combate = true
		buscar_jugador()

	vida_cambiada.emit(vida)

	print("Arbusto recibió ", cantidad, " de daño.")
	print("Vida restante: ", vida)

	if vida <= 0:
		morir()
	else:
		revisar_fase()


## Destello de color y un pequeño aplastamiento. No interrumpe sus ataques:
## es un jefe y no se le puede encadenar.
func reaccionar_al_golpe() -> void:

	if vida <= 0 or estado == Estado.MURIENDO:
		return

	if tween_golpe:
		tween_golpe.kill()

	animacion_arbusto.self_modulate = color_golpe

	tween_golpe = create_tween()

	tween_golpe.tween_property(
		animacion_arbusto,
		"self_modulate",
		Color.WHITE,
		duracion_golpe
	)

	# No interrumpir ataques.
	if estado == Estado.ATACANDO:
		return

	# No reiniciar la animación con golpes consecutivos.
	if estado == Estado.RECIBIENDO_DANO:
		return

	estado_anterior = estado
	tiempo_estado_anterior = tiempo_estado

	estado = Estado.RECIBIENDO_DANO
	velocity = Vector2.ZERO

	animacion_arbusto.stop()
	animacion_arbusto.play("recibir daño")

	tiempo_estado = obtener_duracion_animacion("recibir daño")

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

	ocultar_aviso_raices()

	if tween_golpe:
		tween_golpe.kill()

	animacion_arbusto.self_modulate = Color.WHITE
	animacion_arbusto.scale = escala_arbusto

	collision_layer = 0
	collision_mask = 0

	$HitBox.set_deferred("monitoring", false)
	$HitBox.set_deferred("monitorable", false)

	animacion_arbusto.stop()
	animacion_arbusto.play("muerte")

	await animacion_arbusto.animation_finished

	interfaz_jefe.visible = false

	print("¡El Arbusto Jefe ha sido derrotado!")

	ha_muerto.emit()
	await get_tree().create_timer(2.0).timeout

	var tween = create_tween()

	tween.tween_property(
		animacion_arbusto,
		"modulate:a",
		0.0,
		1.5
	)

	await tween.finished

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


## Barra de vida ancha en el borde inferior (Interfaz Jefe). Aparece una vez.
func _mostrar_barra_jefe() -> void:

	if interfaz_jefe.has_method("mostrar"):
		interfaz_jefe.call("mostrar")
	else:
		interfaz_jefe.visible = true
