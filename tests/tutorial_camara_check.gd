extends SceneTree

## La cámara del tutorial sigue a entre 1 y 4 jugadores que caminan con sus controles.

const TUTORIAL := "res://niveles/tutorial/tutorial.tscn"
const DIRECCIONES := ["izquierda", "derecha", "arriba", "abajo"]

var camara: Camera2D
var fallos := 0


func _initialize() -> void:
	# Solo en una carpeta de datos aislada (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _exigir(condicion: bool, mensaje: String) -> void:
	if not condicion:
		fallos += 1
		printerr("FALLO: ", mensaje)


func _jugadores() -> Array:
	return get_nodes_in_group("Jugador").filter(func(j): return current_scene.is_ancestor_of(j) and not j.is_queued_for_deletion())


func _abrir(seleccion: Dictionary) -> void:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = seleccion
	assert(change_scene_to_file(TUTORIAL) == OK)
	for i in 12:
		await process_frame
	camara = current_scene.get_node("Camara Tutorial")
	_exigir(_jugadores().size() == seleccion.size(), "Deben aparecer %d jugadores." % seleccion.size())


## Mantiene pulsadas las direcciones {"p1": "derecha", ...} y vigila cada paso de física.
func _caminar(rumbos: Dictionary, segundos: float, caso: String) -> void:
	for p in rumbos:
		Input.action_press("%s_%s" % [p, rumbos[p]])
	var peor := 0.0
	for i in int(segundos * Engine.physics_ticks_per_second):
		await physics_frame
		var bordes: Vector2 = camara.bordes_visibles()
		_exigir(bordes.x >= -0.5 and bordes.y <= 480.5, caso + ": la cámara muestra fuera de la sala.")
		for j in _jugadores():
			peor = maxf(peor, maxf(bordes.x - j.global_position.x, j.global_position.x - bordes.y))
		if fallos > 5:
			break
	_exigir(peor <= 0.0, "%s: un jugador salió %.1f px de la vista." % [caso, peor])
	for p in rumbos:
		Input.action_release("%s_%s" % [p, rumbos[p]])
	for i in 60:
		await physics_frame


func _todos(prefijos: Array, rumbo: String) -> Dictionary:
	var rumbos := {}
	for p in prefijos:
		rumbos[p] = rumbo
	return rumbos


func _comprobar() -> void:
	for cantidad in [1, 2, 3, 4]:
		var caso := "%d jugador(es)" % cantidad
		var seleccion := {}
		for i in cantidad:
			seleccion["p%d" % (i + 1)] = i
		await _abrir(seleccion)
		var prefijos := seleccion.keys()
		var inicio := camara.get_screen_center_position().x
		_exigir(is_equal_approx(inicio, 160.0), caso + ": empieza en el borde izquierdo.")

		# Todos juntos a la derecha por el pasillo libre entre los muñecos (bajo Muñeco 1 y 4,
		# sobre Muñeco 2, que está pegado a la pared inferior), y de vuelta.
		await _caminar(_todos(prefijos, "abajo"), 0.6, caso + " abajo")
		await _caminar(_todos(prefijos, "derecha"), 7.0, caso + " derecha")
		_exigir(camara.get_screen_center_position().x > 300.0, caso + ": la cámara no llegó a la derecha.")
		await _caminar(_todos(prefijos, "izquierda"), 7.0, caso + " izquierda")
		_exigir(camara.get_screen_center_position().x < 180.0, caso + ": la cámara no volvió.")

		if cantidad > 1:
			# Cada uno por su lado: la pantalla los retiene a ambos.
			await _caminar(_todos(prefijos, "derecha"), 2.0, caso + " al centro")
			var separados := _todos(prefijos, "derecha")
			separados["p1"] = "izquierda"
			await _caminar(separados, 6.0, caso + " separados")
			# Uno cae: la cámara sigue con los demás, sin errores.
			_jugadores()[0].morir()
			await process_frame
			_exigir(_jugadores().size() == cantidad - 1, caso + ": debe quedar uno menos.")
			await _caminar(_todos(prefijos, "derecha"), 6.0, caso + " tras una baja")
			_exigir(camara.get_screen_center_position().x > 300.0, caso + ": la cámara no siguió a los demás.")
		# Sin jugadores: no debe fallar.
		for j in _jugadores():
			j.morir()
		for i in 5:
			await process_frame
	if fallos == 0:
		print("PASS: la cámara del tutorial sigue a 1-4 jugadores juntos, separados y tras una baja, sin perder a nadie de vista.")
	quit(1 if fallos else 0)
