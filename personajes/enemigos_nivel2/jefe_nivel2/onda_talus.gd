extends Node2D

## La elipse dibujada y el frente de daÃ±o comparten origen, tiempo y radio.
@export_range(10, 60) var radio := 34.0
@export_range(0.3, 1) var profundidad := 0.68
@export_range(0, 30) var empuje := 14.0
@export var calor := Color("ff982e")

const EXPANSION := 0.29
const DURACION := 0.72
const RETROCESO := 0.19

var tiempo := DURACION
var direccion := 1.0
var potencia := 0
var origen_fijo := Vector2.ZERO
var afectados: Dictionary = {}
var golpeados: Dictionary = {}


func _ready() -> void:
	set_physics_process(false)


func golpear(origen: Vector2, frente: float, fuerza: int, victimas_del_golpe: Dictionary) -> void:
	origen_fijo = origen
	global_position = origen
	direccion = frente
	potencia = fuerza
	golpeados = victimas_del_golpe
	tiempo = 0.0
	afectados.clear()
	set_physics_process(true)
	queue_redraw()


func _radio(t: float) -> float:
	return lerpf(5.0, radio, 1.0 - pow(1.0 - minf(t / EXPANSION, 1.0), 2))


func _physics_process(delta: float) -> void:
	global_position = origen_fijo
	var anterior := tiempo
	tiempo += delta
	if anterior < EXPANSION:
		var talus = get_parent()
		for j in get_tree().get_nodes_in_group("Jugador"):
			if not talus._es_objetivo_valido(j) or golpeados.has(j):
				continue
			var pies: Vector2 = talus._pies_de(j)
			var distancia := ((pies - global_position) / Vector2(1, profundidad)).length()
			if distancia > _radio(tiempo) or (anterior > 0 and distancia < _radio(anterior) - 5.0):
				continue
			if j.get("en_suelo") == false or talus._dentro_de_la_arena_desde(global_position, pies) != pies:
				continue
			golpeados[j] = true
			var vida: int = j.vida
			j.recibir_dano(potencia)
			afectados[j] = Vector2.ZERO
			if talus._es_objetivo_valido(j) and j.vida < vida and j is CharacterBody2D and j.get("se_puede_empujar") != false:
				var rumbo := Vector2(direccion, clampf((pies.y - global_position.y) / radio, -0.6, 0.6))
				afectados[j] = rumbo.normalized() * empuje * (1.0 - 0.35 * distancia / radio)
	# Cada vÃ­ctima empieza a frenar al tocar el frente. Las paredes detienen el empuje.
	for j in get_tree().get_nodes_in_group("Jugador"):
		if not afectados.has(j):
			continue
		var resto: Vector2 = afectados[j]
		if resto.is_zero_approx() or j.is_queued_for_deletion() or j.vida <= 0:
			continue
		var paso := resto * (1.0 - exp(-5.0 * delta / RETROCESO))
		afectados[j] = Vector2.ZERO if resto.length() < 0.05 or j.move_and_collide(paso) else resto - paso
	if tiempo >= DURACION:
		golpeados = {}
		afectados.clear()
		set_physics_process(false)
	queue_redraw()


func _draw() -> void:
	if tiempo >= DURACION:
		return
	var t := tiempo / DURACION
	var r := _radio(tiempo)
	var luz := 1.0 - smoothstep(0.16, 0.41, tiempo)
	var blanco := Color("fff6bd")
	var carbon := Color("361e2b")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, profundidad))
	draw_circle(Vector2.ZERO, r, Color("ff5421", 0.13 * luz))
	for i in 9:
		var dir := Vector2.from_angle(i * TAU / 9 + sin(i * 4.0) * 0.13)
		var fin := minf(r, radio * (0.45 + 0.38 * absf(cos(3.6 * i))))
		var codo := (dir + dir.orthogonal() * 0.22) * fin * 0.53
		var grieta := PackedVector2Array([dir * 2, codo, dir * fin * 0.68, dir * fin])
		draw_polyline(grieta, Color(carbon, 1 - t * t), 2.4)
		draw_polyline(grieta, Color(calor, (1 - t) * (1 - t)), 1.1)
		var a := i * TAU / 9
		draw_arc(Vector2.ZERO, r, a, a + 0.67, 10, Color(calor, 0.46 * luz), 5)
		draw_arc(Vector2.ZERO, r, a, a + 0.6, 10, Color(blanco, luz), 1.7)
		draw_arc(Vector2.ZERO, r * 0.76, a + 0.3, a + 0.64, 7, Color(calor, luz), 1.2)
	draw_set_transform(Vector2.ZERO)
	for i in 26:
		var u := minf(t * (1.12 + 0.55 * absf(sin(i * 5.3))), 1.0)
		var p := Vector2.from_angle(i * 2.4) * Vector2(1, profundidad) * radio * (0.5 + 0.6 * absf(sin(i))) * u
		p.y -= (8 + i % 7 * 3) * 4 * u * (1 - u)
		var tam := (1 - u) * (2 + i % 3)
		draw_rect(Rect2(p.round(), Vector2.ONE * tam), carbon if i % 3 == 0 else calor)
		draw_rect(Rect2(p.round(), Vector2(tam * 0.75, tam * 0.4)), blanco if i % 3 else Color("af7364"))
