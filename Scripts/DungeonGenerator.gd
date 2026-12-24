extends Node

# Dimensiones de la mazmorra en casillas.
@export_group("Dimensiones del mapa")
@export_range(20, 100, 1) var map_width: int = 60
@export_range(20, 100, 1) var map_height: int = 40

# Cantidad de habitaciones.
@export_group("Habitaciones")
@export_range(4, 20, 1) var min_rooms: int = 5
@export_range(4, 20, 1) var max_rooms: int = 8

# Tamaño de las habitaciones.
@export_group("Tamaño de habitaciones")
@export_range(4, 15, 1) var min_room_width: int = 5
@export_range(4, 15, 1) var max_room_width: int = 10
@export_range(4, 15, 1) var min_room_height: int = 5
@export_range(4, 15, 1) var max_room_height: int = 8

# Separación entre habitaciones.
@export_group("Distribución")
@export_range(1, 5, 1) var room_spacing: int = 2
@export_range(20, 200, 1) var placement_attempts: int = 100

# Referencias a las capas de la mazmorra.
@onready var ground: TileMapLayer = $"../Ground"
@onready var walls: TileMapLayer = $"../Walls"
@onready var decoration: TileMapLayer = $"../Decoration"
# Referencia al jugador.
@onready var player: CharacterBody2D = $"../Player"

@onready var fog_of_war = $"../FogOfWar"

# Escenas de las hierbas.
@export_group("Objetos")
@export var simple_herb_scene: PackedScene
@export var good_herb_scene: PackedScene
@export var exceptional_herb_scene: PackedScene
@export_range(0, 20, 1) var herb_count: int = 5

# Escenas Enemigo
@export var bamboo_green_scene: PackedScene
@export_range(0, 20, 1) var bamboo_green_count: int = 3

# Escenas de escalera.
@export var door_scene: PackedScene

# Generador aleatorio.
var rng := RandomNumberGenerator.new()

# Habitaciones generadas.
var rooms: Array[Rect2i] = []
var corridor_cells: Array[Vector2i] = []
var occupied_cells: Dictionary = {}

var corridor_lookup: Dictionary = {}

# Casillas que realmente forman parte de habitaciones o pasillos.
var walkable_cells: Dictionary = {}

var directions: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT
]

func _ready() -> void:
	DialogueManager.enable_notifications()
	rng.randomize()

	generate_rooms()
	generate_corridors()

	draw_base_floor()
	draw_rooms()
	draw_corridors()
	
	draw_walls()
	
	place_player_in_room()
	place_herbs()
	place_bamboo_greens()
	place_door()


func draw_base_floor() -> void:
	for x in range(1, map_width - 1):
		for y in range(1, map_height - 1):
			var cell := Vector2i(x, y)

			# Suelo provisional bajo toda la mazmorra.
			ground.set_cell(cell, 0, Vector2i(60, 16))


func _process(_delta: float) -> void:
	update_herbs_visibility()
	update_bamboo_green_visibility()

func place_player_in_room() -> void:
	if rooms.is_empty():
		push_warning("No se han generado habitaciones para colocar al jugador.")
		return

	var room = rooms[0]
	var spawn_cell = room.position + Vector2i(room.size.x / 2, room.size.y / 2)
	
	occupied_cells[spawn_cell] = true

	player.global_position = ground.to_global(ground.map_to_local(spawn_cell)) + Vector2(-2, -13)


