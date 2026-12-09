
extends CharacterBody2D

# =========================================
# REFERÊNCIAS CONFIGURÁVEIS NO INSPECTOR
# =========================================

@export var player_path: NodePath
@export var respawn_marker_path: NodePath

@export_range(16.0, 300.0, 1.0) var stop_distance: float = 120.0

# =========================================
# CONFIGURAÇÕES
# =========================================

const SPEED: float = 300.0
const JUMP_VELOCITY: float = -558.0
const ACCELERATION: float = 1800.0
const FRICTION: float = 1200.0

# Gravidade alternativa caso o player não esteja disponível.
const GRAVITY: float = 1200.0

const FOLLOW_DELAY: float = 0.2
const JUMP_DELAY: float = 0.1
const LOOK_DELAY: float = 0.2
const DASH_DELAY: float = 0.2

const STOP_TOLERANCE: float = 12.0

# PULO DUPLO
const MAX_JUMPS: int = 2

const DASH_SPEED: float = 1200.0
const DASH_DURATION: float = 0.20
const DASH_COOLDOWN: float = 5.0

const AFTERIMAGE_INTERVAL: float = 0.05
const AFTERIMAGE_LIFETIME: float = 0.5
const AFTERIMAGE_ALPHA: float = 1.0

const RESPAWN_DELAY: float = 3.0
const DEATH_JUMP_FORCE: float = -420.0

# =========================================
# ESTADOS
# =========================================

var player: CharacterBody2D = null
var respawn_marker: Marker2D = null

var is_dead: bool = false
var is_respawning: bool = false
var is_dashing: bool = false

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: float = 1.0
var afterimage_timer: float = 0.0

var death_velocity: float = 0.0
var respawn_timer: float = 0.0

var follow_timer: float = 0.0
var look_timer: float = 0.0

var jump_request_timer: float = 0.0
var dash_request_timer: float = 0.0

var jump_request_pending: bool = false
var dash_request_pending: bool = false

# Temporizador exclusivo do pulo duplo automático.
var wall_double_jump_timer: float = 0.0
var wall_double_jump_pending: bool = false

var target_direction: float = 1.0
var target_look_direction: int = 0

var player_was_dashing: bool = false
var player_was_looking: bool = false
var player_was_jumping: bool = false

# Contador de pulos do jogador.
var player_jumps_remaining_last: int = -1

var is_looking: bool = false
var look_direction: int = 0

# Pulos disponíveis para Violet.
var jumps_remaining: int = MAX_JUMPS

var wall_was_detected: bool = false

var last_player_facing: float = 1.0
var following_enabled: bool = false

# Configurações originais de colisão.
var colisao_original_layer: int = 1
var colisao_original_mask: int = 1

# Evita movimento durante a inicialização.
var inicializacao_concluida: bool = false


# =========================================
# NÓS
# =========================================

@onready var animation: AnimatedSprite2D = $anim
@onready var hurtbox: Area2D = $hurtbox
@onready var wall_detector: RayCast2D = $wall_detector


# =========================================
# INICIALIZAÇÃO
# =========================================

func _ready() -> void:
	add_to_group("companions")

	colisao_original_layer = collision_layer
	colisao_original_mask = collision_mask

	animation.speed_scale = 1.0
	wall_detector.enabled = true

	configurar_referencias()

	if not hurtbox.body_entered.is_connected(_on_hurtbox_body_entered):
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)

	if not hurtbox.area_entered.is_connected(_on_hurtbox_area_entered):
		hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	if player != null:
		last_player_facing = obter_direcao_player()
		target_direction = last_player_facing

		follow_timer = 0.0
		following_enabled = false

		if "pulos_restantes" in player:
			player_jumps_remaining_last = int(
				player.get("pulos_restantes")
			)

	inicializacao_concluida = true


# =========================================
# REFERÊNCIAS
# =========================================

func configurar_referencias() -> void:
	if not player_path.is_empty():
		player = get_node_or_null(player_path) as CharacterBody2D

	if player == null:
		encontrar_player()

	if not respawn_marker_path.is_empty():
		respawn_marker = get_node_or_null(
			respawn_marker_path
		) as Marker2D


