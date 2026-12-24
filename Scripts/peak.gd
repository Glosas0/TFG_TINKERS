
extends Node2D

@onready var peak_music: AudioStreamPlayer = $PeakMusic
@onready var boss_music: AudioStreamPlayer = $BossMusic

const MUSIC_FADE_DURATION: float = 1.5
const SCENE_FADE_DURATION: float = 1.5

const PEAK_MUSIC_VOLUME: float = -20.0
const BOSS_MUSIC_VOLUME: float = -16.0

var music_fade_tween: Tween


func _ready() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	Global.energy_system_enabled = true

	if player != null:
		player.facing_direction = Vector2.UP
		player.update_animation(Vector2.UP)

	# Preparar las dos músicas desde el silencio.
	peak_music.volume_db = -80.0
	boss_music.volume_db = -80.0

	boss_music.stop()
	peak_music.play()

	# Entrada progresiva de la música ambiental.
	music_fade_tween = create_tween()
	music_fade_tween.tween_property(
		peak_music,
		"volume_db",
		PEAK_MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	)

	await SceneTransition.fade_from_white(0.8)


func start_boss_music() -> void:
	if boss_music.playing:
		return

	if music_fade_tween != null and music_fade_tween.is_running():
		music_fade_tween.kill()

	boss_music.volume_db = -80.0
	boss_music.play()

	music_fade_tween = create_tween()
	music_fade_tween.set_parallel(true)

	music_fade_tween.tween_property(
		peak_music,
		"volume_db",
		-80.0,
		MUSIC_FADE_DURATION
	)

	music_fade_tween.tween_property(
		boss_music,
		"volume_db",
		BOSS_MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	)

	music_fade_tween.set_parallel(false)
	music_fade_tween.tween_callback(peak_music.stop)


func return_to_peak_music() -> void:
	if music_fade_tween != null and music_fade_tween.is_running():
		music_fade_tween.kill()

	# Recuperar la música ambiental desde el silencio.
	peak_music.volume_db = -80.0

	if not peak_music.playing:
		peak_music.play()

	music_fade_tween = create_tween()
	music_fade_tween.set_parallel(true)

	music_fade_tween.tween_property(
		boss_music,
		"volume_db",
		-80.0,
		MUSIC_FADE_DURATION
	)

	music_fade_tween.tween_property(
		peak_music,
		"volume_db",
		PEAK_MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	)

	music_fade_tween.set_parallel(false)
	music_fade_tween.tween_callback(boss_music.stop)

func fade_out_music() -> void:
	if music_fade_tween != null and music_fade_tween.is_running():
		music_fade_tween.kill()

	music_fade_tween = create_tween()
	music_fade_tween.set_parallel(true)

	music_fade_tween.tween_property(
		peak_music,
		"volume_db",
		-80.0,
		SCENE_FADE_DURATION
	)

	music_fade_tween.tween_property(
		boss_music,
		"volume_db",
		-80.0,
		SCENE_FADE_DURATION
	)

	await music_fade_tween.finished

	peak_music.stop()
	boss_music.stop()
