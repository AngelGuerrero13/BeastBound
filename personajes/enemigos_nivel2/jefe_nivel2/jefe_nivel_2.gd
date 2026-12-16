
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

## Lo que hace durante las fases PIEDRA y LAVA (ver combatir()).
enum Accion {
	PATRULLANDO,
	PERSIGUIENDO,
	ATACANDO,
	ATURDIDO
}

## Fotograma de cada ataque en el que hace efecto.
const FOTOGRAMA_IMPACTO := {
	"ataque_piedra": 3,
	"ataque_lava": 6,
	"lanzar_lava": 6
}

var fase_actual = Fase.ENTERRADO
var accion := Accion.PATRULLANDO

@onready var imagen_personaje: AnimatedSprite2D = $AnimacionTalus
@onready var sombra_talus: Sprite2D = $Sombra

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
## Distancia a la que despierta o sale de la lava. Ya en combate persigue a cualquiera.
@export var distancia_deteccion: float = 120.0

@export_group("Ataques Talus")
## Hasta donde llega el puno por delante de los pies de Talus.
@export var alcance_golpe: float = 45.0
## Diferencia de altura en el suelo a la que aun acierta.
@export var alto_golpe: float = 16.0
## Distancia al jugador a la que se coloca para golpear.
@export var distancia_golpe: float = 32.0
@export var alcance_erupcion: float = 180.0
@export var cooldown_golpe_piedra: float = 1.5
@export var cooldown_golpe_lava: float = 1.0
@export var cooldown_erupcion: float = 5.0
## Descanso minimo tras cualquier ataque.
@export var pausa_entre_ataques: float = 0.6
## Segundos que no se le puede volver a aturdir.
@export var pausa_entre_aturdimientos: float = 4.0

@export_group("Fase inicial")
## Activado: empieza sumergido en la lava, con la vida que le queda tras la fase
## de piedra (arena de lava). Desactivado: empieza enterrado (arena de piedra).
@export var empieza_en_lava: bool = false

@export_group("Rastro de lava")
@export var distancia_entre_charcos: float = 35.0

var posicion_inicial: Vector2
var destino_patruya: Vector2
var espera_patruya: float = 0.0

var escena_zona_lava = preload("res://personajes/enemigos_nivel2/jefe_nivel2/ZonaLava.tscn")
var ultima_posicion_lava: Vector2

var tiempo_golpe_talus: float = 0.0
var tiempo_erupcion_talus: float = 0.0
var tiempo_aturdido: float = 0.0
var tiempo_inmune_aturdir: float = 0.0

## Va camino de su puesto junto al jugador.
var caminando: bool = false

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

	if empieza_en_lava:
		vida = vida_al_transformarse()
		preparar_fase_lava()
		return

	fase_actual = Fase.ENTERRADO
	velocity = Vector2.ZERO
	esta_atacando = false

	jugador_objetivo = null

	reproducir_animacion_talus("enterrado")

	if barra_vida_enemigo:
		barra_vida_enemigo.min_value = vida_al_transformarse()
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

	# La fase de piedra termina siempre con la misma vida: es con la que
	# empieza la fase de lava, que esta en otra escena.
	if fase_actual == Fase.PIEDRA:
		vida = maxi(vida, vida_al_transformarse())

	vida_cambiada.emit(vida)
	if vida > 0 and (fase_actual == Fase.LAVA or vida > vida_al_transformarse()):
		$Sonidos.recibir_golpe(es_nucleo)

	if barra_vida_enemigo:
		barra_vida_enemigo.value = vida

	if fase_actual == Fase.PIEDRA:
		if vida <= vida_al_transformarse():
			transformar_en_lava()

	elif fase_actual == Fase.LAVA:
		if vida <= 0:
			derrotar_talus()


## Vida con la que termina la fase de piedra y empieza la de lava.
func vida_al_transformarse() -> int:
	return maxi(1, roundi(vida_maxima * umbral_transformacion))


