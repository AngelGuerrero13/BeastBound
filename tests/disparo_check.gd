extends SceneTree

## El mago del jugador 1 dispara hacia donde mira, aunque el cursor esté en otro lado.
## La definitiva del tirador envenena a los muñecos sin moverlos y empuja a los enemigos.

const HONGO := "res://personajes/enemigos_nivel1/hongo_cac/hongo_CaC(nivel1).tscn"
const BAJOS := ["res://personajes/enemigos_nivel2/arana_roca/arana_roca.tscn", "res://personajes/enemigos_nivel1/hongo_explosivo/hongo_explosivo.tscn"]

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


func _espera(segundos: float) -> void:
	await create_timer(segundos).timeout


func _comprobar() -> void:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 1, "p2": 3}
	change_scene_to_file("res://niveles/tutorial/tutorial.tscn")
	await _espera(0.5)
	var mago: Node2D
	var tirador: Node2D
	for jugador in get_nodes_in_group("Jugador"):
		if jugador.has_method("disparar_bola"):
			mago = jugador
		elif jugador.has_method("lanzar_definitiva"):
			tirador = jugador
	var munecos := current_scene.get_node("Zona Practica").get_children().filter(func(n): return n.has_method("recibir_dano"))
	for muneco in munecos:
		muneco.global_position = Vector2(440, 30)
	tirador.global_position = Vector2(60, 170)
	mago.global_position = Vector2(240, 120)

	for lado in [1.0, -1.0]:
		for cargado in [false, true]:
			await _disparar(mago, lado, cargado)

	for jugador in [mago, tirador]:
		for lado in [1.0, -1.0]:
			for distancia in [8.0, 60.0]:
				await _probar_enemigos_bajos(jugador, lado, distancia)

	await _probar_definitiva(tirador, munecos[0])
	if fallos == 0:
		print("PASS: el mago dispara hacia donde mira, los disparos aciertan a enemigos bajos y la definitiva del tirador no mueve a los muñecos.")
	quit(1 if fallos else 0)


func _disparar(mago: Node2D, lado: float, cargado: bool) -> void:
	var caso := "Bola %s hacia %s: " % ["cargada" if cargado else "normal", "la derecha" if lado > 0.0 else "la izquierda"]
	mago.voltear_hacia(lado)
	mago.energia_actual = 100.0
	# El cursor, arriba y al lado contrario.
	var cursor := InputEventMouseMotion.new()
	cursor.position = Vector2(20 if lado > 0.0 else 620, 20)
	root.push_input(cursor)
	await process_frame
	var accion := "p1_ataque_cargado" if cargado else "p1_ataque_normal"
	Input.action_press(accion)
	await _espera(mago.tiempo_requerido + 0.1 if cargado else 0.05)
	Input.action_release(accion)

	var bola: Node2D = null
	var limite := Time.get_ticks_msec() + 2000
	while bola == null and Time.get_ticks_msec() < limite:
		await process_frame
		for nodo in current_scene.get_children():
			if nodo.has_method("configurar_bola"):
				bola = nodo
	_exigir(bola != null, caso + "no salió.")
	if bola != null:
		_exigir(bola.direccion_vuelo.is_equal_approx(Vector2(lado, 0)), caso + "vuela hacia %s." % bola.direccion_vuelo)
		_exigir(signf(bola.global_position.x - mago.global_position.x) == lado, caso + "sale por el otro lado.")
		bola.queue_free()
	_exigir(mago.obtener_direccion_frente().x == lado, caso + "el mago se dio la vuelta.")
	await _espera(1.2)


## La araña y el hongo explosivo son bajos: con los pies a la misma altura, los
## disparos deben darles de lejos y también pegados al jugador.
func _probar_enemigos_bajos(jugador: Node2D, lado: float, distancia: float) -> void:
	for ruta in BAJOS:
		var enemigo: Node2D = load(ruta).instantiate()
		enemigo.vida_maxima = 50
		enemigo.vida = 50
		current_scene.add_child(enemigo)
		enemigo.set_physics_process(false)
		enemigo.set_process(false)
		jugador.global_position = Vector2(240, 120)
		jugador.voltear_hacia(lado)
		var pies: Vector2 = jugador.get_node("Colision Sombra").global_position
		enemigo.global_position = Vector2(240 + distancia * lado, pies.y - enemigo.get_node("Colision Sombra").position.y)
		await _espera(0.2)
		await process_frame
		Input.action_press(jugador.prefijo_input + "_ataque_normal")
		await _espera(0.05)
		Input.action_release(jugador.prefijo_input + "_ataque_normal")
		await _espera(1.2)
		_exigir(enemigo.vida < 50, "%s no acierta a %s a %d px (lado %d)." % [jugador.name, ruta.get_file(), distancia, lado])
		enemigo.queue_free()
		jugador.global_position = Vector2(60, 170)
		await physics_frame


func _probar_definitiva(tirador: Node2D, muneco: Node2D) -> void:
	var enemigo: Node2D = load(HONGO).instantiate()
	enemigo.vida_maxima = 50
	enemigo.vida = 50
	current_scene.add_child(enemigo)
	enemigo.set_physics_process(false)
	tirador.global_position = Vector2(200, 130)
	tirador.voltear_hacia(1.0)
	tirador.energia_definitiva = 100.0
	muneco.global_position = Vector2(260, 130)
	enemigo.global_position = Vector2(320, 130)
	await _espera(0.2)
	await process_frame # al empezar el fotograma, para que se vea "recién pulsado"
	Input.action_press("p2_ataque_definitivo")
	await _espera(0.05)
	Input.action_release("p2_ataque_definitivo")
	await _espera(2.0)
	_exigir(muneco.vida < muneco.vida_maxima and muneco.has_node("Veneno Tirador"), "La definitiva daña y envenena al muñeco.")
	_exigir(muneco.global_position.is_equal_approx(Vector2(260, 130)), "La definitiva movió al muñeco hasta %s." % muneco.global_position)
	_exigir(enemigo.global_position.x > 330.0, "La definitiva sigue empujando a los enemigos (x = %s)." % enemigo.global_position.x)
