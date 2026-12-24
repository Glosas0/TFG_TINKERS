
extends Node2D

const CLOUD_TEXTURES: Array[Texture2D] = [
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_2.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_3.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_4.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_5.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_6.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_7.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_8.png"),
	preload("res://Assets/Ninja Adventure - Asset Pack/FX/Environment/Fog_9.png")
]

const MIN_CLOUD_COUNT: int = 4
const MAX_CLOUD_COUNT: int = 6

var clouds: Array[Sprite2D] = []
var velocities: Array[Vector2] = []
var cloud_phases: Array[float] = []
var elapsed_time: float = 0.0

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	create_clouds()


func create_clouds() -> void:
	var screen_size := get_viewport_rect().size
	var cloud_count := rng.randi_range(MIN_CLOUD_COUNT, MAX_CLOUD_COUNT)

	for i in range(cloud_count):
		var cloud := Sprite2D.new()

		var texture_index := rng.randi_range(0, CLOUD_TEXTURES.size() - 1)
		cloud.texture = CLOUD_TEXTURES[texture_index]
		cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cloud.centered = true

		var cloud_size := rng.randf_range(1.0, 1.5)
		cloud.scale = Vector2.ONE * cloud_size

		cloud.modulate = Color(
			0.77,
			0.79,
			0.81,
			rng.randf_range(0.18, 0.32)
		)

		add_child(cloud)

		cloud.position = Vector2(
			rng.randf_range(0.0, screen_size.x),
			rng.randf_range(0.0, screen_size.y)
		)

		clouds.append(cloud)

		var angle := rng.randf_range(0.0, TAU)

		var speed := rng.randf_range(4.0, 8.0)

		if texture_index == 1:
			speed = rng.randf_range(12.0, 18.0)

		velocities.append(
			Vector2.RIGHT.rotated(angle) * speed
		)

		cloud_phases.append(rng.randf_range(0.0, TAU))


func _process(delta: float) -> void:
	elapsed_time += delta

	var screen_size := get_viewport_rect().size

	for i in range(clouds.size()):
		var cloud := clouds[i]

		var phase := elapsed_time * 0.4 + cloud_phases[i]

		var drift := Vector2(
			sin(phase) * 2.5,
			cos(phase * 0.7) * 1.5
		)

		cloud.position += (velocities[i] + drift) * delta

		# Reaparecer por el lado contrario al salir de pantalla.
		var margin := 150.0

		if cloud.position.x < -margin:
			cloud.position.x = screen_size.x + margin
		elif cloud.position.x > screen_size.x + margin:
			cloud.position.x = -margin

		if cloud.position.y < -margin:
			cloud.position.y = screen_size.y + margin
		elif cloud.position.y > screen_size.y + margin:
			cloud.position.y = -margin
