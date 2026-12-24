
extends Node2D

const TILE_SIZE = 48

@onready var dungeon_generator = $"../../DungeonGenerator"
@onready var player = $"../../Player"
@onready var fog_of_war = $"../../FogOfWar"


var explored_cells: Dictionary = {}
var player_cell: Vector2i = Vector2i.ZERO

# 0 = pequeño, 1 = ampliado, 2 = oculto.
var map_mode: int = 0


func _ready() -> void:
	await get_tree().process_frame
	queue_redraw()


func _process(_delta: float) -> void:
	if player == null or dungeon_generator == null:
		return

	player_cell = Vector2i(
		floori(player.global_position.x / TILE_SIZE),
		floori(player.global_position.y / TILE_SIZE)
	)

	update_exploration()
	queue_redraw()


func update_exploration() -> void:
	var inside_room := false

	# Comprobar si Mila está dentro de una habitación.
	for room in dungeon_generator.rooms:
		var room_rect = Rect2i(room.position, room.size)

		if room_rect.has_point(player_cell):
			inside_room = true

			# Revelar toda la habitación.
			for y in range(room.position.y, room.position.y + room.size.y):
				for x in range(room.position.x, room.position.x + room.size.x):
					explored_cells[Vector2i(x, y)] = true

			break

	# Si está en un pasillo, descubrir un área de 3x3.
	if not inside_room:
		for y in range(-1, 2):
			for x in range(-1, 2):
				var cell = player_cell + Vector2i(x, y)

				# Solo descubrir casillas que tengan suelo real.
				if dungeon_generator.has_floor(cell):
					explored_cells[cell] = true


# Convertir una posición del mundo a una casilla del mapa.
func get_map_position(world_position: Vector2, cell_size: float, map_offset: Vector2, min_cell: Vector2i) -> Vector2:
	var cell := Vector2i(
		floori(world_position.x / TILE_SIZE),
		floori(world_position.y / TILE_SIZE)
	)

	if map_mode == 1:
		return map_offset + Vector2(
			cell.x - min_cell.x,
			cell.y - min_cell.y
		) * cell_size

	return map_offset + Vector2(cell.x, cell.y) * cell_size


func _draw() -> void:
	if map_mode == 2:
		return

	var screen_size = get_viewport_rect().size

	var cell_size: float = 5.0
	var map_offset := Vector2(20, 20)

	var min_cell := Vector2i(999999, 999999)
	var max_cell := Vector2i(-999999, -999999)

	# --- MAPA AMPLIADO ---
	if map_mode == 1:
		draw_rect(
			Rect2(Vector2.ZERO, screen_size),
			Color(0.01, 0.01, 0.02, 1.0)
		)

		if explored_cells.is_empty():
			return

		for cell in explored_cells:
			min_cell.x = mini(min_cell.x, cell.x)
			min_cell.y = mini(min_cell.y, cell.y)
			max_cell.x = maxi(max_cell.x, cell.x)
			max_cell.y = maxi(max_cell.y, cell.y)

		var map_width = max_cell.x - min_cell.x + 1
		var map_height = max_cell.y - min_cell.y + 1

		var margin := 60.0

		var scale_x = (screen_size.x - margin * 2.0) / map_width
		var scale_y = (screen_size.y - margin * 2.0) / map_height

		cell_size = min(scale_x, scale_y)
		cell_size = max(cell_size, 2.0)

		var total_size = Vector2(
			map_width * cell_size,
			map_height * cell_size
		)

		map_offset = (screen_size - total_size) / 2.0

	# --- DIBUJAR CASILLAS EXPLORADAS ---
	for cell in explored_cells:
		var pos: Vector2

		if map_mode == 1:
			pos = map_offset + Vector2(
				cell.x - min_cell.x,
				cell.y - min_cell.y
			) * cell_size
		else:
			pos = map_offset + Vector2(cell.x, cell.y) * cell_size

		draw_rect(
			Rect2(pos, Vector2(cell_size, cell_size)),
			Color(0.65, 0.65, 0.68)
		)

	# --- DIBUJAR HIERBAS Y OBJETOS ---
	for item in get_tree().get_nodes_in_group("MinimapObject"):
		if not is_instance_valid(item):
			continue

		var item_cell := Vector2i(
			floori(item.global_position.x / TILE_SIZE),
			floori(item.global_position.y / TILE_SIZE)
		)

		if not explored_cells.has(item_cell):
			continue

		var item_pos = get_map_position(
			item.global_position,
			cell_size,
			map_offset,
			min_cell
		)

		var center = item_pos + Vector2(cell_size / 2.0, cell_size / 2.0)
		var radius = cell_size * 0.4

		var diamond := PackedVector2Array([
			center + Vector2(0, -radius),
			center + Vector2(radius, 0),
			center + Vector2(0, radius),
			center + Vector2(-radius, 0)
		])

		draw_colored_polygon(diamond, Color(0.2, 0.65, 1.0))

	# --- DIBUJAR ENEMIGOS ---
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(enemy):
			continue

		var enemy_cell := Vector2i(
			floori(enemy.global_position.x / TILE_SIZE),
			floori(enemy.global_position.y / TILE_SIZE)
		)

		if fog_of_war == null or not fog_of_war.visible_now.has(enemy_cell):
			continue

		var enemy_pos = get_map_position(
			enemy.global_position,
			cell_size,
			map_offset,
			min_cell
		)

		var enemy_center = enemy_pos + Vector2(cell_size / 2.0, cell_size / 2.0)

		draw_circle(
			enemy_center,
			cell_size * 0.35,
			Color(1.0, 0.15, 0.15)
		)
	
	# --- DIBUJAR ESCALERAS DESCUBIERTAS ---
	for stairs in get_tree().get_nodes_in_group("MinimapStairs"):
		if not is_instance_valid(stairs):
			continue

		var stairs_cell := Vector2i(
			floori(stairs.global_position.x / TILE_SIZE),
			floori(stairs.global_position.y / TILE_SIZE)
		)

		# Solo mostrar si Mila ha descubierto esa casilla.
		if not explored_cells.has(stairs_cell):
			continue

		var stairs_pos = get_map_position(
			stairs.global_position,
			cell_size,
			map_offset,
			min_cell
		)

		# Cuadrado verde sin relleno.
		var margin = cell_size * 0.15
		var square_size = cell_size - margin * 2.0

		draw_rect(
			Rect2(
				stairs_pos + Vector2(margin, margin),
				Vector2(square_size, square_size)
			),
			Color(0.1, 1.0, 0.2),
			false,
			maxf(1.0, cell_size * 0.12)
		)
	
	# --- DIBUJAR A MILA CON PARPADEO ---
	var player_pos: Vector2

	if map_mode == 1:
		player_pos = map_offset + Vector2(
			player_cell.x - min_cell.x,
			player_cell.y - min_cell.y
		) * cell_size
	else:
		player_pos = map_offset + Vector2(
			player_cell.x,
			player_cell.y
		) * cell_size

	var blink = 0.35 + 0.65 * (
		0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
	)

	var player_center = player_pos + Vector2(cell_size / 2.0, cell_size / 2.0)

	draw_circle(
		player_center,
		cell_size * 0.38,
		Color(1.0, 0.85, 0.2, blink)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ALT:
			map_mode = (map_mode + 1) % 3
			queue_redraw()
