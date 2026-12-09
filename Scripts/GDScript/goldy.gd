extends CharacterBody2D

# =========================================
# CONFIGURAÇÕES
# =========================================

const SPEED: float = 300.0
const ACCELERATION: float = 1800.0
const FRICTION: float = 1200.0
const GRAVITY: float = 1200.0

# PULOS
const MAX_JUMPS: int = 2
const JUMP_VELOCITY: float = -558.0
const JUMP_DELAY: float = 0.1

# DASH
const DASH_SPEED: float = 1200.0
const DASH_DURATION: float = 0.20
const DASH_COOLDOWN: float = 5.0

# AFTERIMAGE
const AFTERIMAGE_INTERVAL: float = 0.05
const AFTERIMAGE_LIFETIME: float = 0.5

# TEMPOS DAS AÇÕES
const LOOK_DOWN_IDLE_TIME: float = 0.5


# =========================================
# GATILHOS
# =========================================

@export_group("Gatilhos")

@export_subgroup("Parar")
@export var gatilhos_parar: Node2D

@export_subgroup("Seguir")
@export var gatilhos_seguir: Node2D

@export_subgroup("Pulo")
@export var gatilhos_pulo: Node2D

@export_subgroup("Pulo duplo")
@export var gatilhos_duplo: Node2D

@export_subgroup("Dash")
@export var gatilhos_dash: Node2D

@export_subgroup("Parar e virar")
@export var gatilhos_parar_e_virar: Node2D

@export_subgroup("Parar, virar e olhar para baixo")
@export var gatilhos_parar_virar_olharprabaixo: Node2D

@export_subgroup("Parar e virar para a direita")
@export var gatilhos_parar_e_virar_right: Node2D

@export_subgroup("Parar, virar e dialogar")
@export var gatilhos_parar_e_virar5: Node2D


# =========================================
# DIÁLOGOS
# =========================================

@export_group("Diálogos")

@export var dialogue_id: String = "goldy_intro"

@export var dialogue_actions: Array[Dictionary] = [
	{
		"id": "goldy_intro",
		"actions": ["WALK_RIGHT"]
	},
	{
		"id": "goldy_double_success",
		"actions": ["TURN_AND_WALK_RIGHT"]
	},
	{
		"id": "goldy_double_1",
		"actions": ["TURN_AND_WALK_RIGHT"]
	},
	{
		"id": "goldy_double_2",
		"actions": ["TURN_AND_WALK_RIGHT"]
	},
	{
		"id": "goldy_race",
		"actions": ["TURN_AND_WALK_RIGHT"]
	},
	{
		"id": "goldy_race_win",
		"actions": ["TURN_AND_WALK_RIGHT"]
	},
	{
		"id": "goldy_race_lose",
		"actions": ["TURN_AND_WALK_RIGHT"]
	}
]

var waiting_for_dialogue: bool = false
var current_dialogue_id: String = ""
var dialogue_started_by_goldy: bool = false

var post_dialogue_queue: Array[String] = []
var processing_post_dialogue_actions: bool = false


# =========================================
# ESTADOS
# =========================================

var move_direction: float = 1.0
var is_moving: bool = false

var is_turning: bool = false
var is_looking_down: bool = false

var jumps_remaining: int = MAX_JUMPS

var double_jump_enabled: bool = false
var double_jump_pending: bool = false
var double_jump_timer: float = 0.0

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: float = 1.0
var afterimage_timer: float = 0.0

var turn_then_look_down: bool = false
var turn_then_walk: bool = false

var pending_turn_direction: float = 1.0
var look_down_idle_timer: float = 0.0

var active_areas: Array[Area2D] = []
var area_categories: Dictionary = {}


# =========================================
# NÓS
# =========================================

@onready var collision: CollisionShape2D = $collision
@onready var animation: AnimatedSprite2D = $anim
@onready var hurtbox: Area2D = $hurtbox
@onready var wall_detector: RayCast2D = $wall_detector


# =========================================
# INICIALIZAÇÃO
# =========================================

