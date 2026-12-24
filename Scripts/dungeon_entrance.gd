
extends Area2D

@onready var entrance_sprite: Sprite2D = $DungeonEntranceSprite
@onready var unlock_sound: AudioStreamPlayer = $UnlockSound

const TILE_SIZE := 16

const GAME_FONT: Font = preload("res://Assets/Kenney Pixel.ttf")
const KEY_X_TEXTURE: Texture2D = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Input/Keyboard/KeyX.png")
const EMOTE_TEXTURE: Texture2D = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Emote/emote20.png")

var player_inside: bool = false
var was_unlocked: bool = false
var interaction_started: bool = false

var player_ref: Node2D

var player_emote: Sprite2D
var player_key_icon: Sprite2D
var hud_prompt: HBoxContainer


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D

	if collision != null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16, 16)
		collision.shape = shape

	was_unlocked = Global.has_magic_key

	update_entrance_sprite()

	Global.item_progress_changed.connect(update_entrance_sprite)


func _process(_delta: float) -> void:
	if not player_inside or interaction_started:
		return

	if Input.is_action_just_pressed("interact"):
		await interact_with_entrance()


# --------------------------------------------------
# DETECTAR A MILA
# --------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("Player"):
		return

	player_ref = body
	player_inside = true

	create_player_indicators()

	if is_instance_valid(player_emote):
		player_emote.visible = true

	if is_instance_valid(player_key_icon):
		player_key_icon.visible = true

	setup_hud_prompt(body)

	if is_instance_valid(hud_prompt):
		hud_prompt.get_node("PromptText").text = "ENTRAR"
		hud_prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body != player_ref:
		return

	player_inside = false

	if interaction_started:
		return

	hide_player_indicators()


# --------------------------------------------------
# EMOTES SOBRE LA CABEZA DE MILA
# --------------------------------------------------

func create_player_indicators() -> void:
	if is_instance_valid(player_emote):
		return

	# Emote 20 sobre Mila.
	player_emote = Sprite2D.new()
	player_emote.texture = EMOTE_TEXTURE
	player_emote.position = Vector2(0, -10)
	player_emote.scale = Vector2(0.5, 0.5)
	player_emote.z_index = 20
	player_emote.visible = false
	player_ref.add_child(player_emote)

	# Icono de la tecla X.
	player_key_icon = Sprite2D.new()
	player_key_icon.texture = KEY_X_TEXTURE
	player_key_icon.position = Vector2(6, -10)
	player_key_icon.scale = Vector2(0.25, 0.25)
	player_key_icon.z_index = 21
	player_key_icon.visible = false
	player_ref.add_child(player_key_icon)


func hide_player_indicators() -> void:
	if is_instance_valid(player_emote):
		player_emote.visible = false

	if is_instance_valid(player_key_icon):
		player_key_icon.visible = false

	if is_instance_valid(hud_prompt):
		hud_prompt.visible = false


# --------------------------------------------------
# INDICADOR EN EL HUD INFERIOR
# --------------------------------------------------

func setup_hud_prompt(player: Node2D) -> void:
	var hud_bottom := player.get_node_or_null("UI/HUDBottom") as ColorRect

	if hud_bottom == null:
		push_warning("No se encuentra UI/HUDBottom en Player.")
		return

	if is_instance_valid(hud_prompt):
		return

	hud_prompt = HBoxContainer.new()
	hud_prompt.name = "DungeonEntrancePrompt"
	hud_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	hud_prompt.add_theme_constant_override("separation", 6)

	# Icono X.
	var key_icon := TextureRect.new()
	key_icon.texture = KEY_X_TEXTURE
	key_icon.custom_minimum_size = Vector2(16, 16)
	key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	# Texto.
	var prompt_text := Label.new()
	prompt_text.name = "PromptText"
	prompt_text.text = "ENTRAR"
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
# INTERACTUAR CON LA ENTRADA
# --------------------------------------------------

func interact_with_entrance() -> void:
	if interaction_started:
		return

	interaction_started = true

	# Bloquear el movimiento de Mila.
	if is_instance_valid(player_ref):
		player_ref.set("is_action_locked", true)

	# Comprobar si se ha conseguido la llave.
	if not Global.has_magic_key:

		DialogueManager.show_notification(
			"El acceso parece estar bloqueado...",
			1.0
		)

		await get_tree().create_timer(2.5).timeout

		if not is_inside_tree():
			return

		# Devolver el control a Mila.
		if is_instance_valid(player_ref):
			player_ref.set("is_action_locked", false)

		interaction_started = false
		return

	# Acceso desbloqueado.
	DialogueManager.show_notification(
		"[color=#d8e66b][b]La reliquias del santuario reaccionan...[/b][/color]\n"
		+ "¡La entrada a la mazmorra se ha desbloqueado!",
		1.0
	)

	# Esperar a que termine la notificación.
	await get_tree().create_timer(2.5).timeout

	if not is_inside_tree():
		return

	# Ocultar los indicadores.
	hide_player_indicators()

	# Ejecutar el flash de la entrada.
	var transition = get_parent().get_node_or_null("TransitionFlash")

	if transition != null:
		await transition.play_flash()

	if not is_inside_tree():
		return

	# Transición a blanco.
	await SceneTransition.fade_to_white(0.4)

	if not is_inside_tree():
		return

	# Entrar en la mazmorra.
	get_tree().change_scene_to_file(
		"res://Scenes/dungeon_transition.tscn"
	)


# --------------------------------------------------
# ACTUALIZAR EL SPRITE DE LA ENTRADA
# --------------------------------------------------

func update_entrance_sprite() -> void:
	var atlas_position: Vector2i

	if Global.has_magic_key:
		atlas_position = Vector2i(51, 42)
	else:
		atlas_position = Vector2i(51, 43)

	entrance_sprite.region_rect = Rect2(
		atlas_position * TILE_SIZE,
		Vector2(TILE_SIZE, TILE_SIZE)
	)

	# Solo reproducir el sonido cuando se desbloquea por primera vez.
	if Global.has_magic_key and not was_unlocked:
		was_unlocked = true

		await get_tree().create_timer(2.5).timeout

		if is_inside_tree():
			unlock_sound.play()
