extends CanvasLayer

var overlay: ColorRect


func _ready() -> void:
	layer = 100

	overlay = ColorRect.new()
	overlay.color = Color.WHITE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.modulate.a = 0.0

	add_child(overlay)


func fade_to_white(duration: float = 0.4) -> void:
	overlay.visible = true

	var tween = create_tween()
	tween.tween_property(overlay, "modulate:a", 1.0, duration)

	await tween.finished


func fade_from_white(duration: float = 0.8) -> void:
	var tween = create_tween()
	tween.tween_property(overlay, "modulate:a", 0.0, duration)

	await tween.finished

	overlay.visible = false
