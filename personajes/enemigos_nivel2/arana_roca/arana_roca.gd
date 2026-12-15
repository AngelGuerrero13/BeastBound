extends "res://personajes/personajeBase/personaje_base.gd"

const TIEMPO_ENROLLAR := 0.35
@onready var _textura_pasos: Texture2D = $"Imagen Personaje".texture

enum Estado { PATRULLA, ENROLLANDO, EMBESTIDA, ZARPAZO, RECUPERANDO, MUERTA }

@export var textura_rodar: Texture2D
@export var radio_vision := 120.0
@export var recorrido := Vector2(80, 0)
@export var rapidez_embestida := 210.0
@export var alcance_embestida := 96.0
## Espacio que deja con el borde de la pantalla: ni patrulla ni embiste más allá.
@export var margen_pantalla := 24.0
## Tras atacar se aparta hasta esta distancia, para no quedarse encima del jugador
## (de tan cerca, algunos golpes no la alcanzan).
@export var distancia_retirada := 26.0
@export var rapidez_retirada := 70.0

@onready var patas: CollisionShape2D = $"HitBox/Colision Cuerpo"
@onready var coraza: CollisionShape2D = $"HitBox/Coraza"
@onready var impacto: CollisionShape2D = $"Ataque/Impacto"

@onready var giro: Node2D = $Giro
@onready var animaciones: AnimationPlayer = $Giro/Animaciones

var estado := Estado.PATRULLA
var inicio: Vector2
var de_vuelta := false
var objetivo: Node2D
var rumbo := Vector2.RIGHT
var reloj := 0.0
var distancia_restante := 0.0
var _lado_retirada := 1.0


func _ready() -> void:
	super()
	inicio = global_position
	_usar_hoja_animada(true)

func _physics_process(delta: float) -> void:
	if vida <= 0 or esta_aturdido:
		return
	reloj += delta
	match estado:
		Estado.PATRULLA:
			sprite.frame = int(reloj * 9.0) % 8
			objetivo = _buscar_jugador()
			if objetivo:
				_cambiar(Estado.ENROLLANDO)
				return
			var destino := inicio if de_vuelta else inicio + recorrido
			var paso := (destino - global_position).limit_length(velocidad * delta)
			var visible_paso := _sin_salir_de_vista(paso)
			velocity = visible_paso / delta
			if move_and_slide() or visible_paso != paso or global_position.distance_to(destino) < 1.0:
				de_vuelta = not de_vuelta
		Estado.ENROLLANDO:
			sprite.frame = mini(3, int(reloj * 4.0 / TIEMPO_ENROLLAR))
			if reloj >= TIEMPO_ENROLLAR:
				if not is_instance_valid(objetivo) or not _visible(objetivo):
					_cambiar(Estado.RECUPERANDO)
					return
				rumbo = global_position.direction_to(objetivo.global_position)
				if rumbo.is_zero_approx():
					rumbo = Vector2.RIGHT
				_cambiar(Estado.EMBESTIDA)
		Estado.EMBESTIDA:
			var avance := minf(rapidez_embestida * delta, distancia_restante)
			sprite.rotation += avance * 0.09 * (-1.0 if rumbo.x < 0 else 1.0)
			var impulso := rumbo * avance
			var recorte := _sin_salir_de_vista(impulso)
			var choque := move_and_collide(recorte) != null or recorte != impulso
			distancia_restante -= avance
			for area: Area2D in $Ataque.get_overlapping_areas():
				var jugador := area.get_parent() as Node2D
				if _es_jugador_vivo(jugador) and _visible(jugador):
					var direccion := global_position.direction_to(jugador.global_position)
					if not direccion.is_zero_approx():
						rumbo = direccion
					_cambiar(Estado.ZARPAZO)
					return
			if choque or distancia_restante <= 0.0:
				_cambiar(Estado.RECUPERANDO)
		Estado.ZARPAZO:
			# El evento de daño original sigue en la pista de Zarpazo (0,23 s).
			sprite.frame = 8 + mini(7, int(animaciones.current_animation_position * 4.0 / 0.23))
		Estado.RECUPERANDO:
			sprite.frame = maxi(0, 2 - int(reloj * 9.0))
			_apartarse(delta)
			if reloj >= 0.55:
				_cambiar(Estado.PATRULLA)

## Retrocede de lado si está demasiado cerca de un jugador. Contra el borde de la
## pantalla o una pared no cabe: se pasa al otro lado.
func _apartarse(delta: float) -> void:
	var jugador := _buscar_jugador()
	if jugador == null:
		return
	var separacion := global_position.x - jugador.global_position.x
	if absf(separacion) >= distancia_retirada or absf(global_position.y - jugador.global_position.y) >= distancia_retirada:
		return
	if reloj <= delta * 1.5:
		_lado_retirada = 1.0 if separacion >= 0.0 else -1.0
	var paso := Vector2(_lado_retirada * rapidez_retirada * delta, 0.0)
	if _sin_salir_de_vista(paso) != paso or move_and_collide(paso):
		_lado_retirada = -_lado_retirada

