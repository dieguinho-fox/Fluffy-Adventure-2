
extends CharacterBody2D

const SPEED = 300.0
const JUMP_VELOCITY = -558.0
const SAVE_PATH := "user://vidas.save"
const VIDAS_INICIAIS := 3

# MOVIMENTAÇÃO SUAVE

const ACCELERATION := 1800.0
const FRICTION := 1200.0

# SISTEMA DE DASH

const DASH_SPEED := 1200.0
const DASH_DURATION := 0.20
const DASH_COOLDOWN := 5.0

# AFTERIMAGE

const AFTERIMAGE_INTERVAL := 0.05
const AFTERIMAGE_LIFETIME := 0.5
const AFTERIMAGE_ALPHA := 1.0

# SISTEMA DE OLHAR

const LOOK_DELAY := 1.0
const LOOK_CAMERA_OFFSET := 80.0
const LOOK_CAMERA_SPEED := 250.0

var look_hold_timer := 0.0
var is_looking := false
var look_direction := 0
var camera_base_position := Vector2.ZERO

# ZOOM DA CÂMERA APÓS O DIÁLOGO

const DIALOGUE_ZOOM := Vector2(0.66, 0.66)
const DIALOGUE_ZOOM_DURATION := 0.4
const DIALOGUE_ZOOM_WAIT := 3.2

var camera_zoom_original := Vector2.ONE
var dialogue_zoom_tween: Tween = null

# SISTEMA DE PULO DUPLO

const MAX_PULOS := 2
var pulos_restantes: int = MAX_PULOS

# TIMER

const LIMITE_TEMPO := 599
var tempo := 0

# MORTE

const DEATH_JUMP_FORCE := -420.0
const DEATH_GRAVITY := 1200.0
const DEATH_FALL_DISTANCE := 3000.0

var vidas: int = VIDAS_INICIAIS

var is_dashing := false
var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var dash_direction := 1.0

var can_use_door := false
var current_door = null
var using_door := false

var is_dead := false
var death_velocity := 0.0

var morreu_por_tempo := false
var music_was_muted := false
var afterimage_timer := 0.0

# BLOQUEIO DE DIÁLOGO

var dialogue_locked: bool = false

@onready var animation := $anim as AnimatedSprite2D
@onready var remote_transform := $remote as RemoteTransform2D
@onready var jump_sfx: AudioStreamPlayer2D = $jump_sfx as AudioStreamPlayer2D
@onready var playerdie_sfx: AudioStreamPlayer2D = $playerdie_sfx as AudioStreamPlayer2D
@onready var transicao: ColorRect = $transicao

@onready var game_timer: Timer = $HUD/control/container/timer_container/game_timer
@onready var tempo_label: Label = $HUD/control/container/timer_container/timer_counter
@onready var camera: Camera2D = $Camera2D


# =========================================
# INICIALIZAÇÃO
# =========================================

func _ready() -> void:

	add_to_group("player")

	$HUD/control/container/coins_container/coins_label.text = tr("Moedas")
	$HUD/control/container/score_container/score_label.text = tr("Pontos")
	$HUD/control/container/timer_container/timer_label.text = tr("Tempo")

	carregar_vidas()

	animation.speed_scale = 1.0

	camera_base_position = camera.position
	camera_zoom_original = camera.zoom

	atualizar_hud()

	game_timer.timeout.connect(_on_game_timer_timeout)
	game_timer.start()

	# Conecta ao sistema de diálogos.

	var dialog_manager: Node = get_node_or_null(
		"/root/DialogManager"
	)

	if dialog_manager != null:

		if not dialog_manager.dialogue_state_changed.is_connected(
			_on_dialogue_state_changed
		):

			dialog_manager.dialogue_state_changed.connect(
				_on_dialogue_state_changed
			)


# =========================================
# BLOQUEIO DE DIÁLOGO
# =========================================

