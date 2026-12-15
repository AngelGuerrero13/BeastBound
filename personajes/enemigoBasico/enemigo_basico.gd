extends "res://personajes/personajeBase/personaje_base.gd"

@export_group("IA del Enemigo")
@export var distancia_ataque_melee: float = 40.0
@export var duracion_ataque: float = 0.6

@export_group("Separación")
## Distancia mínima entre los pies de dos enemigos: así no se amontonan en uno solo.
@export var separacion_enemigos: float = 32.0
## Distancia mínima entre los pies del enemigo y los del jugador.
@export var separacion_jugador: float = 26.0
## Velocidad con la que se aparta cuando está demasiado cerca.
@export var fuerza_separacion: float = 90.0

## Hueco junto al jugador que ocupa este enemigo: x = lado (-1 izquierda, 1 derecha),
## y = fila (0 frente a frente; 1 y 2 esperan más atrás, arriba y abajo). ZERO = ninguno.
var _hueco := Vector2i.ZERO

## Si el jugador sale de su área de detección pero está más cerca que esto, lo sigue persiguiendo.
@export var distancia_olvido: float = 320.0

@export_group("Elección de objetivo")
## Cada cuántos segundos vuelve a pensar a qué jugador atacar.
@export var intervalo_reelegir: float = 0.5
## Distancia extra (px) que suma un jugador por cada otro enemigo que ya va a por él:
## así los enemigos se reparten entre los jugadores en vez de ir todos al mismo.
@export var penalizacion_por_atacante: float = 60.0
## Solo cambia de objetivo si el nuevo es al menos esto mejor (px): evita que dude.
@export var margen_cambio: float = 40.0

var jugador_objetivo: Node2D = null
var diccionario_cooldowns: Dictionary = {}
var _reloj_objetivo := 0.0

func _ready() -> void:
	es_jugador = false
	add_to_group("Enemigos")
	_reloj_objetivo = randf() * intervalo_reelegir # que no piensen todos en el mismo frame
	super()

func _physics_process(delta: float) -> void:
	gestionar_cooldowns(delta)
	
	if esta_atacando or vida <= 0:
		velocity = Vector2.ZERO
		move_and_slide()
		return
		
	if not _es_objetivo_valido(jugador_objetivo):
		jugador_objetivo = _jugador_cercano()
	else:
		_reelegir_objetivo(delta)

	if jugador_objetivo and is_instance_valid(jugador_objetivo):
		var distancia = global_position.distance_to(jugador_objetivo.global_position)
		var ataque_elegido = decidir_ataque(distancia)
		
		if ataque_elegido != "":
			# Girar hacia el jugador al empezar el ataque (no solo al caminar).
			voltear_hacia(jugador_objetivo.global_position.x - global_position.x)
			iniciar_ataque(ataque_elegido)
		else:
			mover_hacia_objetivo(distancia)
	else:
		velocity = Vector2.ZERO

	if usa_separacion():
		velocity += _empuje_separacion() * fuerza_separacion
		_no_salir_de_camara()
		
	move_and_slide()

func _on_area_deteccion_body_entered(body: Node2D) -> void:
	# Solo lo toma si no persigue a nadie; si ya tiene objetivo, _reelegir_objetivo decide.
	if body.is_in_group("Jugador") and not _es_objetivo_valido(jugador_objetivo) and _es_objetivo_valido(body):
		jugador_objetivo = body

func _on_area_deteccion_body_exited(body: Node2D) -> void:
	# Al ser empujado o tras embestir puede salir del área: mientras el jugador siga
	# a menos de una pantalla, no lo olvida (si no, se queda quieto para siempre).
	if body == jugador_objetivo and is_instance_valid(body) and global_position.distance_to(body.global_position) <= distancia_olvido:
		return
	if body == jugador_objetivo:
		jugador_objetivo = null

func decidir_ataque(distancia: float) -> String:
	if en_alcance_melee() and puede_atacar_normal:
		return "ataque_normal"
	return ""

func iniciar_ataque(ataque: String) -> void:
	if ataque == "ataque_normal":
		esta_atacando = true
		puede_atacar_normal = false
		
		ejecutar_ataque_normal(jugador_objetivo)
		
		await get_tree().create_timer(duracion_ataque).timeout
		esta_atacando = false
		
		var tiempo_restante = max(0.0, tiempo_recarga_normal - duracion_ataque)
		await get_tree().create_timer(tiempo_restante).timeout
		puede_atacar_normal = true

