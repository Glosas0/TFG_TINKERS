extends Node2D

@export var reveal_duration: float = 8
@export var reveal_max_radius: float = 1.3

@onready var hub_music: AudioStreamPlayer = $HubMusic

const HUB_MUSIC_VOLUME: float = -18.0
const MUSIC_FADE_DURATION: float = 2.0

var music_tween: Tween

func _ready() -> void:
	DialogueManager.enable_notifications()
	start_hub_music()
	start_circular_reveal()
	Global.energy_system_enabled = false


func start_circular_reveal() -> void:
	# Crear una capa por encima de toda la escena.
	var canvas := CanvasLayer.new()
	canvas.layer = 100
	add_child(canvas)

	# Crear el rectángulo blanco que cubre la pantalla.
	var overlay := ColorRect.new()
	overlay.color = Color.WHITE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(overlay)

	# Shader para crear la apertura circular.
	var shader := Shader.new()
	shader.code = """
	shader_type canvas_item;

	uniform vec2 center_uv = vec2(0.5, 0.5);
	uniform float radius = 0.0;
	uniform float aspect_ratio = 1.7778;
	uniform float softness = 0.008;

	void fragment() {
		vec2 difference = SCREEN_UV - center_uv;
		difference.x *= aspect_ratio;

		float distance_from_center = length(difference);

		float alpha = smoothstep(
			radius - softness,
			radius + softness,
			distance_from_center
		);

		COLOR = vec4(1.0, 1.0, 1.0, alpha);
	}
	"""

	var material := ShaderMaterial.new()
	material.shader = shader
	overlay.material = material

	# Esperar a que la cámara y Mila estén colocadas.
	await get_tree().process_frame

	var player := get_node_or_null("Player")

	if player == null:
		push_warning("No se ha encontrado el nodo Player en Hub.")
		canvas.queue_free()
		return

	# Calcular la posición de Mila en pantalla.
	var viewport_size := get_viewport_rect().size
	var player_screen_position: Vector2 = player.get_global_transform_with_canvas().origin

	var center_uv := Vector2(
		player_screen_position.x / viewport_size.x,
		player_screen_position.y / viewport_size.y
	)

	material.set_shader_parameter("center_uv", center_uv)
	material.set_shader_parameter(
		"aspect_ratio",
		viewport_size.x / viewport_size.y
	)

	# Abrir el círculo progresivamente.
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_method(
		func(value: float):
			material.set_shader_parameter("radius", value),
		0.0,
		reveal_max_radius,
		reveal_duration
	)

	await tween.finished

	canvas.queue_free()
	await SceneTransition.fade_from_white(0.8)


func start_hub_music() -> void:
	hub_music.stream = load(
		"res://Assets/Ninja Adventure - Asset Pack/Audio/Musics/4 - Village.ogg"
	) as AudioStream

	if hub_music.stream == null:
		push_error("No se pudo cargar la música del Hub.")
		return

	hub_music.volume_db = -80.0
	hub_music.play()

	music_tween = create_tween()
	music_tween.tween_property(
		hub_music,
		"volume_db",
		HUB_MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	)


func fade_out_hub_music() -> void:
	if not hub_music.playing:
		return

	if music_tween != null and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()
	music_tween.tween_property(
		hub_music,
		"volume_db",
		-80.0,
		MUSIC_FADE_DURATION
	)

	await music_tween.finished
	hub_music.stop()