func encontrar_player() -> void:
	if not player_path.is_empty():
		var jogador_configurado := get_node_or_null(
			player_path
		) as CharacterBody2D

		if jogador_configurado != null:
			player = jogador_configurado
			return

	var jogadores := get_tree().get_nodes_in_group("player")

	if jogadores.is_empty():
		player = null
		return

	player = jogadores[0] as CharacterBody2D

	if player != null and "pulos_restantes" in player:
		player_jumps_remaining_last = int(
			player.get("pulos_restantes")
		)


# =========================================
# GRAVIDADE COMPATÍVEL COM O PLAYER
# =========================================

func obter_gravidade() -> float:
	if player != null and is_instance_valid(player):
		var gravidade_player: Vector2 = player.get_gravity()

		if gravidade_player.y > 0.0:
			return gravidade_player.y

	return GRAVITY


# =========================================
# DIREÇÃO DO JOGADOR
# =========================================

func obter_direcao_player() -> float:
	if player == null:
		return last_player_facing

	if player.velocity.x > 5.0:
		return 1.0

	if player.velocity.x < -5.0:
		return -1.0

	var player_animation := player.get_node_or_null(
		"anim"
	) as AnimatedSprite2D

	if player_animation != null:
		if player_animation.flip_h:
			return -1.0

		if player_animation.scale.x < 0.0:
			return -1.0

		return 1.0

	return last_player_facing


# =========================================
# FÍSICA PRINCIPAL
# =========================================

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		encontrar_player()

		if player == null:
			aplicar_gravidade(delta)
			move_and_slide()
			return

		last_player_facing = obter_direcao_player()
		target_direction = last_player_facing
		follow_timer = 0.0
		following_enabled = false

	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(
			0.0,
			dash_cooldown_timer - delta
		)

	if is_dead:
		processar_morte(delta)
		return

	if is_respawning:
		processar_reaparecimento(delta)
		return

	atualizar_observacao(delta)

	if is_dashing:
		processar_dash(delta)
		atualizar_animacoes()
		return

	aplicar_gravidade(delta)

	processar_seguimento(delta)
	atualizar_detector_parede()
	processar_pulo(delta)

	if (
		dash_request_pending
		and dash_request_timer >= DASH_DELAY
		and dash_cooldown_timer <= 0.0
		and not is_dashing
	):
		dash_request_pending = false
		iniciar_dash()
		processar_dash(delta)
		atualizar_animacoes()
		return

	move_and_slide()
	atualizar_animacoes()


# =========================================
# OBSERVAÇÃO DO JOGADOR
# =========================================

func atualizar_observacao(delta: float) -> void:
	if player == null:
		return

	var direcao_atual: float = obter_direcao_player()

	if direcao_atual != last_player_facing:
		last_player_facing = direcao_atual
		target_direction = direcao_atual
		follow_timer = 0.0
		following_enabled = false

	follow_timer += delta

	if follow_timer >= FOLLOW_DELAY:
		following_enabled = true

	# Detecta novos pulos do jogador.
	var novo_pulo: bool = false
	var player_jumping: bool = player.velocity.y < -50.0

	if "pulos_restantes" in player:
		var pulos_player: int = int(
			player.get("pulos_restantes")
		)

		if (
			player_jumps_remaining_last >= 0
			and pulos_player < player_jumps_remaining_last
		):
			novo_pulo = true

		player_jumps_remaining_last = pulos_player

	if player_jumping and not player_was_jumping:
		novo_pulo = true

	player_was_jumping = player_jumping

	if novo_pulo:
		jump_request_timer = 0.0
		jump_request_pending = true

	if jump_request_pending:
		jump_request_timer += delta

	# Observa o olhar para cima e para baixo.
	var player_looking: bool = false
	var player_look_direction: int = 0

	if "is_looking" in player:
		player_looking = bool(player.get("is_looking"))

	if "look_direction" in player:
		player_look_direction = int(player.get("look_direction"))

	if player_looking:
		if (
			not player_was_looking
			or player_look_direction != target_look_direction
		):
			look_timer = 0.0

		target_look_direction = player_look_direction
		look_timer += delta
	else:
		look_timer = 0.0
		target_look_direction = 0

	player_was_looking = player_looking

	if look_timer >= LOOK_DELAY and player_looking:
		is_looking = true
		look_direction = target_look_direction
	else:
		is_looking = false
		look_direction = 0

	# Observa o dash do jogador.
	var player_dashing: bool = false

	if "is_dashing" in player:
		player_dashing = bool(player.get("is_dashing"))

	if player_dashing and not player_was_dashing:
		dash_request_timer = 0.0
		dash_request_pending = true

	if dash_request_pending:
		dash_request_timer += delta

	player_was_dashing = player_dashing


