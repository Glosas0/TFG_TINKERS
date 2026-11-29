extends Node2D

const TILE_SIZE := 48
const MAX_LENGTH := 5

var path: Array[Vector2] = []
var selected_entity: Node2D = null
var selected_entity_position: Vector2 = Vector2.ZERO
var hooked_entity: Node2D = null
var initial_hook_direction: Vector2 = Vector2.ZERO

var is_retracting: bool = false
var anchor_direction: Vector2 = Vector2.ZERO  # Dirección fija del gancho al enganchar

var is_locked: bool = false

var selected_anchor_cell: Vector2i = Vector2i(-1, -1)
var has_selected_anchor: bool = false
var selected_anchor_is_canopy: bool = false

var anchor_is_hooked: bool = false
var anchor_world_position: Vector2 = Vector2.ZERO
var canopy_target_cell: Vector2i = Vector2i(-1, -1)

func _ready() -> void:
	print("Hook listo")

	var stairs = get_node_or_null("/root/Hub/Stairs")

	if stairs:
		for cell in stairs.get_used_cells():
			var tile_data = stairs.get_cell_tile_data(cell)

			if tile_data and tile_data.get_custom_data("HookAnchor") == true:
				print("ANCLAJE ENCONTRADO EN STAIRS: ", cell)

func _process(_delta: float) -> void:
	# Bloquear todas las acciones mientras el turno se está procesando
	if is_locked:
		return
	
	var dir := Vector2.ZERO

	if Input.is_action_just_pressed("hook_up_left"):
		dir = Vector2(-1, -1)
	elif Input.is_action_just_pressed("hook_up_right"):
		dir = Vector2(1, -1)
	elif Input.is_action_just_pressed("hook_down_left"):
		dir = Vector2(-1, 1)
	elif Input.is_action_just_pressed("hook_down_right"):
		dir = Vector2(1, 1)
	elif Input.is_action_just_pressed("hook_up"):
		dir = Vector2.UP
	elif Input.is_action_just_pressed("hook_down"):
		dir = Vector2.DOWN
	elif Input.is_action_just_pressed("hook_left"):
		dir = Vector2.LEFT
	elif Input.is_action_just_pressed("hook_right"):
		dir = Vector2.RIGHT

	if dir != Vector2.ZERO:
		extend_hook(dir)
		if hooked_entity != null:
			_sync_hooked_enemy()

	if Input.is_action_just_pressed("hook_retract"):
		retract_one()
		if hooked_entity != null:
			_sync_hooked_enemy()
	
	if Input.is_action_just_pressed("hook_retract_all"):
		# Si hay enemigo enganchado, NO permitir retraer
		if hooked_entity != null:
			return
		# Solo retraer gancho sin consumir turno
		path.clear()
		selected_entity = null
		
	 	# Cancelar cualquier anclaje seleccionado.
		has_selected_anchor = false
		selected_anchor_cell = Vector2i(-1, -1)
		selected_anchor_is_canopy = false

		# Limpiar el estado visual del anclaje.
		anchor_is_hooked = false
		anchor_world_position = Vector2.ZERO		

		queue_redraw()
	
	if Input.is_action_just_pressed("hook_drag"):
		engage_enemy()
	
	if Input.is_action_just_pressed("hook_release"):
		release_enemy()
	
	if Input.is_action_just_pressed("hook_attract"):
		attract_selected_enemy()