func _ready() -> void:
	animation.speed_scale = 1.0
	atualizar_direcao_sprite()

	wall_detector.enabled = true

	if not hurtbox.area_entered.is_connected(_on_hurtbox_area_entered):
		hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	if not hurtbox.area_exited.is_connected(_on_hurtbox_area_exited):
		hurtbox.area_exited.connect(_on_hurtbox_area_exited)

	if not animation.animation_finished.is_connected(_on_animation_finished):
		animation.animation_finished.connect(_on_animation_finished)

	registrar_gatilhos()

	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager != null and dialog_manager.has_signal("message_finished"):
		if not dialog_manager.message_finished.is_connected(_on_dialogue_finished):
			dialog_manager.message_finished.connect(_on_dialogue_finished)

	animation.play("idle")


# =========================================
# REGISTRAR GATILHOS
# =========================================

func registrar_gatilhos() -> void:
	area_categories.clear()

	registrar_categoria(gatilhos_parar, "parar")
	registrar_categoria(gatilhos_seguir, "seguir")
	registrar_categoria(gatilhos_pulo, "pulo")
	registrar_categoria(gatilhos_duplo, "duplo")
	registrar_categoria(gatilhos_dash, "dash")
	registrar_categoria(gatilhos_parar_e_virar, "parar_e_virar")
	registrar_categoria(
		gatilhos_parar_virar_olharprabaixo,
		"parar_virar_olharprabaixo"
	)
	registrar_categoria(
		gatilhos_parar_e_virar_right,
		"parar_e_virar_right"
	)
	registrar_categoria(gatilhos_parar_e_virar5, "parar_e_virar5")


func registrar_categoria(no_pai: Node, categoria: String) -> void:
	if no_pai == null:
		return

	registrar_area_recursiva(no_pai, categoria)


func registrar_area_recursiva(no: Node, categoria: String) -> void:
	if no is Area2D:
		var area: Area2D = no as Area2D
		area_categories[area] = categoria
		print("Gatilho registrado: ", area.get_path(), " | categoria: ", categoria)

	for filho in no.get_children():
		registrar_area_recursiva(filho, categoria)


# =========================================
# FÍSICA PRINCIPAL
# =========================================

func _physics_process(delta: float) -> void:
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)

	if look_down_idle_timer > 0.0:
		look_down_idle_timer -= delta

		if look_down_idle_timer <= 0.0:
			look_down_idle_timer = 0.0
			is_looking_down = true
			animation.play("look_down")

	if is_dashing:
		processar_dash(delta)
		return

	aplicar_gravidade(delta)
	processar_movimento(delta)
	atualizar_detector_parede()
	processar_pulo_duplo(delta)

	move_and_slide()

	atualizar_animacoes()


# =========================================
# MOVIMENTO
# =========================================

func processar_movimento(delta: float) -> void:
	if is_turning or is_looking_down:
		velocity.x = 0.0
		return

	if is_moving:
		velocity.x = move_toward(
			velocity.x,
			move_direction * SPEED,
			ACCELERATION * delta
		)
	else:
		velocity.x = move_toward(
			velocity.x,
			0.0,
			FRICTION * delta
		)


# =========================================
# GRAVIDADE
# =========================================

func aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		if velocity.y > 0.0:
			velocity.y = 0.0

		jumps_remaining = MAX_JUMPS
		double_jump_pending = false
		double_jump_timer = 0.0


# =========================================
# PULO
# =========================================

func executar_pulo() -> void:
	if jumps_remaining <= 0:
		return

	jumps_remaining -= 1
	velocity.y = JUMP_VELOCITY

	is_looking_down = false
	look_down_idle_timer = 0.0


func solicitar_pulo() -> void:
	if is_dashing or is_turning:
		return

	if jumps_remaining > 0:
		executar_pulo()


# =========================================
# PULO DUPLO AUTOMÁTICO
# =========================================

