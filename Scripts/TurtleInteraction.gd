
extends Area2D

const GAME_FONT: Font = preload("res://Assets/Kenney Pixel.ttf")
const KEY_X_TEXTURE: Texture2D = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Input/Keyboard/KeyX.png")
const EMOTE_TEXTURE: Texture2D = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Emote/emote20.png")

var player_nearby: bool = false
var dialogue_started: bool = false
var has_spoken_this_visit: bool = false

var player_ref: Node2D

var emote: Sprite2D
var interaction_label: Sprite2D
var hud_prompt: HBoxContainer


func _ready() -> void:
	create_interaction_indicator()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	if not player_nearby:
		return

	if dialogue_started or has_spoken_this_visit:
		return

	if Input.is_action_just_pressed("interact"):
		start_turtle_dialogue()


# --------------------------------------------------
# DETECTAR AL JUGADOR
# --------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("Player"):
		return

	player_ref = body
	player_nearby = true

	if dialogue_started or has_spoken_this_visit:
		return

	emote.visible = true
	interaction_label.visible = true

	setup_hud_prompt(body)

	if is_instance_valid(hud_prompt):
		hud_prompt.get_node("PromptText").text = "INTERACTUAR"
		hud_prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body != player_ref:
		return

	player_nearby = false
	has_spoken_this_visit = false

	if dialogue_started:
		return

	emote.visible = false
	interaction_label.visible = false

	if is_instance_valid(hud_prompt):
		hud_prompt.visible = false


# --------------------------------------------------
# INDICADORES SOBRE LA TORTUGA
# --------------------------------------------------

func create_interaction_indicator() -> void:
	emote = Sprite2D.new()
	emote.texture = EMOTE_TEXTURE
	emote.position = Vector2(0, -28)
	emote.scale = Vector2(1.5, 1.5)
	emote.visible = false
	emote.z_index = 10
	add_child(emote)

	interaction_label = Sprite2D.new()
	interaction_label.texture = KEY_X_TEXTURE
	interaction_label.position = Vector2(17, -30)
	interaction_label.scale = Vector2(0.75, 0.75)
	interaction_label.visible = false
	interaction_label.z_index = 11
	add_child(interaction_label)


# --------------------------------------------------
# INDICADOR EN EL HUD
# --------------------------------------------------

func setup_hud_prompt(player: Node2D) -> void:
	var hud_bottom := player.get_node_or_null("UI/HUDBottom") as ColorRect

	if hud_bottom == null:
		push_warning("No se encuentra UI/HUDBottom en Player.")
		return

	if is_instance_valid(hud_prompt):
		return

	hud_prompt = HBoxContainer.new()
	hud_prompt.name = "InteractionPrompt"
	hud_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	hud_prompt.add_theme_constant_override("separation", 6)

	var key_icon := TextureRect.new()
	key_icon.texture = KEY_X_TEXTURE
	key_icon.custom_minimum_size = Vector2(16, 16)
	key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var prompt_text := Label.new()
	prompt_text.name = "PromptText"
	prompt_text.text = "HABLAR"
	prompt_text.add_theme_font_override("font", GAME_FONT)
	prompt_text.add_theme_font_size_override("font_size", 12)
	prompt_text.add_theme_color_override("font_color", Color.WHITE)
	prompt_text.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt_text.add_theme_constant_override("outline_size", 3)

	hud_prompt.add_child(key_icon)
	hud_prompt.add_child(prompt_text)

	hud_prompt.visible = false
	hud_bottom.add_child(hud_prompt)


# --------------------------------------------------
# CONVERSACIÓN CON EL SEÑOR TORTUGA CEBOLLETA
# --------------------------------------------------

func start_turtle_dialogue() -> void:
	if dialogue_started or has_spoken_this_visit:
		return

	dialogue_started = true

	# Bloquear las acciones de Mila.
	if is_instance_valid(player_ref):
		player_ref.set("is_action_locked", true)

	if is_instance_valid(hud_prompt):
		hud_prompt.get_node("PromptText").text = "CONTINUAR"
		hud_prompt.visible = true

	var messages: Array[String] = []

	# ----------------------------------------------
	# DIÁLOGO DESPUÉS DE CONSEGUIR LA VICTORIA
	# ----------------------------------------------

	if Global.mountain_victory_completed:

		if not Global.emerald_permission_granted:
			messages = [
				"¡Por todas las raíces del bosque! ¡Mila has regresado!",
				"¡Has alcanzado la cima de la Montaña Nubosa y conseguido la Gema Esmeralda! ¡Qué hazaña tan extraordinaria!",
				"Como Señor del Bosque, quiero concederte mi más sincero reconocimiento.",
				"¡Tienes mi permiso para llevarte nuestra preciada reliquia! ¡Te la has ganado!",
				"¡Que su luz ilumine siempre tu camino, pequeña artesana!"
			]
		else:
			messages = [
				"¡Mila, qué alegría volver a verte!",
				"¡Todo el bosque conoce ya tu hazaña en la Montaña Nubosa!",
				"Recuerda que tienes mi permiso para llevarte la Gema Esmeralda.",
				"¡Has demostrado ser una auténtica aventurera, pequeña artesana!"
			]

	# ----------------------------------------------
	# DIÁLOGO ORIGINAL ANTES DE LA VICTORIA
	# ----------------------------------------------

	else:
		messages = [
			"¡Bienvenida, pequeña artesana!",
			"Yo soy el señor de esta montaña, más bien antiguo ya que los bambunos me han echado de ella y acabé en esta roca",
			"Para poder acceder a la Montaña Nubosa debes encontrar las tres reliquias de este santuario.",
			"Una se encuentra en el bosque entre algunos matorrales, otra está tras el río y la última entre las copas de los árboles.",
			"¡Reúne las tres y podrás emprender el ascenso a la Montaña Nubosa!",
			"Batalla contra los bambunos y ayudanos a recuperar nuestra reliquía sagrada",
			"¡La Gema Esmeralda de la Montaña Nubosa!"
		]

	# ----------------------------------------------
	# MOSTRAR LAS FRASES
	# ----------------------------------------------

	for message in messages:

		DialogueManager.show_notification(
			"[color=#d8e66b][b]Señor Tortuga Cebolleta:[/b][/color] "
			+ message,
			9999.0
		)

		# Esperar a que se suelte la tecla X.
		while Input.is_action_pressed("interact"):
			await get_tree().process_frame

		# Esperar a la siguiente pulsación.
		while not Input.is_action_just_pressed("interact"):
			await get_tree().process_frame

	# ----------------------------------------------
	# FINALIZAR CONVERSACIÓN
	# ----------------------------------------------

	DialogueManager.hide_notification()

	# Conceder el permiso al terminar el diálogo especial.
	if Global.mountain_victory_completed:
		if not Global.emerald_permission_granted:
			Global.grant_emerald_permission()

	# Ocultar todos los indicadores.
	emote.visible = false
	interaction_label.visible = false

	if is_instance_valid(hud_prompt):
		hud_prompt.visible = false

	dialogue_started = false

	# Si Mila sigue dentro del área, ya ha hablado
	# durante esta visita.
	has_spoken_this_visit = player_nearby

	# Devolver el control a Mila.
	if is_instance_valid(player_ref):
		player_ref.set("is_action_locked", false)