func extend_hook(direction: Vector2) -> void:
	if is_locked:
		return

	
	# Guardar y fijar únicamente la dirección inicial del gancho
	if path.is_empty():
		initial_hook_direction = direction.normalized()

		var player = get_parent()
		player.facing_direction = initial_hook_direction
		player.update_animation(initial_hook_direction)
	
	if path.size() > 0 and direction == -path[-1]:
		retract_one()
		return
	
	# Si estamos en un anclaje, impedir avanzar,
	# pero permitir retroceder para cancelar la selección.
	if has_selected_anchor:
		return
	
	if hooked_entity != null:
		if path.size() == 1 and direction == -anchor_direction:
			return
	
	if path.size() >= MAX_LENGTH:
		return
	
	if selected_entity != null and is_hook_reaching_entity(selected_entity):
		return
	
	var start_pos = get_end_position()
	var end_pos = start_pos + direction * TILE_SIZE
	
	var stairs = get_node_or_null("/root/Hub/Stairs")

	if stairs:
		var cell = stairs.local_to_map(stairs.to_local(end_pos))
		var tile_data = stairs.get_cell_tile_data(cell)


		if tile_data:
			print("HookAnchor: ", tile_data.get_custom_data("HookAnchor"))
		else:
			print("No hay tile en esa casilla de Stairs")
	


	if stairs:
		var cell = stairs.local_to_map(stairs.to_local(end_pos))
		var tile_data = stairs.get_cell_tile_data(cell)

		if tile_data:
			print("Casilla Stairs: ", cell, " | HookAnchor: ", tile_data.get_custom_data("HookAnchor"))
		
	
	
	# Comprobar si la casilla de destino contiene un punto de anclaje
	if hooked_entity == null and selected_entity == null:
		
		var canopy = get_node_or_null("/root/Hub/Canopy")

		# Primero comprobar los anclajes de Stairs.
		if stairs:
			var local_pos = stairs.to_local(end_pos)
			var cell = stairs.local_to_map(local_pos)
			var tile_data = stairs.get_cell_tile_data(cell)
			
			if tile_data and tile_data.get_custom_data("HookAnchor") == true:
				selected_anchor_cell = cell
				selected_anchor_is_canopy = false
				has_selected_anchor = true

				path.append(direction)
				queue_redraw()
				print("Anclaje de Stairs detectado: ", cell)
				return

		# Después comprobar los anclajes situados directamente en Canopy.
		if canopy:
			var local_pos = canopy.to_local(end_pos)
			var cell = canopy.local_to_map(local_pos)
			var tile_data = canopy.get_cell_tile_data(cell)

			if tile_data and tile_data.get_custom_data("HookAnchor") == true:
				selected_anchor_cell = cell
				selected_anchor_is_canopy = true
				has_selected_anchor = true

				path.append(direction)
				queue_redraw()
				print("Anclaje de Canopy detectado: ", cell)
				return
	
	# Evitar cruzar la propia trayectoria
	if _would_self_intersect(direction):
		return

	
	
	# Autocolisión
	var player_pos = get_parent().global_position
	var current_pos = player_pos
	var occupied_tiles: Array[Vector2] = [current_pos]
	for dir in path:
		current_pos += dir * TILE_SIZE
		occupied_tiles.append(current_pos)
	if occupied_tiles.has(end_pos):
		return
	
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(start_pos, end_pos)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = []
	if hooked_entity != null:
		query.exclude.append(hooked_entity.get_rid())
	
	var result = space_state.intersect_ray(query)
	
	if result:
		var collider = result.collider
	
		# En Canopy, ignorar los troncos de la capa inferior.
		if get_parent().is_in_canopy and collider.is_in_group("Wall"):
			path.append(direction)
			queue_redraw()
			return
		
		# Si llevamos algo enganchado
		if hooked_entity != null:
			var holding_consumible = hooked_entity.is_in_group("MinimapCoin") or hooked_entity.is_in_group("MinimapHeart") or hooked_entity.is_in_group("MinimapKey")
			var holding_enemy = hooked_entity.is_in_group("Enemy")
			var holding_rock = hooked_entity.is_in_group("Rock")

			if holding_consumible or holding_rock:
				if collider.is_in_group("Wall") or collider.is_in_group("Rock") or collider.is_in_group("Enemy") or collider == get_parent() or collider.is_in_group("MinimapCoin") or collider.is_in_group("MinimapHeart") or collider.is_in_group("MinimapKey"):
					return

			elif holding_enemy:
				if collider.is_in_group("Wall") or collider.is_in_group("Rock") or collider == get_parent() or collider.is_in_group("Enemy"):
					return

		else:
			if selected_entity != null:
				return

			# Si encuentra una pared, comprobar si el anclaje está
			# exactamente una casilla más allá.
			if collider.is_in_group("Wall"):
				
				if not get_parent().is_in_canopy and stairs:
					
					var next_pos = end_pos + direction * TILE_SIZE
					var next_cell = stairs.local_to_map(
						stairs.to_local(next_pos)
					)
					var next_tile_data = stairs.get_cell_tile_data(next_cell)

					# Permitir atravesar el tronco, pero NO activar todavía
					# el anclaje que está detrás.
					if next_tile_data and next_tile_data.get_custom_data("HookAnchor") == true:
						path.append(direction)
						queue_redraw()
						print("Tronco atravesado. El anclaje está delante: ", next_cell)
						return

				# Cualquier otra pared sigue bloqueando el gancho.
				return

			# Seleccionar objetivos normales
			if collider.is_in_group("Enemy") or collider.is_in_group("MinimapCoin") or collider.is_in_group("MinimapHeart") or collider.is_in_group("MinimapKey") or collider.is_in_group("Rock"):
				selected_entity = collider
				selected_entity_position = collider.global_position
				path.append(direction)
				queue_redraw()
				return
		
	path.append(direction)
	queue_redraw()
	