func _on_dialogue_state_changed(active: bool) -> void:

	dialogue_locked = active

	if active:

		# Cancela um zoom anterior caso outro diálogo comece.

		if dialogue_zoom_tween != null and dialogue_zoom_tween.is_running():
			dialogue_zoom_tween.kill()

		# Cancela ações de movimento.

		is_dashing = false
		dash_timer = 0.0

		velocity.x = 0.0

		# Cancela o sistema de olhar.

		look_hold_timer = 0.0
		is_looking = false
		look_direction = 0

	else:

		var dialog_manager: Node = get_node_or_null("/root/DialogManager")

		if dialog_manager != null:
			if dialog_manager.current_dialogue_id == "goldy_double_2":
				animar_zoom_pos_dialogo()


func animar_zoom_pos_dialogo() -> void:

	# Interrompe qualquer animação anterior de zoom.

	if dialogue_zoom_tween != null and dialogue_zoom_tween.is_running():
		dialogue_zoom_tween.kill()

	dialogue_zoom_tween = create_tween()
	dialogue_zoom_tween.set_trans(Tween.TRANS_SINE)
	dialogue_zoom_tween.set_ease(Tween.EASE_IN_OUT)

	# Vai para o zoom 0.68 suavemente.

	dialogue_zoom_tween.tween_property(
		camera,
		"zoom",
		DIALOGUE_ZOOM,
		DIALOGUE_ZOOM_DURATION
	)

	# Mantém o zoom por 2 segundos.

	dialogue_zoom_tween.tween_interval(DIALOGUE_ZOOM_WAIT)

	# Retorna suavemente ao zoom original da câmera.

	dialogue_zoom_tween.tween_property(
		camera,
		"zoom",
		camera_zoom_original,
		DIALOGUE_ZOOM_DURATION
	)


func atualizar_animacao_bloqueada() -> void:

	animation.speed_scale = 1.0

	if not is_on_floor():

		if velocity.y < 0.0:

			if animation.animation != "jump":
				animation.play("jump")

		else:

			if animation.animation != "falling":
				animation.play("falling")

	else:

		if absf(velocity.x) > 5.0:

			animation.play("run")

		else:

			if animation.animation != "idle":
				animation.play("idle")


# =========================================
# CONTROLE DA PAUSA
# =========================================

func pode_pausar() -> bool:

	if is_dead:
		return false

	if dialogue_locked:
		return false

	if is_dashing or dash_timer > 0.0:
		return false

	if using_door:
		return false

	if not is_on_floor() and velocity.y > 0.0:
		return false

	return true


# =========================================
# SISTEMA DE OLHAR
# =========================================

func atualizar_olhar(delta: float) -> void:

	var tecla_cima: bool = Input.is_action_pressed("olhar_cima")
	var tecla_baixo: bool = Input.is_action_pressed("olhar_baixo")

	var pode_olhar: bool = (
		is_on_floor()
		and not is_dead
		and not is_dashing
		and not using_door
		and not dialogue_locked
		and absf(velocity.x) <= 5.0
	)

	var nova_direcao: int = 0

	if pode_olhar:

		if tecla_cima and not tecla_baixo:
			nova_direcao = -1

		elif tecla_baixo and not tecla_cima:
			nova_direcao = 1

	if nova_direcao != 0:

		if nova_direcao != look_direction:

			look_hold_timer = 0.0
			is_looking = true
			look_direction = nova_direcao

		look_hold_timer += delta

	else:

		look_hold_timer = 0.0
		is_looking = false
		look_direction = 0

	# A câmera tem seu próprio atraso de 1 segundo.

	var camera_target: Vector2 = camera_base_position

	if is_looking and look_hold_timer >= LOOK_DELAY:

		camera_target.y += LOOK_CAMERA_OFFSET * look_direction

	camera.position = camera.position.move_toward(
		camera_target,
		LOOK_CAMERA_SPEED * delta
	)


# =========================================
# SISTEMA DE PORTAS
# =========================================

func usar_porta() -> void:

	if current_door == null:
		return

	is_looking = false
	look_hold_timer = 0.0
	look_direction = 0

	using_door = true
	velocity = Vector2.ZERO

	animation.speed_scale = 1.0
	animation.play("door_anim")

	var tween := create_tween()

	tween.tween_property(
		transicao,
		"modulate:a",
		1.0,
		1.0
	)

	await tween.finished

	teleportar_porta()

	animation.play("idle")

	tween = create_tween()

	tween.tween_property(
		transicao,
		"modulate:a",
		0.0,
		1.0
	)

	await tween.finished

	using_door = false


