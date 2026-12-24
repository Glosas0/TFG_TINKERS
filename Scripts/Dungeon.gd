extends Node2D

@onready var dungeon_music: AudioStreamPlayer = $DungeonMusic

const MUSIC_FADE_DURATION: float = 1.5
const MUSIC_VOLUME: float = -25.0

var music_tween: Tween


func _ready() -> void:
	start_dungeon_music()
	Global.energy_system_enabled = true


func start_dungeon_music() -> void:
	var music_path: String = ""

	match Global.current_floor:
		1, 2, 3:
			music_path = "res://Assets/Ninja Adventure - Asset Pack/Audio/Musics/1 - Adventure Begin.ogg"
		4, 5, 6:
			music_path = "res://Assets/Ninja Adventure - Asset Pack/Audio/Musics/28 - Tension.ogg"
		7, 8, 9:
			music_path = "res://Assets/Ninja Adventure - Asset Pack/Audio/Musics/19 - Ascension.ogg"
		10:
			music_path = "res://Assets/Ninja Adventure - Asset Pack/Audio/Musics/24 - Final Area.ogg"

	if music_path.is_empty():
		return

	var music := load(music_path) as AudioStream

	if music == null:
		push_error("No se pudo cargar la música: " + music_path)
		return

	dungeon_music.stream = music
	dungeon_music.volume_db = -80.0
	dungeon_music.play()

	if music_tween != null and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()
	music_tween.tween_property(
		dungeon_music,
		"volume_db",
		MUSIC_VOLUME,
		MUSIC_FADE_DURATION
	)


func fade_out_dungeon_music() -> void:
	if not dungeon_music.playing:
		return

	if music_tween != null and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()
	music_tween.tween_property(
		dungeon_music,
		"volume_db",
		-80.0,
		MUSIC_FADE_DURATION
	)

	await music_tween.finished
	dungeon_music.stop()
