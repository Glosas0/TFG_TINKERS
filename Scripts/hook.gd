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

var selected_anchor_node: Area2D = null

var anchor_is_hooked: bool = false
var anchor_world_position: Vector2 = Vector2.ZERO
var canopy_target_cell: Vector2i = Vector2i(-1, -1)

var is_anchor_climbing: bool = false
var anchor_climb_points: Array[Vector2] = []
var anchor_climb_progress: float = 0.0

func get_world_layer(layer_name: String) -> TileMapLayer:
	var world = get_tree().current_scene
	if world == null:
		return null

	return world.get_node_or_null(layer_name) as TileMapLayer

func get_grid_cell_center(world_position: Vector2) -> Vector2:
	var ground = get_world_layer("Ground")

	if ground == null:
		return world_position

	var cell = ground.local_to_map(
		ground.to_local(world_position)
	)

	return ground.to_global(
		ground.map_to_local(cell)
	)


func _ready() -> void:
	print("Hook listo")

	var stairs = get_world_layer("Stairs")

	if stairs:
		for cell in stairs.get_used_cells():
			var tile_data = stairs.get_cell_tile_data(cell)

			if tile_data and tile_data.get_custom_data("HookAnchor") == true:
				print("ANCLAJE ENCONTRADO EN STAIRS: ", cell)
				

func play_hook_segment_sound() -> void:
	$HookSegmentSound.play()


func add_hook_segment(direction: Vector2) -> void:
	path.append(direction)
	play_hook_extend_sound()


func remove_hook_segment() -> void:
	if path.is_empty():
		return

	path.pop_back()
	play_hook_segment_sound()


func play_hook_extend_sound() -> void:
	$HookExtendSound.play()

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
		is_locked = true

		while path.size() > 0:
			remove_hook_segment()
			queue_redraw()
			await get_tree().create_timer(0.08).timeout

		selected_entity = null

		# Cancelar cualquier anclaje seleccionado.
		has_selected_anchor = false
		selected_anchor_cell = Vector2i(-1, -1)
		selected_anchor_is_canopy = false

		# Limpiar el estado visual del anclaje.
		anchor_is_hooked = false
		anchor_world_position = Vector2.ZERO

		queue_redraw()

		is_locked = false
		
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

	# Impedir que el gancho atraviese a Mila,
	# vuelva sobre su trayectoria o se cruce consigo mismo.
	if _would_self_intersect(direction):
		return

	# Comprobar si la siguiente casilla contiene un anclaje.
	var anchor := find_anchor_at_position(end_pos)

	if anchor != null:
		selected_anchor_node = anchor
		has_selected_anchor = true

		add_hook_segment(direction)
		queue_redraw()
		return
	

	
	var stairs = get_world_layer("Stairs")
	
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
		
		var canopy = get_world_layer("Canopy")

		# Primero comprobar los anclajes de Stairs.
		if stairs:
			var local_pos = stairs.to_local(end_pos)
			var cell = stairs.local_to_map(local_pos)
			var tile_data = stairs.get_cell_tile_data(cell)
			
			if tile_data and tile_data.get_custom_data("HookAnchor") == true:
				selected_anchor_cell = cell
				selected_anchor_is_canopy = false
				has_selected_anchor = true

				add_hook_segment(direction)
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

				add_hook_segment(direction)
				queue_redraw()
				print("Anclaje de Canopy detectado: ", cell)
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
			add_hook_segment(direction)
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
						add_hook_segment(direction)
						queue_redraw()
						print("Tronco atravesado. El anclaje está delante: ", next_cell)
						return

				# Cualquier otra pared sigue bloqueando el gancho.
				return

			# Seleccionar objetivos normales
			if collider.is_in_group("Enemy") or collider.is_in_group("MinimapCoin") or collider.is_in_group("MinimapHeart") or collider.is_in_group("MinimapKey") or collider.is_in_group("Rock"):
				selected_entity = collider
				selected_entity_position = collider.global_position
				add_hook_segment(direction)
				queue_redraw()
				return
		
	add_hook_segment(direction)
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
	
	remove_hook_segment()
	
	# Si retrocedemos desde un anclaje, cancelar su selección.
	if has_selected_anchor or selected_anchor_node != null:
		has_selected_anchor = false
		selected_anchor_cell = Vector2i(-1, -1)
		selected_anchor_is_canopy = false
		selected_anchor_node = null
		
	
	if selected_entity != null and not is_hook_reaching_entity(selected_entity):
		selected_entity = null
		
	if path.is_empty():
		selected_anchor_node = null
		has_selected_anchor = false

	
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
	
	# Nuevo sistema de anclajes.
	if selected_anchor_node != null:
		if is_instance_valid(selected_anchor_node):
			await move_to_marker_anchor()
			return

		selected_anchor_node = null

	# Compatibilidad temporal con los anclajes antiguos de Dungeon.
	if has_selected_anchor:
		var anchor_layer = get_world_layer(
			"Canopy" if selected_anchor_is_canopy else "Stairs"
		)

		if anchor_layer == null:
			return

		var hook_end = get_end_position()
		var hook_end_cell = anchor_layer.local_to_map(
			anchor_layer.to_local(hook_end)
		)

		if hook_end_cell != selected_anchor_cell:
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

	var stairs = get_world_layer("Stairs")
	var canopy = get_world_layer("Canopy")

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

	# Consumir energía por utilizar el gancho.
	Global.consume_energy(5)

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
	is_anchor_climbing = true
	has_selected_anchor = false

	queue_redraw()

	# Subir a Mila progresivamente, recogiendo el gancho.
	var start_position = player.global_position
	var distance = start_position.distance_to(target_position)
	var steps = maxi(1, ceili(distance / TILE_SIZE))
	var step_duration = 0.12

	for i in range(1, steps + 1):
		var next_position = start_position.lerp(
			target_position,
			float(i) / float(steps)
		)

		var tween = create_tween()
		tween.set_trans(Tween.TRANS_LINEAR)
		tween.set_ease(Tween.EASE_IN_OUT)

		tween.tween_property(
			player,
			"global_position",
			next_position,
			step_duration
		)

		# Actualizar la cuerda durante el movimiento.
		tween.parallel().tween_method(
			_refresh_hook_drawing,
			0.0,
			1.0,
			step_duration
		)

		await tween.finished
		play_hook_segment_sound()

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
	is_anchor_climbing = false

	queue_redraw()

	await get_tree().create_timer(0.15).timeout

	# Procesar el turno de los enemigos.
	await player.finish_player_turn()

	is_locked = false
	
