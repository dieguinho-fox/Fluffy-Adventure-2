
extends Area2D

@export var dialogue_id: String = "goldy_intro"
@export var trigger_once: bool = true

@onready var ui_advance: TouchScreenButton = $"../../mobile controls/ui_advance"

var already_triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)

	# Começa com o botão invisível.
	ui_advance.visible = false

	# Obtém o DialogManager.
	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager != null:
		# Detecta quando o diálogo termina.
		if dialog_manager.has_signal("message_finished"):
			if not dialog_manager.message_finished.is_connected(_on_dialogue_finished):
				dialog_manager.message_finished.connect(_on_dialogue_finished)
	else:
		push_warning("Area2D: DialogManager não encontrado.")


func _on_body_entered(body: Node2D) -> void:
	# Verifica se quem entrou foi o jogador.
	if not body.is_in_group("player"):
		return

	if already_triggered:
		return

	# Obtém o DialogManager.
	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager == null:
		push_warning("Area2D: DialogManager não encontrado.")
		return

	# Inicia o diálogo.
	var dialogue_started: bool = dialog_manager.start_dialogue(dialogue_id)

	if not dialogue_started:
		push_warning("Area2D: Não foi possível iniciar o diálogo.")
		return

	# Mostra o botão durante o diálogo.
	ui_advance.visible = true

	# Procura o Goldy.
	var goldy: Node = get_tree().get_first_node_in_group("goldy")

	if goldy != null and goldy.has_method("registrar_dialogo_externo"):
		goldy.registrar_dialogo_externo(dialogue_id)
	else:
		push_warning("Area2D: Goldy não encontrado no grupo 'goldy'.")

	already_triggered = true

	if trigger_once:
		set_deferred("monitoring", false)


func _on_dialogue_finished() -> void:
	# Esconde o botão quando o diálogo termina.
	ui_advance.visible = false
