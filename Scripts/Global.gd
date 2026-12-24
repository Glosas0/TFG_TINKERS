extends Node

signal health_changed(current_health: int, maximum_health: int)
signal item_progress_changed

var max_health: int = 16
var health: int = max_health

# Energía (hambre)
var max_energy: float = 100.0
var energy: float = 100.0
var energy_fraction: float = 0.0
var energy_system_enabled: bool = true

signal energy_changed(current_energy: float, maximum_energy: float)

var turns_without_energy: int = 0


var coins: int = 0

# Estadísticas de combate de Mila.
var attack_power: int = 1
var defense: int = 1

var level: int = 1
var current_floor: int = 1

var experience: int = 0

signal experience_changed(current_experience: int, required_experience: int)
signal level_up_occurred(new_level: int)

@onready var level_up_sound: AudioStreamPlayer = AudioStreamPlayer.new()

var dungeon_seed: int = 573957

var turns_since_regen: int = 0

var run_result: String = ""

# Estadísticas de la partida actual.
var enemies_defeated: int = 0

var simple_herbs_consumed: int = 0
var good_herbs_consumed: int = 0
var exceptional_herbs_consumed: int = 0

var damage_dealt: int = 0
var damage_received: int = 0

var total_turns: int = 0
var highest_floor_reached: int = 1

const TOTAL_FLOORS: int = 11


var player_facing_direction: Vector2 = Vector2.DOWN
var has_saved_player_direction: bool = false

# Progreso permanente de los objetos de la llave.
var has_wood_piece: bool = false
var has_metal_piece: bool = false
var has_magic_feather: bool = false
var has_magic_key: bool = false


# Progreso permanente de la historia.
var mountain_victory_completed: bool = false
var emerald_permission_granted: bool = false

@export var testing_mode: bool = true
const PROGRESS_PATH := "user://progress.cfg"
const TESTING_MODE := false

func _ready() -> void:
	load_progress()
	
	level_up_sound.stream = preload(
		"res://Assets/Ninja Adventure - Asset Pack/Audio/Jingles/Secret3.wav"
	)
	level_up_sound.volume_db = -18.0
	add_child(level_up_sound)
	
func recover_health(amount: int) -> void:
	var previous_health = health

	health = min(health + amount, max_health)

	if health != previous_health:
		health_changed.emit(health, max_health)

func increase_max_health(amount: int, restore_current: bool = false) -> void:
	max_health += amount

	if restore_current:
		health += amount

	health_changed.emit(health, max_health)
	
	
# ==================================================
# SISTEMA DE ENERGÍA
# ==================================================

func consume_energy(amount: float) -> void:
	
	if not energy_system_enabled:
		return
	
	
	if amount <= 0.0 or energy <= 0.0:
		return

	energy_fraction += amount

	while energy_fraction >= 1.0:
		energy_fraction -= 1.0
		energy = maxf(0.0, energy - 1.0)

	energy_changed.emit(energy, max_energy)

	print("⚡ Energía: ", int(energy), "/", int(max_energy))

func restore_energy(amount: float) -> void:
	
	if not energy_system_enabled:
		return
	
	if amount <= 0.0:
		return

	energy = minf(max_energy, energy + amount)
	

	if energy > 0.0:
		turns_without_energy = 0

	energy_changed.emit(energy, max_energy)

	print("⚡ Energía recuperada: ", int(energy), "/", int(max_energy))

func process_hunger_turn() -> void:
	if energy > 0:
		turns_without_energy = 0
		return

	turns_without_energy += 1

	print("⚠️ ¡Mila está agotada! Pierde 1 PS.")

	var players := get_tree().get_nodes_in_group("Player")

	if players.is_empty():
		return

	var player = players[0]

	if is_instance_valid(player) and player.has_method("take_damage"):
		player.call_deferred("take_damage", 1, "Agotamiento")


func reset_energy() -> void:
	energy = max_energy
	turns_without_energy = 0
	energy_changed.emit(energy, max_energy)

