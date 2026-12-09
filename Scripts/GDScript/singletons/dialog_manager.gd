
extends Node

signal message_finished
signal dialogue_state_changed(active: bool)

const DIALOG_BOX_SCENE: PackedScene = preload(
	"res://cenas/Prefabs/dialog_box.tscn"
)

const FALLBACK_LOCALE: String = "pt-br"

# ==================================================
# BANCO DE DIÁLOGOS
# ==================================================

const DIALOGUES: Dictionary = {
	"goldy_intro": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Aqui nós iremos aprender o pulo duplo",
				"en": "Hello! Welcome to the adventure!",
				"es": "¡Hola! ¡Bienvenido a la aventura!"
			},
			{
				"pt-br": "Observe como irei fazer e tente fazer",
				"en": "Are you ready to begin?",
				"es": "¿Estás listo para comenzar?"
			}
		]
	},

	"goldy_double_success": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Boa!",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			}
		]
	},

	"goldy_double_1": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Aqui iremos usar o pulo duplo pra atravessar",
				"en": "Hello! Welcome to the adventure!",
				"es": "¡Hola! ¡Bienvenido a la aventura!"
			},
			{
				"pt-br": "Observe e tente",
				"en": "Are you ready to begin?",
				"es": "¿Estás listo para comenzar?"
			}
		]
	},

	"goldy_double_2": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Aqui já é meio difícil",
				"en": "Hello! Welcome to the adventure!",
				"es": "¡Hola! ¡Bienvenido a la aventura!"
			},
			{
				"pt-br": "Mas nada que nós não possa fazer!",
				"en": "Are you ready to begin?",
				"es": "¿Estás listo para comenzar?"
			},
			{
				"pt-br": "Me observe e tente fazer você mesmo",
				"en": "Are you ready to begin?",
				"es": "¿Estás listo para comenzar?"
			}
		]
	},

	"goldy_race": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Boa!",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Para ver se você aprendeu...",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Iremos fazer uma pequena corrida!",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Preparar... apontar...",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			}
		]
	},

	"goldy_race_win": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Demoreu hein hahaha",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Mas com o tempo você aprende estratégias para ganhar",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Vamos voltar pra...",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			}
		]
	},

	"goldy_race_lose": {
		"character_name": "Goldy",
		"outline_color": Color.GOLD,
		"lines": [
			{
				"pt-br": "Nossa, cê é rápido hein",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Eu vou querer uma revanche depois de um lanche",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			},
			{
				"pt-br": "Vamos voltar pra...",
				"en": "Watch out! There's danger ahead!",
				"es": "¡Cuidado! ¡Hay peligro más adelante!"
			}
		]
	}
}

# ==================================================
# VARIÁVEIS
# ==================================================

var message_lines: Array[String] = []
var current_line: int = 0

var dialog_box: Control
var dialog_box_layer: CanvasLayer

var is_message_active: bool = false
var can_advance_message: bool = false

var dialogue_character_name: String = ""
var dialogue_outline_color: Color = Color.BLACK

var current_dialogue_id: String = ""

# ==================================================
# INICIAR DIÁLOGO POR ID
# ==================================================

func start_dialogue(
	dialogue_id: String,
	character_name_override: String = "",
	outline_color_override: Variant = null
) -> bool:

	if is_message_active:
		return false

	if not DIALOGUES.has(dialogue_id):
		push_error("DialogManager: ID de diálogo não encontrado: " + dialogue_id)
		return false

	var dialogue_data: Dictionary = DIALOGUES[dialogue_id]

	var lines: Array = dialogue_data.get("lines", [])

	if lines.is_empty():
		push_error("DialogManager: O diálogo '" + dialogue_id + "' não possui falas.")
		return false

	# Registra o ID do diálogo atual.
	current_dialogue_id = dialogue_id

	# Nome do personagem
	dialogue_character_name = str(
		dialogue_data.get("character_name", "")
	)

	if not character_name_override.is_empty():
		dialogue_character_name = character_name_override

	# Cor da outline
	dialogue_outline_color = dialogue_data.get(
		"outline_color",
		Color.BLACK
	)

	if outline_color_override is Color:
		dialogue_outline_color = outline_color_override

	# Preparar falas
	message_lines.clear()

	for line in lines:
		message_lines.append(get_localized_text(line))

	current_line = 0
	is_message_active = true
	can_advance_message = false

	criar_caixa_dialogo()

	dialogue_state_changed.emit(true)

	show_text()

	return true


# ==================================================
# TRADUÇÃO
# ==================================================

func get_localized_text(line: Variant) -> String:

	if line is String:
		return tr(line)

	if not line is Dictionary:
		return str(line)

	var locale: String = TranslationServer.get_locale().to_lower().replace("_", "-")
	var base_locale: String = locale.split("-")[0]

	var fallback: String = FALLBACK_LOCALE.to_lower().replace("_", "-")
	var fallback_base: String = fallback.split("-")[0]

	if line.has(locale):
		return str(line[locale])

	if line.has(base_locale):
		return str(line[base_locale])

	if line.has(fallback):
		return str(line[fallback])

	if line.has(fallback_base):
		return str(line[fallback_base])

	if not line.is_empty():
		return str(line[line.keys()[0]])

	return ""


# ==================================================
# CRIAR CAIXA DE DIÁLOGO
# ==================================================

func criar_caixa_dialogo() -> void:

	dialog_box_layer = CanvasLayer.new()
	dialog_box_layer.name = "DialogueCanvasLayer"
	dialog_box_layer.layer = 10

	get_tree().root.add_child(dialog_box_layer)

	dialog_box = DIALOG_BOX_SCENE.instantiate() as Control

	dialog_box_layer.add_child(dialog_box)

	dialog_box.text_display_finished.connect(
		_on_all_text_displayed
	)


# ==================================================
# EXIBIR FALA
# ==================================================

func show_text() -> void:

	if not is_instance_valid(dialog_box):
		return

	can_advance_message = false

	dialog_box.display_text(
		message_lines[current_line],
		dialogue_character_name,
		dialogue_outline_color
	)


func _on_all_text_displayed() -> void:
	can_advance_message = true


# ==================================================
# AVANÇAR DIÁLOGO
# ==================================================

func _unhandled_input(event: InputEvent) -> void:

	if not event.is_action_pressed("advance_message"):
		return

	if not is_message_active:
		return

	if not can_advance_message:
		return

	if current_line + 1 < message_lines.size():
		current_line += 1
		show_text()
		return

	finalizar_dialogo()


# ==================================================
# FINALIZAR DIÁLOGO
# ==================================================

func finalizar_dialogo() -> void:

	if not is_message_active:
		return

	is_message_active = false
	can_advance_message = false

	current_line = 0
	message_lines.clear()

	if is_instance_valid(dialog_box_layer):
		dialog_box_layer.queue_free()

	dialog_box = null
	dialog_box_layer = null

	# O Player lê o ID durante este sinal para decidir se aplica o zoom.
	dialogue_state_changed.emit(false)
	message_finished.emit()

	# Limpa o ID depois que os sinais de encerramento foram emitidos.
	current_dialogue_id = ""
