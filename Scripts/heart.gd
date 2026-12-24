extends Area2D

enum HerbType {
	SIMPLE,
	GOOD,
	EXCEPTIONAL
}

@export var herb_type: HerbType = HerbType.SIMPLE


func _ready() -> void:
	add_to_group("MinimapHeart")
	$Sprite2D.z_as_relative = true
	$Sprite2D.z_index = 0



func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("Player"):
		return

	match herb_type:
		HerbType.SIMPLE:
			Global.use_simple_herb()

			DialogueManager.show_notification(
				"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
				+ "[color=#75d878][b]hierba sencilla[/b][/color].",
				1.8
			)

		HerbType.GOOD:
			Global.use_good_herb()

			DialogueManager.show_notification(
				"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
				+ "[color=#75d878][b]hierba buena[/b][/color].",
				1.8
			)

		HerbType.EXCEPTIONAL:
			Global.use_exceptional_herb()

			DialogueManager.show_notification(
				"[color=#f2d75c][b]Mila[/b][/color] ha recogido una "
				+ "[color=#75d878][b]hierba excepcional[/b][/color].",
				1.8
			)

	queue_free()