func mover_hacia_objetivo(distancia: float) -> void:
	if not en_alcance_melee() or _hueco.y > 0:
		velocity = _hacia_hueco(distancia_ataque_melee * 0.8, _pies())
		voltear_hacia(velocity.x if velocity.x != 0.0 else jugador_objetivo.global_position.x - global_position.x)
	else:
		velocity = Vector2.ZERO

func gestionar_cooldowns(delta: float) -> void:
	for habilidad in diccionario_cooldowns.keys():
		if diccionario_cooldowns[habilidad] > 0:
			diccionario_cooldowns[habilidad] -= delta

func aplicar_cooldown(habilidad: String, tiempo: float) -> void:
	diccionario_cooldowns[habilidad] = tiempo

func habilidad_disponible(habilidad: String) -> bool:
	return not diccionario_cooldowns.has(habilidad) or diccionario_cooldowns[habilidad] <= 0

func aturdir(duracion: float) -> void:
	esta_atacando = true
	await get_tree().create_timer(duracion).timeout
	if vida > 0:
		esta_atacando = false

## Los ataques que avanzan a propósito (embestida, explosión) la desactivan.
func usa_separacion() -> bool:
	return true

func _pies() -> Vector2:
	var sombra := get_node_or_null("Colision Sombra") as Node2D
	return sombra.global_position if sombra else global_position

## Suma de empujes que lo alejan de otros enemigos y del jugador cuando están
## demasiado cerca. Cuanto más cerca, más fuerte.
func _empuje_separacion() -> Vector2:
	var empuje := Vector2.ZERO
	var mis_pies := _pies()
	for otro in get_tree().get_nodes_in_group("Enemigos"):
		if otro == self or not is_instance_valid(otro) or otro.vida <= 0:
			continue
		empuje += _alejarse(mis_pies, otro._pies(), separacion_enemigos, get_instance_id() < otro.get_instance_id())
	if is_instance_valid(jugador_objetivo):
		var sombra := jugador_objetivo.get_node_or_null("Colision Sombra") as Node2D
		var pies_jugador := sombra.global_position if sombra else jugador_objetivo.global_position
		# Apartarse del jugador tiene prioridad sobre apartarse de otro enemigo.
		empuje += _alejarse(mis_pies, pies_jugador, separacion_jugador, true) * 2.0
	return empuje.limit_length(1.0)

func _alejarse(desde: Vector2, otro: Vector2, radio: float, desempate: bool) -> Vector2:
	var lejos := desde - otro
	var medida := lejos
	var d := medida.length()
	if d >= radio:
		return Vector2.ZERO
	if d < 0.5:
		lejos = Vector2.RIGHT if desempate else Vector2.LEFT # encima exacto: cada uno a un lado
	return lejos.normalized() * (1.0 - d / radio)

## Con la cámara bloqueada, apartarse no debe sacarlo de la vista.
func _no_salir_de_camara() -> void:
	var bordes := bordes_de_vista(16.0)
	if global_position.x <= bordes.x and velocity.x < 0.0:
		velocity.x = 0.0
	elif global_position.x >= bordes.y and velocity.x > 0.0:
		velocity.x = 0.0

func _pies_de(nodo: Node2D) -> Vector2:
	var sombra := nodo.get_node_or_null("Colision Sombra") as Node2D
	return sombra.global_position if sombra else nodo.global_position

## Elige un hueco libre alrededor del jugador: primero frente a frente por su lado,
## luego espera detrás por ese lado; solo cruza al otro lado si el suyo está lleno. Así no se amontonan todos
## en el mismo punto ni se meten encima del jugador.
func _punto_de_ataque(alcance: float) -> Vector2:
	var pies_jugador := _pies_de(jugador_objetivo)
	var lado := 1 if _pies().x >= pies_jugador.x else -1
	var opciones := [Vector2i(lado, 0), Vector2i(lado, 1), Vector2i(-lado, 0), Vector2i(lado, 2), Vector2i(-lado, 1), Vector2i(-lado, 2)]
	# Con el jugador pegado al borde de la pantalla, los huecos de ese lado no se ven.
	var bordes := bordes_de_vista(16.0)
	_hueco = opciones[-1]
	for h in opciones:
		var x: float = pies_jugador.x + h.x * alcance * (1.0 if h.y == 0 else 1.8)
		if x >= bordes.x and x <= bordes.y and not _hueco_ocupado(h):
			_hueco = h
			break
	if _hueco.y == 0:
		return pies_jugador + Vector2(_hueco.x * alcance, 0.0)
	return pies_jugador + Vector2(_hueco.x * alcance * 1.8, -18.0 if _hueco.y == 1 else 18.0)