func place_herbs() -> void:
	
	print("Hierba simple: ", simple_herb_scene)
	print("Hierba buena: ", good_herb_scene)
	print("Hierba excepcional: ", exceptional_herb_scene)
	print("Cantidad de hierbas: ", herb_count)
	
	var scenes: Array[PackedScene] = [
		simple_herb_scene,
		good_herb_scene,
		exceptional_herb_scene
	]

	for i in range(herb_count):
		var scene_index = rng.randi_range(0, scenes.size() - 1)
		var herb_scene = scenes[scene_index]

		if herb_scene == null:
			continue

		var placed := false

		for attempt in range(100):
			# Elegir una habitación aleatoria.
			var room = rooms[rng.randi_range(0, rooms.size() - 1)]

			# Elegir una casilla aleatoria de esa habitación.
			var cell := Vector2i(
				rng.randi_range(room.position.x, room.position.x + room.size.x - 1),
				rng.randi_range(room.position.y, room.position.y + room.size.y - 1)
			)

			# No ocupar posiciones reservadas.
			if occupied_cells.has(cell):
				continue

			var herb = herb_scene.instantiate()
			print("Hierba creada: ", herb_scene.resource_path)
			get_parent().add_child.call_deferred(herb)
			

			herb.global_position = ground.to_global(ground.map_to_local(cell))
			print("Posición de hierba: ", herb.global_position)
			print("Hierba local: ", herb.position)
			print("Hierba global: ", herb.global_position)
			print("Sprite visible: ", herb.get_node("Sprite2D").visible)
			print("Sprite textura: ", herb.get_node("Sprite2D").texture)

			occupied_cells[cell] = true
			placed = true
			break

		if not placed:
			print("No se pudo colocar una hierba.")


func place_bamboo_greens() -> void:
	print("ENTRANDO EN PLACE_BAMBOO_GREENS")
	print("Escena asignada: ", bamboo_green_scene)
	print("Cantidad solicitada: ", bamboo_green_count)
	print("Habitaciones disponibles: ", rooms.size())
	if bamboo_green_scene == null or rooms.is_empty():
		return

	var placed_count := 0

	for i in range(bamboo_green_count):
		for attempt in range(100):
			var room = rooms[rng.randi_range(0, rooms.size() - 1)]

			var cell := Vector2i(
				rng.randi_range(room.position.x, room.position.x + room.size.x - 1),
				rng.randi_range(room.position.y, room.position.y + room.size.y - 1)
			)

			if occupied_cells.has(cell):
				continue

			var enemy = bamboo_green_scene.instantiate()
			print("Enemigo creado: ", enemy)
			print("Escena: ", bamboo_green_scene.resource_path)
			get_parent().add_child.call_deferred(enemy)

			enemy.global_position = ground.to_global(ground.map_to_local(cell))
			print("Posición enemigo: ", enemy.global_position)

			occupied_cells[cell] = true
			placed_count += 1
			break

	print("BambooGreen colocados: ", placed_count)

func place_door() -> void:
	if door_scene == null or rooms.is_empty():
		push_warning("No se ha asignado la escena de la escalera.")
		return

	for attempt in range(100):
		var room = rooms[rng.randi_range(0, rooms.size() - 1)]

		var cell := Vector2i(
			rng.randi_range(room.position.x, room.position.x + room.size.x - 1),
			rng.randi_range(room.position.y, room.position.y + room.size.y - 1)
		)

		if occupied_cells.has(cell):
			continue

		var door = door_scene.instantiate()
		get_parent().add_child.call_deferred(door)
		door.global_position = ground.to_global(ground.map_to_local(cell))

		occupied_cells[cell] = true

		print("Escalera colocada en: ", cell)
		return

	push_warning("No se ha encontrado espacio para colocar la escalera.")

func generate_rooms() -> void:
	rooms.clear()

	var target_rooms = rng.randi_range(min_rooms, max_rooms)

	for attempt in range(placement_attempts):
		if rooms.size() >= target_rooms:
			break

		var room_width = rng.randi_range(min_room_width, max_room_width)
		var room_height = rng.randi_range(min_room_height, max_room_height)

		var room_x = rng.randi_range(3, map_width - room_width - 3)
		var room_y = rng.randi_range(3, map_height - room_height - 3)

		var new_room = Rect2i(room_x, room_y, room_width, room_height)

		var overlaps = false

		for existing_room in rooms:
			var expanded_room = Rect2i(
				existing_room.position - Vector2i(room_spacing, room_spacing),
				existing_room.size + Vector2i(room_spacing * 2, room_spacing * 2)
			)

			if expanded_room.intersects(new_room):
				overlaps = true
				break

		if not overlaps:
			rooms.append(new_room)

	print("Habitaciones generadas: ", rooms.size())



