
extends CanvasLayer

@onready var pause_menu: CanvasLayer = $"."

var player: CharacterBody2D = null


func _ready() -> void:
	# O menu continua funcionando enquanto o jogo estiver pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS

	visible = false

	$menu_holder/pausado.text = tr("Pausado")
	$menu_holder/resume_btn.text = tr("Continuar")
	$menu_holder/quit_btn.text = tr("Menu")

	# Procura o jogador.
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	if visible:
		# Fecha o menu de pausa.
		get_tree().paused = false
		visible = false
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		return

	# Impede a pausa caso o jogador esteja em um estado proibido.
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if not is_instance_valid(player):
		return

	if not player.has_method("pode_pausar"):
		return

	if not player.pode_pausar():
		return

	# Abre o menu.
	$menu_holder/resume_btn.grab_focus()
	visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_resume_btn_pressed() -> void:
	get_tree().paused = false
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _on_quit_btn_pressed() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://cenas/menu.tscn")