func processar_pulo_duplo(delta: float) -> void:
	var parede_detectada: bool = wall_detector.is_colliding()

	if is_on_floor():
		jumps_remaining = MAX_JUMPS
		double_jump_timer = 0.0
		double_jump_pending = false

	if (
		is_on_floor()
		and parede_detectada
		and jumps_remaining == MAX_JUMPS
	):
		executar_pulo()
		double_jump_pending = false
		double_jump_timer = 0.0
		return

	if (
		not is_on_floor()
		and velocity.y > 0.0
		and parede_detectada
		and jumps_remaining == 1
	):
		if not double_jump_pending:
			double_jump_pending = true
			double_jump_timer = 0.0

		double_jump_timer += delta

		if double_jump_timer >= JUMP_DELAY:
			executar_pulo()
			double_jump_pending = false
			double_jump_timer = 0.0
			return
	else:
		double_jump_pending = false
		double_jump_timer = 0.0


# =========================================
# DETECTOR DE PAREDE
# =========================================

func atualizar_detector_parede() -> void:
	if absf(velocity.x) > 5.0:
		wall_detector.target_position.x = (
			absf(wall_detector.target_position.x)
			* signf(velocity.x)
		)
	else:
		wall_detector.target_position.x = (
			absf(wall_detector.target_position.x)
			* move_direction
		)

	wall_detector.force_raycast_update()


# =========================================
# DASH
# =========================================

func iniciar_dash() -> void:
	if is_dashing or dash_cooldown_timer > 0.0:
		return

	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cooldown_timer = DASH_COOLDOWN
	afterimage_timer = 0.0

	# Usa a direção visual do sprite, como o jogador.
	dash_direction = -1.0 if animation.flip_h else 1.0

	is_looking_down = false
	look_down_idle_timer = 0.0
	is_turning = false

	turn_then_look_down = false
	turn_then_walk = false

	double_jump_pending = false
	double_jump_timer = 0.0
	velocity.y = 0.0

	atualizar_direcao_sprite()
	animation.speed_scale = 1.0
	animation.play("dash")


func processar_dash(delta: float) -> void:
	dash_timer -= delta
	afterimage_timer -= delta

	if afterimage_timer <= 0.0:
		criar_afterimage()
		afterimage_timer = AFTERIMAGE_INTERVAL

	# Mantém a velocidade horizontal do dash, como no jogador.
	velocity.x = dash_direction * DASH_SPEED
	velocity.y = 0.0

	move_and_slide()

	animation.speed_scale = 1.0

	if animation.animation != "dash":
		animation.play("dash")

	if dash_timer <= 0.0:
		is_dashing = false


# =========================================
# AFTERIMAGE
# =========================================

func criar_afterimage() -> void:
	if animation.sprite_frames == null:
		return

	var textura: Texture2D = animation.sprite_frames.get_frame_texture(
		animation.animation,
		animation.frame
	)

	if textura == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = textura
	ghost.global_position = animation.global_position
	ghost.global_rotation = animation.global_rotation
	ghost.global_scale = animation.global_scale
	ghost.centered = animation.centered
	ghost.offset = animation.offset
	ghost.flip_h = animation.flip_h
	ghost.flip_v = animation.flip_v
	ghost.z_index = animation.z_index - 1
	ghost.modulate = Color(1.0, 1.0, 1.0, 1.0)

	get_tree().current_scene.add_child(ghost)

	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, AFTERIMAGE_LIFETIME)
	tween.finished.connect(ghost.queue_free)


# =========================================
# DIREÇÃO DO SPRITE
# O desenho original olha para a direita.
# flip_h = false: direita
# flip_h = true: esquerda
# =========================================

func atualizar_direcao_sprite() -> void:
	animation.flip_h = move_direction < 0.0


# =========================================
# PARAR
# =========================================

func parar() -> void:
	is_moving = false
	is_looking_down = false
	is_turning = false

	turn_then_look_down = false
	turn_then_walk = false
	look_down_idle_timer = 0.0
	velocity.x = 0.0

	atualizar_direcao_sprite()
	animation.speed_scale = 1.0

	if is_on_floor():
		animation.play("idle")


