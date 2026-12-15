extends SceneTree

## Recorre las oleadas y emboscadas del Nivel 2 con el jugador pegado a un borde de la pantalla:
## ningún enemigo sale de la vista y todas las oleadas se pueden terminar.

const SEGUNDOS_POR_OLEADA := 7.0


func _initialize() -> void:
	# Solo en una carpeta de datos aislada (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _comprobar() -> void:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 1}
	change_scene_to_file("res://niveles/nivel 2/nivel_oleada_2.tscn")
	await create_timer(0.6).timeout
	var gestor := current_scene.get_node("GestorOleadas")
	var jugador: Node2D = get_nodes_in_group("Jugador")[0]
	jugador.vida_maxima = 99999
	jugador.vida = 99999
	var fallos := 0
	var clases := {}
	if gestor.total_oleadas != 5:
		fallos += 1
		printerr("FALLO: se esperaban 5 oleadas y hay ", gestor.total_oleadas)

	for oleada in range(1, gestor.total_oleadas + 1):
		jugador.global_position = gestor.zonas_oleada[oleada].global_position
		var previstos: int = gestor.obtener_lista_oleada(oleada).size()
		for emboscada in gestor.emboscadas.get_children():
			if emboscada.oleada == oleada:
				previstos += emboscada.enemigos_validos().size()
		await create_timer(4.0).timeout # la cámara llega y aparecen todos, también la emboscada
		if _enemigos(gestor).size() != previstos:
			fallos += 1
			printerr("FALLO: en la oleada %d salen %d enemigos de %d." % [oleada, _enemigos(gestor).size(), previstos])
		var lado := 1.0 if oleada % 2 == 0 else -1.0
		var peor := {}
		var limite := Time.get_ticks_msec() + int(SEGUNDOS_POR_OLEADA * 1000)
		while Time.get_ticks_msec() < limite:
			var centro := root.get_camera_2d().get_screen_center_position().x
			jugador.global_position = Vector2(centro + lado * 140.0, 110.0 + 30.0 * sin(Time.get_ticks_msec() / 900.0))
			await physics_frame
			for enemigo in _enemigos(gestor):
				var clase: String = enemigo.scene_file_path.get_file().get_basename()
				clases[clase] = true
				peor[clase] = maxf(peor.get(clase, -INF), absf(enemigo.global_position.x - centro) - 160.0)
		for clase in peor:
			if peor[clase] > 0.0:
				fallos += 1
				printerr("FALLO: oleada %d, %s sale %.0f px de la pantalla." % [oleada, clase, peor[clase]])
		for enemigo in _enemigos(gestor):
			enemigo.recibir_dano(enemigo.vida)
		limite = Time.get_ticks_msec() + 3000
		while gestor.oleada_actual == oleada and Time.get_ticks_msec() < limite:
			await physics_frame
		if gestor.oleada_actual == oleada:
			fallos += 1
			printerr("FALLO: la oleada %d no termina al derrotar a todos." % oleada)
		if oleada < gestor.total_oleadas:
			fallos += await _probar_emboscada(gestor, jugador, oleada)

	if clases.size() != 3:
		fallos += 1
		printerr("FALLO: faltan enemigos, solo salieron ", clases.keys())
	if fallos == 0:
		print("PASS: las 5 oleadas y 8 emboscadas del Nivel 2 usan escorpiones, arañas y phantoms, nadie sale de la pantalla y todas terminan.")
	quit(1 if fallos else 0)


## Cruza la emboscada que hay después de la oleada: bloquea la cámara, aparecen por detrás y se despeja.
func _probar_emboscada(gestor: Node, jugador: Node2D, numero: int) -> int:
	var emboscada: Area2D = gestor.emboscadas.get_node("Emboscada %d" % numero)
	var area: Node2D = emboscada.get_node("AreaActivacion")
	var destino := area.global_position
	jugador.global_position = destino - Vector2(60, 0)
	await create_timer(1.5).timeout
	jugador.global_position = destino
	await create_timer(2.5).timeout
	var fallos := 0
	var enemigos := _enemigos(gestor)
	if not emboscada.usada or enemigos.size() != emboscada.enemigos_validos().size() or not current_scene.camara.esta_bloqueada():
		fallos += 1
		printerr("FALLO: la emboscada %d no salta bien (%d enemigos)." % [numero, enemigos.size()])
	var centro := root.get_camera_2d().get_screen_center_position().x
	for enemigo in enemigos:
		if absf(enemigo.global_position.x - centro) > 160.0:
			fallos += 1
			printerr("FALLO: emboscada %d, %s fuera de la pantalla." % [numero, enemigo.name])
		enemigo.recibir_dano(enemigo.vida)
	await create_timer(1.0).timeout
	if gestor.combates_activos != 0 or gestor.oleada_actual != numero + 1:
		fallos += 1
		printerr("FALLO: la emboscada %d no se despeja." % numero)
	return fallos


func _enemigos(gestor: Node) -> Array:
	return gestor.get_children().filter(func(n): return "es_jugador" in n and n.vida > 0)