func level_up() -> void:
	level += 1

	# Aumentar vida máxima y recuperar los puntos adicionales.
	increase_max_health(8, true)

	# Mejorar las estadísticas de combate.
	attack_power += 1
	defense += 1

	print("Nuevas estadísticas de Mila:")
	print("Ataque: ", attack_power)
	print("Defensa: ", defense)
	print("Vida máxima: ", max_health)

# Experiencia necesaria para alcanzar el siguiente nivel.
func get_experience_required() -> int:
	return 100 + (level - 1) * 50


# Añadir experiencia a Mila.
func gain_experience(amount: int) -> void:
	if amount <= 0:
		return

	experience += amount

	print("Mila obtiene ", amount, " XP.")

	# Comprobar si puede subir uno o varios niveles.
	while experience >= get_experience_required():
		experience -= get_experience_required()

		level_up()
		
		level_up_sound.play()

		print("¡Mila ha subido al nivel ", level, "!")

		level_up_occurred.emit(level)

		DialogueManager.show_notification(
			"[color=#f2d75c][b]¡Mila ha subido al nivel %d![/b][/color]" % level,
			2.0,
			false
		)
		
		# Esperar antes de mostrar la segunda notificación.
		await get_tree().create_timer(2.0).timeout
		
		DialogueManager.show_notification(
			"[color=#75e68a][b]¡Estadísticas mejoradas![/b][/color]\n"
			+ "[color=#f2d75c]+8 PS máximos[/color]  "
			+ "[color=#e69b45]+1 Ataque[/color]  "
			+ "[color=#70bfff]+1 Defensa[/color]",
			2.5,
			false
		)

	experience_changed.emit(experience, get_experience_required())

	print(
		"Experiencia: ",
		experience,
		"/",
		get_experience_required()
	)


func register_turn() -> void:
	total_turns += 1

	# Sin energía, Mila no recupera vida naturalmente.
	if energy <= 0:
		turns_since_regen = 0
		process_hunger_turn()
		return

	turns_since_regen += 1

	if turns_since_regen >= 5:
		turns_since_regen = 0
		recover_health(1)

# --- ESTADÍSTICAS DE COMBATE ---

func register_enemy_defeated() -> void:
	enemies_defeated += 1


func register_damage_dealt(amount: int) -> void:
	damage_dealt += amount


func register_damage_received(amount: int) -> void:
	damage_received += amount


# --- ESTADÍSTICAS DE PARTIDA ---

func register_floor_reached(floor_number: int) -> void:
	current_floor = floor_number
	highest_floor_reached = max(highest_floor_reached, floor_number)


# --- PROGRESO DE LA HISTORIA ---

func register_mountain_victory() -> void:
	if mountain_victory_completed:
		return

	mountain_victory_completed = true
	save_progress()

	print("Mila ha completado la aventura de la Montaña Nubosa.")


func grant_emerald_permission() -> void:
	if emerald_permission_granted:
		return

	emerald_permission_granted = true
	save_progress()

	print("El Señor del Bosque ha concedido permiso para llevarse la Gema Esmeralda.")


func reset_statistics() -> void:
	enemies_defeated = 0

	simple_herbs_consumed = 0
	good_herbs_consumed = 0
	exceptional_herbs_consumed = 0

	damage_dealt = 0
	damage_received = 0

	total_turns = 0
	highest_floor_reached = 1


func use_simple_herb() -> void:
	simple_herbs_consumed += 1

	if health == max_health:
		increase_max_health(2)
	else:
		recover_health(5)
	
	restore_energy(10)


func use_good_herb() -> void:
	good_herbs_consumed += 1

	if health == max_health:
		increase_max_health(4)
	else:
		recover_health(15)
		restore_energy(25)


func use_exceptional_herb() -> void:
	exceptional_herbs_consumed += 1
	recover_health(max_health)
	restore_energy(50)

func reset_run() -> void:
	max_health = 16
	health = max_health
	coins = 0
	level = 1
	experience = 0
	
	energy = 100.0
	max_energy = 100.0
	energy_fraction = 0.0
	turns_without_energy = 0
	energy_changed.emit(energy, max_energy)
	
	attack_power = 1
	defense = 0
	
	current_floor = 1
	turns_since_regen = 0
	
	player_facing_direction = Vector2.DOWN
	has_saved_player_direction = false

	health_changed.emit(health, max_health)

	print("🔄 Partida reiniciada. Mila vuelve a sus valores iniciales.")
	

