extends Node2D

@export var show_coordinates: bool = false
@export var font_size: int = 4

@onready var dungeon_generator = get_node("../../DungeonGenerator")

func _ready() -> void:
	visible = show_coordinates

	# Hace que la capa siga el movimiento y el zoom de la cámara.
	get_parent().follow_viewport_enabled = true

func _draw() -> void:
	var font = ThemeDB.fallback_font

	if font == null:
		return

	# Dibujar la cuadrícula.
	for x in range(dungeon_generator.map_width + 1):
		var start = Vector2(x * 16, 0)
		var end = Vector2(x * 16, dungeon_generator.map_height * 16)
		draw_line(start, end, Color(0.5, 0.8, 1.0, 0.35), 0.5)

	for y in range(dungeon_generator.map_height + 1):
		var start = Vector2(0, y * 16)
		var end = Vector2(dungeon_generator.map_width * 16, y * 16)
		draw_line(start, end, Color(0.5, 0.8, 1.0, 0.35), 0.5)

	# Dibujar las coordenadas.
	for x in range(dungeon_generator.map_width):
		for y in range(dungeon_generator.map_height):
			var cell_text = "%d/%d" % [x, y]
			var text_width = font.get_string_size(cell_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var position = Vector2(
				x * 16 + (16 - text_width) / 2.0,
				y * 16 + 11
			)

			draw_string_outline(
				font,
				position,
				cell_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				-1,
				font_size,
				1,
				Color.BLACK
			)

			draw_string(
				font,
				position,
				cell_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				-1,
				font_size,
				Color.WHITE
			)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F2:
			visible = not visible
			queue_redraw()
