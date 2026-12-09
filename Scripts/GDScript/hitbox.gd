extends Area2D

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	Globals.score += 100

	if "JUMP_VELOCITY" in body:
		body.velocity.y = body.JUMP_VELOCITY

	owner.queue_free()
