
extends Control

@onready var health_progress: TextureProgressBar = $HealthProgress
@onready var health_label: Label = $Casing/HealthLabel
@onready var level_label: Label = $"../LevelPanel/LevelLabel"
@onready var max_health_label: Label = $"../MaxHealthPanel/MaxHealthLabel"
@onready var casing: Control = $Casing

@onready var attack_label: Label = $"../AttackDefensePanel/AttackLabel"
@onready var defense_label: Label = $"../AttackDefensePanel/DefenseLabel"

var danger_icon: Node2D

const DANGER_THRESHOLD: float = 0.45
const BLINK_INTERVAL: float = 0.4
const DANGER_COLOR := Color("#ff4545")
const WARNING_COLOR := Color("#ffdf35")

var current_level: int = 1
var max_health: int = 16
var current_health: int = 16

var normal_ps_color: Color
var normal_health_color: Color

var danger_active: bool = false
var showing_warning: bool = false
var blink_timer: float = 0.0


func _ready() -> void:
	current_level = Global.level

	normal_ps_color = max_health_label.get_theme_color("font_color")
	normal_health_color = health_label.get_theme_color("font_color")

	create_danger_icon()

	update_health(Global.health, Global.max_health)
	update_combat_stats()

	Global.health_changed.connect(_on_global_health_changed)
	Global.level_up_occurred.connect(_on_level_up_occurred)

func _process(delta: float) -> void:
	if not danger_active:
		return

	blink_timer += delta

	if blink_timer >= BLINK_INTERVAL:
		blink_timer = 0.0
		showing_warning = not showing_warning

		health_label.visible = not showing_warning
		danger_icon.visible = showing_warning

func update_health(current: int, maximum: int) -> void:
	current_health = current
	max_health = maximum

	health_progress.min_value = 0
	health_progress.max_value = max_health
	health_progress.value = current_health

	level_label.text = "NIV.  " + str(Global.level)
	max_health_label.text = str(current_health) + "/" + str(max_health)

	update_danger_warning()


func update_danger_warning() -> void:
	var percentage := 1.0

	if max_health > 0:
		percentage = float(current_health) / float(max_health)

	var should_warn := percentage < DANGER_THRESHOLD

	danger_active = should_warn
	blink_timer = 0.0
	showing_warning = false

	# Al actualizar la vida, siempre volvemos a mostrar el número.
	health_label.text = str(current_health)
	health_label.show()

	# Ocultar siempre el icono antes de comprobar el estado.
	danger_icon.hide()

	if danger_active:
		max_health_label.add_theme_color_override(
			"font_color",
			DANGER_COLOR
		)
	else:
		max_health_label.add_theme_color_override(
			"font_color",
			normal_ps_color
		)


func create_danger_icon() -> void:
	danger_icon = Node2D.new()
	danger_icon.name = "PixelDangerIcon"
	danger_icon.z_index = 10

	# Contorno negro de la exclamación.
	var outline := Polygon2D.new()
	outline.color = Color.BLACK
	outline.polygon = PackedVector2Array([
		Vector2(2, 0),
		Vector2(8, 0),
		Vector2(7, 8),
		Vector2(3, 8)
	])
	danger_icon.add_child(outline)

	# Interior amarillo.
	var exclamation := Polygon2D.new()
	exclamation.color = Color("#ffdf35")
	exclamation.polygon = PackedVector2Array([
		Vector2(3, 1),
		Vector2(7, 1),
		Vector2(6, 7),
		Vector2(4, 7)
	])
	danger_icon.add_child(exclamation)

	# Contorno negro del punto.
	var dot_outline := ColorRect.new()
	dot_outline.position = Vector2(3, 8)
	dot_outline.size = Vector2(4, 4)
	dot_outline.color = Color.BLACK
	danger_icon.add_child(dot_outline)

	# Punto amarillo.
	var dot := ColorRect.new()
	dot.position = Vector2(4, 9)
	dot.size = Vector2(2, 2)
	dot.color = Color("#ffdf35")
	danger_icon.add_child(dot)

	casing.add_child(danger_icon)
	danger_icon.hide()

	# Centrar en el espacio del número.
	danger_icon.position = (
		health_label.position
		+ (health_label.size - Vector2(10, 12)) / 2.0
		+ Vector2(-1, 0)
	)

func _on_global_health_changed(current: int, maximum: int) -> void:
	update_health(current, maximum)
	
	
func update_combat_stats() -> void:
	attack_label.text = "ATQ  " + str(Global.attack_power)
	defense_label.text = "DEF  " + str(Global.defense)
	
	
func _on_level_up_occurred(_new_level: int) -> void:
	update_health(Global.health, Global.max_health)
	update_combat_stats()
