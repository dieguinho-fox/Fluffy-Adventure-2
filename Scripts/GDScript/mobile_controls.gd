
extends CanvasLayer

var player: CharacterBody2D = null

var pause_button: CanvasItem = null
var jump_button: CanvasItem = null
var dash_button: CanvasItem = null

var left_button: CanvasItem = null
var right_button: CanvasItem = null
var up_button: CanvasItem = null
var down_button: CanvasItem = null

var dialogue_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Localiza os controles.
	pause_button = find_child("ui_pause", true, false) as CanvasItem
	jump_button = find_child("ui_jump", true, false) as CanvasItem
	dash_button = find_child("ui_dash_", true, false) as CanvasItem

	left_button = find_child("ui_left", true, false) as CanvasItem
	right_button = find_child("ui_right", true, false) as CanvasItem
	up_button = find_child("ui_up", true, false) as CanvasItem
	down_button = find_child("ui_down", true, false) as CanvasItem

	# Compatibilidade com o nome alternativo do botão de dash.
	if not is_instance_valid(dash_button):
		dash_button = find_child("ui_dash", true, false) as CanvasItem

	# Conecta ao DialogManager.
	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager != null:
		if dialog_manager.has_signal("dialogue_state_changed"):
			if not dialog_manager.dialogue_state_changed.is_connected(_on_dialogue_state_changed):
				dialog_manager.dialogue_state_changed.connect(_on_dialogue_state_changed)

		# Verifica se já existe um diálogo ativo.
		dialogue_active = dialog_manager.is_message_active
	else:
		push_warning("Controles: DialogManager não encontrado.")

	procurar_player()
	atualizar_controles()


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		procurar_player()

	atualizar_controles()


func procurar_player() -> void:
	var encontrado := get_tree().get_first_node_in_group("player")

	if encontrado is CharacterBody2D:
		player = encontrado as CharacterBody2D


func _on_dialogue_state_changed(active: bool) -> void:
	dialogue_active = active
	atualizar_controles()


func atualizar_controles() -> void:
	# Os controles só devem aparecer no Android.
	if OS.get_name() != "Windows":
		visible = true
	elif not is_instance_valid(player):
		visible = true
	else:
		if player.is_dead:
			visible = false
			return

		visible = Globals.controles_enabled

	# Controles ficam invisíveis durante diálogos.
	var mostrar_controles: bool = not dialogue_active

	if is_instance_valid(left_button):
		left_button.visible = mostrar_controles

	if is_instance_valid(right_button):
		right_button.visible = mostrar_controles

	if is_instance_valid(up_button):
		up_button.visible = mostrar_controles

	if is_instance_valid(down_button):
		down_button.visible = mostrar_controles

	if is_instance_valid(jump_button):
		jump_button.visible = mostrar_controles

	if is_instance_valid(dash_button):
		dash_button.visible = mostrar_controles

	# O botão de pausa segue as regras do próprio jogador.
	if is_instance_valid(pause_button):
		pause_button.visible = (
			Globals.controles_enabled
			and is_instance_valid(player)
			and player.pode_pausar()
		)
