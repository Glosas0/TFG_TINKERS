
extends CanvasLayer

signal dialogue_started
signal dialogue_finished

const CHARACTERS_PER_SECOND: float = 35.0

const BLINK_SPEED: float = 1
var blink_time: float = 0.0

@onready var dialogue_box: PanelContainer = $DialogueBox
@onready var portrait: TextureRect = $DialogueBox/MarginContainer/HBoxContainer/Portrait
@onready var speaker_name: Label = $DialogueBox/MarginContainer/HBoxContainer/TextContainer/SpeakerName
@onready var dialogue_text: RichTextLabel = $DialogueBox/MarginContainer/HBoxContainer/TextContainer/DialogueText
@onready var continue_indicator: Label = $DialogueBox/MarginContainer/HBoxContainer/TextContainer/ContinueIndicator
@onready var notification_box: PanelContainer = $NotificationBox
@onready var notification_text: RichTextLabel = $NotificationBox/MarginContainer/NotificationText
@onready var notification_sound: AudioStreamPlayer = $NotificationSound

var dialogue_queue: Array[Dictionary] = []

var is_dialogue_active: bool = false
var is_typing: bool = false

var typewriter_accumulator: float = 0.0
var was_tree_paused: bool = false

var is_notification: bool = false
var notification_timer: float = 0.0
var notification_duration: float = 2.0
var notification_active: bool = false

var notifications_enabled: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dialogue_box.hide()
	notification_box.hide()
	#call_deferred("show_dialogue", "MILA", "¡Hola! Bienvenido a Tinkers. Estoy lista para explorar.")
	#call_deferred("show_notification", "Mila ha encontrado una hierba. HHABXUDBSBS.NIAHOUISHUIHA.SNOIANHBSU.KJNICBNEUCB EJDBEUJBC EDBEJCBEJC.EOJDIECNEIC", 3.0)

func show_notification(
	message: String,
	duration: float = 2.0,
	play_sound: bool = true
) -> void:
	if not notifications_enabled:
		return

	notification_text.clear()

	notification_text.add_theme_font_size_override("normal_font_size", 12)
	notification_text.add_theme_font_size_override("bold_font_size", 12)

	notification_text.parse_bbcode(message)

	notification_timer = 0.0
	notification_duration = duration
	notification_active = true

	notification_box.show()

	if play_sound:
		notification_sound.play()

func show_dialogue(
	speaker: String,
	message: String,
	character_portrait: Texture2D = null
) -> void:

	dialogue_queue.append({
		"speaker": speaker,
		"message": message,
		"portrait": character_portrait
	})

	if not is_dialogue_active:
		start_dialogue()



	if not is_dialogue_active:
		start_dialogue()


func show_dialogue_sequence(lines: Array[Dictionary]) -> void:
	for line in lines:
		dialogue_queue.append(line)

	if not is_dialogue_active and not dialogue_queue.is_empty():
		start_dialogue()


func start_dialogue() -> void:
	if dialogue_queue.is_empty():
		return

	is_dialogue_active = true

	was_tree_paused = get_tree().paused
	get_tree().paused = true

	dialogue_box.show()
	dialogue_started.emit()

	display_next_line()


func display_next_line() -> void:
	if dialogue_queue.is_empty():
		close_dialogue()
		return

	var line: Dictionary = dialogue_queue.pop_front()
	

	continue_indicator.visible = false

	speaker_name.text = line.get("speaker", "")

	dialogue_text.text = line.get("message", "")
	dialogue_text.visible_characters = 0

	var character_portrait: Texture2D = line.get("portrait") as Texture2D
	#portrait.texture = character_portrait
	#portrait.visible = character_portrait != null
	
	portrait.hide()

	typewriter_accumulator = 0.0
	is_typing = dialogue_text.get_total_character_count() > 0

	continue_indicator.visible = not is_typing
	
	blink_time = 0.0
	continue_indicator.modulate.a = 0.0


func _process(delta: float) -> void:
	
		# Sistema independiente de notificaciones.
	if notification_active:
		notification_timer += delta

		if notification_timer >= notification_duration:
			notification_active = false
			notification_box.hide()
	
	
	if not is_dialogue_active:
		return

	# Escritura progresiva del texto.
	if is_typing:
		typewriter_accumulator += delta * CHARACTERS_PER_SECOND

		var characters_to_show := int(typewriter_accumulator)

		if characters_to_show > 0:
			typewriter_accumulator -= characters_to_show

			dialogue_text.visible_characters = min(
				dialogue_text.visible_characters + characters_to_show,
				dialogue_text.get_total_character_count()
			)

		if dialogue_text.visible_characters >= dialogue_text.get_total_character_count():
			finish_typing()

	# Parpadeo del indicador cuando ya se puede continuar.
	if not is_typing and continue_indicator.visible:
		blink_time += delta * BLINK_SPEED

		var alpha := (sin(blink_time * TAU) + 1.0) / 2.0
		continue_indicator.modulate.a = lerpf(0.25, 1.0, alpha)

	if is_dialogue_active and is_notification and not is_typing:
		notification_timer += delta
		
		if notification_timer >= notification_duration:
			display_next_line()

func finish_typing() -> void:
	is_typing = false
	dialogue_text.visible_characters = -1

	blink_time = 0.0
	continue_indicator.modulate.a = 1.0
	continue_indicator.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not is_dialogue_active:
		return

	if event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()

		if is_typing:
			finish_typing()
		else:
			display_next_line()
	



func close_dialogue() -> void:
	dialogue_box.hide()

	is_dialogue_active = false
	is_typing = false

	dialogue_queue.clear()

	get_tree().paused = was_tree_paused

	dialogue_finished.emit()


func clear_notifications() -> void:
	notifications_enabled = false
	notification_active = false
	notification_timer = 0.0

	notification_text.clear()
	notification_box.hide()

	if notification_sound.playing:
		notification_sound.stop()


func enable_notifications() -> void:
	notifications_enabled = true

	notification_active = false
	notification_timer = 0.0

	notification_text.clear()
	notification_box.hide()

func hide_notification() -> void:
	notification_active = false
	notification_timer = 0.0
	notification_box.hide()
