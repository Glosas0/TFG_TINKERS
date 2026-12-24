
extends Node2D

var target_positions: Array[Vector2] = []

var pulse_time: float = 0.0

const BASE_RADIUS: float = 9.0
const PIXEL_SIZE: float = 2.0

func _process(delta: float) -> void:
	pulse_time += delta * 3.0
	queue_redraw()


func set_targets(positions: Array) -> void:
	target_positions.clear()

	for position in positions:
		if position is Vector2:
			target_positions.append(position)

	visible = not target_positions.is_empty()
	queue_redraw()


func _draw() -> void:
	var pulse := (sin(pulse_time) + 1.0) / 2.0

	var radius := BASE_RADIUS + pulse * 1.5

	var fill_alpha := 0.18 + pulse * 0.16
	var border_alpha := 0.75 + pulse * 0.25

	for world_position in target_positions:
		var center := to_local(world_position)

		var limit := int(ceil(radius))

		for x in range(-limit, limit + 1):
			for y in range(-limit, limit + 1):

				var distance := Vector2(x, y).length()

				if distance > radius:
					continue

				var pixel_position := center + Vector2(
					x * PIXEL_SIZE,
					y * PIXEL_SIZE
				)

				var is_border := distance >= radius - 2.5

				if is_border:
					draw_rect(
						Rect2(
							pixel_position,
							Vector2(PIXEL_SIZE, PIXEL_SIZE)
						),
						Color(1.0, 0.82, 0.2, border_alpha)
					)
				else:
					draw_rect(
						Rect2(
							pixel_position,
							Vector2(PIXEL_SIZE, PIXEL_SIZE)
						),
						Color(1.0, 0.72, 0.12, fill_alpha)
					)