func attract_selected_enemy() -> void:
	if selected_entity == null or not is_instance_valid(selected_entity):
		return
		
	var was_attracting_enemy: bool = selected_entity.is_in_group("Enemy")
	var attracted_enemy_name := ""

	if was_attracting_enemy:
		attracted_enemy_name = selected_entity.enemy_display_name
		
	if not is_hook_reaching_entity(selected_entity):
		return
	
	if is_locked:
		return
	
	Global.consume_energy(5)
	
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
		remove_hook_segment()
		if not is_inside_tree(): break
		if hooked_entity != null and is_instance_valid(hooked_entity):
			_sync_hooked_enemy()
		queue_redraw()
		await get_tree().create_timer(0.08).timeout
	
	# Fase 2: Retraer el resto del gancho
	while path.size() > 0:
		remove_hook_segment()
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
	
	if was_attracting_enemy:
		DialogueManager.show_notification(
			(
				"[color=#f2d75c][b]Mila[/b][/color] ha atraído a "
				+ "[color=#e69b45][b]%s[/b][/color] con su gancho."
			) % attracted_enemy_name,
			1.8
		)
	
	# Procesar el turno de los enemigos.
	await get_parent().finish_player_turn()

	# Desbloquear el gancho.
	is_locked = false


func _collect_item(item: Node2D) -> void:
	if not is_instance_valid(item):
		return

	var player = get_parent()

	if item.is_in_group("MinimapKey"):
		player.set("has_key", true)

		DialogueManager.show_notification(
			"[color=#f2d75c][b]Mila[/b][/color] ha recogido una llave.",
			1.8
		)

		print("¡Llave recogida con el gancho!")

	
	elif item.is_in_group("MinimapHeart"):
		match item.herb_type:
			0: # SIMPLE
				Global.use_simple_herb()
				DialogueManager.show_notification(
					"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
					+ "[color=#75d878][b]hierba sencilla[/b][/color] con el gancho.",
					1.8
				)

			1: # GOOD
				Global.use_good_herb()
				DialogueManager.show_notification(
					"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
					+ "[color=#75d878][b]buena hierba[/b][/color] con el gancho.",
					1.8
				)

			2: # EXCEPTIONAL
				Global.use_exceptional_herb()
				DialogueManager.show_notification(
					"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
					+ "[color=#75d878][b]hierba excepcional[/b][/color] con el gancho.",
					1.8
				)


	elif item.is_in_group("MinimapCoin"):
		Global.coins += 1

		DialogueManager.show_notification(
			"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
			+ "[color=#f2d75c][b]moneda[/b][/color].",
			1.8
		)

		print("¡Moneda recogida con el gancho!")

	item.queue_free()


