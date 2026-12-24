
extends Node2D

const TILE_SIZE := 48


func _draw() -> void:
	var hook := get_parent()

	if hook == null:
		return
		
		
	# ENEMIGO SELECCIONADO: recuadro amarillo.
	var selected_entity = hook.get("selected_entity")

	if selected_entity != null and is_instance_valid(selected_entity):
		var selected_corner := Vector2(
			floor(selected_entity.global_position.x / TILE_SIZE) * TILE_SIZE,
			floor(selected_entity.global_position.y / TILE_SIZE) * TILE_SIZE
		)

		draw_rect(
			Rect2(
				to_local(selected_corner),
				Vector2(TILE_SIZE, TILE_SIZE)
			),
			Color(0xffd90066),
			true
		)



	var anchor_selected := false
	var anchor_center := Vector2.ZERO

	# Anclajes de la capa Anchors.
	var selected_anchor_node := hook.get("selected_anchor_node") as Node2D

	if selected_anchor_node != null and is_instance_valid(selected_anchor_node):
		anchor_center = hook.call(
			"get_grid_cell_center",
			selected_anchor_node.global_position
		)
		anchor_selected = true

	# Anclajes antiguos de Stairs y Canopy.
	elif hook.get("has_selected_anchor"):
		var layer_name := "Canopy" if hook.get("selected_anchor_is_canopy") else "Stairs"
		var anchor_layer := hook.call("get_world_layer", layer_name) as TileMapLayer

		if anchor_layer != null:
			var selected_cell: Vector2i = hook.get("selected_anchor_cell")
			anchor_center = anchor_layer.to_global(
				anchor_layer.map_to_local(selected_cell)
			)
			anchor_selected = true

	if not anchor_selected:
		return

	var corner := anchor_center - Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0)
	corner = to_local(corner)

	var color := Color(1.0, 0.82, 0.25, 0.95)

	var background_color: Color

	if hook.get("is_anchor_climbing"):
		background_color = Color(0.15, 0.75, 0.85, 0.30)
	else:
		background_color = Color(1.0, 0.78, 0.15, 0.20)

	var background_margin := 2.0

	draw_rect(
		Rect2(
			corner + Vector2(background_margin, background_margin),
			Vector2(
				TILE_SIZE - background_margin * 2.0,
				TILE_SIZE - background_margin * 2.0
			)
		),
		background_color,
		true
	)

	if hook.get("is_anchor_climbing"):
		var margin := 2.0

		draw_rect(
			Rect2(
				corner + Vector2(margin, margin),
				Vector2(
					TILE_SIZE - margin * 2.0,
					TILE_SIZE - margin * 2.0
				)
			),
			color,
			false,
			2.0
		)
	else:
		var inset := 5.0
		var edge := 1.0

		draw_line(
			corner + Vector2(inset, edge),
			corner + Vector2(TILE_SIZE - inset, edge),
			color,
			2.0
		)

		draw_line(
			corner + Vector2(inset, TILE_SIZE - edge),
			corner + Vector2(TILE_SIZE - inset, TILE_SIZE - edge),
			color,
			2.0
		)

		draw_line(
			corner + Vector2(edge, inset),
			corner + Vector2(edge, TILE_SIZE - inset),
			color,
			2.0
		)

		draw_line(
			corner + Vector2(TILE_SIZE - edge, inset),
			corner + Vector2(TILE_SIZE - edge, TILE_SIZE - inset),
			color,
			2.0
		)