func retract_one() -> void:
	if is_retracting:
		return
	
	if path.size() == 0:
		return
	
	# CON ENEMIGO ENGANCHADO: no permitir retraer más allá del anclaje
	# El path mínimo es 1 (casilla adyacente al jugador)
	if hooked_entity != null and path.size() <= 1:
		return
	
	path.pop_back()
	
	# Si retrocedemos desde un anclaje, cancelar su selección.
	if has_selected_anchor:
		has_selected_anchor = false
		selected_anchor_cell = Vector2i(-1, -1)
		selected_anchor_is_canopy = false
	
	if selected_entity != null and not is_hook_reaching_entity(selected_entity):
		selected_entity = null
	
	queue_redraw()

func is_hook_reaching_entity(entity: Node2D) -> bool:
	if entity == null or path.size() == 0:
		return false
	
	var end_pos = get_end_position()
	# Usar la posición guardada al seleccionar
	return end_pos.distance_to(selected_entity_position) < 24.0

func is_hook_on_selected_enemy() -> bool:
	if selected_entity == null or path.size() == 0:
		return false
	
	var end_pos = get_end_position()
	var enemy_pos = selected_entity.global_position
	return end_pos.distance_to(enemy_pos) < 24.0

func engage_enemy() -> void:
	# Comprobar primero si hemos seleccionado un punto de anclaje
	if has_selected_anchor:
		var anchor_layer = get_node_or_null(
			"/root/Hub/Canopy" if selected_anchor_is_canopy else "/root/Hub/Stairs"
		)
		if anchor_layer == null:
			return
			
		var hook_end = get_end_position()
		var hook_end_cell = anchor_layer.local_to_map(
			anchor_layer.to_local(hook_end)
		)

		# Solo subir si la punta está exactamente en la casilla del anclaje.
		if hook_end_cell != selected_anchor_cell:
			print("La punta del gancho no está en la casilla del anclaje")
			return
			
		await climb_to_anchor()
		return

	if selected_entity == null:
		return

	if not is_hook_reaching_entity(selected_entity):
		return

	print("Enganchando a: ", selected_entity.name)
	hooked_entity = selected_entity
	selected_entity = null

	# Fijar la dirección de anclaje en la PRIMERA casilla del path
	if path.size() > 0:
		anchor_direction = path[0]

		var player = get_parent()
		player.facing_direction = anchor_direction.normalized()
		player.update_animation(player.facing_direction)
	else:
		anchor_direction = Vector2.ZERO

	if hooked_entity.has_method("set_hooked"):
		hooked_entity.set_hooked(true)

	_sync_hooked_enemy()
	queue_redraw()

