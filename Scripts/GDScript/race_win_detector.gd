extends Area2D

@export var trigger_once: bool = true

var race_finished: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if race_finished:
		return

	if not body is CharacterBody2D:
		return

	var body_name: String = body.name.to_lower()

	if body_name != "player" and body_name != "goldy":
		return

	var globals: Node = get_node_or_null("/root/Globals")

	if globals == null:
		push_warning("Area2D: Autoload 'Globals' não encontrado.")
		return

	if body_name == "player":
		globals.set("race_win", true)
		print("Corrida: jogador venceu!")
	else:
		globals.set("race_win", false)
		print("Corrida: Goldy venceu!")

	race_finished = true

	if trigger_once:
		set_deferred("monitoring", false)