func generate_corridors() -> void:
	corridor_cells.clear()
	corridor_lookup.clear()

	if rooms.size() < 2:
		return

	# Conectar las dos primeras habitaciones.
	if not connect_two_rooms(rooms[0], rooms[1]):
		print("No se pudo conectar la primera pareja de habitaciones.")
		return

	# Conectar el resto de habitaciones a la red existente.
	for i in range(2, rooms.size()):
		if not connect_room_to_network(rooms[i]):
			print("No se pudo conectar la habitación: ", i)

	print("Casillas de pasillo generadas: ", corridor_cells.size())



func carve_horizontal(start_x: int, end_x: int, y: int) -> void:
	var direction = 1 if end_x >= start_x else -1
	var x = start_x

	while true:
		var cell = Vector2i(x, y)

		if not corridor_cells.has(cell):
			corridor_cells.append(cell)

		if x == end_x:
			break

		x += direction


func carve_vertical(start_y: int, end_y: int, x: int) -> void:
	var direction = 1 if end_y >= start_y else -1
	var y = start_y

	while true:
		var cell = Vector2i(x, y)

		if not corridor_cells.has(cell):
			corridor_cells.append(cell)

		if y == end_y:
			break

		y += direction



func draw_rooms() -> void:
	for room in rooms:
		for x in range(room.position.x, room.position.x + room.size.x):
			for y in range(room.position.y, room.position.y + room.size.y):
				var cell = Vector2i(x, y)
				walkable_cells[cell] = true
				
				var tile = get_random_room_floor()

				ground.set_cell(cell, 0, tile)


func get_random_room_floor() -> Vector2i:
	var chance = rng.randi_range(1, 100)

	if chance <= 40:
		return Vector2i(56, 16)
	elif chance <= 50:
		return Vector2i(57, 16)
	elif chance <= 70:
		return Vector2i(58, 16)
	elif chance <= 90:
		return Vector2i(59, 16)
	else:
		return Vector2i(58, 15)


func draw_corridors() -> void:
	for cell in corridor_cells:
		if is_inside_room(cell):
			continue

		walkable_cells[cell] = true

		var tile: Vector2i

		if rng.randf() < 0.5:
			tile = Vector2i(60, 16)
		else:
			tile = Vector2i(59, 15)

		ground.set_cell(cell, 0, tile)