func climb_to_anchor() -> void:
	if is_locked or not has_selected_anchor:
		return

	var stairs = get_node_or_null("/root/Hub/Stairs")
	var canopy = get_node_or_null("/root/Hub/Canopy")

	if stairs == null or canopy == null:
		print("No se encuentran Stairs o Canopy")
		return

	var player = get_parent()

	# Determinar la casilla de destino según la capa del anclaje.
	if selected_anchor_is_canopy:
		canopy_target_cell = selected_anchor_cell
	else:
		var canopy_direction = Vector2i(0, -1)
		canopy_target_cell = selected_anchor_cell + canopy_direction

	var destination_cell: Vector2i

	if selected_anchor_is_canopy:
	
		# Anclaje situado directamente en Canopy.
		if path.is_empty():
			print("No hay dirección de gancho disponible")
			return

		var hook_direction = Vector2i(path[-1])

		# Comprobar las dos casillas que flanquean el anclaje.
		var cell_before = canopy_target_cell - hook_direction
		var cell_after = canopy_target_cell + hook_direction

		var tile_before = canopy.get_cell_tile_data(cell_before)
		var tile_after = canopy.get_cell_tile_data(cell_after)

		# Priorizar la casilla anterior.
		if tile_before != null:
			destination_cell = cell_before
		elif tile_after != null:
			destination_cell = cell_after
		else:
			print("No hay ninguna casilla válida junto al anclaje")
			return
			
	else:
		# Anclaje de Stairs: conservar el comportamiento original.
		destination_cell = canopy_target_cell    

	var target_position = canopy.to_global(
		canopy.map_to_local(destination_cell)
	)
	
	# Mantener la referencia habitual de los pies.
	target_position.x -= TILE_SIZE * 0.042
	target_position.y -= TILE_SIZE * 0.2

	# Bloquear acciones durante el desplazamiento.
	is_locked = true
	player.is_action_locked = true

	# Guardar la posición real del anclaje para dibujar correctamente la cuerda.
	if selected_anchor_is_canopy:
		anchor_world_position = canopy.to_global(
			canopy.map_to_local(selected_anchor_cell)
		)
	else:
		anchor_world_position = stairs.to_global(
			stairs.map_to_local(selected_anchor_cell)
		)

	anchor_is_hooked = true
	has_selected_anchor = false

	queue_redraw()

	# Atraer a Mila hacia la copa.
	var duration = maxf(0.2, float(path.size()) * 0.12)

	var tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(
		player,
		"global_position",
		target_position,
		duration
	)

	await tween.finished

	# Asegurar la posición final.
	player.global_position = target_position
	player.is_in_canopy = true

	# Dibujar a Mila por encima de la capa Canopy.
	player.z_index = canopy.z_index + 1

	# Recoger el gancho.
	path.clear()
	selected_anchor_cell = Vector2i(-1, -1)
	selected_anchor_is_canopy = false
	anchor_is_hooked = false

	queue_redraw()

	await get_tree().create_timer(0.15).timeout

	# Finalizar el turno.
	player.player_action_completed.emit()

	is_locked = false
	player.is_action_locked = false
	
func attract_selected_enemy() -> void:
	if selected_entity == null or not is_instance_valid(selected_entity):
		return
	
	if not is_hook_reaching_entity(selected_entity):
		return
	
	if is_locked:
		return
	
	# BLOQUEAR INPUTS
	get_parent().is_action_locked = true
	
	hooked_entity = selected_entity
	selected_entity = null
	
	if hooked_entity.has_method("set_hooked"):
		hooked_entity.set_hooked(true)
	
	_sync_hooked_enemy()
	queue_redraw()
	
	is_locked = true
	
	# Fase 1: Retraer hasta que el path tenga 1 elemento
	while path.size() > 1:
		path.pop_back()
		if not is_inside_tree(): break
		if hooked_entity != null and is_instance_valid(hooked_entity):
			_sync_hooked_enemy()
		queue_redraw()
		await get_tree().create_timer(0.08).timeout
	
	# Fase 2: Retraer el resto del gancho
	while path.size() > 0:
		path.pop_back()
		if not is_inside_tree(): break
		queue_redraw()
		await get_tree().create_timer(0.08).timeout
	
	# 1. Guardamos la referencia en una variable local
	var entity_to_release = hooked_entity
	
	# 2. Limpiamos la variable global inmediatamente
	hooked_entity = null 
	
	# 3. Comprobamos que la variable local siga siendo válida
	if entity_to_release != null and is_instance_valid(entity_to_release):
		
		# Si es Enemigo o Roca: solo se libera (cambia de color)
		if entity_to_release.is_in_group("Enemy") or entity_to_release.is_in_group("Rock"):
			if entity_to_release.has_method("set_hooked"):
				entity_to_release.set_hooked(false)
				
			# Si es un enemigo, que compruebe si pisó un consumible al ser atraído
			if entity_to_release.is_in_group("Enemy"):
				if entity_to_release.has_method("consume_items_on_tile"):
					entity_to_release.consume_items_on_tile()
					
		# Si es consumible: se recoge
		elif entity_to_release.is_in_group("MinimapCoin") or entity_to_release.is_in_group("MinimapHeart") or entity_to_release.is_in_group("MinimapKey"):
			_collect_item(entity_to_release)
	
	queue_redraw()
	
	await get_tree().create_timer(0.15).timeout
	get_parent().player_action_completed.emit()
	
	# 4. Desbloquear al final
	is_locked = false
	get_parent().is_action_locked = false