## Recorta un desplazamiento para que no la saque de la pantalla. Si ya está fuera
## (la empujaron o la cámara aún no llega), solo la deja volver.
func _sin_salir_de_vista(paso: Vector2) -> Vector2:
	var bordes := bordes_de_vista(margen_pantalla)
	if paso.x < 0.0:
		paso.x = maxf(paso.x, minf(0.0, bordes.x - global_position.x))
	elif paso.x > 0.0:
		paso.x = minf(paso.x, maxf(0.0, bordes.y - global_position.x))
	return paso

func _visible(jugador: Node2D) -> bool:
	if not _es_jugador_vivo(jugador):
		return false
	if global_position.distance_squared_to(jugador.global_position) > radio_vision * radio_vision:
		return false
	var rayo := PhysicsRayQueryParameters2D.create(global_position, jugador.global_position, 1)
	rayo.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(rayo).is_empty()

func _buscar_jugador() -> Node2D:
	var cercano: Node2D
	var menor := INF
	for jugador: Node2D in get_tree().get_nodes_in_group("Jugador"):
		var distancia := global_position.distance_squared_to(jugador.global_position)
		if distancia < menor and _visible(jugador):
			cercano = jugador
			menor = distancia
	return cercano

func _usar_hoja_animada(activa: bool) -> void:
	sprite.frame = 0
	sprite.texture = _textura_pasos if activa else textura_rodar
	sprite.hframes = 8 if activa else 4
	sprite.vframes = 2 if activa else 1

func _cambiar(nuevo: Estado) -> void:
	estado = nuevo
	reloj = 0.0
	velocity = Vector2.ZERO
	sprite.rotation = 0.0
	var compacta := nuevo in [Estado.ENROLLANDO, Estado.EMBESTIDA, Estado.RECUPERANDO]
	patas.set_deferred("disabled", compacta or nuevo == Estado.MUERTA)
	coraza.set_deferred("disabled", not compacta)
	impacto.set_deferred("disabled", nuevo != Estado.EMBESTIDA)
	_usar_hoja_animada(nuevo in [Estado.PATRULLA, Estado.ZARPAZO])
	giro.visible = nuevo == Estado.MUERTA
	sprite.visible = not giro.visible
	match nuevo:
		Estado.PATRULLA:
			sprite.frame = 0
		Estado.ENROLLANDO:
			$Voz.atacar($"Sonido Enrollar")
			sprite.frame = 0
		Estado.RECUPERANDO:
			sprite.frame = 2
		Estado.EMBESTIDA:
			sprite.frame = 3
			distancia_restante = alcance_embestida
		Estado.ZARPAZO:
			giro.rotation = rumbo.angle() - PI / 2.0
			sprite.rotation = giro.rotation
			sprite.frame = 8
			animaciones.play(&"Zarpazo")
		Estado.MUERTA:
			giro.rotation = 0.0
			$Voz.silenciar()
			$"Sonido Enrollar".stop()
			$"Sonido Derrota".play()
			create_tween().tween_interval(0.36).finished.connect(_romper_coraza)
			animaciones.play(&"Muerte")

func _es_jugador_vivo(jugador: Node2D) -> bool:
	return is_instance_valid(jugador) and not jugador.is_queued_for_deletion() \
		and jugador.is_in_group("Jugador") and jugador.vida > 0

# El fotograma de máxima extensión comprueba quién sigue delante de las patas.
func _impactar() -> void:
	if estado != Estado.ZARPAZO or esta_aturdido:
		return
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = impacto.shape
	consulta.transform = Transform2D(0.0, global_position + rumbo * 11.0)
	consulta.collision_mask = $Ataque.collision_mask
	consulta.collide_with_areas = true
	consulta.collide_with_bodies = false
	var golpeados := {}
	for contacto in get_world_2d().direct_space_state.intersect_shape(consulta):
		var jugador := (contacto.collider as Area2D).get_parent() as Node2D
		if _es_jugador_vivo(jugador) and not golpeados.has(jugador) and _visible(jugador):
			golpeados[jugador] = true
			jugador.recibir_dano(dano)

func _terminar_animacion(nombre: StringName) -> void:
	if nombre == &"Zarpazo" and estado == Estado.ZARPAZO:
		_cambiar(Estado.RECUPERANDO)
	elif nombre == &"Muerte" and estado == Estado.MUERTA:
		queue_free()

func recibir_dano(cantidad: int) -> void:
	if estado != Estado.MUERTA:
		super(cantidad)

func morir() -> void:
	if estado == Estado.MUERTA:
		return
	_cambiar(Estado.MUERTA)
	barra_vida_enemigo.hide()
	sombra.hide()
	collision_layer = 0
	collision_mask = 0
	$HitBox.set_deferred("monitorable", false)
	$"Colision Sombra".set_deferred("disabled", true)
	ha_muerto.emit()

func _romper_coraza() -> void:
	$Piedritas.restart()
	$Estallido.iniciar()
