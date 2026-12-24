extends Control

@onready var title_label: Label = $CenterContainer/MainPanel/MarginContainer/Content/Title
@onready var subtitle_label: Label = $CenterContainer/MainPanel/MarginContainer/Content/Subtitle

@onready var enemies_label: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/Statistics/EnemiesLabel
@onready var damage_dealt_label: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/Statistics/DamageDealtLabel
@onready var damage_received_label: RichTextLabel= $CenterContainer/MainPanel/MarginContainer/Content/Statistics/DamageReceivedLabel
@onready var herbs_label: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/Statistics/HerbsLabel
@onready var turns_label: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/Statistics/TurnsLabel
@onready var floor_label: RichTextLabel = $CenterContainer/MainPanel/MarginContainer/Content/Statistics/FloorLabel

@onready var result_floor_label: Label = $CenterContainer/MainPanel/MarginContainer/Content/ResultFloor
@onready var continue_button: Label = $CenterContainer/MainPanel/MarginContainer/Content/ContinueButton
@onready var enter_icon: TextureRect = $EnterIcon
@onready var background_square_timer: Timer = $BackgroundSquareTimer

@onready var result_emblem: TextureRect = $ResultEmblem
@onready var mila_emblem: AnimatedSprite2D = $MilaEmblem

@onready var victory_music: AudioStreamPlayer = $VictoryMusic
@onready var defeat_music: AudioStreamPlayer = $DefeatMusic

const END_MUSIC_VOLUME: float = -20.0
const MUSIC_FADE_DURATION: float = 2.0

var is_leaving_screen: bool = false
var enter_icon_tween: Tween

const VICTORY_TEXTURE = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Emote/emote8.png")
const DEFEAT_TEXTURE = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Emote/emote17.png")

func _ready() -> void:
	update_result_screen()
	play_ending_music()

	animate_enter_icon()
	animate_result_emblem()
	animate_mila_emblem()

	background_square_timer.wait_time = 0.08
	background_square_timer.one_shot = false

	if not background_square_timer.timeout.is_connected(_on_background_square_timer_timeout):
		background_square_timer.timeout.connect(_on_background_square_timer_timeout)

	background_square_timer.start()