func collect_wood_piece() -> void:
	if has_wood_piece:
		return

	has_wood_piece = true
	check_magic_key()
	save_progress()
	item_progress_changed.emit()

	print("Mila ha conseguido la pieza de madera.")


func collect_metal_piece() -> void:
	if has_metal_piece:
		return

	has_metal_piece = true
	check_magic_key()
	save_progress()
	item_progress_changed.emit()

	print("Mila ha conseguido la pieza de metal.")


func collect_magic_feather() -> void:
	if has_magic_feather:
		return

	has_magic_feather = true
	check_magic_key()
	save_progress()
	item_progress_changed.emit()

	print("Mila ha conseguido la pluma mágica.")

func check_magic_key() -> void:
	if has_wood_piece and has_metal_piece and has_magic_feather:
		if not has_magic_key:
			has_magic_key = true

			print("RETUMBO: acceso a la mazmorra desbloqueado")

			show_key_unlock_notification()


func show_key_unlock_notification() -> void:
	await get_tree().create_timer(2.5).timeout

	DialogueManager.show_notification(
		"Parece que algo ha retumbado a lo lejos...",
		2.0
	)



func save_progress() -> void:
	var config := ConfigFile.new()

	# Reliquias y llave.
	config.set_value("items", "wood", has_wood_piece)
	config.set_value("items", "metal", has_metal_piece)
	config.set_value("items", "feather", has_magic_feather)
	config.set_value("items", "magic_key", has_magic_key)

	# Progreso permanente de la historia.
	config.set_value("story", "mountain_victory", mountain_victory_completed)
	config.set_value("story", "emerald_permission", emerald_permission_granted)

	var error := config.save(PROGRESS_PATH)

	if error != OK:
		push_error("No se pudo guardar el progreso.")
		
		
func load_progress() -> void:
	var config := ConfigFile.new()
	var error := config.load(PROGRESS_PATH)

	if error == OK:
		# Recuperar progreso de la historia.
		mountain_victory_completed = config.get_value(
			"story", "mountain_victory", false
		)

		emerald_permission_granted = config.get_value(
			"story", "emerald_permission", false
		)

	# Mantener el comportamiento de pruebas para las reliquias.
	if TESTING_MODE:
		has_wood_piece = false
		has_metal_piece = false
		has_magic_feather = false
		has_magic_key = false

		item_progress_changed.emit()
		return

	if error != OK:
		return

	has_wood_piece = config.get_value("items", "wood", false)
	has_metal_piece = config.get_value("items", "metal", false)
	has_magic_feather = config.get_value("items", "feather", false)
	has_magic_key = config.get_value("items", "magic_key", false)

	item_progress_changed.emit()


# ==================================================
# MENÚ PRINCIPAL: PARTIDA NUEVA / CONTINUAR
# ==================================================

func has_saved_progress() -> bool:
	return FileAccess.file_exists(PROGRESS_PATH)


func start_new_game() -> void:
	# Borrar el progreso anterior, si existe.
	if FileAccess.file_exists(PROGRESS_PATH):
		var path := ProjectSettings.globalize_path(PROGRESS_PATH)
		var error := DirAccess.remove_absolute(path)

		if error != OK:
			push_error("No se pudo borrar el progreso anterior.")
			return

	# Reiniciar estadísticas y atributos de Mila.
	reset_run()
	reset_statistics()

	# Reiniciar las reliquias.
	has_wood_piece = false
	has_metal_piece = false
	has_magic_feather = false
	has_magic_key = false

	# Reiniciar el progreso de la historia.
	mountain_victory_completed = false
	emerald_permission_granted = false

	# Crear el nuevo archivo de progreso.
	save_progress()

	item_progress_changed.emit()

	print("🆕 Nueva partida iniciada.")


func continue_game() -> bool:
	if not has_saved_progress():
		push_warning("No existe ninguna partida guardada.")
		return false

	# Recuperar las reliquias y el progreso de la historia.
	load_progress()

	print("📂 Progreso recuperado. Continuando partida.")

	return true
