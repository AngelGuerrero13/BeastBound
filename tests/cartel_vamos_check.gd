extends SceneTree

## El cartel "¡VAMOS!" sale al despejar un combate, no al cruzar zonas de oleadas sin enemigos.

func _initialize() -> void:
	# Solo en una carpeta de datos aislada (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _comprobar() -> void:
	var correcto := true
	for ruta in ["res://niveles/nivel 1/nivel_oleda_1.tscn", "res://niveles/nivel 2/nivel_oleada_2.tscn"]:
		if not await _recorrer(ruta):
			correcto = false
	if correcto:
		print("PASS: el cartel solo aparece tras despejar un combate y la salida se abre al final.")
	quit(0 if correcto else 1)


## Recorre el nivel derrotando a todos y compara carteles con combates despejados.
func _recorrer(ruta: String) -> bool:
	root.get_node("Progreso").reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 0}
	assert(change_scene_to_file(ruta) == OK)
	for i in 20:
		await process_frame
	var gestor := current_scene.get_node("GestorOleadas")
	var jugador: Node2D = get_nodes_in_group("Jugador").filter(func(j): return current_scene.is_ancestor_of(j))[0]
	jugador.vida_maxima = 9999
	jugador.vida = 9999
	var cuenta := {"despejados": 0, "carteles": 0}
	gestor.combate_terminado.connect(func(): cuenta.despejados += 1)
	var limite := Time.get_ticks_msec() + 120000
	while jugador.global_position.x < 4650.0 and Time.get_ticks_msec() < limite:
		jugador.global_position.x += 4.0
		await physics_frame
		for e in gestor.get_children():
			if "vida" in e and e.vida > 0 and not e.is_queued_for_deletion():
				e.recibir_dano(9999)
		if gestor.cartel_vamos.visible:
			cuenta.carteles += 1
			gestor.cartel_vamos.ocultar()
	var correcto: bool = jugador.global_position.x >= 4650.0 and cuenta.despejados >= gestor.total_oleadas \
		and cuenta.carteles == cuenta.despejados and gestor.oleada_actual == gestor.total_oleadas + 1 \
		and gestor.zona_salida.monitoring
	print("%s: %d oleadas, %d combates despejados, %d carteles, salida abierta: %s" % [current_scene.name,
		gestor.total_oleadas, cuenta.despejados, cuenta.carteles, gestor.zona_salida.monitoring])
	if not correcto:
		printerr("FALLO: ", ruta)
	return correcto