func lanzar_proyectiles_magma() -> void:
	if escena_magma == null:
		push_warning("No se asigno la escena de magma")
		return

	var origen := _pies() + Vector2(0, -30)
	var destinos: Array[Vector2] = []

	# Una roca va a donde esta parado cada jugador; las demas caen alrededor.
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if destinos.size() < cantidad_magma and _es_objetivo_valido(jugador) \
				and _distancia_a(jugador) <= alcance_erupcion:
			destinos.append(_pies_de(jugador))

	var angulo_inicial := randf_range(0.0, TAU)
	var restantes := cantidad_magma - destinos.size()

	for i in restantes:
		var rumbo := Vector2.from_angle(angulo_inicial + TAU * float(i) / restantes)
		destinos.append(_dentro_de_la_arena(
			_pies() + rumbo * randf_range(distancia_minima_magma, distancia_maxima_magma)
		))

	for i in destinos.size():
		var destino := destinos[i]
		var proyectil = escena_magma.instantiate()
		get_parent().add_child(proyectil)
		# Toda la descarga cae a la vez. Basta con escuchar una de las rocas.
		if i == 0:
			proyectil.impacto.connect($Sonidos.caida_magma, CONNECT_ONE_SHOT)
		proyectil.lanzar(origen, destino)


## Si entre Talus y el punto hay una pared, devuelve el suelo justo antes de ella.
func _dentro_de_la_arena(punto: Vector2) -> Vector2:
	return _dentro_de_la_arena_desde(_pies(), punto)


func _dentro_de_la_arena_desde(origen: Vector2, punto: Vector2) -> Vector2:
	var consulta := PhysicsRayQueryParameters2D.create(origen, punto, 1)
	var choque := get_world_2d().direct_space_state.intersect_ray(consulta)
	if choque.is_empty():
		return punto
	return choque.position + choque.normal * 8.0


# ==================================================
# DESPERTAR DE PIEDRA
# ==================================================