func teleportar_porta() -> void:

	if current_door == null:
		return

	for door in get_tree().get_nodes_in_group("doors"):

		if door.door_id == current_door.target_door_id:

			global_position = door.get_node("SpawnPoint").global_position

			velocity = Vector2.ZERO

			pulos_restantes = MAX_PULOS

			break


# =========================================
# FÍSICA E MOVIMENTAÇÃO
# =========================================

func _physics_process(delta: float) -> void:

	# MORTE

	if is_dead:

		atualizar_olhar(delta)

		death_velocity += DEATH_GRAVITY * delta

		animation.position.y += death_velocity * delta

		if death_velocity < 0.0:

			if animation.animation != "death":
				animation.play("death")

		else:

			if animation.animation != "death_falling":
				animation.play("death_falling")

		if animation.global_position.y > global_position.y + DEATH_FALL_DISTANCE:
			finalizar_morte()

		return

	# PORTA

	if using_door:

		atualizar_olhar(delta)

		return

	# BLOQUEIO DURANTE DIÁLOGO

	if dialogue_locked:

		# Impede movimento horizontal e ações.

		velocity.x = 0.0

		# Mantém a gravidade funcionando.

		if not is_on_floor():
			velocity += get_gravity() * delta

		move_and_slide()

		atualizar_animacao_bloqueada()

		return

	# ATUALIZA COOLDOWN DO DASH

	if dash_cooldown_timer > 0.0:

		dash_cooldown_timer -= delta

		if dash_cooldown_timer < 0.0:
			dash_cooldown_timer = 0.0

	# PORTAS

	if (
		can_use_door
		and current_door != null
		and Input.is_action_just_pressed("abrir_porta")
	):

		usar_porta()

		return

	# SISTEMA DE OLHAR

	atualizar_olhar(delta)

	# DASH

	if (
		Input.is_action_just_pressed("dash")
		and not is_dashing
		and dash_cooldown_timer <= 0.0
	):

		iniciar_dash()

	if is_dashing:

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

		return

	# GRAVIDADE

	if not is_on_floor():
		velocity += get_gravity() * delta

	# MOVIMENTO LATERAL

	var direction: float = Input.get_axis(
		"andar_esquerda",
		"andar_direita"
	)

	if direction != 0.0:

		velocity.x = move_toward(
			velocity.x,
			direction * SPEED,
			ACCELERATION * delta
		)

		animation.scale.x = direction

	else:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			FRICTION * delta
		)

	# PULO DUPLO

	if is_on_floor():
		pulos_restantes = MAX_PULOS

	if (
		Input.is_action_just_pressed("ui_accept")
		and pulos_restantes > 0
	):

		pulos_restantes -= 1

		velocity.y = JUMP_VELOCITY

		jump_sfx.play()

	move_and_slide()

	# ANIMAÇÕES

	if not is_on_floor():

		animation.speed_scale = 1.0

		if velocity.y < 0.0:
			animation.play("jump")

		else:
			animation.play("falling")

	else:

		if is_looking:

			animation.speed_scale = 1.0

			if look_direction == -1:

				if animation.animation != "look_up":
					animation.play("look_up")

			elif look_direction == 1:

				if animation.animation != "look_down":
					animation.play("look_down")

		elif absf(velocity.x) > 5.0:

			animation.play("run")

			var velocidade_horizontal: float = absf(velocity.x)

			var velocidade_normalizada: float = clampf(
				velocidade_horizontal / SPEED,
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

			if animation.animation == "wait":
				pass

			elif animation.animation != "idle":
				animation.play("idle")

			elif not animation.is_playing():
				animation.play("wait")


# =========================================
# SISTEMA DE DASH
# =========================================

func iniciar_dash() -> void:

	is_dashing = true

	dash_timer = DASH_DURATION

	dash_cooldown_timer = DASH_COOLDOWN

	afterimage_timer = 0.0

	look_hold_timer = 0.0
	is_looking = false
	look_direction = 0

	if animation.scale.x >= 0.0:
		dash_direction = 1.0

	else:
		dash_direction = -1.0

	animation.scale.x = dash_direction


# =========================================
# AFTERIMAGE
# =========================================

func criar_afterimage() -> void:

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

	ghost.scale = Vector2.ONE

	ghost.flip_h = false
	ghost.flip_v = animation.scale.x < 0.0

	ghost.centered = animation.centered
	ghost.offset = animation.offset

	ghost.z_index = 0

	ghost.modulate = Color(
		1.0,
		1.0,
		1.0,
		AFTERIMAGE_ALPHA
	)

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
# TIMER
# =========================================

func _on_game_timer_timeout() -> void:

	if is_dead:
		return

	tempo += 1

	atualizar_hud()

	var tempo_restante := LIMITE_TEMPO - tempo

	if tempo_restante <= 10:

		if tempo % 2 == 0:
			tempo_label.modulate = Color.RED

		else:
			tempo_label.modulate = Color.WHITE

	else:

		tempo_label.modulate = Color.WHITE

	if tempo >= LIMITE_TEMPO:

		game_timer.stop()

		morreu_por_tempo = true

		perder_vida()


func atualizar_hud() -> void:

	var minutos = tempo / 60
	var segundos = tempo % 60

	tempo_label.text = "%02d:%02d" % [
		minutos,
		segundos
	]


# =========================================
# DETECÇÃO DE INIMIGOS / DEATHZONE
# =========================================

func _on_hurtbox_body_entered(body: Node2D) -> void:

	if body.is_in_group("enemies") and not is_dead:
		perder_vida()


func _on_hurtbox_area_entered(area: Area2D) -> void:

	print(area.name)

	if area.is_in_group("enemies") and not is_dead:
		perder_vida()


# =========================================
# SISTEMA DE VIDAS
# =========================================

func perder_vida() -> void:

	if is_dead:
		return

	is_dead = true

	game_timer.stop()

	velocity = Vector2.ZERO

	is_dashing = false

	pulos_restantes = 0

	look_hold_timer = 0.0
	is_looking = false
	look_direction = 0

	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)

	var music_bus := AudioServer.get_bus_index("Music")

	if music_bus != -1:

		music_was_muted = AudioServer.is_bus_mute(music_bus)

		AudioServer.set_bus_mute(music_bus, true)

	playerdie_sfx.play()

	death_velocity = DEATH_JUMP_FORCE

	animation.play("death")

	if morreu_por_tempo:
		return

	if vidas > 0:
		vidas -= 1

	salvar_vidas()


