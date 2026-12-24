extends Area2D

const TILE_SIZE := 48
const HIGHLIGHT_DURATION := 1.5

@export var anchor_enabled: bool = true
@export var anchor_name: String = "Anclaje"

@onready var anchor_sprite: Sprite2D = $Sprite2D

var highlight_material: ShaderMaterial
var highlight_time: float = 0.0
var grid_highlight_enabled: bool = false


func _ready() -> void:
	setup_highlight_shader()


func _process(delta: float) -> void:
	if not grid_highlight_enabled:
		return

	highlight_time += delta

	var progress := fposmod(
		highlight_time / HIGHLIGHT_DURATION,
		1.0
	)

	var sweep_position: float = lerp(-0.4, 2.4, progress)

	highlight_material.set_shader_parameter(
		"sweep_position",
		sweep_position
	)


func setup_highlight_shader() -> void:
	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

uniform bool highlight_enabled = false;
uniform float sweep_position = -0.4;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;

	if (highlight_enabled) {
		// Recorrido diagonal del brillo.
		float diagonal = UV.x + UV.y;

		float band = 1.0 - smoothstep(
			0.0,
			0.18,
			abs(diagonal - sweep_position)
		);

		// Destello dorado.
		vec3 highlight_color = vec3(1.0, 0.88, 0.48);

		tex.rgb = mix(
			tex.rgb,
			highlight_color,
			band * 0.9
		);
	}

	COLOR = tex;
}
"""

	highlight_material = ShaderMaterial.new()
	highlight_material.shader = shader


func set_grid_highlight_enabled(enabled: bool) -> void:
	if not anchor_enabled:
		enabled = false

	if grid_highlight_enabled == enabled:
		return

	grid_highlight_enabled = enabled

	if enabled:
		highlight_time = 0.0
		anchor_sprite.material = highlight_material

		highlight_material.set_shader_parameter(
			"highlight_enabled",
			true
		)
	else:
		anchor_sprite.material = null
		highlight_time = 0.0

func can_be_used() -> bool:
	return anchor_enabled


func get_grid_position() -> Vector2:
	var grid := get_tree().current_scene.get_node_or_null("Ground") as TileMapLayer

	if grid == null:
		return global_position

	var cell := grid.local_to_map(grid.to_local(global_position))

	return grid.to_global(grid.map_to_local(cell))


func get_grid_cell() -> Vector2i:
	var grid := get_tree().current_scene.get_node_or_null("Ground") as TileMapLayer

	if grid == null:
		return Vector2i.ZERO

	return grid.local_to_map(grid.to_local(global_position))
