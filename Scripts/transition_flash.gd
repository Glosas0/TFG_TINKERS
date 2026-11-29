extends CanvasLayer

@onready var flash: ColorRect = $Flash


func play_flash() -> void:
	flash.modulate.a = 0.0
	flash.visible = true

	var tween = create_tween()
	tween.tween_property(flash, "modulate:a", 1.0, 0.6)
	await tween.finished
