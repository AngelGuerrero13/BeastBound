extends "res://personajes/personajeBase/personaje_base.gd"

@export var escena_bola_magica: PackedScene
## Bola del ataque cargado; si está vacía se usa la normal agrandada.
@export var escena_bola_cargada: PackedScene

@export_group("Definitiva: Curación")
## Vida que recupera cada jugador curado (sin pasar de su vida_maxima).
@export var cantidad_curacion: int = 2
## Solo cura a los jugadores que estén a esta distancia o menos del mago.
@export var radio_curacion: float = 250.0
## Segundos hasta poder volver a curar.
@export var recarga_curacion: float = 15.0
## Si está activo, el mago también se cura a sí mismo.
@export var curarse_a_si_mismo: bool = false
## Efecto que aparece a los pies del mago y de cada jugador curado.
@export var escena_aura: PackedScene

const AuraSanadora = preload("res://personajes/clases_jugador/mago/aura_sanadora.gd")

var curacion_disponible := true

@onready var punto_disparo: Marker2D = $"Origen Disparo"
## Animaciones de la escena: idle; atacar (la bola sale en su cuadro 3);
## cargar (bucle 1-2-3-3-2-1 mientras se llena la barra); atacar_cargado (cuadros 4-9,
## la bola sale en la explosión) y definitiva (cura en su último cuadro).
@onready var animaciones: AnimationPlayer = $"Animaciones Personaje"

var _bola_pendiente := false
var _objetivo_pendiente: Node2D = null
var _cargada_pendiente := false
var _curacion_pendiente := false

func _ready() -> void:
	super()
	animaciones.animation_finished.connect(_al_terminar_animacion)

func _process(delta: float) -> void:
	super(delta)
	_animar_carga()
	if es_jugador and curacion_disponible and not (esta_atacando or esta_cargando or esta_aturdido) \
			and Input.is_action_just_pressed(prefijo_input + "_ataque_definitivo"):
		lanzar_definitiva()

## Empieza la animación "definitiva"; la curación llega en su último cuadro.
func lanzar_definitiva() -> void:
	curacion_disponible = false
	esta_atacando = true
	velocity = Vector2.ZERO
	_curacion_pendiente = true
	animaciones.play("definitiva", -1, 1.0 / animaciones.speed_scale)
	animaciones.seek(0.0, true)

## Mientras se lanza la definitiva no se puede atacar ni cargar.
func _en_definitiva() -> bool:
	return _curacion_pendiente or animaciones.current_animation == "definitiva"

func manejar_ataque_normal() -> void:
	if not _en_definitiva():
		super()

func manejar_ataque_cargado(delta: float) -> void:
	if not _en_definitiva():
		super(delta)

## Definitiva: cura a los demás jugadores vivos que estén dentro de radio_curacion.
## La llama la pista de método de "definitiva". Devuelve cuántos jugadores curó.
func ejecutar_curacion() -> int:
	_curacion_pendiente = false
	if curacion_disponible:
		curacion_disponible = false # llamada directa, sin animación
	AuraSanadora.poner_en(escena_aura, self)
	var curados := 0
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if jugador == self and not curarse_a_si_mismo:
			continue
		if not is_instance_valid(jugador) or not ("vida" in jugador) or jugador.vida <= 0:
			continue
		if global_position.distance_to(jugador.global_position) > radio_curacion:
			continue
		var antes: int = jugador.vida
		jugador.vida = mini(jugador.vida + cantidad_curacion, jugador.vida_maxima)
		if jugador.vida != antes:
			jugador.vida_cambiada.emit(jugador.vida) # actualiza los corazones del HUD
			_destello_curacion(jugador)
			if jugador != self:
				AuraSanadora.poner_en(escena_aura, jugador)
			curados += 1
	_esperar_recarga_curacion()
	return curados

func _esperar_recarga_curacion() -> void:
	await get_tree().create_timer(recarga_curacion).timeout
	curacion_disponible = true

## Parpadeo verde sobre el jugador curado.
func _destello_curacion(jugador: Node2D) -> void:
	var imagen := jugador.get_node_or_null("Imagen Personaje") as CanvasItem
	if imagen == null:
		return
	var destello := imagen.create_tween()
	destello.tween_property(imagen, "modulate", Color(0.5, 1.6, 0.5), 0.15)
	destello.tween_property(imagen, "modulate", Color.WHITE, 0.35)

## Mientras se llena la barra del ataque cargado, "cargar" se repite en bucle
## (cuadros 1-2-3-3-2-1). Si se suelta antes de llenarla, vuelve a idle.
func _animar_carga() -> void:
	if esta_cargando and not ya_disparo_cargado:
		if animaciones.current_animation != "cargar":
			animaciones.play("cargar", -1, 1.0 / animaciones.speed_scale)
	elif animaciones.assigned_animation == "cargar":
		animaciones.play("idle")
		animaciones.seek(0.0, true)

func ejecutar_ataque_normal(objetivo: Node2D) -> void:
	_animar_ataque(objetivo, false)

func ejecutar_ataque_cargado(objetivo: Node2D) -> void:
	_animar_ataque(objetivo, true)

## Empieza la animación de ataque; la bola se dispara en _soltar_bola().
func _animar_ataque(objetivo: Node2D, es_cargada: bool) -> void:
	_soltar_bola() # si había otro ataque a medias, su bola sale ya
	_bola_pendiente = true
	_objetivo_pendiente = objetivo
	_cargada_pendiente = es_cargada
	# speed_scale (0.654) es para la idle: el ataque se compensa para durar lo que marca su línea de tiempo (1 s).
	var anim := "atacar_cargado" if es_cargada else "atacar"
	var rapidez := 1.0 / animaciones.speed_scale
	if not es_cargada:
		# Con Velocidad Ataque alta, la animación se acelera para caber entre dos ataques.
		rapidez *= maxf(1.0, animaciones.get_animation(anim).length / recarga_ataque_normal())
	animaciones.play(anim, -1, rapidez)
	animaciones.seek(0.0, true)

## Llamada desde la pista de método de "atacar" y "atacar_cargado".
func _soltar_bola() -> void:
	if not _bola_pendiente:
		return
	_bola_pendiente = false
	var objetivo := _objetivo_pendiente if is_instance_valid(_objetivo_pendiente) else null
	disparar_bola(objetivo, _cargada_pendiente)

func _al_terminar_animacion(anim: StringName) -> void:
	if anim == &"definitiva":
		if _curacion_pendiente:
			ejecutar_curacion()
		esta_atacando = false
	elif anim == &"atacar" or anim == &"atacar_cargado":
		_soltar_bola()
	else:
		return
	animaciones.play("idle")
	animaciones.seek(0.0, true)

func disparar_bola(objetivo: Node2D, es_cargada: bool) -> void:
	if not escena_bola_magica:
		print("Error: La escena de la bola mágica no ha sido asignada en el Inspector del Mago.")
		return
	
	var dir = obtener_direccion_frente()
	
	var escena := escena_bola_cargada if es_cargada and escena_bola_cargada else escena_bola_magica
	var nueva_bola = escena.instantiate()
	get_tree().current_scene.add_child(nueva_bola)
	
	nueva_bola.global_position = global_position + Vector2(abs(punto_disparo.position.x) * dir.x, punto_disparo.position.y)
	
	nueva_bola.configurar_bola(objetivo, es_cargada, dir, dano)