# =========================================
# MOVIMENTAR PARA UMA DIREÇÃO
# =========================================

func iniciar_movimento(direcao: float) -> void:
	move_direction = signf(direcao)

	is_moving = true
	is_turning = false
	is_looking_down = false

	turn_then_look_down = false
	turn_then_walk = false
	look_down_idle_timer = 0.0

	atualizar_direcao_sprite()

	if is_on_floor():
		animation.play("run")


# =========================================
# SEGUIR PARA A DIREITA
# =========================================

func seguir() -> void:
	iniciar_movimento(1.0)


# =========================================
# PARAR E VIRAR
# =========================================

func parar_e_virar() -> void:
	is_moving = false
	is_looking_down = false
	velocity.x = 0.0

	var nova_direcao: float = move_direction * -1.0
	var nome_animacao: String = "turn_left" if nova_direcao > 0.0 else "turn_right"

	iniciar_animacao_virar(
		false,
		nome_animacao,
		nova_direcao
	)


# =========================================
# INICIAR ANIMAÇÃO DE VIRAR
# =========================================

func iniciar_animacao_virar(
	olhar_baixo: bool,
	nome_animacao: String = "turn_right",
	direcao_final: float = 0.0,
	andar_depois: bool = false
) -> void:
	if is_turning:
		return

	if nome_animacao != "turn_left" and nome_animacao != "turn_right":
		push_warning("Goldy: animação de virada inválida: " + nome_animacao)
		return

	if animation.sprite_frames == null:
		push_warning("Goldy: o AnimatedSprite2D não possui SpriteFrames.")
		return

	if not animation.sprite_frames.has_animation(nome_animacao):
		push_warning("Goldy: animação não encontrada: " + nome_animacao)
		return

	is_moving = false
	is_turning = true

	is_looking_down = false
	look_down_idle_timer = 0.0

	turn_then_look_down = olhar_baixo
	turn_then_walk = andar_depois

	if direcao_final != 0.0:
		pending_turn_direction = signf(direcao_final)
	elif nome_animacao == "turn_right":
		pending_turn_direction = -1.0
	else:
		pending_turn_direction = 1.0

	velocity.x = 0.0
	animation.speed_scale = 1.0

	# Desativa o loop para que animation_finished seja emitido.
	animation.sprite_frames.set_animation_loop(nome_animacao, false)

	# Inicia a animação de virada do primeiro frame.
	animation.stop()
	animation.flip_h = false
	animation.play(nome_animacao)
	animation.frame = 0
	animation.frame_progress = 0.0

	print(
		"INICIANDO VIRADA: ",
		nome_animacao,
		" | direção final: ",
		"direita" if pending_turn_direction > 0.0 else "esquerda"
	)


# =========================================
# PARAR, VIRAR E OLHAR PARA BAIXO
# =========================================

func parar_virar_olharprabaixo() -> void:
	is_moving = false
	is_looking_down = false
	velocity.x = 0.0

	var nova_direcao: float = move_direction * -1.0
	var nome_animacao: String = "turn_left" if nova_direcao > 0.0 else "turn_right"

	iniciar_animacao_virar(
		true,
		nome_animacao,
		nova_direcao
	)


# =========================================
# PARAR E VIRAR PARA A DIREITA
# =========================================

func parar_e_virar_right() -> void:
	# Este gatilho agora inverte a direção atual.
	# Se Goldy estiver olhando para a direita, vira para a esquerda.
	# Se estiver olhando para a esquerda, vira para a direita.
	parar_e_virar()


# =========================================
# FINALIZAR A VIRADA
# =========================================

