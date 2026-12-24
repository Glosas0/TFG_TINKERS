extends Node2D

@onready var ground: TileMapLayer = $"../Ground"
@onready var player: CharacterBody2D = $"../Player"
@export var player_clear_radius: float = 100.0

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


const MIN_CLOUD_COUNT: int = 13
const MAX_CLOUD_COUNT: int = 24

var clouds: Array[Sprite2D] = []
var velocities: Array[Vector2] = []
var cloud_phases: Array[float] = []
var elapsed_time: float = 0.0

func _ready() -> void:
	create_clouds()

func create_clouds() -> void:
	var cells = ground.get_used_cells()

	if cells.is_empty():
		return

	var rng = RandomNumberGenerator.new()
	rng.randomize()

	var cloud_count = rng.randi_range(MIN_CLOUD_COUNT, MAX_CLOUD_COUNT)

	for i in range(cloud_count):
		var min_x = cells[0].x
		var max_x = cells[0].x
		var min_y = cells[0].y
		var max_y = cells[0].y

		for c in cells:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
			min_y = mini(min_y, c.y)
			max_y = maxi(max_y, c.y)

		var cell = Vector2i(
			rng.randi_range(min_x, max_x),
			rng.randi_range(min_y, max_y)
		)

	
		var cloud = Sprite2D.new()
		cloud.texture = CLOUD_TEXTURES[rng.randi_range(0, CLOUD_TEXTURES.size() - 1)]
		cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cloud.centered = true
		
		var cloud_size = rng.randf_range(1, 1.5)
		cloud.scale = Vector2(cloud_size, cloud_size)

		cloud.modulate = Color(0.77, 0.79, 0.81, rng.randf_range(0.18, 0.32))

		add_child(cloud)

		var world_position = ground.to_global(ground.map_to_local(cell))
		cloud.position = to_local(world_position)

		clouds.append(cloud)

		var angle = rng.randf_range(0.0, TAU)

		# Cuanto más pequeña sea la imagen, más rápido se mueve.
		var texture_index = CLOUD_TEXTURES.find(cloud.texture)
		var speed: float

		if texture_index == 1:
			speed = rng.randf_range(12.0, 18.0)
		else:
			speed = lerp(4.0, 8.0, float(texture_index) / 8.0)

		speed *= rng.randf_range(0.85, 1.15)

		velocities.append(Vector2.RIGHT.rotated(angle) * speed)
		cloud_phases.append(rng.randf_range(0.0, TAU))


func _process(delta: float) -> void:
	elapsed_time += delta

	for i in range(clouds.size()):
		var phase = elapsed_time * 0.4 + cloud_phases[i]

		var drift = Vector2(
			sin(phase) * 2.5,
			cos(phase * 0.7) * 1.5
		)

		clouds[i].position += (velocities[i] + drift) * delta

		var distance_to_player = clouds[i].global_position.distance_to(player.global_position)

		var target_alpha = 1.0

		if distance_to_player < player_clear_radius:
			target_alpha = 0.0
		elif distance_to_player < player_clear_radius + 80.0:
			target_alpha = (distance_to_player - player_clear_radius) / 80.0

		var color = clouds[i].modulate
		color.a = lerp(color.a, target_alpha * 0.32, delta * 6.0)
		clouds[i].modulate = color