func _hueco_ocupado(h: Vector2i) -> bool:
	for otro in get_tree().get_nodes_in_group("Enemigos"):
		if otro != self and is_instance_valid(otro) and otro.vida > 0 and otro._hueco == h and otro.jugador_objetivo == jugador_objetivo:
			return true
	return false

## Velocidad para llegar a su hueco desde el punto "desde" (sus pies o su figura).
func _hacia_hueco(alcance: float, desde: Vector2) -> Vector2:
	var rumbo := _punto_de_ataque(alcance) - desde
	if rumbo.length() < 3.0:
		return Vector2.ZERO
	# Si el hueco está al otro lado del jugador, lo rodea por arriba o por abajo.
	var pies_jugador := _pies_de(jugador_objetivo)
	if signf(desde.x - pies_jugador.x) != signf(rumbo.x + desde.x - pies_jugador.x) and absf(desde.y - pies_jugador.y) < 26.0 and absf(desde.x - pies_jugador.x) < 64.0:
		rumbo = Vector2(rumbo.x * 0.25, 30.0 if desde.y >= pies_jugador.y else -30.0)
	return rumbo.normalized() * minf(velocidad, rumbo.length() * 8.0)

## Deja libre su hueco (al retroceder) para que otro enemigo pueda ocuparlo.
func soltar_hueco() -> void:
	_hueco = Vector2i.ZERO

## Golpe cuerpo a cuerpo: el jugador está a su lado (pies casi a la misma altura),
## no encima ni debajo de él.
func en_alcance_melee() -> bool:
	if not is_instance_valid(jugador_objetivo):
		return false
	var rumbo := _pies_de(jugador_objetivo) - _pies()
	return rumbo.length() <= distancia_ataque_melee and absf(rumbo.y) <= 10.0 and absf(rumbo.x) >= 12.0

## Sin objetivo (por ejemplo, si nació fuera de la vista en una emboscada), busca
## el mejor jugador vivo a menos de distancia_olvido (ver _puntaje_objetivo).
func _jugador_cercano() -> Node2D:
	var mejor: Node2D = null
	var mejor_p := INF
	for j in get_tree().get_nodes_in_group("Jugador"):
		if not _es_objetivo_valido(j) or global_position.distance_to(j.global_position) > distancia_olvido:
			continue
		var p := _puntaje_objetivo(j)
		if p < mejor_p:
			mejor = j
			mejor_p = p
	return mejor

## Jugador vivo, en la escena y controlado por una persona.
func _es_objetivo_valido(j) -> bool:
	# is_instance_valid primero: con un jugador ya borrado (murió) "is" da error.
	if not is_instance_valid(j):
		return false
	return j is Node2D and j != self and not j.is_queued_for_deletion() \
		and j.is_in_group("Jugador") and j.get("vida") != null and j.vida > 0 \
		and (j.get("es_jugador") == null or j.es_jugador)

## Cuanto más bajo, mejor objetivo: su distancia más una penalización por cada
## otro enemigo vivo que ya lo persigue.
func _puntaje_objetivo(j: Node2D) -> float:
	var otros := 0
	for e in get_tree().get_nodes_in_group("Enemigos"):
		if e != self and is_instance_valid(e) and e.get("vida") != null and e.vida > 0 \
				and e.get("jugador_objetivo") == j:
			otros += 1
	return global_position.distance_to(j.global_position) + otros * penalizacion_por_atacante

## Cada intervalo_reelegir segundos comprueba si otro jugador es claramente mejor
## objetivo que el actual (más cerca o con menos enemigos encima) y cambia a él.
func _reelegir_objetivo(delta: float) -> void:
	_reloj_objetivo -= delta
	if _reloj_objetivo > 0.0:
		return
	_reloj_objetivo = intervalo_reelegir
	var mejor := _jugador_cercano()
	if mejor == null or mejor == jugador_objetivo:
		return
	if _puntaje_objetivo(mejor) + margen_cambio < _puntaje_objetivo(jugador_objetivo):
		jugador_objetivo = mejor
		soltar_hueco()