# =========================================
# SEGUIMENTO ATRÁS DO JOGADOR
# =========================================

func processar_seguimento(delta: float) -> void:
	if not inicializacao_concluida:
		velocity.x = 0.0
		return

	if player == null or not following_enabled:
		velocity.x = move_toward(
			velocity.x,
			0.0,
			FRICTION * delta
		)
		return

	var ponto_alvo_x: float = (
		player.global_position.x
		- last_player_facing * stop_distance
	)

	var diferenca_x: float = ponto_alvo_x - global_position.x

	if absf(diferenca_x) <= STOP_TOLERANCE:
		velocity.x = 0.0
		return

	var direcao: float = signf(diferenca_x)

	velocity.x = move_toward(
		velocity.x,
		direcao * SPEED,
		ACCELERATION * delta
	)

	animation.scale.x = direcao


# =========================================
# DETECTOR DE PAREDE
# =========================================

func atualizar_detector_parede() -> void:
	if absf(velocity.x) > 5.0:
		wall_detector.target_position.x = (
			absf(wall_detector.target_position.x)
			* signf(velocity.x)
		)
	elif player != null:
		var direcao_alvo: float = signf(
			player.global_position.x - global_position.x
		)

		if direcao_alvo != 0.0:
			wall_detector.target_position.x = (
				absf(wall_detector.target_position.x)
				* direcao_alvo
			)

	wall_detector.force_raycast_update()


# =========================================
# PULO DUPLO DO VIOLET
# =========================================

func processar_pulo(delta: float) -> void:
	var parede_detectada: bool = wall_detector.is_colliding()

	# Recupera os dois pulos ao aterrissar.
	if is_on_floor():
		jumps_remaining = MAX_JUMPS
		wall_double_jump_timer = 0.0
		wall_double_jump_pending = false

	# Primeiro pulo: parede detectada no chão.
	if (
		is_on_floor()
		and parede_detectada
		and jumps_remaining == MAX_JUMPS
	):
		executar_pulo()

		jump_request_pending = false
		jump_request_timer = 0.0

		wall_was_detected = parede_detectada
		return

	# Pulo duplo automático:
	# só começa a contar quando Violet está caindo,
	# detecta uma parede e ainda tem um pulo disponível.
	if (
		not is_on_floor()
		and velocity.y > 0.0
		and parede_detectada
		and jumps_remaining == 1
	):
		if not wall_double_jump_pending:
			wall_double_jump_pending = true
			wall_double_jump_timer = 0.0

		wall_double_jump_timer += delta

		if wall_double_jump_timer >= JUMP_DELAY:
			executar_pulo()

			wall_double_jump_pending = false
			wall_double_jump_timer = 0.0
			jump_request_pending = false
			jump_request_timer = 0.0

			wall_was_detected = parede_detectada
			return
	else:
		# Se parar de cair ou deixar de detectar a parede,
		# cancela a contagem para não saltar atrasado.
		wall_double_jump_pending = false
		wall_double_jump_timer = 0.0

	wall_was_detected = parede_detectada

	# Mantém o acompanhamento dos pulos do jogador.
	if (
		jump_request_pending
		and jump_request_timer >= JUMP_DELAY
	):
		if jumps_remaining > 0:
			executar_pulo()

		jump_request_pending = false
		jump_request_timer = 0.0


func executar_pulo() -> void:
	if jumps_remaining <= 0:
		return

	jumps_remaining -= 1
	velocity.y = JUMP_VELOCITY


# =========================================
# GRAVIDADE
# =========================================

func aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity.y += obter_gravidade() * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0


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

	is_looking = false
	look_direction = 0

	if player != null:
		var diferenca: float = (
			player.global_position.x - global_position.x
		)

		if absf(diferenca) > stop_distance:
			dash_direction = signf(diferenca)
		else:
			dash_direction = last_player_facing
	else:
		dash_direction = last_player_facing

	animation.scale.x = dash_direction