func finalizar_virada() -> void:
	if not is_turning:
		return

	# Aplica a direção definida quando a virada começou.
	move_direction = pending_turn_direction
	animation.flip_h = move_direction < 0.0

	is_turning = false
	velocity.x = 0.0

	print(
		"VIRADA FINALIZADA | direção: ",
		"direita" if move_direction > 0.0 else "esquerda",
		" | flip_h: ",
		animation.flip_h
	)

	if turn_then_look_down:
		turn_then_look_down = false
		turn_then_walk = false

		is_moving = false
		is_looking_down = false

		animation.play("idle")
		look_down_idle_timer = LOOK_DOWN_IDLE_TIME

	elif turn_then_walk:
		turn_then_walk = false
		is_moving = true
		is_looking_down = false

		if is_on_floor():
			animation.play("run")
		else:
			animation.play("jump")

	else:
		is_moving = false
		is_looking_down = false
		animation.play("idle")

	if processing_post_dialogue_actions:
		executar_proxima_acao()


# =========================================
# FINALIZAÇÃO DAS ANIMAÇÕES
# =========================================

func _on_animation_finished() -> void:
	print("ANIMAÇÃO FINALIZOU: ", animation.animation)

	if not is_turning:
		return

	if animation.animation != "turn_left" and animation.animation != "turn_right":
		return

	finalizar_virada()


# =========================================
# INICIAR DIÁLOGO POR ID
# =========================================

func exibir_dialogo(id: String = "") -> void:
	var id_para_exibir: String = id

	if id_para_exibir.is_empty():
		id_para_exibir = dialogue_id

	if id_para_exibir.is_empty():
		push_warning("Goldy: Nenhum ID de diálogo foi definido.")
		return

	var dialog_manager: Node = get_node_or_null("/root/DialogManager")

	if dialog_manager == null:
		push_warning("Goldy: DialogManager não foi encontrado.")
		return

	if dialogue_started_by_goldy:
		return

	var iniciou: bool = dialog_manager.start_dialogue(id_para_exibir)

	if not iniciou:
		push_warning("Goldy: Não foi possível iniciar o diálogo.")
		return

	current_dialogue_id = id_para_exibir
	waiting_for_dialogue = true
	dialogue_started_by_goldy = true

	print("Goldy: iniciou diálogo: ", current_dialogue_id)


# =========================================
# ENCONTRAR AÇÕES PELO ID
# =========================================

func obter_acoes_dialogo(id: String) -> Array[String]:
	for config in dialogue_actions:
		if str(config.get("id", "")) != id:
			continue

		var resultado: Array[String] = []
		var actions: Array = config.get("actions", [])

		for action in actions:
			resultado.append(str(action).to_upper())

		return resultado

	return []


# =========================================
# DIÁLOGO TERMINOU
# =========================================

func _on_dialogue_finished() -> void:
	print("Goldy: sinal message_finished recebido.")

	if not dialogue_started_by_goldy:
		print("Goldy: esse diálogo não foi iniciado por mim.")
		return

	var finished_dialogue_id: String = current_dialogue_id

	waiting_for_dialogue = false
	dialogue_started_by_goldy = false
	current_dialogue_id = ""

	print("Goldy: ID finalizado: ", finished_dialogue_id)

	post_dialogue_queue = obter_acoes_dialogo(finished_dialogue_id)
	print("Goldy: ações encontradas: ", post_dialogue_queue)

	processing_post_dialogue_actions = true
	executar_proxima_acao()


# =========================================
# EXECUTAR PRÓXIMA AÇÃO DA LISTA
# =========================================

func executar_proxima_acao() -> void:
	if not processing_post_dialogue_actions:
		return

	if post_dialogue_queue.is_empty():
		print("Goldy: lista de ações concluída.")
		processing_post_dialogue_actions = false
		return

	var action: String = post_dialogue_queue.pop_front()
	print("Goldy: executando ação: ", action)

	match action:
		"NONE":
			executar_proxima_acao()

		"TURN_RIGHT":
			iniciar_animacao_virar(false, "turn_left", 1.0)

		"TURN_LEFT":
			iniciar_animacao_virar(false, "turn_right", -1.0)

		"WALK_RIGHT":
			iniciar_movimento(1.0)
			encerrar_lista_acoes()

		"WALK_LEFT":
			iniciar_movimento(-1.0)
			encerrar_lista_acoes()

		"TURN_AND_WALK_RIGHT":
			iniciar_animacao_virar(false, "turn_left", 1.0, true)
			encerrar_lista_acoes()

		"TURN_AND_WALK_LEFT":
			iniciar_animacao_virar(false, "turn_right", -1.0, true)
			encerrar_lista_acoes()

		"JUMP":
			solicitar_pulo()
			executar_proxima_acao()

		"DASH":
			if dash_cooldown_timer <= 0.0:
				iniciar_dash()
				return

			executar_proxima_acao()

		"LOOK_DOWN":
			is_moving = false
			is_looking_down = true
			velocity.x = 0.0
			atualizar_direcao_sprite()
			animation.play("look_down")
			encerrar_lista_acoes()

		_:
			push_warning("Goldy: ação desconhecida: " + action)
			executar_proxima_acao()


