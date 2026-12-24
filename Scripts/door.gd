extends Area2D

@onready var ground: TileMapLayer = $"../Ground"

var activated := false


func _ready() -> void:
	add_to_group("MinimapStairs")
	$Sprite2D.z_as_relative = false
	$Sprite2D.z_index = 1


func _process(_delta: float) -> void:
	var sprite := $Sprite2D
	sprite.z_index = 0



func check_player_on_stairs(player: Node2D) -> bool:
	if activated:
		return false

	if player == null or not is_instance_valid(player):
		return false

	# Obtener la casilla exacta de Mila.
	var player_cell = ground.local_to_map(
		ground.to_local(player.global_position)
	)

	# Obtener la casilla exacta de la escalera.
	var stair_cell = ground.local_to_map(
		ground.to_local(global_position)
	)

	if player_cell != stair_cell:
		return false

	activated = true
	set_deferred("monitoring", false)

	# Fundir la música de la mazmorra antes de salir.
	var dungeon := get_tree().current_scene

	if dungeon != null and dungeon.has_method("fade_out_dungeon_music"):
		await dungeon.fade_out_dungeon_music()

	# Cubrir la mazmorra actual.
	await SceneTransition.fade_to_white(0.6)

	print("🪜 ¡Mila ha alcanzado la escalera!")

	# Actualizar el piso y la semilla.
	Global.current_floor += 1
	Global.dungeon_seed += randi_range(1, 40000)

	# Cubrir la mazmorra actual.
	await SceneTransition.fade_to_white(0.6)

	# Mostrar la presentación del nuevo piso.
	get_tree().change_scene_to_file(
		"res://Scenes/dungeon_transition.tscn"
	)

	return true