func despertar_talus() -> void:
	if fase_actual != Fase.ENTERRADO:
		return

	fase_actual = Fase.DESPERTANDO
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
	sombra_talus.show()
	esta_atacando = false

	if barra_vida_enemigo:
		barra_vida_enemigo.show()

	posicion_inicial = global_position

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
	esta_atacando = true
	velocity = Vector2.ZERO

	jugador_objetivo = null
	soltar_hueco()

	ataque_actual_talus = ""
	impacto_realizado = false

	if barra_vida_enemigo:
		barra_vida_enemigo.hide()

	$HitBox.set_deferred("monitorable", false)
	$Nucleo.set_deferred("monitorable", false)
	print("Talus se hunde en la lava")

	if imagen_personaje.sprite_frames.has_animation("transformacion_lava"):
		imagen_personaje.play("transformacion_lava")
		await imagen_personaje.animation_finished

	if not is_inside_tree():
		return

	talus_transformado.emit()

	# La poza que deja se desvanece. Talus sigue en la arena de lava.
	imagen_personaje.set_process(false)
	var desvanecer := create_tween().set_parallel()
	desvanecer.tween_property(imagen_personaje, "scale", Vector2(0.05, 0.035), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	desvanecer.tween_property(imagen_personaje, "position:y", -5.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	desvanecer.tween_property(self, "modulate:a", 0.0, 0.5)
	await desvanecer.finished

	# GestorJefe abre la salida con esta senal.
	ha_muerto.emit()
	queue_free()


# ==================================================
# INICIO DE LA FASE DE LAVA
# ==================================================

func preparar_fase_lava() -> void:
	if barra_vida_enemigo:
		barra_vida_enemigo.min_value = 0
		barra_vida_enemigo.max_value = vida_al_transformarse()
	fase_actual = Fase.SUMERGIDO_LAVA
	sombra_talus.hide()
	esta_atacando = false
	velocity = Vector2.ZERO

	dano = dano_lava
	velocidad = velocidad_fase_2

	posicion_inicial = global_position
	destino_patruya = global_position
	ultima_posicion_lava = global_position

	jugador_objetivo = null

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


# ==================================================
# EMERGER DE LA LAVA
# ==================================================

func emerger_talus() -> void:
	if fase_actual != Fase.SUMERGIDO_LAVA:
		return

	fase_actual = Fase.EMERGIENDO_LAVA
	esta_atacando = true
	velocity = Vector2.ZERO

	if imagen_personaje.sprite_frames.has_animation("aparicion_lava"):
		imagen_personaje.play("aparicion_lava")
		await imagen_personaje.animation_finished

	if not is_inside_tree():
		return

	fase_actual = Fase.LAVA
	sombra_talus.show()
	esta_atacando = false

	if barra_vida_enemigo:
		barra_vida_enemigo.value = vida
		barra_vida_enemigo.show()

	jugador_objetivo = _jugador_cercano()

	elegir_destino_patruya()

	reproducir_animacion_talus("reposo_lava")

	print("Talus ha emergido de la lava")
	print("Vida restante: ", vida)

	talus_emergido.emit()


# ==================================================
# PROCESAMIENTO PRINCIPAL
# ==================================================

func _physics_process(delta: float) -> void:
	match fase_actual:
		Fase.TRANSFORMACION:
			# Retrocede, luego se sumerge y huye bajo el suelo.
			var f := imagen_personaje.frame + imagen_personaje.frame_progress
			var retirada := (1.0 - smoothstep(2, 4, f)) * smoothstep(0, 1, f)
			velocity = -obtener_direccion_frente() * 48.0 * retirada
			move_and_slide()
		Fase.ENTERRADO:
			velocity = Vector2.ZERO

			# Despierta al acercarse un jugador o al recibir un golpe.
			if _jugador_cercano() != null:
				despertar_talus()

		Fase.SUMERGIDO_LAVA:
			velocity = Vector2.ZERO

			if _jugador_cercano() != null:
				emerger_talus()

		Fase.PIEDRA, Fase.LAVA:
			combatir(delta)

		_:
			velocity = Vector2.ZERO


# ==================================================
# MAQUINA DE ESTADOS DEL COMBATE
# ==================================================
#
#  PATRULLANDO -> PERSIGUIENDO   hay un jugador vivo
#  PERSIGUIENDO -> ATACANDO      elegir_ataque() devuelve uno
#  ATACANDO -> PERSIGUIENDO      termina la animacion del ataque
#  cualquiera -> ATURDIDO        aturdir(); al acabar, vuelve a perseguir
#
# cambiar_accion() es el unico sitio donde cambia el estado.

func cambiar_accion(nueva: Accion) -> void:
	accion = nueva
	esta_atacando = nueva == Accion.ATACANDO
	velocity = Vector2.ZERO
	caminando = false

	if nueva != Accion.ATACANDO:
		ataque_actual_talus = ""


func combatir(delta: float) -> void:
	tiempo_golpe_talus = maxf(0.0, tiempo_golpe_talus - delta)
	tiempo_erupcion_talus = maxf(0.0, tiempo_erupcion_talus - delta)
	tiempo_inmune_aturdir = maxf(0.0, tiempo_inmune_aturdir - delta)

	match accion:
		Accion.ATACANDO:
			# Lo conduce la animacion: ver _on_animacion_talus_frame_changed().
			velocity = Vector2.ZERO
			return

		Accion.ATURDIDO:
			velocity = Vector2.ZERO
			tiempo_aturdido -= delta
			if tiempo_aturdido <= 0.0:
				tiempo_inmune_aturdir = pausa_entre_aturdimientos
				cambiar_accion(Accion.PERSIGUIENDO)
			return

		Accion.PATRULLANDO:
			jugador_objetivo = _jugador_cercano()
			if jugador_objetivo != null:
				cambiar_accion(Accion.PERSIGUIENDO)
			else:
				patrullar_talus(delta)

		Accion.PERSIGUIENDO:
			if _es_objetivo_valido(jugador_objetivo):
				_reelegir_objetivo(delta)
			else:
				jugador_objetivo = _jugador_cercano()

			if jugador_objetivo == null:
				posicion_inicial = global_position
				elegir_destino_patruya()
				cambiar_accion(Accion.PATRULLANDO)
			else:
				var ataque := elegir_ataque()
				if ataque != "":
					iniciar_ataque_talus(ataque)
					return
				perseguir_talus()

	move_and_slide()
	actualizar_animacion_talus()

	if fase_actual == Fase.LAVA:
		dejar_rastro_lava()


## Ataque que puede usar ahora mismo contra su objetivo, o "" si ninguno.
func elegir_ataque() -> String:
	if fase_actual == Fase.LAVA and tiempo_erupcion_talus <= 0.0 \
			and _distancia_a(jugador_objetivo) <= alcance_erupcion:
		return "lanzar_lava"

	if tiempo_golpe_talus <= 0.0 and _al_alcance_del_golpe(jugador_objetivo):
		return "ataque_lava" if fase_actual == Fase.LAVA else "ataque_piedra"

	return ""


func iniciar_ataque_talus(ataque: String) -> void:
	cambiar_accion(Accion.ATACANDO)
	ataque_actual_talus = ataque
	impacto_realizado = false
	_mirar_al_objetivo()

	imagen_personaje.stop()
	imagen_personaje.play(ataque)


## Pone en marcha la espera del ataque que acaba de terminar o de cortarse.
func _terminar_ataque() -> void:
	match ataque_actual_talus:
		"ataque_piedra":
			tiempo_golpe_talus = cooldown_golpe_piedra
		"ataque_lava":
			tiempo_golpe_talus = cooldown_golpe_lava
		"lanzar_lava":
			tiempo_erupcion_talus = cooldown_erupcion

	# Respiro para los jugadores: nunca encadena dos ataques seguidos.
	tiempo_golpe_talus = maxf(tiempo_golpe_talus, pausa_entre_ataques)
	tiempo_erupcion_talus = maxf(tiempo_erupcion_talus, pausa_entre_ataques)


## La embestida del tanque corta el ataque y lo deja quieto. Despues es inmune un
## rato, para que no se le pueda aturdir sin parar.
func aturdir(duracion: float) -> void:
	if fase_actual != Fase.PIEDRA and fase_actual != Fase.LAVA:
		return
	if accion == Accion.ATURDIDO or tiempo_inmune_aturdir > 0.0:
		return

	if accion == Accion.ATACANDO:
		_terminar_ataque()

	cambiar_accion(Accion.ATURDIDO)
	tiempo_aturdido = duracion
	actualizar_animacion_talus()


## Camina hasta ponerse a un lado del jugador, en su misma fila. Una vez colocado
## no vuelve a andar hasta que el jugador sale del alcance del golpe.
func perseguir_talus() -> void:
	var pies := _pies()
	var pies_jugador := _pies_de(jugador_objetivo)

	if not caminando and _al_alcance_del_golpe(jugador_objetivo):
		velocity = Vector2.ZERO
		_mirar_al_objetivo()
		return

	var lado := 1.0 if pies.x >= pies_jugador.x else -1.0
	var puesto := pies_jugador + Vector2(lado * distancia_golpe, 0.0)

	# Contra una pared no cabe por ese lado: va por el otro.
	if _dentro_de_la_arena_desde(pies_jugador, puesto) != puesto:
		lado = -lado
		puesto = pies_jugador + Vector2(lado * distancia_golpe, 0.0)

	var rumbo := puesto - pies

	if rumbo.length() < 3.0:
		caminando = false
		velocity = Vector2.ZERO
		_mirar_al_objetivo()
		return

	# Para cambiar de lado rodea al jugador en vez de empujarlo.
	var cruza := signf(pies.x - pies_jugador.x) == -lado
	if cruza and absf(pies.y - pies_jugador.y) < 26.0 and absf(pies.x - pies_jugador.x) < 64.0:
		rumbo = Vector2(rumbo.x * 0.25, 30.0 if pies.y >= pies_jugador.y else -30.0)

	caminando = true
	velocity = rumbo.normalized() * velocidad
	if absf(velocity.x) > 1.0:
		voltear_hacia(velocity.x)


func _mirar_al_objetivo() -> void:
	voltear_hacia(_pies_de(jugador_objetivo).x - _pies().x)


func _distancia_a(jugador: Node2D) -> float:
	return _pies().distance_to(_pies_de(jugador))


## El jugador esta a un lado de Talus, en su fila y al alcance del puno.
func _al_alcance_del_golpe(jugador: Node2D) -> bool:
	var rumbo := _pies_de(jugador) - _pies()
	return absf(rumbo.x) <= alcance_golpe and absf(rumbo.y) <= alto_golpe


# ==================================================
# DETECCION DE JUGADORES
# ==================================================
## Los dos puños de piedra tocan el suelo en el mismo fotograma.
func aplicar_golpe_talus() -> void:
	var frente := obtener_direccion_frente().x
	var golpeados: Dictionary = {}
	if ataque_actual_talus == "ataque_piedra":
		var pies := _pies()
		var primer_puno := _dentro_de_la_arena(pies + Vector2(frente * 19.0, 0))
		var segundo_puno := _dentro_de_la_arena(pies - Vector2(frente * 19.0, 0))
		$"Onda Expansiva".golpear(primer_puno, frente, dano, golpeados)
		$"Onda Segundo Puño".golpear(segundo_puno, -frente, dano, golpeados)
	else:
		var centro := _dentro_de_la_arena(_pies() + Vector2(frente * 25.0, 0))
		$"Onda Expansiva".golpear(centro, frente, dano, golpeados)

## Mejor objetivo. Dormido solo ve a los que se acercan; ya en combate persigue a
## cualquiera de la arena, para que no se le pueda disparar de lejos sin respuesta.
func _jugador_cercano() -> Node2D:
	var en_combate: bool = fase_actual == Fase.PIEDRA or fase_actual == Fase.LAVA
	var mejor: Node2D = null
	var mejor_puntaje: float = INF

	for jugador in get_tree().get_nodes_in_group("Jugador"):

		if not _es_objetivo_valido(jugador):
			continue

		if not en_combate and _distancia_a(jugador) > distancia_deteccion:
			continue

		var puntaje := _puntaje_objetivo(jugador)

		if puntaje < mejor_puntaje:
			mejor = jugador
			mejor_puntaje = puntaje

	return mejor


func _on_area_deteccion_body_entered(_body: Node2D) -> void:
	# El objetivo lo elige combatir().
	pass


func _on_area_deteccion_body_exited(_body: Node2D) -> void:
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


func patrullar_talus(delta: float) -> void:
	if espera_patruya > 0.0:
		espera_patruya -= delta
		velocity = Vector2.ZERO
		return

	var rumbo := destino_patruya - global_position

	# El destino puede quedar detras de una pared: si choca, elige otro.
	if rumbo.length() <= 3.0 or get_slide_collision_count() > 0:
		velocity = Vector2.ZERO
		espera_patruya = pausa_patruya
		elegir_destino_patruya()
		return

	velocity = rumbo.normalized() * velocidad_patruya

	if absf(velocity.x) > 0.3:
		voltear_hacia(velocity.x)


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
		vida = vida_al_transformarse()
		transformar_en_lava()

	elif fase_actual == Fase.LAVA:
		derrotar_talus()

func derrotar_talus() -> void:
	if fase_actual != Fase.LAVA:
		return

	fase_actual = Fase.DERROTADO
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
	ha_muerto.emit()

	queue_free()


func _on_animacion_talus_frame_changed() -> void:
	if accion != Accion.ATACANDO or impacto_realizado:
		return

	if imagen_personaje.animation != ataque_actual_talus:
		return

	if imagen_personaje.frame < FOTOGRAMA_IMPACTO[ataque_actual_talus]:
		return

	impacto_realizado = true

	if ataque_actual_talus == "lanzar_lava":
		$Sonidos/Erupcion.play()
		lanzar_proyectiles_magma()
	else:
		$Sonidos.impacto(fase_actual == Fase.LAVA)
		aplicar_golpe_talus()


func _on_animacion_talus_animation_finished() -> void:
	if accion != Accion.ATACANDO or imagen_personaje.animation != ataque_actual_talus:
		return

	_terminar_ataque()
	cambiar_accion(Accion.PERSIGUIENDO)
	actualizar_animacion_talus()
