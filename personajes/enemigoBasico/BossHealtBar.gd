extends CanvasLayer

@onready var barra: TextureProgressBar = $"Barra Vida Jefe"

func configurar(vida_maxima: int, vida_actual: int) -> void:
	barra.max_value = vida_maxima
	barra.value = vida_actual

func actualizar_vida(nueva_vida: int) -> void:
	barra.value = nueva_vida
