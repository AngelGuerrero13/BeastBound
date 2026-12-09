# Pruebas automáticas

Cada prueba es un script `extends SceneTree` que termina imprimiendo `PASS: ...`.
Las que crean partidas o cambian ajustes solo se ejecutan si la carpeta de datos de
Godot contiene `/test-appdata`, para no tocar las partidas reales.

## Linux (Godot de Flatpak)

El lanzador de Flatpak reescribe `XDG_DATA_HOME` y `APPDATA`, así que la carpeta aislada
se activa con un `override.cfg` temporal en la raíz del proyecto (está en `.gitignore`):

```bash
printf '[application]\n\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="BeastBound-pruebas/test-appdata"\n' > override.cfg
flatpak run --env=BEASTBOUND_SAVE_TESTS=1 org.godotengine.Godot --headless --path . -s res://tests/niveles_check.gd
rm override.cfg   # importante: si queda, el juego y el editor usan la carpeta de pruebas
```

## Windows

Ejecuta Godot con `APPDATA` apuntando a una carpeta que termine en `test-appdata`
(por ejemplo `tests/test-appdata`) y `BEASTBOUND_SAVE_TESTS=1`.

Si una aserción falla, Godot no se cierra solo: usa un límite de tiempo (`timeout`).
