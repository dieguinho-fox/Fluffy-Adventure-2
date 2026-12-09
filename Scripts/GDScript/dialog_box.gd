
extends MarginContainer

const BOX_HEIGHT: float = 190.0
const BOX_BOTTOM_MARGIN: float = 30.0
const BOX_SIDE_MARGIN: float = 40.0

const NAME_LABEL_HEIGHT: float = 32.0
const LABEL_SEPARATION: int = 8

@onready var text_label: Label = $label_margin/text_label
@onready var name_label: Label = $label_margin/character_name
@onready var letter_timer_display: Timer = $letter_timer_display

var text: String = ""
var letter_index: int = 0

var letter_display_timer: float = 0.07
var space_display_timer: float = 0.05
var punctuation_display_timer: float = 0.2

signal text_display_finished()


func _ready() -> void:

	# =========================================
	# POSIÇÃO DA CAIXA
	# =========================================

	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0

	offset_left = BOX_SIDE_MARGIN
	offset_right = -BOX_SIDE_MARGIN
	offset_top = -(BOX_HEIGHT + BOX_BOTTOM_MARGIN)
	offset_bottom = -BOX_BOTTOM_MARGIN

	custom_minimum_size.y = BOX_HEIGHT

	# =========================================
	# ORGANIZAÇÃO DOS LABELS
	# =========================================

	var label_margin: MarginContainer = $label_margin

	# Retira os Labels do MarginContainer.
	label_margin.remove_child(name_label)
	label_margin.remove_child(text_label)

	# Cria um layout vertical.
	var layout := VBoxContainer.new()

	layout.name = "DialogueLayout"
	layout.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	layout.add_theme_constant_override(
		"separation",
		LABEL_SEPARATION
	)

	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL

	label_margin.add_child(layout)

	# Nome do personagem primeiro.
	name_label.custom_minimum_size.y = NAME_LABEL_HEIGHT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	layout.add_child(name_label)

	# Texto abaixo do nome.
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

	layout.add_child(text_label)

	# =========================================
	# BACKGROUND
	# =========================================

	var background: Control = get_node_or_null("background")

	if background != null:

		background.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)


# =========================================
# EXIBIR TEXTO E NOME DO PERSONAGEM
# =========================================

func display_text(
	text_to_display: String,
	character_name: String,
	outline_color: Color = Color.BLACK
) -> void:

	text = text_to_display
	letter_index = 0

	letter_timer_display.stop()

	name_label.text = character_name
	name_label.visible = not character_name.is_empty()

	name_label.add_theme_color_override(
		"font_outline_color",
		outline_color
	)

	text_label.add_theme_color_override(
		"font_outline_color",
		outline_color
	)

	text_label.text = ""

	if text.is_empty():

		text_display_finished.emit()
		return

	display_letter()


# =========================================
# EXIBIR LETRA POR LETRA
# =========================================

func display_letter() -> void:

	if letter_index >= text.length():

		letter_timer_display.stop()
		text_display_finished.emit()

		return

	var current_letter: String = text[letter_index]

	text_label.text += current_letter
	letter_index += 1

	if letter_index >= text.length():

		letter_timer_display.stop()
		text_display_finished.emit()

		return

	match current_letter:

		"!", "?", ",", ".", ":", ";":
			letter_timer_display.start(punctuation_display_timer)

		" ":
			letter_timer_display.start(space_display_timer)

		_:
			letter_timer_display.start(letter_display_timer)


func _on_letter_timer_display_timeout() -> void:
	display_letter()