func _collect_item(item: Node2D) -> void:
	var player = get_parent()
	
	if item.is_in_group("MinimapKey"):
		player.set("has_key", true)
		print("¡Llave recogida con el gancho!")
	elif item.is_in_group("MinimapHeart"):
		if Global.health < Global.max_health:
			Global.health += 1
			print("¡Corazón recogido con el gancho!")
		else:
			print("Vida al máximo, el corazón se pierde")
	elif item.is_in_group("MinimapCoin"):
		Global.coins += 1
		print("¡Moneda recogida con el gancho!")
	
	item.queue_free()


func release_enemy() -> void:
	if is_locked:
		return
	
	if hooked_entity == null:
		return
	
	# BLOQUEAR INPUTS
	get_parent().is_action_locked = true
	
	# 1. Guardamos la referencia en una variable local
	var entity_to_release = hooked_entity
	
	# 2. Limpiamos la variable global inmediatamente
	hooked_entity = null 
	
	# 3. Comprobamos que la variable local siga siendo válida
	if entity_to_release != null and is_instance_valid(entity_to_release):
		if entity_to_release.has_method("set_hooked"):
			entity_to_release.set_hooked(false)
			
		# 4. Si es un enemigo, que compruebe si pisó un consumible al ser soltado
		if entity_to_release.is_in_group("Enemy"):
			if entity_to_release.has_method("consume_items_on_tile"):
				entity_to_release.consume_items_on_tile()
	
	# 5. Iniciar animación de retracción y bloquear
	is_locked = true
	await retract_all_animated()
	
	await get_tree().create_timer(0.15).timeout
	get_parent().player_action_completed.emit()
	
	# 6. Desbloquear al final
	is_locked = false
	get_parent().is_action_locked = false

func retract_all_animated() -> void:
	while path.size() > 0:
		path.pop_back()
		queue_redraw()
		await get_tree().create_timer(0.08).timeout
	
	selected_entity = null
	queue_redraw()
	
	# Limpiar el anclaje
	anchor_direction = Vector2.ZERO




# Mueve al enemigo enganchado exactamente a la punta del gancho
func _sync_hooked_enemy() -> void:
	if hooked_entity == null or not is_instance_valid(hooked_entity):
		return
	
	# Verificar que el nodo Hook aún existe y está en el árbol
	if not is_inside_tree():
		return
	
	# Si el path está vacío, no hacer nada
	if path.size() == 0:
		return
	
	var target_pos = get_end_position()
	
	# Redondear al grid
	var grid_aligned_pos = Vector2(
		floor(target_pos.x / TILE_SIZE) * TILE_SIZE + TILE_SIZE / 2.0,
		floor(target_pos.y / TILE_SIZE) * TILE_SIZE + TILE_SIZE / 2.0
	)
	
	# Verificar que get_world_2d() no sea null
	var world = get_world_2d()
	if world == null:
		return
	
	var space_state = world.direct_space_state
	if space_state == null:
		return
	
	var query = PhysicsPointQueryParameters2D.new()
	query.position = grid_aligned_pos
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = 1
	
	var hits = space_state.intersect_point(query, 16)
	var is_blocked = false
	
	for hit in hits:
		var collider = hit.get("collider")
		if collider is Node:
			if collider.is_in_group("Wall"):
				is_blocked = true
				break
			if collider.is_in_group("Enemy") and collider != hooked_entity:
				is_blocked = true
				break
			# Bloquear si hay otra piedra o consumible
			if collider.is_in_group("Rock") and collider != hooked_entity:
				is_blocked = true
				break
			# Bloquear si hay otro objeto en la casilla (excepto el enganchado)
			if (collider.is_in_group("MinimapCoin") or collider.is_in_group("MinimapHeart") or collider.is_in_group("MinimapKey")) and collider != hooked_entity:
				is_blocked = true
				break
	
	if not is_blocked:
		hooked_entity.global_position = grid_aligned_pos
	
	queue_redraw()

