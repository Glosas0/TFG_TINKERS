extends CanvasLayer

@onready var overlay: ColorRect = $WhiteOverlay


func _ready() -> void:
	var tween = create_tween()
	tween.tween_property(overlay, "modulate:a", 0.0, 2)

	await tween.finished
	overlay.visible = false
