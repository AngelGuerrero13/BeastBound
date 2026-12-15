extends SceneTree

# Ejecutar con APPDATA en tests/test-appdata para aislar los ajustes.
func _initialize() -> void:
	# Solo en una carpeta de datos aislada (contiene /test-appdata): protege partidas y ajustes reales.
	# En Linux/Flatpak se activa con un override.cfg temporal (ver tests/README.md).
	if not OS.get_user_data_dir().replace("\\", "/").contains("/test-appdata"):
		push_error("Ejecuta las pruebas con una carpeta de datos aislada (test-appdata).")
		quit(1)
		return
	call_deferred("_comprobar")


func _esperar_fundido() -> void:
	var fundidos = root.get_node("Fundidos")
	if fundidos.ocupado:
		await fundidos.terminado


func _comprobar() -> void:
	var escenas := [
		"res://PersonajeBase.tscn",
		"res://assets/art/fondos/beastbound_fondos_arboles_nivel_v2/fondos_nivel1.tscn",
		"res://niveles/nivel 1/nivel_oleda_1.tscn",
		"res://niveles/nivel 1/JefeZona/jefe_nivel_1.tscn",
		"res://niveles/nivel 2/nivel_oleada_2.tscn",
		"res://personajes/personajeBase/personaje_base.tscn",
		"res://personajes/clases_jugador/mago/mago.tscn",
		"res://personajes/clases_jugador/mago/bola_fuego.tscn",
		"res://personajes/clases_jugador/tanque/tanque.tscn",
		"res://personajes/enemigoBasico/enemigo_basico.tscn",
		"res://personajes/muñecoPrueba/muñeco_prueba.tscn",
		"res://ui/menu_principal.tscn",
		"res://ui/seleccion_partidas.tscn",
		"res://niveles/tutorial/tutorial.tscn",
	]
	for ruta in escenas:
		var escena: Node = load(ruta).instantiate()
		assert(escena != null, ruta)
		escena.free()
	var tutorial: Node = load("res://niveles/tutorial/tutorial.tscn").instantiate()
	var suelo: TileMapLayer = tutorial.get_node("Fondo/Suelo")
	assert(suelo.tile_set != null and not suelo.get_used_cells().is_empty())
	assert(tutorial.get_node("Fondo/Pared Granero") is TileMapLayer)
	assert(tutorial.get_node("Fondo/Decoracion Granero").get_child_count() == 5)
	assert(tutorial.get_node("Fondo/Plantillas").get_child_count() == 7)
	assert(tutorial.get_node("Zona Practica").get_child_count() == 7, "Tres marcadores y cuatro muñecos.")
	for ataque in ["Normal", "Cargado", "Definitiva"]:
		var icono: AnimatedSprite2D = tutorial.get_node("Interfaz Tutorial/Panel Ataques/Ataques/%s/Boton/Icono" % ataque)
		for mando in ["xbox", "ps", "switch"]:
			assert(icono.sprite_frames.has_animation(mando + " " + ataque.to_lower()))
	assert(tutorial.get_node("Interfaz Tutorial/Boton Avanzar") is Button)
	assert(tutorial.get_node("Interfaz Tutorial/Boton Avanzar").theme.get_stylebox("normal", "Button") is StyleBoxTexture)
	assert(tutorial.get_node("Camara Tutorial").limit_right == 480)
	tutorial.free()
	var nivel: Node = load("res://niveles/nivel 1/nivel_oleda_1.tscn").instantiate()
	var superior: CollisionShape2D = nivel.get_node("Limites Nivel/Pared Superior/Colision Superior")
	var inferior: CollisionShape2D = nivel.get_node("Limites Nivel/Pared Inferior/Colision Inferior")
	assert(superior.position.y < inferior.position.y)
	assert(nivel.get_node("Fondo/Capa 7 Pared Superior") is TileMapLayer)
	assert(nivel.get_node("Camara Nivel") is Camera2D)
	# Los personajes ya no están fijos en el nivel: los crea PuntosSpawn al jugar.
	assert(nivel.has_node("PuntosSpawn") and nivel.has_node("Interfaz Global"))
	var mago: Node = load("res://personajes/clases_jugador/mago/mago.tscn").instantiate()
	var animaciones: AnimationPlayer = mago.get_node("Animaciones Personaje")
	for nombre in animaciones.get_animation_list():
		var animacion := animaciones.get_animation(nombre)
		for indice in animacion.get_track_count():
			var ruta := String(animacion.track_get_path(indice)).get_slice(":", 0)
			assert(mago.has_node(ruta), "La animacion debe apuntar al nodo renombrado.")
	# Los corazones están en el HUD heredado del nivel (Interfaz Global).
	var hud: Control = nivel.get_node("Interfaz Global/Interfaces/Interfaz Jugador")
	var corazones: HFlowContainer = hud.get_node("Interfaz/Marco Vida/Corazones Vida")
	var corazon_original := corazones.get_child(0)
	root.add_child(nivel)
	root.add_child(mago)
	mago.vida_maxima = 6
	mago.vida = 3
	hud.vincular(mago)
	assert(corazones.get_child(0) == corazon_original, "Conservar los corazones editados en la escena.")
	assert(corazones.get_children().filter(func(c): return c.visible).size() == 3)
	assert(corazones.get_child(1).texture == hud.textura_corazon_mitad)
	mago.queue_free()
	nivel.queue_free()
	assert(change_scene_to_file("res://ui/menu_principal.tscn") == OK)
	await process_frame
	await process_frame
	var menu := current_scene
	assert(menu.get_node("Centro Menu/Margen Interior/Botones Menu/Boton Jugar/Icono Jugar").texture != null)
	menu.animacion_introduccion.kill()
	menu._mostrar_menu()
	menu._ajustes()
	await _esperar_fundido()
	assert(menu.libro_ajustes.visible)
	menu.libro_ajustes.get_node("Pagina Audio/Volumen General").value = 37
	assert(root.get_node("Ajustes").volumenes.general == 37)
	assert(menu.libro_ajustes.get_node("Pagina Audio/Porcentaje General").text == "37%")
	menu._cerrar_modal()
	await _esperar_fundido()
	assert(not menu.libro_ajustes.visible)
	menu._creditos()
	await _esperar_fundido()
	assert(menu.modal.visible and menu.contenido.get_node("Creditos").visible)
	var ventana: Control = menu.get_node("Ventanas Menu/Centro Ventana/Panel Ventana")
	assert(menu.get_global_rect().encloses(ventana.get_global_rect()))
	menu._cerrar_modal()
	await _esperar_fundido()
	assert(not menu.modal.visible)
	print("PASS: %d escenas, tutorial editable, paredes, camara, animaciones, corazones del HUD y ventanas del menu." % escenas.size())
	quit()