func release_enemy() -> void:
	if is_locked:
		return
	
	if hooked_entity == null:
		return
		
	# Consumir 5 puntos por soltar cualquier entidad u objeto.
	Global.consume_energy(5)
	
	# BLOQUEAR INPUTS
	get_parent().is_action_locked = true
	
	# 1. Guardamos la referencia en una variable local
	var entity_to_release = hooked_entity
	
	var released_enemy_name := ""
	var was_releasing_enemy := entity_to_release.is_in_group("Enemy")
	var was_releasing_rock := entity_to_release.is_in_group("Rock")

	if was_releasing_enemy:
		released_enemy_name = entity_to_release.enemy_display_name
	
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

	if was_releasing_enemy:
		DialogueManager.show_notification(
			(
				"[color=#f2d75c][b]Mila[/b][/color] ha desplazado a "
				+ "[color=#e69b45][b]%s[/b][/color] con su gancho."
			) % released_enemy_name,
			1.8
		)
	elif was_releasing_rock:
		DialogueManager.show_notification(
			"[color=#f2d75c][b]Mila[/b][/color] ha desplazado una "
			+ "[color=#a9b0b8][b]roca[/b][/color] con su gancho.",
			1.8
		)
	elif entity_to_release.is_in_group("MinimapHeart"):
		var herb_name := "hierba"

		match entity_to_release.herb_type:
			0:
				herb_name = "hierba sencilla"
			1:
				herb_name = "buena hierba"
			2:
				herb_name = "hierba excepcional"

		DialogueManager.show_notification(
			(
				"[color=#f2d75c][b]Mila[/b][/color] ha desplazado una "
				+ "[color=#75d878][b]%s[/b][/color] con su gancho."
			) % herb_name,
			1.0
		)
		
	# Procesar el turno de los enemigos.
	await get_parent().finish_player_turn()

	# Desbloquear el gancho.
	is_locked = false

func retract_all_animated() -> void:
	while path.size() > 0:
		remove_hook_segment()
		queue_redraw()
		await get_tree().create_timer(0.08).timeout

	selected_entity = null
	queue_redraw()

	# Limpiar el anclaje.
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
	
	# Ajustar al centro real de la casilla.
	var grid_aligned_pos = get_grid_cell_center(target_pos)
	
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

	var player_center = get_grid_cell_center(
		get_parent().global_position
	)

	return player_center + pos

func is_tile_occupied(global_pos: Vector2) -> bool:
	var current_pos = get_parent().global_position
	for dir in path:
		current_pos += dir * TILE_SIZE
		if current_pos.distance_to(global_pos) < 1.0:
			return true
	return false

func _draw() -> void:
	# Actualizar el recuadro del anclaje en su nodo independiente.
	var selection_highlight := get_node_or_null("SelectionHighlight")

	if selection_highlight != null:
		selection_highlight.queue_redraw()

	
	# Dibujar tile del enemigo seleccionado (amarillo).
	

	# Obtener el centro de la casilla de Mila.
	var player_center = get_grid_cell_center(
		get_parent().global_position
	)

	# El origen del gancho siempre será el centro
	# de la casilla actual de Mila.
	var start_local = to_local(player_center)
	
	
	# RECUADRO NARANJA: entidad enganchada.
	# Se dibuja desde Hook para que quede por encima de los objetos.
	if hooked_entity != null and is_instance_valid(hooked_entity):
		var hooked_corner := Vector2(
			floor(hooked_entity.global_position.x / TILE_SIZE) * TILE_SIZE,
			floor(hooked_entity.global_position.y / TILE_SIZE) * TILE_SIZE
		)

		draw_rect(
			Rect2(
				to_local(hooked_corner),
				Vector2(TILE_SIZE, TILE_SIZE)
			),
			Color(1.0, 0.224, 0.0, 0.702),
			true
		)
	

	# Obtener todos los puntos del gancho.
	var hook_points: Array[Vector2] = [start_local]

	if is_anchor_climbing:
		for point in anchor_climb_points:
			hook_points.append(to_local(point))

	elif anchor_is_hooked:
		hook_points.append(to_local(anchor_world_position))

	else:
		var current_pos = start_local

		for dir in path:
			current_pos += dir * TILE_SIZE
			hook_points.append(current_pos)

	# PRIMERA CAPA: sombras de los remaches.
	for i in range(1, hook_points.size()):
		draw_metal_shadow(hook_points[i])

	# SEGUNDA CAPA: segmentos de cinta métrica.
	for i in range(hook_points.size() - 1):
		draw_measuring_tape(hook_points[i], hook_points[i + 1])

	# TERCERA CAPA: remaches metálicos.
	for i in range(1, hook_points.size()):
		draw_metal_circle(hook_points[i])

