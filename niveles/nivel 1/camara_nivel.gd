extends Camera2D

const RESOLUCION := Vector2(640.0, 360.0)

@export var limite_izquierdo: float = 0.0
@export var limite_derecho: float = 4808.0
@export var limite_superior: float = 0.0
@export var limite_inferior: float = 360.0

@export var margen_personaje: float = 20.0 

func _ready() -> void:
	zoom = Vector2.ONE
	
	# Apagamos los límites visuales del motor. El código hará todo el trabajo.
	limit_left = -10000000
	limit_right = 10000000
	limit_top = -10000000
	limit_bottom = 10000000

func _physics_process(_delta: float) -> void:
	var jugadores_todos = get_tree().get_nodes_in_group("Jugador")
	var vivos = []
	for j in jugadores_todos:
		if is_instance_valid(j) and j.vida > 0:
			vivos.append(j)
			
	if vivos.is_empty():
		return
		
	var min_pos = vivos[0].global_position
	var max_pos = vivos[0].global_position
	
	for j in vivos:
		min_pos.x = minf(min_pos.x, j.global_position.x)
		max_pos.x = maxf(max_pos.x, j.global_position.x)
		min_pos.y = minf(min_pos.y, j.global_position.y)
		max_pos.y = maxf(max_pos.y, j.global_position.y)
		
	var mitad_pantalla = RESOLUCION / 2.0
	
	# --- EJE X: Lógica anti-arrastre pura ---
	var rango_min_x = max_pos.x - mitad_pantalla.x + margen_personaje
	var rango_max_x = min_pos.x + mitad_pantalla.x - margen_personaje
	var nueva_x = global_position.x
	
	# Si los jugadores caben en la pantalla, calculamos el centro
	if rango_min_x <= rango_max_x:
		var centro_ideal_x = (min_pos.x + max_pos.x) / 2.0
		nueva_x = clampf(centro_ideal_x, rango_min_x, rango_max_x)
		
	# --- EJE Y: Lógica anti-arrastre pura ---
	var rango_min_y = max_pos.y - mitad_pantalla.y + margen_personaje
	var rango_max_y = min_pos.y + mitad_pantalla.y - margen_personaje
	var nueva_y = global_position.y
	
	if rango_min_y <= rango_max_y:
		var centro_ideal_y = (min_pos.y + max_pos.y) / 2.0
		nueva_y = clampf(centro_ideal_y, rango_min_y, rango_max_y)

	# --- BLOQUEO ABSOLUTO DENTRO DEL MAPA ---
	nueva_x = clampf(nueva_x, limite_izquierdo + mitad_pantalla.x, limite_derecho - mitad_pantalla.x)
	nueva_y = clampf(nueva_y, limite_superior + mitad_pantalla.y, limite_inferior - mitad_pantalla.y)
	
	global_position = Vector2(nueva_x, nueva_y)