func draw_walls() -> void:
	var wall_cells: Dictionary = {}

	# Perímetro exterior de la mazmorra.
	for x in range(map_width):
		wall_cells[Vector2i(x, 0)] = true
		wall_cells[Vector2i(x, map_height - 1)] = true

	for y in range(map_height):
		wall_cells[Vector2i(0, y)] = true
		wall_cells[Vector2i(map_width - 1, y)] = true
		
	# Segundo perímetro interior: pared con bordes y esquinas.
	for x in range(1, map_width - 1):
		wall_cells[Vector2i(x, 1)] = true
		wall_cells[Vector2i(x, map_height - 2)] = true

	for y in range(1, map_height - 1):
		wall_cells[Vector2i(1, y)] = true
		wall_cells[Vector2i(map_width - 2, y)] = true
		

	# Rellenar con paredes las casillas interiores no transitables.
	for x in range(1, map_width - 1):
		for y in range(1, map_height - 1):
			var cell := Vector2i(x, y)

			if not walkable_cells.has(cell):
				wall_cells[cell] = true

	# Añadir paredes alrededor del suelo.
	for floor_cell in ground.get_used_cells():
		for x in range(-1, 2):
			for y in range(-1, 2):
				if x == 0 and y == 0:
					continue

				var neighbor := floor_cell + Vector2i(x, y)

				if ground.get_cell_source_id(neighbor) == -1:
					wall_cells[neighbor] = true

	# Dibujar todas las paredes.
	for cell in wall_cells:
		var tile: Vector2i

		# Perímetro de agua: se mantiene intacto.
		if cell == Vector2i(0, 0):
			tile = Vector2i(31, 31)
		elif cell == Vector2i(map_width - 1, 0):
			tile = Vector2i(34, 31)
		elif cell == Vector2i(0, map_height - 1):
			tile = Vector2i(31, 34)
		elif cell == Vector2i(map_width - 1, map_height - 1):
			tile = Vector2i(34, 34)
		elif cell.x == 0 or cell.x == map_width - 1:
			tile = Vector2i(30, 32)
		elif cell.y == 0 or cell.y == map_height - 1:
			tile = Vector2i(28, 34)

		# Segundo perímetro de pared interior.
		elif cell == Vector2i(1, 1):
			tile = Vector2i(0, 42)
		elif cell == Vector2i(map_width - 2, 1):
			tile = Vector2i(2, 42)
		elif cell == Vector2i(1, map_height - 2):
			tile = Vector2i(0, 44)
		elif cell == Vector2i(map_width - 2, map_height - 2):
			tile = Vector2i(2, 44)
		
				# Pared superior.
		elif cell.y == 1:
			tile = Vector2i(1, 42)

		# Pared inferior.
		elif cell.y == map_height - 2:
			tile = Vector2i(1, 44)

		# Pared izquierda.
		elif cell.x == 1:
			tile = Vector2i(0, 43)

		# Pared derecha.
		elif cell.x == map_width - 2:
			tile = Vector2i(2, 43)

		# Resto de paredes normales.
		else:
			tile = get_wall_tile(cell)

		walls.set_cell(cell, 0, tile)

		
		


func has_floor(cell: Vector2i) -> bool:
	return (
		ground.get_cell_source_id(cell) != -1
		and walls.get_cell_source_id(cell) == -1
	)



func get_wall_neighbors(cell: Vector2i) -> Dictionary:
	return {
		"up": walkable_cells.has(cell + Vector2i.UP),
		"right": walkable_cells.has(cell + Vector2i.RIGHT),
		"down": walkable_cells.has(cell + Vector2i.DOWN),
		"left": walkable_cells.has(cell + Vector2i.LEFT),

		"up_left": walkable_cells.has(cell + Vector2i(-1, -1)),
		"up_right": walkable_cells.has(cell + Vector2i(1, -1)),
		"down_left": walkable_cells.has(cell + Vector2i(-1, 1)),
		"down_right": walkable_cells.has(cell + Vector2i(1, 1))
	}



