
extends CanvasLayer

@onready var title_container: VBoxContainer = $Background/CenterContainer/TitleContainer
@onready var dungeon_name_label: Label = $Background/CenterContainer/TitleContainer/DungeonName
@onready var floor_name_label: Label = $Background/CenterContainer/TitleContainer/FloorName

func _ready() -> void:
	print("1. INICIO DE TRANSICIÓN")
	Global.register_floor_reached(Global.current_floor)

	title_container.modulate.a = 0.0
	
	if Global.current_floor == 11:
		floor_name_label.text = "CIMA"
	else:
		floor_name_label.text = "PISO " + str(Global.current_floor)

	# Elegimos qué escena vamos a cargar.
	var next_scene_path := "res://Scenes/Dungeon.tscn"

	if Global.current_floor > 10:
		next_scene_path = "res://Scenes/peak.tscn"

	# Comenzamos a cargar la mazmorra en segundo plano.
	var load_error := ResourceLoader.load_threaded_request(
		next_scene_path,
		"PackedScene"
	)

	if load_error != OK:
		push_error("No se pudo iniciar la carga de: " + next_scene_path)
		return

	print("2. CARGA EN SEGUNDO PLANO INICIADA: ", next_scene_path)

	# Pequeña pausa antes de mostrar el título.
	await get_tree().create_timer(0.2).timeout

	# Aparece el título mientras retiramos el blanco.
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(title_container, "modulate:a", 1.0, 1.0)

	await SceneTransition.fade_from_white(1.0)

	print("3. TÍTULO VISIBLE")

	# Tiempo para leer el piso.
	await get_tree().create_timer(1.5).timeout

	# Desaparece el título suavemente.
	var tween_out := create_tween()
	tween_out.set_trans(Tween.TRANS_SINE)
	tween_out.set_ease(Tween.EASE_IN_OUT)
	tween_out.tween_property(title_container, "modulate:a", 0.0, 0.8)

	await tween_out.finished

	title_container.visible = false

	print("4. TÍTULO OCULTO")

	# Cubrimos la pantalla antes de mostrar la nueva mazmorra.
	await SceneTransition.fade_to_white(0.8)

	print("5. ESPERANDO A QUE TERMINE LA CARGA")

	# Esperamos a que la escena esté preparada.
	var load_finished := false

	while not load_finished:
		var progress: Array = []

		var status := ResourceLoader.load_threaded_get_status(
			next_scene_path,
			progress
		)

		print("ESTADO DE CARGA: ", status, " | PROGRESO: ", progress)

		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				load_finished = true

			ResourceLoader.THREAD_LOAD_FAILED:
				push_error("FALLO AL CARGAR: " + next_scene_path)
				return

			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_error("RECURSO INVÁLIDO: " + next_scene_path)
				return

			_:
				await get_tree().process_frame

	# Recuperamos la escena ya cargada.
	var packed_scene := ResourceLoader.load_threaded_get(
		next_scene_path
	) as PackedScene

	if packed_scene == null:
		push_error("La escena cargada no es válida.")
		return

	print("6. ESCENA PREPARADA. CAMBIANDO...")

	var error := get_tree().change_scene_to_packed(packed_scene)

	if error != OK:
		push_error("Error al cambiar de escena: " + str(error))
