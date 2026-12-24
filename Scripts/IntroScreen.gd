
extends Control

enum IntroState {
	MENU,
	TITLE,
	STORY
}

var current_state: IntroState = IntroState.MENU


@export_file("*.tscn") var hub_scene_path: String

@onready var main_menu: VBoxContainer = $CenterContainer/MainPanel/MarginContainer/Content/MainMenu

@onready var new_game_button: Button = $CenterContainer/MainPanel/MarginContainer/Content/MainMenu/NewGameRow/NewGameButton
@onready var continue_button: Button = $CenterContainer/MainPanel/MarginContainer/Content/MainMenu/ContinueRow/ContinueButton


@onready var new_game_enter: TextureRect = $CenterContainer/MainPanel/MarginContainer/Content/MainMenu/NewGameRow/NewGameEnter
@onready var continue_enter: TextureRect = $CenterContainer/MainPanel/MarginContainer/Content/MainMenu/ContinueRow/ContinueEnter



@onready var title: Label = $CenterContainer/MainPanel/MarginContainer/Content/Title
@onready var subtitle: Label = $CenterContainer/MainPanel/MarginContainer/Content/Subtitle
@onready var story_text: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/StoryText

@onready var enter_icon: TextureRect = $EnterIcon
@onready var mila_emblem: AnimatedSprite2D = $MilaEmblem
@onready var background_square_timer: Timer = $BackgroundSquareTimer

@onready var main_panel: PanelContainer = $CenterContainer/MainPanel

@onready var intro_music: AudioStreamPlayer = $IntroMusic
@export var music_volume_db: float = -8.0
@export var music_fade_in_duration: float = 2.0
@export var music_fade_out_duration: float = 1.0

var music_tween: Tween
var enter_icon_tween: Tween
var is_transitioning: bool = false

var new_game_enter_tween: Tween
var continue_enter_tween: Tween