func get_wall_tile(cell: Vector2i) -> Vector2i:
	var neighbors = get_wall_neighbors(cell)

	var up = neighbors["up"]
	var right = neighbors["right"]
	var down = neighbors["down"]
	var left = neighbors["left"]

	var up_left = neighbors["up_left"]
	var up_right = neighbors["up_right"]
	var down_left = neighbors["down_left"]
	var down_right = neighbors["down_right"]
	
	
	# GRUPO 1: Esquinas interiores + pared vertical de pasillo.
	# Esquina superior izquierda + pared vertical.
	if not up and right and not down and not left \
	and up_left and up_right and not down_left and down_right:
		return Vector2i(5, 42)
	
	# Esquina superior izquierda + pared vertical (variante).
	if not up and right and not down and not left \
	and up_left and not up_right and not down_left and down_right:
		return Vector2i(5, 42)

	# Esquina superior derecha + pared vertical.
	if not up and not right and not down and left \
	and up_left and up_right and down_left and not down_right:
		return Vector2i(6, 42)
	
	# Esquina superior derecha + pared vertical (nueva variante).
	if not up and not right and not down and left \
	and up_left and up_right and not down_left and not down_right:
		return Vector2i(6, 42)

	# Esquina inferior izquierda + pared vertical.
	if not up and right and not down and not left \
	and not up_left and down_left and down_right:
		return Vector2i(5, 43)
	
	# Esquina inferior izquierda + pared vertical (nueva variante).
	if not up and right and not down and not left \
	and not up_left and up_right and down_left and not down_right:
		return Vector2i(5, 43)
	
	# Esquina inferior derecha + pared vertical.
	if not up and not right and not down and left \
	and not up_right and down_left and down_right:
		return Vector2i(6, 43)
	
	# Esquina inferior derecha + pared vertical (nueva variante).
	if not up and not right and not down and left \
	and not up_right and not down_left and down_right:
		return Vector2i(6, 43)
		
		
	
	# Grupo 2: esquina exterior inferior izquierda + interior superior derecha
	# primera variante de (7,42).
	if not up and not right and down and left \
	and not up_left and up_right and down_left and down_right:
		return Vector2i(7, 42)
		
	# Grupo 2: segunda variante de (7,42).
	if not up and not right and down and left \
	and up_left and up_right and down_left and down_right:
		return Vector2i(7, 42)
	
	
	# (8,42): pared a la derecha.
	if not up and right and down and not left \
	and up_left and up_right and down_left and down_right:
		return Vector2i(8, 42)
		
	# Grupo 2: esquina exterior inferior derecha + interior superior izquierda (variante).
	if not up and right and down and not left \
	and up_left and up_right and not down_left and down_right:
		return Vector2i(8, 42)
	
	# Grupo 2: esquina exterior inferior derecha + interior superior izquierda (otra variante).
	if not up and right and down and not left \
	and up_left and not up_right and down_left and down_right:
		return Vector2i(8, 42)

	# (7,43): esquina exterior superior izquierda.
	# Grupo 2: variante de esquina exterior superior izquierda + interior inferior derecha.
	if up and not right and not down and left \
	and up_left and up_right and down_left and down_right:
		return Vector2i(7, 43)
	
	# Grupo 2: variante de esquina exterior superior izquierda + interior inferior derecha.
	if up and not right and not down and left \
	and up_left and not up_right and down_left and down_right:
		return Vector2i(7, 43)
	 # Grupo 2: esquina exterior superior izquierda + interior inferior derecha (variante).
	if up and not right and not down and left \
	and up_left and up_right and not down_left and down_right:
		return Vector2i(7, 43)
		
	# (8,43): esquina exterior superior derecha.

	
	# Grupo 2: variante de esquina exterior superior derecha + interior inferior izquierda.
	if up and right and not down and not left \
	and up_left and up_right and down_left and down_right:
		return Vector2i(8, 43)
	
	
	
	# GRUPO 3: Esquinas interiores + pared horizontal de pasillo.
	
	# Esquina superior derecha + pared horizontal.
	if not up and not right and down and not left \
	and not up_left and up_right and not down_left and down_right:
		return Vector2i(10, 42)
		
	# Esquina superior derecha + pared horizontal (variante).
	if not up and not right and down and not left \
	and not up_left and up_right and down_left and not down_right:
		return Vector2i(10, 42)
	
	# Esquina superior derecha + pared horizontal (nueva variante).
	if not up and not right and down and not left \
	and not up_left and up_right and down_left and down_right:
		return Vector2i(10, 42)

	# Esquina superior izquierda + pared horizontal.
	if not up and not right and down and not left \
	and up_left and not up_right and down_left and down_right:
		return Vector2i(9, 42)

	# Esquina superior izquierda + pared horizontal (variante).
	if not up and not right and down and not left \
	and up_left and not up_right and down_left and not down_right:
		return Vector2i(9, 42)
		
	# Esquina superior izquierda + pared horizontal (nueva variante).
	if not up and not right and down and not left \
	and up_left and not up_right and not down_left and down_right:
		return Vector2i(9, 42)
	
	# Esquina inferior derecha + pared horizontal.
	if up and not right and not down and not left \
	and up_left and up_right and not down_left and down_right:
		return Vector2i(10, 43)

	# Esquina inferior izquierda + pared horizontal.
	if up and not right and not down and not left \
	and up_left and up_right and down_left and not down_right:
		return Vector2i(9, 43)
	
	# Esquina inferior izquierda + pared horizontal (variante).
	if up and not right and not down and not left \
	and up_left and not up_right and not down_left and down_right:
		return Vector2i(10, 43)
		
	# Esquina inferior izquierda + pared horizontal (nueva variante).
	if up and not right and not down and not left \
	and not up_left and up_right and not down_left and down_right:
		return Vector2i(10, 43)
	
	
	# GRUPO 4: pared con suelo en las dos diagonales inferiores.
	if not up and not right and not down and not left \
	and not up_left and not up_right and down_left and down_right:
		return Vector2i(9, 44)
	
	# Suelo en las dos diagonales superiores.
	if not up and not right and not down and not left \
	and up_left and up_right and not down_left and not down_right:
		return Vector2i(10, 44)

	# Suelo en las diagonales izquierda (superior e inferior).
	if not up and not right and not down and not left \
	and up_left and not up_right and down_left and not down_right:
		return Vector2i(10, 45)

	# Suelo en las diagonales derecha (superior e inferior).
	if not up and not right and not down and not left \
	and not up_left and up_right and not down_left and down_right:
		return Vector2i(9, 45)
	
	
	# Finales de paredes con suelo en tres lados.
	if left and right and down and not up:
		return Vector2i(4, 44)

	if left and right and up and not down:
		return Vector2i(5, 44)

	if up and down and left and not right:
		return Vector2i(7, 44)

	if up and down and right and not left:
		return Vector2i(8, 44)

	# Paredes con suelo a ambos lados.
	if left and right and not up and not down:
		return Vector2i(3, 44)

	if up and down:
		return Vector2i(6, 44)

	# Esquinas exteriores.
	if up and left and up_left:
		return Vector2i(0, 42)

	if up and right and up_right:
		return Vector2i(2, 42)

	if down and left and down_left:
		return Vector2i(0, 44)

	if down and right and down_right:
		return Vector2i(2, 44)


	# Esquinas interiores.
	if not up and not left and up_left:
		return Vector2i(3, 42)

	if not up and not right and up_right:
		return Vector2i(4, 42)

	if not down and not left and down_left:
		return Vector2i(3, 43)

	if not down and not right and down_right:
		return Vector2i(4, 43)

	# Paredes rectas.
	if down:
		return Vector2i(1, 44)

	if up:
		return Vector2i(1, 42)

	if right:
		return Vector2i(2, 43)

	if left:
		return Vector2i(0, 43)

	# Muro completamente sólido.
	return Vector2i(1, 43)



