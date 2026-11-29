extends CanvasLayer

@onready var title_container: VBoxContainer = $Background/CenterContainer/TitleContainer


func _ready() -> void:
	# Las letras empiezan invisibles.
	title_container.modulate.a = 0.0

	await get_tree().create_timer(0.2).timeout

	# Aparición progresiva de las letras negras.
	var tween = create_tween()
	tween.tween_property(title_container, "modulate:a", 1.0, 0.8)
	await tween.finished

	# Tiempo durante el que se muestra el letrero.
	await get_tree().create_timer(1).timeout

	# Las letras desaparecen hasta dejar únicamente el fondo blanco.
	var tween_out = create_tween()
	tween_out.tween_property(title_container, "modulate:a", 0.0, 0.6)
	await tween_out.finished

	# Entramos en la mazmorra.
	get_tree().change_scene_to_file("res://Scenes/world.tscn")
