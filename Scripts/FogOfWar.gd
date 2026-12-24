extends Node2D

# Referencias a las capas de la mazmorra.
@onready var ground: TileMapLayer = $"../Ground"
@onready var player: CharacterBody2D = $"../Player"
@onready var dungeon_generator = $"../DungeonGenerator"

# Tamaño de cada casilla en píxeles del mundo.
const TILE_SIZE: int = 48

# Color de la niebla.
const FOG_COLOR: Color = Color(0, 0, 0, 0.75)

# Casillas actualmente visibles.
var visible_now: Dictionary = {}

# Casillas descubiertas alguna vez.
var discovered_ever: Dictionary = {}

# Última casilla ocupada por Mila.
var last_player_cell: Vector2i = Vector2i(-999, -999)
var fog_time: float = 0.0


func _draw() -> void:
	var all_cells: Dictionary = {}

	for cell in ground.get_used_cells():
		all_cells[cell] = true

	for cell in $"../Walls".get_used_cells():
		all_cells[cell] = true

	for cell in $"../Decoration".get_used_cells():
		all_cells[cell] = true
		
	
	# Ampliar la niebla más allá de los límites de la mazmorra.
	var margin := 15

	var used_rect := ground.get_used_rect()

	for x in range(used_rect.position.x - margin, used_rect.end.x + margin):
		for y in range(used_rect.position.y - margin, used_rect.end.y + margin):
			all_cells[Vector2i(x, y)] = true

	# Dibujar la niebla.
	for cell in all_cells:
		if not visible_now.has(cell):
			var ground_position = ground.map_to_local(cell)
			var fog_position = to_local(ground.to_global(ground_position))

			draw_rect(
				Rect2(
					fog_position - Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0),
					Vector2(TILE_SIZE, TILE_SIZE)
				),
				FOG_COLOR
			)

	# Redondear las esquinas exteriores de la zona iluminada.
	var radius: float = 70.0
	

	for cell in visible_now:
		var top_left = ground.map_to_local(cell)
		top_left = to_local(ground.to_global(top_left))
		top_left -= Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0)

		var up = visible_now.has(cell + Vector2i.UP)
		var down = visible_now.has(cell + Vector2i.DOWN)
		var left = visible_now.has(cell + Vector2i.LEFT)
		var right = visible_now.has(cell + Vector2i.RIGHT)

		# Esquina superior izquierda.
		if right and down and not up and not left:
			draw_rounded_corner(top_left, radius, Vector2(radius, radius), -90.0, -180.0)

		# Esquina superior derecha.
		if left and down and not up and not right:
			draw_rounded_corner(top_left + Vector2(TILE_SIZE, 0), radius, Vector2(-radius, radius), -90.0, 0.0)

		# Esquina inferior izquierda.
		if right and up and not down and not left:
			draw_rounded_corner(top_left + Vector2(0, TILE_SIZE), radius, Vector2(radius, -radius), 180.0, 90.0)

		# Esquina inferior derecha.
		if left and up and not down and not right:
			draw_rounded_corner(top_left + Vector2(TILE_SIZE, TILE_SIZE), radius, Vector2(-radius, -radius), 0.0, 90.0)
	


func draw_rounded_corner(corner: Vector2, radius: float, center_offset: Vector2, start_angle: float, end_angle: float) -> void:
	var center = corner + center_offset

	var points := PackedVector2Array()
	points.append(corner)

	for i in range(49):
		var angle = deg_to_rad(lerp(start_angle, end_angle, float(i) / 48.0))
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)

	draw_colored_polygon(points, FOG_COLOR)


func _ready() -> void:
	update_visibility()


func _process(delta: float) -> void:
	fog_time += delta

	var player_cell = ground.local_to_map(
		ground.to_local(player.global_position)
	)

	if player_cell != last_player_cell:
		update_visibility()

	queue_redraw()


func update_visibility() -> void:
	var player_cell = ground.local_to_map(
		ground.to_local(player.global_position)
	)

	last_player_cell = player_cell
	visible_now.clear()

	# Comprobar si Mila está dentro de una habitación.
	var inside_room := false

	for room in dungeon_generator.rooms:
		if room.has_point(player_cell):
			inside_room = true
			break

	if inside_room:
		# Dentro de la habitación solo se ilumina la sala y su perímetro.
		reveal_current_room(player_cell)
	else:
		# Fuera de las habitaciones vuelve la visión de 3x3.
		for x in range(-1, 2):
			for y in range(-1, 2):
				var cell = player_cell + Vector2i(x, y)
				visible_now[cell] = true
				discovered_ever[cell] = true

	queue_redraw()


func reveal_current_room(player_cell: Vector2i) -> void:
	for room in dungeon_generator.rooms:
		if room.has_point(player_cell):

			# Revelar todas las casillas de la habitación.
			for x in range(room.position.x, room.position.x + room.size.x):
				for y in range(room.position.y, room.position.y + room.size.y):
					var cell = Vector2i(x, y)
					visible_now[cell] = true
					discovered_ever[cell] = true
			
			# Revelar una casilla adicional alrededor de la habitación.
			for x in range(room.position.x - 1, room.position.x + room.size.x + 1):
				for y in range(room.position.y - 1, room.position.y + room.size.y + 1):
					var cell = Vector2i(x, y)
					visible_now[cell] = true
					discovered_ever[cell] = true

			# Direcciones cardinales.
			var directions = [
				Vector2i.UP,
				Vector2i.RIGHT,
				Vector2i.DOWN,
				Vector2i.LEFT
			]

			# Revelar la primera casilla de cada pasillo conectado.
			for corridor_cell in dungeon_generator.corridor_cells:
				for direction in directions:
					var neighbor = corridor_cell + direction

					if room.has_point(neighbor):
						visible_now[corridor_cell] = true
						discovered_ever[corridor_cell] = true
						break

			return
