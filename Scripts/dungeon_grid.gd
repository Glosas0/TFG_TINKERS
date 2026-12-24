# dungeon_grid.gd
extends Node2D

const TILE_SIZE := 48

var show_grid: bool = false
var dungeon_size: Vector2 = Vector2.ZERO
@onready var fog_of_war = $"../FogOfWar"

func _ready() -> void:
	# Calcular el tamaño total de la dungeon
	var generation = get_tree().current_scene.get_node_or_null("DungeonGenerator")
	if generation == null:
		push_warning("DungeonGrid: no se encuentra Generation")
		return
	
	var map_width = generation.map_width
	var map_height = generation.map_height
	var room_spacing = TILE_SIZE
	dungeon_size = Vector2(map_width * room_spacing, map_height * room_spacing)
	
	print("Tamaño de cuadrícula: ", dungeon_size)
	print("Posición DungeonGrid: ", global_position)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_grid"):
		show_grid = !show_grid
		queue_redraw()


func _draw() -> void:
	if not show_grid:
		return

	var grid_color: Color = Color(0.8, 0.9, 1.0, 0.2)

	for cell in fog_of_war.visible_now:
		var cell_position = Vector2(cell) * TILE_SIZE + Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0)

		var rect = Rect2(
			cell_position - Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0),
			Vector2(TILE_SIZE, TILE_SIZE)
		)

		# Dibujar los cuatro lados de la casilla iluminada.
		draw_line(rect.position, rect.position + Vector2(TILE_SIZE, 0), grid_color, 1.0)
		draw_line(rect.position, rect.position + Vector2(0, TILE_SIZE), grid_color, 1.0)
		draw_line(rect.position + Vector2(TILE_SIZE, 0), rect.position + Vector2(TILE_SIZE, TILE_SIZE), grid_color, 1.0)
		draw_line(rect.position + Vector2(0, TILE_SIZE), rect.position + Vector2(TILE_SIZE, TILE_SIZE), grid_color, 1.0)