func is_inside_room(cell: Vector2i) -> bool:
	for room in rooms:
		if room.has_point(cell):
			return true

	return false


func get_room_exit(room: Rect2i, side: int) -> Vector2i:
	var center_x = room.position.x + room.size.x / 2
	var center_y = room.position.y + room.size.y / 2

	match side:
		0: # Arriba
			return Vector2i(center_x, room.position.y - 1)

		1: # Derecha
			return Vector2i(room.position.x + room.size.x, center_y)

		2: # Abajo
			return Vector2i(center_x, room.position.y + room.size.y)

		3: # Izquierda
			return Vector2i(room.position.x - 1, center_y)

	return Vector2i.ZERO


func is_near_room(cell: Vector2i) -> bool:
	for room in rooms:
		var expanded_room = Rect2i(
			room.position - Vector2i.ONE,
			room.size + Vector2i(2, 2)
		)

		if expanded_room.has_point(cell):
			return true

	return false
	
	

func is_valid_corridor_cell(cell: Vector2i) -> bool:
	# No permitir salir de los límites del mapa.
	if cell.x < 2 or cell.x >= map_width - 2:
		return false

	if cell.y < 2 or cell.y >= map_height - 2:
		return false

	# No atravesar habitaciones ni su margen de separación.
	if is_near_room(cell):
		return false

	return true