func play_ending_music() -> void:
	victory_music.stop()
	defeat_music.stop()

	victory_music.volume_db = -80.0
	defeat_music.volume_db = -80.0

	var selected_music: AudioStreamPlayer

	if Global.run_result == "victory":
		selected_music = victory_music
	else:
		selected_music = defeat_music

	selected_music.play()

	var tween := create_tween()
	tween.tween_property(
		selected_music,
		"volume_db",
		END_MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func fade_out_ending_music() -> void:
	var active_music: AudioStreamPlayer

	if victory_music.playing:
		active_music = victory_music
	elif defeat_music.playing:
		active_music = defeat_music
	else:
		return

	var tween := create_tween()

	tween.tween_property(
		active_music,
		"volume_db",
		-80.0,
		MUSIC_FADE_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await tween.finished

	active_music.stop()
		


func update_result_screen() -> void:
	if Global.run_result == "victory":
		title_label.text = "¡ENHORABUENA!"
		subtitle_label.text = "¡Has superado la Montaña Nublada!"
		floor_label.text = "Pisos completados: [color=#c69b42]%d[/color]" % Global.TOTAL_FLOORS
		result_floor_label.text = "¡La aventura ha terminado con éxito!"
		result_emblem.texture = VICTORY_TEXTURE
		mila_emblem.play("victory")
	else:
		title_label.text = "GAME OVER"
		subtitle_label.text = "La expedición ha terminado..."
		floor_label.text = "Piso alcanzado: [color=#c69b42]%d[/color]" % Global.highest_floor_reached
		result_floor_label.text = "Mila ha caído en la mazmorra..."
		result_emblem.texture = DEFEAT_TEXTURE
		mila_emblem.play("defeat")

	enemies_label.text = "Enemigos derrotados: [color=#c69b42]%d[/color]" % Global.enemies_defeated

	damage_dealt_label.text = "Daño infligido: [color=#c69b42]%d[/color]" % Global.damage_dealt

	damage_received_label.text = "Daño recibido: [color=#c69b42]%d[/color]" % Global.damage_received

	herbs_label.text = (
		"Hierbas consumidas: "
		+ "[color=#c69b42]%d[/color] / " % Global.simple_herbs_consumed
		+ "[color=#c69b42]%d[/color] / " % Global.good_herbs_consumed
		+ "[color=#c69b42]%d[/color]" % Global.exceptional_herbs_consumed
	)

	turns_label.text = "Turnos jugados: [color=#c69b42]%d[/color]" % Global.total_turns


func _on_continue_button_pressed() -> void:
	if is_leaving_screen:
		return

	is_leaving_screen = true

	# Confirmación visual de la pulsación.
	await animate_continue_feedback()

	# Fundido de salida de la música.
	await fade_out_ending_music()

	Global.reset_run()
	Global.run_result = ""

	get_tree().change_scene_to_file("res://Scenes/Hub.tscn")
	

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
	


	# Icono: efecto de pulsación.
	tween.tween_property(
		enter_icon,
		"scale",
		Vector2(0.82, 0.82),
		0.10
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		enter_icon,
		"modulate",
		Color(1.5, 1.5, 1.5, 1.0),
		0.10
	)

	# Texto: también se comprime ligeramente.
	tween.tween_property(
		continue_button,
		"scale",
		Vector2(0.94, 0.94),
		0.10
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		continue_button,
		"modulate",
		Color(0.941, 0.976, 0.333, 1.0),
		0.10
	)

	await tween.finished

	# Recuperación rápida.
	var recovery := create_tween()
	recovery.set_parallel(true)

	recovery.tween_property(
		enter_icon,
		"scale",
		Vector2.ONE,
		0.12
	)

	recovery.tween_property(
		continue_button,
		"scale",
		Vector2.ONE,
		0.12
	)


	await recovery.finished


func animate_result_emblem() -> void:
	result_emblem.pivot_offset = result_emblem.size / 2.0
	result_emblem.scale = Vector2.ZERO
	result_emblem.rotation = 0.0

	var tween = create_tween()

	# Aparición con rebote.
	tween.tween_property(
		result_emblem,
		"scale",
		Vector2(1.2, 0.8),
		0.35
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		result_emblem,
		"scale",
		Vector2(0.9, 1.15),
		0.15
	)

	tween.tween_property(
		result_emblem,
		"scale",
		Vector2.ONE,
		0.15
	)

	# Animación continua.
	var loop = create_tween()
	loop.set_loops()

	if Global.run_result == "victory":
		# Pequeños saltitos alegres.
		loop.tween_property(
			result_emblem,
			"scale",
			Vector2(1.15, 0.85),
			2
		)

		loop.parallel().tween_property(
			result_emblem,
			"rotation",
			deg_to_rad(8),
			0.18
		)

		loop.tween_property(
			result_emblem,
			"scale",
			Vector2(0.9, 1.15),
			0.18
		)

		loop.parallel().tween_property(
			result_emblem,
			"rotation",
			deg_to_rad(-8),
			0.18
		)

		loop.tween_property(
			result_emblem,
			"scale",
			Vector2.ONE,
			0.18
		)

		loop.parallel().tween_property(
			result_emblem,
			"rotation",
			0.0,
			0.18
		)

	else:
		# Balanceo gracioso de derrota.
		loop.tween_property(
			result_emblem,
			"rotation",
			deg_to_rad(-10),
			0.35
		)

		loop.tween_property(
			result_emblem,
			"rotation",
			deg_to_rad(10),
			0.5
		)

		loop.tween_property(
			result_emblem,
			"rotation",
			0.0,
			0.35
		)

func animate_mila_emblem() -> void:
	var tween = create_tween()
	tween.set_loops()

	if Global.run_result == "victory":
		# Mila da pequeños saltitos.
		tween.tween_property(
			mila_emblem,
			"position:y",
			mila_emblem.position.y - 5,
			0.4
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

		tween.tween_property(
			mila_emblem,
			"position:y",
			mila_emblem.position.y,
			0.4
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	else:
		# Mila se balancea ligeramente.
		tween.tween_property(
			mila_emblem,
			"rotation",
			deg_to_rad(-4),
			0.5
		)

		tween.tween_property(
			mila_emblem,
			"rotation",
			deg_to_rad(4),
			0.5
		)
		
		
		
func start_background_squares() -> void:
	randomize()

	# Crear varios cuadrados iniciales.
	for i in range(25):
		spawn_background_square()


func spawn_background_square() -> void:
	var square := ColorRect.new()

	var square_size := randf_range(8.0, 24.0)
	square.size = Vector2(square_size, square_size)

	square.position = Vector2(
		randf_range(0.0, size.x - square_size),
		randf_range(0.0, size.y - square_size)
	)

	var colors: Array[Color] = [
		Color("#f2c14e"), # Amarillo dorado
		Color("#e09f3e"), # Naranja
		Color("#bc6c25"), # Marrón anaranjado
		Color("#f4e1b5"), # Crema
		Color("#d4a373"), # Beige
		Color("#9c6644"), # Marrón
		Color("#e6b8a2")  # Rosa apagado
	]

	square.color = colors.pick_random()
	square.modulate.a = 0.0
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	square.z_index = -5

	add_child(square)

	var tween := create_tween()

	# Aparecer.
	tween.tween_property(
		square,
		"modulate:a",
		randf_range(0.12, 0.70),
		0.4
	)

	# Permanecer visible.
	tween.tween_interval(randf_range(0.5, 1.2))

	# Desaparecer.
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


func _on_background_square_timer_timeout() -> void:
	spawn_background_square()
	
		
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_continue_button_pressed()
