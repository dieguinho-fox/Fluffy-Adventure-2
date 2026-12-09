
extends Area2D

@export var trigger_once: bool = true
@export var cena_apos_dialogo: PackedScene

@onready var ui_advance: TouchScreenButton = $"../../mobile controls/ui_advance"

var already_triggered: bool = false
var dialogue_id: String = ""


func _ready() -> void:
	body_entered.connect(_on_body_entered)

	# Começa com o botão invisível.
	ui_advance.visible = false


func _on_body_entered(body: Node2D) -> void:
	if already_triggered:
		return

	if not body.is_in_group("player"):
		return

	already_triggered = true

	if trigger_once:
		set_deferred("monitoring", false)

	# Dá tempo para a área de chegada atualizar Globals.race_win.
	await get_tree().process_frame

	var dialog_manager: Node = get_node_or_null("/root/DialogManager")
	if dialog_manager == null:
		push_warning("Area2D: DialogManager não encontrado.")
		return

	var globals: Node = get_node_or_null("/root/Globals")
	if globals == null:
		push_warning("Area2D: Autoload 'Globals' não encontrado.")
		return

	var race_win_value: Variant = globals.get("race_win")
	print("Resultado da corrida lido pelo diálogo: ", race_win_value)

	if bool(race_win_value):
		dialogue_id = "goldy_race_lose"
	else:
		dialogue_id = "goldy_race_win"

	print("ID de diálogo selecionado: ", dialogue_id)

	var callback: Callable = _on_message_finished

	if not dialog_manager.has_signal("message_finished"):
		push_warning("Area2D: DialogManager não possui o sinal 'message_finished'.")
		return

	if not dialog_manager.is_connected("message_finished", callback):
		dialog_manager.connect("message_finished", callback)

	var dialogue_started: bool = dialog_manager.start_dialogue(dialogue_id)

	if not dialogue_started:
		if dialog_manager.is_connected("message_finished", callback):
			dialog_manager.disconnect("message_finished", callback)

		push_warning("Area2D: Não foi possível iniciar o diálogo '%s'." % dialogue_id)
		return

	# Mostra o botão durante o diálogo.
	ui_advance.visible = true

	var goldy: Node = get_tree().get_first_node_in_group("goldy")

	if goldy != null and goldy.has_method("registrar_dialogo_externo"):
		goldy.registrar_dialogo_externo(dialogue_id)
	else:
		push_warning("Area2D: Goldy não encontrado no grupo 'goldy'.")


func _on_message_finished() -> void:
	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager != null:
		var callback: Callable = _on_message_finished

		if dialog_manager.is_connected("message_finished", callback):
			dialog_manager.disconnect("message_finished", callback)

	# Esconde o botão ao terminar o diálogo.
	ui_advance.visible = false

	if cena_apos_dialogo == null:
		push_warning("Area2D: Nenhuma cena foi definida em 'Cena após diálogo'.")
		return

	get_tree().change_scene_to_packed(cena_apos_dialogo)