func find_corridor_path(start: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var open_list: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var visited: Array[Vector2i] = [start]

	while not open_list.is_empty():
		var current = open_list.pop_front()

		if current == target:
			var path: Array[Vector2i] = [target]

			while path[0] != start:
				path.push_front(came_from[path[0]])

			return path

		for direction in directions:
			var neighbor = current + direction

			if visited.has(neighbor):
				continue

			# El destino puede ser un pasillo ya existente.
			if neighbor != target and not is_valid_corridor_cell(neighbor):
				continue

			# Se permite llegar al destino, a un pasillo existente
			# o a una casilla libre.
			if neighbor == target or corridor_cells.has(neighbor) or is_valid_corridor_cell(neighbor):
				visited.append(neighbor)
				came_from[neighbor] = current
				open_list.append(neighbor)

	return []


func carve_corridor_path(path: Array[Vector2i]) -> void:
	for cell in path:
		if not corridor_lookup.has(cell):
			corridor_cells.append(cell)
			corridor_lookup[cell] = true


func connect_two_rooms(room_a: Rect2i, room_b: Rect2i) -> bool:
	var best_path: Array[Vector2i] = []
	var best_distance := 2147483647

	for side_a in range(4):
		var exit_a = get_room_exit(room_a, side_a)

		for side_b in range(4):
			var exit_b = get_room_exit(room_b, side_b)

			var path = find_corridor_path(exit_a, exit_b)

			if path.is_empty():
				continue

			if path.size() < best_distance:
				best_distance = path.size()
				best_path = path

	if best_path.is_empty():
		return false

	carve_corridor_path(best_path)
	return true


func connect_room_to_network(room: Rect2i) -> bool:
	var best_path: Array[Vector2i] = []

	for side in range(4):
		var exit_cell := get_room_exit(room, side)
		var path := find_path_to_nearest_corridor(exit_cell)

		if path.is_empty():
			continue

		if best_path.is_empty() or path.size() < best_path.size():
			best_path = path

	if best_path.is_empty():
		return false

	carve_corridor_path(best_path)
	return true


func find_nearest_corridor(origin: Vector2i) -> Vector2i:
	var nearest_cell := Vector2i.ZERO
	var nearest_distance := 2147483647

	for cell in corridor_cells:
		if is_near_room(cell):
			continue
			
		var path = find_corridor_path(origin, cell)

		if path.is_empty():
			continue

		var distance = path.size()

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_cell = cell

	return nearest_cell


func find_path_to_nearest_corridor(origin: Vector2i) -> Array[Vector2i]:
	var open_list: Array[Vector2i] = [origin]
	var visited: Dictionary = {origin: true}
	var came_from: Dictionary = {}

	var index := 0

	while index < open_list.size():
		var current := open_list[index]
		index += 1

		# Hemos encontrado un pasillo existente.
		if current != origin \
		and corridor_lookup.has(current) \
		and not is_near_room(current):

			var path: Array[Vector2i] = [current]

			while path.back() != origin:
				path.append(came_from[path.back()])

			path.reverse()
			return path

		for direction in directions:
			var neighbor := current + direction

			if visited.has(neighbor):
				continue

			# Solo atravesamos casillas válidas o pasillos existentes.
			if not corridor_lookup.has(neighbor) \
			and not is_valid_corridor_cell(neighbor):
				continue

			visited[neighbor] = true
			came_from[neighbor] = current
			open_list.append(neighbor)

	return []


func update_herbs_visibility() -> void:
	for herb in get_tree().get_nodes_in_group("MinimapObject"):
		if not is_instance_valid(herb):
			continue

		var herb_cell = ground.local_to_map(
			ground.to_local(herb.global_position)
		)

		herb.visible = fog_of_war.visible_now.has(herb_cell)

func update_bamboo_green_visibility() -> void:
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(enemy):
			continue

		var enemy_cell = ground.local_to_map(
			ground.to_local(enemy.global_position)
		)

		enemy.visible = fog_of_war.visible_now.has(enemy_cell)