func draw_measuring_tape(start: Vector2, finish: Vector2) -> void:
	var direction = (finish - start).normalized()
	var perpendicular = Vector2(-direction.y, direction.x)
	var length = start.distance_to(finish)

	# Cuerpo oscuro de la cinta.
	draw_line(start, finish, Color(0.12, 0.10, 0.06), 8.0)

	# Cuerpo amarillo.
	draw_line(start, finish, Color(0.912, 0.808, 0.469, 1.0), 5.0)

	# Marcas de medición.
	var marks = int(length / 6.0)

	for i in range(marks + 1):
		var distance = minf(i * 6.0, length)
		var point = start + direction * distance

		var mark_length = 3.0

		# Marca más larga al completar cada casilla.
		if i % 8 == 0:
			mark_length = 7.0

		draw_line(
			point - perpendicular * (mark_length / 2.0),
			point + perpendicular * (mark_length / 2.0),
			Color(0.20, 0.13, 0.04),
			1.5
		)
		

func draw_metal_shadow(center: Vector2, radius: float = 6.0) -> void:
	draw_circle(
		center + Vector2(1, 1),
		radius + 1,
		Color(0.12, 0.10, 0.08)
	)

func draw_metal_circle(center: Vector2, radius: float = 6.0) -> void:

	# Contorno metálico oscuro.
	draw_circle(center, radius, Color(0.18, 0.20, 0.22))

	# Superficie metálica.
	draw_circle(center, radius - 1.5, Color(0.65, 0.68, 0.70))

	# Centro metálico más oscuro.
	draw_circle(center, radius - 3.0, Color(0.38, 0.42, 0.45))

	# Brillo superior izquierdo.
	draw_circle(center + Vector2(-1.5, -1.5), 1.5, Color(0.95, 0.96, 0.88))
	
	

func _refresh_hook_drawing(_value: float) -> void:
	queue_redraw()

	var selection_highlight := get_node_or_null("SelectionHighlight")

	if selection_highlight != null:
		selection_highlight.queue_redraw()


func _would_self_intersect(direction: Vector2) -> bool:
	var points: Array[Vector2] = [Vector2.ZERO]
	var current := Vector2.ZERO

	# Reconstruir todos los puntos de la trayectoria.
	for step in path:
		current += step
		points.append(current)

	var new_start := current
	var new_end := current + direction

	# Impedir volver a una casilla ya ocupada,
	# incluida la posición inicial de Mila.
	for point in points:
		if new_end.distance_squared_to(point) < 0.0001:
			return true

	# Comprobar cruces con los segmentos anteriores.
	# Ignoramos el último porque comparte el inicio
	# con el nuevo segmento.
	for i in range(maxi(0, points.size() - 2)):
		if _segments_intersect(
			new_start,
			new_end,
			points[i],
			points[i + 1]
		):
			return true

	return false