func get_end_position() -> Vector2:
	var pos = Vector2.ZERO
	for dir in path:
		pos += dir * TILE_SIZE
	return get_parent().global_position + pos

func is_tile_occupied(global_pos: Vector2) -> bool:
	var current_pos = get_parent().global_position
	for dir in path:
		current_pos += dir * TILE_SIZE
		if current_pos.distance_to(global_pos) < 1.0:
			return true
	return false

func _draw() -> void:
	# Dibujar tile del enemigo seleccionado (amarillo)
	if selected_entity != null and is_instance_valid(selected_entity):
		var tile_corner = Vector2(
			floor(selected_entity.global_position.x / TILE_SIZE) * TILE_SIZE,
			floor(selected_entity.global_position.y / TILE_SIZE) * TILE_SIZE
		)
		var local_pos = to_local(tile_corner)
		draw_rect(Rect2(local_pos, Vector2(TILE_SIZE, TILE_SIZE)), Color(1.0, 0.85, 0.0, 0.4), true)
	
	# Dibujar tile del enemigo enganchado (naranja)
	if hooked_entity != null and is_instance_valid(hooked_entity):
		var tile_corner = Vector2(
			floor(hooked_entity.global_position.x / TILE_SIZE) * TILE_SIZE,
			floor(hooked_entity.global_position.y / TILE_SIZE) * TILE_SIZE
		)
		var local_pos = to_local(tile_corner)
		draw_rect(Rect2(local_pos, Vector2(TILE_SIZE, TILE_SIZE)), Color(1.0, 0.5, 0.0, 0.7), true)
	
	# Dibujar el gancho
	if anchor_is_hooked:
		var anchor_local = to_local(anchor_world_position)
		draw_line(Vector2.ZERO, anchor_local, Color.YELLOW, 4.0)
		draw_circle(anchor_local, 6.0, Color.ORANGE)
	else:
		var current_pos = Vector2.ZERO

		for dir in path:
			var next_pos = current_pos + dir * TILE_SIZE
			draw_line(current_pos, next_pos, Color.YELLOW, 4.0)
			draw_circle(next_pos, 6.0, Color.ORANGE)
			current_pos = next_pos


func _would_self_intersect(direction: Vector2) -> bool:
	var points: Array[Vector2] = [Vector2.ZERO]
	var current := Vector2.ZERO

	# Reconstruir los puntos de la trayectoria existente
	for step in path:
		current += step
		points.append(current)

	var new_start := current
	var new_end := current + direction

	# Comprobar si el nuevo segmento cruza segmentos anteriores
	for i in range(points.size() - 1):

		# Ignorar el último segmento porque comparte el punto de inicio
		if i == points.size() - 2:
			continue

		if _segments_intersect(
			new_start,
			new_end,
			points[i],
			points[i + 1]
		):
			return true

	return false


func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var o1 = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	var o2 = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
	var o3 = (d.x - c.x) * (a.y - c.y) - (d.y - c.y) * (a.x - c.x)
	var o4 = (d.x - c.x) * (b.y - c.y) - (d.y - c.y) * (b.y - c.y)

	if ((o1 > 0 and o2 < 0) or (o1 < 0 and o2 > 0)) and \
	   ((o3 > 0 and o4 < 0) or (o3 < 0 and o4 > 0)):
		return true

	return false
