extends SceneTree

func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		quit(1)
		return
	call_deferred("_comprobar")

func _esperar_nivel(nombre: String) -> void:
	var limite := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limite:
		await process_frame
		if current_scene and current_scene.name == nombre and current_scene.can_process():
			break
	for i in 6:
		await process_frame
	assert(current_scene.name == nombre, "No se abrió " + nombre)

func _esperar() -> void:
	await process_frame
	await process_frame
	await physics_frame

func _comprobar() -> void:
	var ajustes = root.get_node("Ajustes")
	ajustes.jugadores_seleccionados = {"p2": 3}
	root.get_node("Partidas").estado_pendiente = {}
	root.get_node("Progreso").reiniciar()
	var escena = load("res://personajes/clases_jugador/tirador/tirador.tscn")
	var editable = escena.instantiate()
	assert(editable.get_script().get_base_script().resource_path == "res://personajes/personajeBase/personaje_base.gd")
	var dibujo: AnimatedSprite2D = editable.get_node("Imagen Personaje/Animacion Raton")
	for animacion in dibujo.sprite_frames.get_animation_names():
		assert(dibujo.sprite_frames.get_frame_texture(animacion, 0) != null)
	assert(editable.get_node("HitBox/Colision Cuerpo").shape != null)
	assert(editable.retrato != null)
	editable.free()
	# Sin Mundo: cada nivel es una escena independiente cargada con Progreso.
	var arranque := Node.new()
	root.add_child(arranque)
	current_scene = arranque
	assert(root.get_node("Progreso").cambiar_nivel("res://niveles/tutorial/tutorial.tscn") == OK)
	await _esperar_nivel("Tutorial")
	for indice in range(2):
		var nivel = current_scene
		var raton: CharacterBody2D
		for jugador in get_nodes_in_group("Jugador"):
			if nivel.is_ancestor_of(jugador) and jugador.prefijo_input == "p2":
				raton = jugador
		assert(raton != null, "La selección 3 debe crear el ratón en cada nivel.")
		assert(raton.scene_file_path == escena.resource_path)
		assert(raton.is_visible_in_tree() and raton.get_node("Imagen Personaje/Animacion Raton").is_visible_in_tree())
		raton.global_position = Vector2(250, 140)
		await _esperar()
		var inicio := raton.position
		Input.action_press("p1_derecha")
		for paso in range(6):
			await physics_frame
		Input.action_release("p1_derecha")
		assert(raton.position.distance_to(inicio) < 0.1, "El ratón P2 no debe responder a P1.")
		for accion in ["derecha", "izquierda", "arriba", "abajo"]:
			inicio = raton.position
			Input.action_press("p2_" + accion)
			for paso in range(6):
				await physics_frame
			Input.action_release("p2_" + accion)
			assert(raton.position.distance_to(inicio) > 1.0, "Debe moverse con la base: " + accion)
			await _esperar()
		Input.action_press("p2_salto")
		await _esperar()
		Input.action_release("p2_salto")
		assert(not raton.en_suelo or raton.altura > 0.0, "El salto debe seguir perteneciendo a la base.")
		var vida_inicial: int = raton.vida
		raton.recibir_dano(1)
		assert(raton.vida == vida_inicial - 1)
		if OS.get_environment("BEASTBOUND_CAPTURA") == "1":
			await RenderingServer.frame_post_draw
			var archivo := OS.get_environment("BEASTBOUND_CAPTURA_DIR").path_join("raton_tutorial.png" if indice == 0 else "raton_nivel1.png")
			root.get_texture().get_image().save_png(archivo)
		raton.ejecutar_ataque_normal(null)
		assert(nivel.get_children().all(func(n): return not n.has_method("configurar_flecha") or n.tirador != raton))
		var flecha: Node
		for paso in range(60):
			await physics_frame
			for nodo in nivel.get_children():
				if nodo.has_method("configurar_flecha") and nodo.tirador == raton:
					flecha = nodo
					break
			if flecha:
				break
		assert(flecha != null, "La flecha debe salir al soltar la cuerda.")
		assert(flecha.tirador == raton and flecha.dano == raton.dano)
		assert(flecha.get_node("Imagen Flecha/Punta Flecha") is Polygon2D)
		flecha.queue_free()
		if indice == 0:
			nivel._cambiar_nivel()
			await _esperar_nivel("NivelOleda1")
	print("PASS: ratón visible desde selección 3, movimiento heredado en cuatro direcciones, P2 independiente, salto, daño, disparo y paso Tutorial → Nivel 1.")
	quit()


