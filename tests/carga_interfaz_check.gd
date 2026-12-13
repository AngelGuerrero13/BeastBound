extends SceneTree

## La carga tapa la interfaz (CanvasLayer) del nivel que se prepara detrás, su cámara
## no la mueve ni amplía y la cuenta del tutorial no corre hasta entrar.
## Con ventana y CARGA_CAPTURA=ruta.png guarda una captura de la carga.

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


func _capas_encima(nivel: Node, carga: Node) -> Array:
	return nivel.find_children("*", "CanvasLayer", true, false).filter(func(c): return c.visible and c.layer >= carga.layer).map(func(c): return String(c.name))


func _comprobar() -> void:
	var progreso := root.get_node("Progreso")
	progreso.reiniciar()
	root.get_node("Ajustes").jugadores_seleccionados = {"p1": 0}
	for ruta in ["res://niveles/tutorial/tutorial.tscn", "res://niveles/nivel 1/nivel_oleda_1.tscn"]:
		_exigir(progreso.cambiar_nivel(ruta) == OK, "No empezó la carga de %s." % ruta)
		var carga := current_scene
		while carga.escena_preparada == null:
			await process_frame
		var nivel: Node = carga.escena_preparada
		for i in 20:
			await process_frame
			_exigir(_capas_encima(nivel, carga).is_empty(), "La interfaz tapa la carga: %s" % [_capas_encima(nivel, carga)])
			var fondo: Control = carga.get_node("Fondo")
			_exigir(fondo.get_global_transform_with_canvas() == Transform2D.IDENTITY and fondo.size == root.get_visible_rect().size, "La cámara del nivel mueve la carga.")
		if nivel.has_node("Tiempo Practica"):
			_exigir(nivel.get_node("Tiempo Practica").time_left > 59.9, "La cuenta corre durante la carga.")
			if OS.has_environment("CARGA_CAPTURA"):
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("CARGA_CAPTURA"))
		while current_scene != nivel:
			await process_frame
		await process_frame
		_exigir(not is_instance_valid(carga), "La pantalla de carga debe cerrarse al entrar.")
	if fallos == 0:
		print("PASS: ni la interfaz ni la cámara del nivel alteran la pantalla de carga.")
	quit(1 if fallos else 0)