func finalizar_morte() -> void:

	if playerdie_sfx.playing:
		return

	var music_bus := AudioServer.get_bus_index("Music")

	if music_bus != -1:
		AudioServer.set_bus_mute(music_bus, music_was_muted)

	if morreu_por_tempo:

		Achievements.unlock_achievement("final_secreto")

		get_tree().change_scene_to_file(
			"res://cenas/creditos_lite.tscn"
		)

		return

	if vidas <= 0:

		zerar_vidas()

		get_tree().change_scene_to_file(
			"res://cenas/gameover.tscn"
		)

	else:

		ir_para_tela_de_carregamento()


func ir_para_tela_de_carregamento() -> void:

	var cena_atual := get_tree().current_scene.scene_file_path

	var nome_base := cena_atual.get_file().get_basename()

	var caminho := "res://cenas/%s_carregamento.tscn" % nome_base

	get_tree().change_scene_to_file(caminho)


# =========================================
# SAVE / LOAD
# =========================================

func salvar_vidas() -> void:

	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.WRITE
	)

	if file:

		file.store_32(vidas)

		file.close()


func carregar_vidas() -> void:

	if FileAccess.file_exists(SAVE_PATH):

		var file := FileAccess.open(
			SAVE_PATH,
			FileAccess.READ
		)

		if file:

			vidas = file.get_32()

			file.close()

			if vidas <= 0:

				vidas = VIDAS_INICIAIS

				salvar_vidas()

	else:

		vidas = VIDAS_INICIAIS

		salvar_vidas()


func zerar_vidas() -> void:

	if FileAccess.file_exists(SAVE_PATH):

		DirAccess.remove_absolute(SAVE_PATH)