func processar_dash(delta: float) -> void:
	dash_timer -= delta
	afterimage_timer -= delta

	if afterimage_timer <= 0.0:
		criar_afterimage()
		afterimage_timer = AFTERIMAGE_INTERVAL

	velocity.x = dash_direction * DASH_SPEED
	velocity.y = 0.0

	move_and_slide()

	animation.speed_scale = 1.0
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
	ghost.modulate = Color(1.0, 1.0, 1.0, AFTERIMAGE_ALPHA)

	get_tree().current_scene.add_child(ghost)

	var tween := ghost.create_tween()

	tween.tween_property(
		ghost,
		"modulate:a",
		0.0,
		AFTERIMAGE_LIFETIME
	)

	tween.finished.connect(ghost.queue_free)


# =========================================
# ANIMAÇÕES
# =========================================

func atualizar_animacoes() -> void:
	if is_dead or is_respawning:
		return

	if is_dashing:
		if animation.animation != "dash":
			animation.play("dash")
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

	if is_looking and absf(velocity.x) <= 5.0:
		if look_direction == -1:
			if animation.animation != "look_up":
				animation.play("look_up")
		elif look_direction == 1:
			if animation.animation != "look_down":
				animation.play("look_down")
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
		animation.speed_scale = 1.0

		if animation.animation != "idle":
			animation.play("idle")


# =========================================
# MORTE
# =========================================

func morrer() -> void:
	if is_dead or is_respawning:
		return

	is_dead = true
	is_dashing = false

	velocity = Vector2.ZERO
	death_velocity = DEATH_JUMP_FORCE
	respawn_timer = RESPAWN_DELAY

	jumps_remaining = 0
	jump_request_pending = false
	jump_request_timer = 0.0

	wall_double_jump_pending = false
	wall_double_jump_timer = 0.0

	is_looking = false
	look_direction = 0

	collision_layer = 0
	collision_mask = 0

	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)

	animation.position = Vector2.ZERO
	animation.speed_scale = 1.0
	animation.play("death")


func processar_morte(delta: float) -> void:
	death_velocity += obter_gravidade() * delta
	animation.position.y += death_velocity * delta

	if death_velocity >= 0.0:
		if animation.animation != "death_falling":
			animation.play("death_falling")

	respawn_timer -= delta

	if respawn_timer <= 0.0:
		reaparecer()


# =========================================
# REAPARECIMENTO NO MARKER2D
# =========================================

func reaparecer() -> void:
	if respawn_marker == null or not is_instance_valid(respawn_marker):
		if not respawn_marker_path.is_empty():
			respawn_marker = get_node_or_null(
				respawn_marker_path
			) as Marker2D

	if respawn_marker == null:
		push_error("Violet: configure respawn_marker_path no Inspector.")
		respawn_timer = 1.0
		return

	global_position = respawn_marker.global_position

	animation.position = Vector2.ZERO
	animation.speed_scale = 1.0
	animation.play("idle")

	velocity = Vector2.ZERO
	death_velocity = 0.0

	is_dead = false
	is_respawning = false
	is_dashing = false

	jumps_remaining = MAX_JUMPS

	collision_layer = colisao_original_layer
	collision_mask = colisao_original_mask

	hurtbox.set_deferred("monitoring", true)
	hurtbox.set_deferred("monitorable", true)

	follow_timer = 0.0
	look_timer = 0.0

	jump_request_timer = 0.0
	dash_request_timer = 0.0

	jump_request_pending = false
	dash_request_pending = false

	wall_was_detected = false
	wall_double_jump_pending = false
	wall_double_jump_timer = 0.0

	is_looking = false
	look_direction = 0

	player_was_dashing = false
	player_was_looking = false
	player_was_jumping = false

	if player != null and "pulos_restantes" in player:
		player_jumps_remaining_last = int(
			player.get("pulos_restantes")
		)
	else:
		player_jumps_remaining_last = -1

	following_enabled = false

	if player != null:
		last_player_facing = obter_direcao_player()
		target_direction = last_player_facing

	follow_timer = 0.0


func processar_reaparecimento(delta: float) -> void:
	aplicar_gravidade(delta)
	move_and_slide()


# =========================================
# DETECÇÃO DE INIMIGOS
# =========================================

func _on_hurtbox_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies"):
		morrer()


func _on_hurtbox_area_entered(area: Area2D) -> void:
	# Não morrer ao tocar na área usada para eliminar inimigos.
	if area.is_in_group("enemy_killer"):
		return

	if area.is_in_group("enemies"):
		morrer()