# =========================================
# ENCERRAR LISTA DE AÇÕES
# =========================================

func encerrar_lista_acoes() -> void:
	post_dialogue_queue.clear()
	processing_post_dialogue_actions = false


# =========================================
# PARAR, VIRAR E DIALOGAR
# =========================================

func parar_e_virar5(id: String = "") -> void:
	is_moving = false
	is_looking_down = false
	velocity.x = 0.0

	var nova_direcao: float = move_direction * -1.0
	var nome_animacao: String = "turn_left" if nova_direcao > 0.0 else "turn_right"

	iniciar_animacao_virar(
		false,
		nome_animacao,
		nova_direcao
	)

	exibir_dialogo(id)


# =========================================
# PROCESSAMENTO DOS AREA2D
# =========================================

func _on_hurtbox_area_entered(area: Area2D) -> void:
	print("Área detectada pelo hurtbox: ", area.get_path())

	if active_areas.has(area):
		return

	active_areas.append(area)
	print("Goldy: entrou na área: ", area.name)

	var categoria: String = str(area_categories.get(area, ""))
	print("Categoria encontrada: ", categoria)

	match categoria:
		"parar":
			parar()

		"seguir":
			seguir()

		"pulo":
			solicitar_pulo()

		"duplo":
			double_jump_enabled = true
			solicitar_pulo()

		"dash":
			iniciar_dash()

		"parar_e_virar":
			parar_e_virar()

		"parar_virar_olharprabaixo":
			parar_virar_olharprabaixo()

		"parar_e_virar_right":
			parar_e_virar_right()

		"parar_e_virar5":
			parar_e_virar5()

		_:
			pass


func _on_hurtbox_area_exited(area: Area2D) -> void:
	active_areas.erase(area)

	if area_categories.get(area, "") == "duplo":
		double_jump_enabled = false
		double_jump_pending = false
		double_jump_timer = 0.0


# =========================================
# ATUALIZAÇÃO DAS ANIMAÇÕES
# =========================================

func atualizar_animacoes() -> void:
	if is_dashing:
		return

	if is_turning:
		return

	if is_looking_down:
		return

	if look_down_idle_timer > 0.0:
		if animation.animation != "idle":
			animation.play("idle")
		return

	animation.speed_scale = 1.0

	if not is_on_floor():
		if velocity.y < 0.0:
			if animation.animation != "jump":
				animation.play("jump")
		else:
			if animation.animation != "falling":
				animation.play("falling")
		return

	if absf(velocity.x) > 5.0:
		if animation.animation != "run":
			animation.play("run")

		var velocidade_normalizada: float = clampf(
			absf(velocity.x) / SPEED,
			0.0,
			1.0
		)

		animation.speed_scale = lerpf(
			0.375,
			1.0,
			velocidade_normalizada
		)
	else:
		if animation.animation != "idle":
			animation.play("idle")


# =========================================
# REGISTRAR DIÁLOGO EXTERNO
# =========================================

func registrar_dialogo_externo(id: String) -> void:
	if id.is_empty():
		return

	current_dialogue_id = id
	waiting_for_dialogue = true
	dialogue_started_by_goldy = true

	print("Goldy: diálogo externo registrado: ", id)