func _segments_intersect(
	a: Vector2,
	b: Vector2,
	c: Vector2,
	d: Vector2
) -> bool:
	const EPSILON := 0.0001

	var o1 = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	var o2 = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
	var o3 = (d.x - c.x) * (a.y - c.y) - (d.y - c.y) * (a.x - c.x)
	var o4 = (d.x - c.x) * (b.y - c.y) - (d.y - c.y) * (b.x - c.x)

	# Cruce normal.
	if (
		((o1 > EPSILON and o2 < -EPSILON) or
		(o1 < -EPSILON and o2 > EPSILON))
		and
		((o3 > EPSILON and o4 < -EPSILON) or
		(o3 < -EPSILON and o4 > EPSILON))
	):
		return true

	# Comprobar también contactos y solapamientos.
	if abs(o1) <= EPSILON and _point_on_segment(c, a, b):
		return true

	if abs(o2) <= EPSILON and _point_on_segment(d, a, b):
		return true

	if abs(o3) <= EPSILON and _point_on_segment(a, c, d):
		return true

	if abs(o4) <= EPSILON and _point_on_segment(b, c, d):
		return true

	return false


func _point_on_segment(
	point: Vector2,
	a: Vector2,
	b: Vector2
) -> bool:
	const EPSILON := 0.0001

	return (
		point.x >= minf(a.x, b.x) - EPSILON
		and point.x <= maxf(a.x, b.x) + EPSILON
		and point.y >= minf(a.y, b.y) - EPSILON
		and point.y <= maxf(a.y, b.y) + EPSILON
	)


func get_anchors_layer() -> Node2D:
	var world := get_tree().current_scene

	if world == null:
		return null

	return world.get_node_or_null("Anchors") as Node2D


func find_anchor_at_position(world_position: Vector2) -> Area2D:
	var anchors := get_anchors_layer()

	if anchors == null:
		return null

	var ground := get_world_layer("Ground") as TileMapLayer

	if ground == null:
		return null

	var target_cell: Vector2i = ground.local_to_map(
		ground.to_local(world_position)
	)

	for anchor in anchors.get_children():
		if not anchor is Area2D:
			continue

		if not anchor.has_method("can_be_used"):
			continue

		if not anchor.can_be_used():
			continue

		if not anchor.has_method("get_grid_cell"):
			continue

		if anchor.get_grid_cell() == target_cell:
			return anchor

	return null




func _refresh_anchor_climb(value: float) -> void:
	anchor_climb_progress = value
	queue_redraw()


func move_to_marker_anchor() -> void:
	if is_locked:
		return

	if selected_anchor_node == null:
		return

	if not is_instance_valid(selected_anchor_node):
		selected_anchor_node = null
		return

	var player := get_parent() as CharacterBody2D

	if player == null or path.is_empty():
		return

	var final_facing_direction: Vector2 = path.back()
	
	Global.consume_energy(5)
	
	is_locked = true
	player.is_action_locked = true
	is_anchor_climbing = true

	var player_cell_center := get_grid_cell_center(player.global_position)
	var player_offset := player.global_position - player_cell_center

	# La última dirección indica dónde está el anclaje.
	# Mila debe terminar mirando en esa dirección.
	player.facing_direction = path[path.size() - 1]

	anchor_climb_points.clear()

	var current_position := player_cell_center

	for direction in path:
		current_position += direction * TILE_SIZE
		anchor_climb_points.append(current_position)

	# IMPORTANTE:
	# Mientras quede una sola posición, es la casilla del anclaje.
	# No permitimos que Mila avance hasta ella.
	while anchor_climb_points.size() > 1:

		if not is_instance_valid(player):
			break

		var next_point: Vector2 = anchor_climb_points[0]
		var target_position := next_point + player_offset

		anchor_climb_progress = 0.0

		var tween := create_tween()
		tween.set_trans(Tween.TRANS_LINEAR)
		tween.set_ease(Tween.EASE_IN_OUT)

		tween.tween_property(
			player,
			"global_position",
			target_position,
			0.12
		)

		tween.parallel().tween_method(
			_refresh_anchor_climb,
			0.0,
			1.0,
			0.12
		)

		await tween.finished

		if not is_instance_valid(player):
			break

		anchor_climb_points.pop_front()
		play_hook_segment_sound()
		queue_redraw()

	anchor_climb_points.clear()
	path.clear()
	
	# Mila termina mirando hacia el anclaje.
	player.facing_direction = final_facing_direction
	player.update_animation(final_facing_direction)

	is_anchor_climbing = false
	anchor_climb_progress = 0.0
	selected_anchor_node = null
	has_selected_anchor = false

	queue_redraw()

	if is_instance_valid(player):
		await player.finish_player_turn()

	is_locked = false