func _ready() -> void:

	# Estado inicial: menú principal.
	current_state = IntroState.MENU

	# Mostrar título, subtítulo y menú.
	title.visible = true
	subtitle.visible = true
	main_menu.visible = true

	# Ocultar la historia y el antiguo mensaje de ENTER.
	story_text.visible = false

	# Comprobar si existe una partida guardada.
	continue_button.disabled = not Global.has_saved_progress()

	# Conectar los botones.
	if not new_game_button.pressed.is_connected(_on_new_game_pressed):
		new_game_button.pressed.connect(_on_new_game_pressed)

	if not continue_button.pressed.is_connected(_on_continue_pressed):
		continue_button.pressed.connect(_on_continue_pressed)

	# Navegación con las flechas.
	new_game_button.focus_neighbor_bottom = continue_button.get_path()
	continue_button.focus_neighbor_top = new_game_button.get_path()

	# Conectar indicadores de selección.
	if not new_game_button.focus_entered.is_connected(_on_new_game_focus):
		new_game_button.focus_entered.connect(_on_new_game_focus)

	if not continue_button.focus_entered.is_connected(_on_continue_focus):
		continue_button.focus_entered.connect(_on_continue_focus)

	new_game_enter.hide()
	continue_enter.hide()
	

	# Título original.
	title.text = "TINKERS"
	title.add_theme_font_size_override("font_size", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	setup_title_pixel_effect()

	# Subtítulo original.
	subtitle.text = "UNA AVENTURA EN LA MONTAÑA NUBOSA"

	# Seleccionar inicialmente Partida Nueva.
	new_game_button.grab_focus()

	# Música.
	fade_in_music()

	# Efectos visuales.
	animate_mila()
	start_background_squares()

	background_square_timer.wait_time = 0.08
	background_square_timer.one_shot = false

	if not background_square_timer.timeout.is_connected(_on_background_square_timer_timeout):
		background_square_timer.timeout.connect(_on_background_square_timer_timeout)

	background_square_timer.start()

# --------------------------------------------------
# INTRODUCCIÓN
# --------------------------------------------------

func _input(event: InputEvent) -> void:
	if current_state == IntroState.MENU:
		return

	if event.is_action_pressed("ui_accept"):
		advance_intro()


func advance_intro() -> void:
	if is_transitioning:
		return

	match current_state:
		IntroState.TITLE:
			show_story()

		IntroState.STORY:
			is_transitioning = true
			start_adventure()


func show_story() -> void:
	current_state = IntroState.STORY

	story_text.text = (
		"Más allá de los bosques conocidos se alza la "
		+ "[color=#c69b42]Montaña Nubosa[/color], "
		+ "un lugar lleno de misterios, criaturas y antiguos secretos.\n\n"
		+ "Mila ha decidido emprender una expedición "
		+ "para descubrir qué se esconde en su cima y poder obtener material para su obra maestra.\n\n"
		+ "Pero el camino no será sencillo..."
	)

	story_text.visible = true
	subtitle.text = "UNA EXPEDICIÓN COMIENZA"
	


func show_title() -> void:
	
	
	current_state = IntroState.TITLE

	title.text = "TINKERS"
	subtitle.text = "UNA AVENTURA EN LA MONTAÑA NUBLADA"

	story_text.text = "[center][color=#c69b42]PULSA ENTER PARA EMPEZAR[/color][/center]"
	story_text.visible = true
	


func start_adventure() -> void:
	if hub_scene_path.is_empty():
		push_warning("Debes asignar la escena del Hub en el Inspector.")
		return
	
	# Fundir la música antes de abandonar la introducción.
	await fade_out_music()
	
	# Guardamos el árbol antes de iniciar la transición.
	var scene_tree := get_tree()

	print("1. INICIANDO TRANSICIÓN AL HUB")

	# Comenzar la carga mientras aparece el flash.
	var load_error := ResourceLoader.load_threaded_request(
		hub_scene_path,
		"PackedScene"
	)

	if load_error != OK:
		push_error("No se pudo iniciar la carga del Hub.")
		return

	# El flash y la carga transcurren simultáneamente.
	await SceneTransition.fade_to_white(0.35)

	print("2. ESPERANDO A QUE TERMINE LA CARGA")

	var load_finished := false

	while not load_finished:
		var progress: Array = []

		var status := ResourceLoader.load_threaded_get_status(
			hub_scene_path,
			progress
		)

		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				load_finished = true

			ResourceLoader.THREAD_LOAD_FAILED:
				push_error("Error al cargar el Hub.")
				return

			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_error("La ruta del Hub no es válida.")
				return

			_:
				await scene_tree.process_frame

	var packed_scene := ResourceLoader.load_threaded_get(
		hub_scene_path
	) as PackedScene

	if packed_scene == null:
		push_error("La escena del Hub no es válida.")
		return

	print("3. HUB PREPARADO. CAMBIANDO...")

	var error := scene_tree.change_scene_to_packed(packed_scene)

	if error != OK:
		push_error("Error al cambiar al Hub: " + str(error))

# --------------------------------------------------
# MOVIMIENTO DE MILA
# --------------------------------------------------

func animate_mila() -> void:
	mila_emblem.position = get_random_screen_entry()

	while is_inside_tree():
		var destination := get_random_screen_exit()
		var attempts := 0

		# Evitar que Mila atraviese el panel central.
		while attempts < 50:
			if not path_crosses_panel(mila_emblem.position, destination):
				break

			destination = get_random_screen_exit()
			attempts += 1

		if attempts >= 50:
			await get_tree().create_timer(0.2).timeout
			continue

		var direction := (destination - mila_emblem.position).normalized()
		var animation := get_walk_animation(direction)

		if mila_emblem.sprite_frames != null:
			if mila_emblem.sprite_frames.has_animation(animation):
				mila_emblem.play(animation)

		var tween := create_tween()

		tween.tween_property(
			mila_emblem,
			"position",
			destination,
			randf_range(7.0, 10.0)
		).set_trans(Tween.TRANS_LINEAR)

		await tween.finished

		if not is_inside_tree():
			return

		# Esperar fuera de pantalla.
		await get_tree().create_timer(0.15).timeout

		if not is_inside_tree():
			return

		# Reaparecer por otro lado.
		mila_emblem.position = get_random_screen_entry()


func get_walk_animation(direction: Vector2) -> String:
	var angle := rad_to_deg(atan2(direction.y, direction.x))

	if angle >= -22.5 and angle < 22.5:
		return "walk_right"
	elif angle >= 22.5 and angle < 67.5:
		return "walk_down_right"
	elif angle >= 67.5 and angle < 112.5:
		return "walk"
	elif angle >= 112.5 and angle < 157.5:
		return "walk_down_left"
	elif angle >= 157.5 or angle < -157.5:
		return "walk_left"
	elif angle >= -157.5 and angle < -112.5:
		return "walk_up_left"
	elif angle >= -112.5 and angle < -67.5:
		return "walk_up"
	else:
		return "walk_up_right"


func get_random_screen_entry() -> Vector2:
	var margin := 35.0

	var entries: Array[Vector2] = [
		Vector2(-margin, randf_range(0, size.y)),
		Vector2(size.x + margin, randf_range(0, size.y)),
		Vector2(randf_range(0, size.x), -margin),
		Vector2(randf_range(0, size.x), size.y + margin),
		Vector2(-margin, -margin),
		Vector2(size.x + margin, -margin),
		Vector2(-margin, size.y + margin),
		Vector2(size.x + margin, size.y + margin)
	]

	return entries.pick_random()


func get_random_screen_exit() -> Vector2:
	return get_random_screen_entry()


# --------------------------------------------------
# EVITAR EL PANEL CENTRAL
# --------------------------------------------------

func is_inside_panel(point: Vector2) -> bool:
	var panel_rect := Rect2(
		main_panel.position,
		main_panel.size
	).grow(40.0)

	return panel_rect.has_point(point)


func path_crosses_panel(start: Vector2, finish: Vector2) -> bool:
	var panel_rect := Rect2(
		main_panel.position,
		main_panel.size
	).grow(40.0)

	for i in range(21):
		var point := start.lerp(finish, float(i) / 20.0)

		if panel_rect.has_point(point):
			return true

	return false


# --------------------------------------------------
# ANIMACIÓN DEL ICONO ENTER
# --------------------------------------------------

func animate_menu_enter_icon(icon: TextureRect, tween: Tween) -> Tween:
	icon.pivot_offset = icon.size / 2.0
	icon.scale = Vector2.ONE

	tween = create_tween()
	tween.set_loops()

	tween.tween_property(
		icon,
		"scale",
		Vector2(1.035, 1.035),
		1.4
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		icon,
		"scale",
		Vector2.ONE,
		1.4
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	return tween

func animate_enter_icon() -> void:
	enter_icon.pivot_offset = enter_icon.size / 2.0
	enter_icon.scale = Vector2.ONE

	enter_icon_tween = create_tween()
	enter_icon_tween.set_loops()

	enter_icon_tween.tween_property(
		enter_icon,
		"scale",
		Vector2(1.035, 1.035),
		1.4
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	enter_icon_tween.tween_property(
		enter_icon,
		"scale",
		Vector2.ONE,
		1.4
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func animate_continue_feedback() -> void:
	# Detener el movimiento continuo del icono.
	if enter_icon_tween != null and enter_icon_tween.is_running():
		enter_icon_tween.kill()

	enter_icon.pivot_offset = enter_icon.size / 2.0
	continue_button.pivot_offset = continue_button.size / 2.0

	var tween := create_tween()
	tween.set_parallel(true)

# --------------------------------------------------
# CUADRADOS ANIMADOS DEL FONDO
# --------------------------------------------------

func start_background_squares() -> void:
	randomize()

	for i in range(25):
		spawn_background_square()


func spawn_background_square() -> void:
	var square := ColorRect.new()

	var square_size := randf_range(8.0, 24.0)

	square.size = Vector2(square_size, square_size)

	square.position = Vector2(
		randf_range(0.0, maxf(0.0, size.x - square_size)),
		randf_range(0.0, maxf(0.0, size.y - square_size))
	)

	var colors: Array[Color] = [
		Color("#f2c14e"),
		Color("#e09f3e"),
		Color("#bc6c25"),
		Color("#f4e1b5"),
		Color("#d4a373"),
		Color("#9c6644")
	]

	square.color = colors.pick_random()
	square.modulate.a = 0.0
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	square.z_index = -5

	add_child(square)

	var tween := create_tween()

	tween.tween_property(
		square,
		"modulate:a",
		randf_range(0.15, 0.30),
		0.4
	)

	tween.tween_interval(randf_range(0.5, 1.2))

	tween.tween_property(
		square,
		"modulate:a",
		0.0,
		0.7
	)

	tween.finished.connect(func():
		if is_instance_valid(square):
			square.queue_free()
	)



func setup_title_pixel_effect() -> void:
	var shader := Shader.new()

	shader.code = """
	shader_type canvas_item;

	uniform float cell_size = 16.0;
	uniform float speed = 0.8;
	uniform float intensity = 0.8;

	float hash_cell(vec2 p) {
		return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
	}

	vec3 get_pixel_color(float index) {
		if (index < 1.0) {
			return vec3(0.949, 0.757, 0.306);
		} else if (index < 2.0) {
			return vec3(0.878, 0.624, 0.243);
		} else if (index < 3.0) {
			return vec3(0.737, 0.424, 0.145);
		} else if (index < 4.0) {
			return vec3(0.957, 0.882, 0.710);
		} else if (index < 5.0) {
			return vec3(0.831, 0.639, 0.451);
		} else {
			return vec3(0.612, 0.400, 0.267);
		}
	}

	void fragment() {
		vec2 cell = floor(FRAGCOORD.xy / cell_size);

		float random_value = hash_cell(cell);

		float pulse = 0.5 + 0.5 * sin(
			TIME * speed + random_value * 6.28318
		);

		float active = smoothstep(0.72, 0.96, pulse);

		float color_index = floor(
			hash_cell(cell + vec2(19.0, 43.0)) * 6.0
		);

		vec3 pixel_color = get_pixel_color(color_index);

		COLOR.rgb = mix(
			COLOR.rgb,
			pixel_color,
			active * intensity
		);
	}
	"""

	var material := ShaderMaterial.new()
	material.shader = shader

	title.material = material


func _on_background_square_timer_timeout() -> void:
	spawn_background_square()


func fade_in_music() -> void:
	intro_music.volume_db = -40.0
	intro_music.play()

	if music_tween and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()

	music_tween.tween_property(
		intro_music,
		"volume_db",
		music_volume_db,
		music_fade_in_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func fade_out_music() -> void:
	if music_tween and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()

	music_tween.tween_property(
		intro_music,
		"volume_db",
		-40.0,
		music_fade_out_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await music_tween.finished

	intro_music.stop()



# --------------------------------------------------
# MENÚ PRINCIPAL
# --------------------------------------------------

func _on_new_game_pressed() -> void:
	if is_transitioning:
		return

	is_transitioning = true

	Global.start_new_game()

	main_menu.hide()
	show_title()

	is_transitioning = false


func _on_continue_pressed() -> void:
	if is_transitioning:
		return

	is_transitioning = true

	if not Global.continue_game():
		is_transitioning = false
		return

	start_adventure()

func _on_new_game_focus() -> void:
	continue_enter.hide()

	if continue_enter_tween and continue_enter_tween.is_running():
		continue_enter_tween.kill()

	continue_enter.scale = Vector2.ONE

	new_game_enter.show()

	if new_game_enter_tween and new_game_enter_tween.is_running():
		new_game_enter_tween.kill()

	new_game_enter_tween = animate_menu_enter_icon(
		new_game_enter,
		new_game_enter_tween
	)


func _on_continue_focus() -> void:
	new_game_enter.hide()

	if new_game_enter_tween and new_game_enter_tween.is_running():
		new_game_enter_tween.kill()

	new_game_enter.scale = Vector2.ONE

	continue_enter.show()

	if continue_enter_tween and continue_enter_tween.is_running():
		continue_enter_tween.kill()

	continue_enter_tween = animate_menu_enter_icon(
		continue_enter,
		continue_enter_tween
	)
