@icon("res://Assets/Sprites/Editor/Icons/Player.png")
class_name Player
extends CharacterBody2D

const BUBBLE_PARTICLE = preload("res://Instances/Particles/Player/bubble_particle.tscn")

const climb_speed := 50
const climb_sprint := 80
const p_max := 112.0
const jump_gravity := 11.25
const fall_gravity := 22.5

enum Slopes {GRADUAL = 11, NORMAL = 23, STEEP = 45, VERY_STEEP = 67}

signal landed_on_ground
signal debug_settings_open
signal level_finish_complete
signal on_jump

var yoshi_module: PlayerYoshi
var power_module: PlayerPower
var carry_module: PlayerCarry
var holding_module: PlayerHolding
var combat_module: PlayerCombat

func _init() -> void:
	yoshi_module = PlayerYoshi.new(self)
	power_module = PlayerPower.new(self)
	carry_module = PlayerCarry.new(self)
	holding_module = PlayerHolding.new(self)
	combat_module = PlayerCombat.new(self)

# --- General state ---
var current_animation := "Idle"
var player: Player = self

var can_land := false
var can_jump := true
var can_crush := true
var invincible := false
var vardelta := 0.0
var can_step := false
var force_crouch := false
var spin_free := false
var can_turn := false

var facing_direction := 1
var turning := false
var direction := 1
var input_direction := 0
var velocity_direction := 1
var slope_direction := 1
var velocity_lerp := Vector2.ZERO
var gravity := 0.0
var sprinting := false
var current_slope_height := 0.0
var moving_up_slope := false
var can_move := true
var can_damage := true
var can_hurt := true
var can_slip := true
var can_dive := true
var can_bump := true

var timer_frozen := false
var dead := false
var out_of_game := false
var clone := false
var state := ""

var score_save := 0
var p_meter := 0.0
var star_points_goal := 0
var jump_combo := 0
var combo_vals := [100, 200, 400, 800, 1000, 2000, 4000, 8000, 0]
var flags := {}
var flip_panel: FlipPanel = null
var riding_cloud: LakituCloud = null
var cosmic_route := []

@export var starting_direction := 1
@export var fast_death := false ## Keeps death quick and skips losing lives (Kaizo).
@export var camera_down := false ## Moves the camera down on spawn.
@export var vertical_camera := false ## Widens camera margins for vertical levels.

var player_id := 0
var character: CharacterResource = null
var animation_override := ""
var sprite_frame_dir := ""
var sprite_speed_scale := 1.0

# --- States / modes ---
var sliding := false
var swimming := false
var climbing := false
var flying := false
var fluttering := false
var crouching := false
var running := false
var skidding := false
var spinning := false
var attacking := false
var ground_pounding := false
var ground_pound_land_timer := 1.0

var spin_attacking := false
var spin_jumping := false
var jump_queued := false
var jumped := false
var run_jumped := false
var no_wall_jump := false
var can_wall_climb := true

var on_triangle_block := false
var on_ice := false
var on_snow := false
var in_shell := false

var can_fire := true
var fire_attack := false
var fire_meter := 1.0
var metal_meter := 0.0

var climb_punch := false
var climb_area_velocity := Vector2.ZERO
var climb_x_lock := false
var climb_x_position := 0.0

var water_current_speed := Vector2.ZERO
var water_skimmed := false
var pipe_travel_path: Curve2D = null
var pipe_travel_reverse := false
var pipe_travel_destination: PipeToPipeArea = null
var pipe_travel_speed := 200
var pipe_direction := ""

# --- Power-ups ---
var power_script: PowerScript = null
var power_states: Array[PlayerState] = []
var power_sprite_extras: Array[Node] = []
var power_state: PlayerPowerUpState
var power_state_name := ""
var current_power := ""

var is_mega := false
var is_star := false
var star_warning_played := false

# --- Yoshi ---
var yoshi_animation_override := ""
var yoshi_perma_fly := false
var yoshi_tongue := false
var stand_yoshi_tongue := false
var yoshi_stomp := false
var can_ride_yoshi := true
var riding_yoshi := false
var yoshi_colour: Yoshi.colours
var yoshi_stored: Node = null
var yoshi_item: Node = null
var yoshi_flying := false
var yoshi_berries_eaten := [0, 0, 0]
var yoshi_eaten := false ## has the player been eaten by another yoshi?

# --- Carrying / holding ---
var carrying := false
var carried := false
var can_pickup := true
var holding := false
var held_object = null
var carry_target: Node2D = null
var carry_height := 16.0
var carrying_player: Player = null ## The player that is carrying this one!

static var held_item_scene = null
static var first_load := true
static var current_level_route: PlayerGhost

# --- Node references ---
@onready var spawn_position := global_position
@onready var starting_position := global_position
@onready var powerup_extras_node: Node2D = $Sprite/PowerupExtras
@onready var power_up_extras: Node2D = $Sprite/PowerupExtras
@onready var hold_position_animations: AnimationPlayer = $Sprite/HoldPosition/Animations
@onready var hold_position: RemoteTransform2D = $Sprite/HoldPosition
@onready var yoshi_tongue_node: Sprite2D = $Yoshi/Body/Head/Tongue
@onready var yoshi_tongue_line: Line2D = $Yoshi/Body/Head/TongueLine
@onready var yoshi_animations: AnimationPlayer = $Yoshi/YoshiAnimations
@onready var yoshi_mario_point: Node2D = $Yoshi/MarioPoint
@onready var yoshi_head: Sprite2D = $Yoshi/Body/Head
@onready var yoshi_body: Sprite2D = $Yoshi/Body
@onready var head_animations: AnimationPlayer = $Yoshi/Body/Head/HeadAnimations
@onready var yoshi: Node2D = $Yoshi
@onready var yoshi_hack = Yoshi.new()
@onready var yoshi_scene = preload("res://Instances/Prefabs/Interactables/yoshi.tscn")
@onready var invicibility_glimmer: GPUParticles2D = $Particles/InvicibilityGlimmer
@onready var air_twirl_particles: GPUParticles2D = $Particles/AirTwirl
@onready var particles: Node = $Particles
@onready var bubble_particle: GPUParticles2D = $Particles/Bubble
@onready var skid_particles: GPUParticles2D = $Particles/Skid
@onready var flash = preload("res://Instances/Parts/flash_particle.tscn")
@onready var flash_animation_player: AnimationPlayer = $Sprite/Flash
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var big_collision_box: CollisionShape2D = $BigCollisionBox
@onready var small_hitbox: CollisionShape2D = $Hitbox/SmallHitbox
@onready var big_hitbox: CollisionShape2D = $Hitbox/BigHitbox
@onready var hitbox_area: Area2D = $Hitbox
@onready var spin_attack_shape: CollisionShape2D = $AttackBoxes/SpinAttack/CollisionShape2D
@onready var spin_attack_hitbox: Area2D = $AttackBoxes/SpinAttack
@onready var camera: Camera2D = $Camera
@onready var liquid_checker: Node2D = $LiquidCheck
@onready var ice_check: RayCast2D = $Raycasts/IceCheck
@onready var starman_timer: Timer = $Timers/StarmanTimer
@onready var jump_buffer: Timer = $Timers/JumpBuffer
@onready var state_machine: Node = $States
@onready var normal: Node = $States/Normal
@onready var character_script: Node = $CharacterScript
@onready var carry_position: Marker2D = $CarryPosition
@onready var carry_collision: CollisionShape2D = $CarryCollision
@onready var step_collision: CollisionShape2D = $StepCollision
@onready var step_collision_2: CollisionShape2D = $StepCollision2
@onready var collision_check: StaticBody2D = $CrushCollisionCheck
@onready var on_screen_notifier: VisibleOnScreenNotifier2D = $OnScreenNotifier
@onready var id_label_pos: Node2D = $CanvasLayer/Node2D
@onready var player_id_label: Label = $CanvasLayer/Node2D/PlayerIDLabel
@onready var skid_sfx: AudioStreamPlayer2D = $SkidSFX
@onready var ice_skid_sfx: AudioStreamPlayer2D = $IceSkidSFX
@onready var fire_ball_scene = preload("res://Instances/Prefabs/Projectiles/fireball.tscn")
@onready var small_power_state = preload("res://Resources/PlayerPowerUpState/Small.tres")

func _exit_tree() -> void:
	Yoshi.yoshi_amount -= 1
	CoopManager.player_amount -= 1
	for i in [CoopManager.alive_players, CoopManager.active_players, CoopManager.players]:
		i.erase(player_id)

func _ready() -> void:
	direction = starting_direction
	CoopManager.bubble_fly_away = false
	CoopManager.active_players[player_id] = self
	CoopManager.alive_players[player_id] = self

	set_character(CoopManager.player_characters[player_id])
	set_power_state(load(CoopManager.player_power_states[player_id]))
	riding_yoshi = CoopManager.player_yoshis[player_id]
	if GameManager.current_level_info != null:
		if GameManager.current_level_info.yoshi_allowed == false:
			riding_yoshi = false
	if riding_yoshi:
		Yoshi.yoshi_amount += 1

	CoopManager.player_spawned.emit()
	player_id_label.text = str(player_id + 1)
	player_id_label.modulate = CoopManager.player_colours[player_id]
	CoopManager.players[player_id] = self
	CoopManager.active_players[player_id] = self
	CoopManager.player_amount += 1

	if camera_down:
		var pos := global_position.y
		player.global_position.y += 128
		camera.align()
		global_position.y = pos
	if vertical_camera:
		camera.drag_top_margin = 0
		camera.drag_bottom_margin = 0.2

	yoshi_colour = CoopManager.yoshi_colours[player_id]
	timer_frozen = false
	if first_load:
		GameManager.time = 400
	first_load = false
	GameManager.yoshi_present = riding_yoshi
	if power_state == null:
		power_state = small_power_state
	if riding_yoshi:
		can_ride_yoshi = false

	show()
	if is_instance_valid(GameManager.current_level):
		camera.top_level = GameManager.current_level.lock_camera
		camera.limit_right = GameManager.current_level.camera_left_end_position
		camera.limit_top = GameManager.current_level.camera_top_end_position + 16
		if (
			GameManager.checkpoint_level != ""
			and GameManager.current_level.scene_file_path == GameManager.checkpoint_level
		):
			self.global_position = GameManager.checkpoint_position
	CoopManager.coop_camera.global_position = global_position
	player.direction = starting_direction
	camera.global_position = global_position
	if CoopManager.get_first_any_player() != self:
		$CanvasLayer/MainHUD.queue_free()

	await get_tree().physics_frame
	if CoopManager.game_overed_players.has(player_id):
		remove_from_game()
	elif CoopManager.dead_players.has(player_id):
		await get_tree().create_timer(0.1, false).timeout
		bubble_respawn()

func _process(delta: float) -> void:
	var label_height = -39
	if power_state.hitbox_size == "Small":
		label_height = -30
	var label_origin := get_global_transform_with_canvas().origin
	id_label_pos.global_position = label_origin + Vector2(0, label_height)
	player_id_label.visible = (
		CoopManager.coop_enabled
		and CoopManager.splitscreen == false
		and CoopManager.players_connected > 1
		and CoopManager.active_players.has(player_id)
		and not out_of_game
	)

	if GameManager.time <= 0:
		die()
	$Sprite/Crown.visible = CoopManager.crown_player == player_id
	yoshi_module.handle_yoshi(delta)
	MusicPlayer.is_yoshi = riding_yoshi
	GameManager.riding_yoshi = riding_yoshi
	if Input.is_action_just_pressed("debug_settings"):
		debug_settings_open.emit()
	if power_state:
		power_state_name = power_state.state_name
	if global_position.y > 112:
		die(true)

	particles.scale.x = direction
	holding_module.handle_holding()
	power_module.handle_power_state()
	carry_module.handle_carrying(delta)
	var move_left = CoopManager.get_player_input_str("move_left", player.player_id)
	var move_right = CoopManager.get_player_input_str("move_right", player.player_id)
	input_direction = sign(Input.get_axis(move_left, move_right))

	if holding:
		var run_action = CoopManager.get_player_input_str("run", player.player_id)
		if Input.is_action_just_released(run_action):
			release_held_object()

	if is_star:
		if int(starman_timer.time_left) == 3:
			if star_warning_played == false:
				SoundManager.play_sfx(SoundManager.starman_low, self)
				star_warning_played = true
		material.set_shader_parameter("strength", 0.35)
	else:
		material.set_shader_parameter("strength", 0)
	invicibility_glimmer.emitting = is_star
	spin_attack_shape.set_deferred("disabled", not spin_attacking)

	if player.hitbox_area.monitoring:
		var climbable := player.hitbox_area.get_overlapping_areas().any(
			player.is_climbable
		)
		if climbable and not swimming and not climbing and not dead:
			var move_up = CoopManager.get_player_input_str("move_up", player.player_id)
			if Input.is_action_pressed(move_up) and not riding_yoshi and not holding:
				state_machine.transition_to("Climb")
	if Input.is_action_just_pressed("noclip") and OS.is_debug_build():
		if state_machine.state.name == "NoClip":
			state_machine.transition_to("Normal")
		else:
			state_machine.transition_to("NoClip")

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("debug_secret"):
		state_machine.transition_to("NoClip")
	if Input.is_action_just_pressed("debug_clear"):
		state_machine.transition_to("AnimationTest")

	can_turn = riding_yoshi or holding or carrying
	if hitbox_area.monitoring:
		var overlapping := hitbox_area.get_overlapping_areas()
		can_jump = not overlapping.any(
			func(area): return area is JumpDisableArea
		)
		for i in overlapping:
			if i is JumpDisableArea:
				player.jump_queued = false
				if i.player_slow:
					player.velocity.x = clamp(player.velocity.x, -50, 50)

	if player.is_on_floor() and (not sliding and not is_star):
		jump_combo = 0
	vardelta = delta
	CoopManager.player_power_states[player_id] = power_state.resource_path
	combat_module.check_for_collisions()

	if get_floor_normal().x < 0:
		slope_direction = -1
	elif get_floor_normal().x > 0:
		slope_direction = 1
	elif is_equal_approx(get_floor_normal().x, 0):
		slope_direction = 0
	moving_up_slope = player.direction == -slope_direction
	velocity_direction = sign(player.velocity.x)
	set_collision_mask_value(19, state_machine.state.name == "Climb")
	$Raycasts/WallJumpWall.target_position.x = 4 * direction
	no_wall_jump = $Raycasts/WallJumpWall.is_colliding()

	if is_mega:
		for i in hitbox_area.get_overlapping_bodies():
			if i is Block:
				i.shatter()
	if player.is_on_ceiling() and player.is_on_floor() == false and can_bump:
		bump_ceiling()
	elif player.is_on_floor():
		can_bump = true
	if is_on_floor():
		can_dive = true
		can_wall_climb = true

	if can_move:
		move_and_slide()
	velocity_lerp = lerp(velocity_lerp, velocity, delta * 10)
	on_ice = ice_check.is_colliding()

# --- Core ---
func set_character(char: CharacterResource) -> void:
	character = char
	if char.character_script != null:
		character_script.queue_free()
		character_script = Node.new()
		character_script.set_script(char.character_script)
		add_child(character_script)

func add_to_game() -> void:
	CoopManager.active_players[player_id] = self
	CoopManager.alive_players[player_id] = self
	show()
	out_of_game = false

func remove_from_game() -> void:
	carry_let_go()
	CoopManager.player_amount -= 1
	out_of_game = true
	CoopManager.active_players.erase(player_id)
	CoopManager.alive_players.erase(player_id)
	state_machine.transition_to("Freeze")
	hide()

func water_enter(current_speed) -> void:
	in_shell = state_machine.state.name == "ShellSlide"
	water_current_speed = current_speed
	if in_shell:
		return
	if power_state.can_water_damage:
		damage()
	elif (
		state_machine.state.can_change
		and state_machine.state.name != "Pipe"
	):
		state_machine.transition_to("Swim", {current = current_speed})

func water_exit() -> void:
	if (
		in_shell
		or CoopManager.pipe_exiting
		or out_of_game
		or state_machine.state.name != "Swim"
	):
		return
	var move_up = CoopManager.get_player_input_str("move_up", player.player_id)
	if Input.is_action_pressed(move_up):
		velocity.y = -300
	else:
		velocity.y = -150
	state_machine.transition_to("Normal")

func enter_pipe(pipe_direction := "Down", pipe: Node = null) -> void:
	if state_machine.state.name == "Pipe":
		return
	carry_let_go()
	var data := {
		"Enter": true,
		"Direction": pipe_direction,
		"GroundPound": ground_pounding,
		"Pipe": pipe
	}
	state_machine.transition_to("Pipe", data)

func exit_pipe(pipe: Node, pipe_direction := "Down") -> void:
	if state_machine.state.name == "Pipe":
		return
	add_to_game()
	sprite.hide()
	if pipe.cannon_exit:
		state_machine.transition_to("Freeze")
		global_position = pipe.global_position
		reset_physics_interpolation()
		sprite.show()
		GameManager.can_pause = true
		state_machine.transition_to("Normal")
		player.vibrate_controller(1, 0.25)
		p_meter = p_max
		velocity.x = 480
		velocity.y = -480
		sprinting = true
		play_sfx("bullet")
		running = true
	else:
		var data := {"Exit": true, "Direction": pipe_direction, "Pipe": pipe}
		state_machine.transition_to("Pipe", data)

func get_slope_height(normal := Vector2.UP) -> int:
	var slope_arr := [
		0, Player.Slopes.GRADUAL, Player.Slopes.NORMAL,
		Player.Slopes.STEEP, Player.Slopes.VERY_STEEP
	]
	var diff_arr := []
	for i in slope_arr:
		var current_slope_angle = abs(rad_to_deg(normal.angle() + deg_to_rad(90)))
		var diff = abs(current_slope_angle - i)
		diff_arr.append(diff)
	return slope_arr[diff_arr.find(diff_arr.min())]

func is_on_slope() -> bool:
	return current_slope_height != 0

func is_climbable(area: Area2D) -> bool:
	return area is Climbable

func play_turn_animation(new_direction := 1) -> void:
	turning = true
	player.yoshi_animations.stop(false)
	if SettingsManager.sprite_settings.yoshi == 0:
		player.yoshi_animations.play("TurnClassic")
	else:
		player.yoshi_animations.play("Turn")
	if player.riding_yoshi:
		await get_tree().create_timer(0.2, false).timeout
	else:
		await get_tree().create_timer(0.1, false).timeout
	player.facing_direction = new_direction
	turning = false

func handle_turn_stuff(yoshi := true, hold := true) -> void:
	if player.holding:
		if hold == false:
			player.facing_direction = player.input_direction
			return
	if player.riding_yoshi:
		if yoshi == false:
			player.facing_direction = player.input_direction
			return
	if not player.yoshi_tongue and not player.turning:
		if player.input_direction != 0:
			if not can_turn:
				player.facing_direction = player.input_direction
			elif (
				player.facing_direction != player.input_direction
				and not player.turning
			):
				player.play_turn_animation(player.input_direction)
		player.sprite.scale.x = player.facing_direction

func has_flag(flag_name := "") -> bool:
	if flags.has(flag_name):
		return flags.get(flag_name)
	return false

func add_jump_combo() -> void:
	play_sfx("stomp_attack", 1 + (float(jump_combo) / 10))
	jump_combo += 1
	jump_combo = clamp(jump_combo, 0, combo_vals.size() - 1)
	if jump_combo >= 8:
		SoundManager.play_sfx(SoundManager.one_up, self)
		GameManager.add_life(1, global_position)
		return
	GameManager.add_score(combo_vals[jump_combo], true, global_position)

func game_over() -> void:
	GameManager.game_over()

func level_finish() -> void:
	if riding_cloud != null:
		riding_cloud.queue_free()

func boss_defeated(cutscene := "", primary := false) -> void:
	carry_let_go()
	var data := {
		"Secret": false,
		"Bonus": false,
		"Boss": true,
		"Level": cutscene,
		"Cutscene": primary
	}
	state_machine.transition_to("LevelFinish", data)
	GameManager.run_states = {}

func screenshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://Screenshots")
	await get_tree().physics_frame
	var capture = get_viewport().get_texture().get_image()
	var time = Time.get_datetime_string_from_datetime_dict(
		Time.get_datetime_dict_from_system(), false
	)
	time = time.replace(":", "-")
	var file_name = "user://Screenshots/" + time + ".png"
	capture.save_png(file_name)
	SoundManager.play_ui_sound(SoundManager.correct)

func vibrate_controller(strength := 0.5, duration := 0.1) -> void:
	Input.start_joy_vibration(
		CoopManager.player_device_ids[player_id], strength, strength, duration
	)

func play_sfx(sfx_name := "", pitch := 1.0) -> void:
	SoundManager.play_sfx(get_sfx(sfx_name), self, pitch)

func play_global_sfx(sfx_name := "", pitch := 1.0) -> void:
	SoundManager.play_global_sfx(get_sfx(sfx_name), pitch)

func play_ui_sfx(sfx_name := "", pitch := 1.0) -> void:
	SoundManager.play_ui_sfx(get_sfx(sfx_name), pitch)

func get_sfx(sfx_name := "") -> String:
	if character.sound_library.sounds.has(sfx_name):
		return character.sound_library.sounds[sfx_name].resource_path
	else:
		return ""

# --- Signal callbacks ---
func _on_jump_buffer_timeout() -> void:
	jump_queued = false

func _on_online_packet_delay_timeout() -> void:
	OnlineManager.upload_level_player_packet(self)

func _on_water_bubble_timer_timeout() -> void:
	if state_machine.state.name == "Swim":
		var node = BUBBLE_PARTICLE.instantiate()
		node.global_position = global_position - Vector2(0, 16)
		add_sibling(node)
	$WaterBubbleTimer.start(randf_range(0.5, 2))

func _on_hitbox_area_entered(area: Area2D) -> void:
	if state_machine.state.name == "Freeze":
		return
	if area.owner is Player:
		combat_module.player_collision_query(area.owner)
	elif area.owner is Enemy:
		if area.owner.z_index_dependant:
			if area.owner.z_index != z_index:
				return
		combat_module.enemy_collision_query(area.owner, area)

func _on_spin_attack_area_entered(area: Area2D) -> void:
	combat_module.spin_attack_area_entered(area)

func _on_fence_punch_hitbox_area_entered(area: Area2D) -> void:
	combat_module.fence_punch_area_entered(area)

func _on_slam_hitbox_area_entered(area: Area2D) -> void:
	combat_module.slam_hitbox_area_entered(area)

# --- Yoshi ---
func check_yoshi_item(item := yoshi_item) -> void:
	yoshi_module.check_yoshi_item(item)

func yoshi_berry_eat(colour := 0) -> void:
	await yoshi_module.yoshi_berry_eat(colour)

func yoshi_use_tongue() -> void:
	yoshi_module.yoshi_use_tongue()

func yoshi_mount(_yosh: Yoshi) -> void:
	await yoshi_module.yoshi_mount(_yosh)

func yoshi_dismount(hurt := false) -> void:
	await yoshi_module.yoshi_dismount(hurt)

func yoshi_tongue_hit(area: Area2D) -> void:
	yoshi_module.yoshi_tongue_hit(area)

func yoshi_grab_wings() -> void:
	await yoshi_module.yoshi_grab_wings()

# --- Power-ups ---
func level_finish_powerup_reward() -> void:
	power_module.level_finish_powerup_reward()

func power_up(power: PlayerPowerUpState) -> void:
	await power_module.power_up(power)

func damage() -> void:
	await power_module.damage()

func die(force := false) -> void:
	power_module.die(force)

func bubble_respawn() -> void:
	power_module.bubble_respawn()

func set_power_state(power: PlayerPowerUpState) -> void:
	await power_module.set_power_state(power)

func disable_damage(animation := true) -> void:
	await power_module.disable_damage(animation)

func super_star() -> void:
	await power_module.super_star()

func ice_freeze() -> void:
	power_module.ice_freeze()

func mega_mushroom_grow() -> void:
	await power_module.mega_mushroom_grow()

# --- Carrying ---
func carry_let_go() -> void:
	carry_module.carry_let_go()

func carry_grab(target: Node2D) -> void:
	carry_module.carry_grab(target)

func is_carriable(area: Area2D) -> bool:
	return carry_module.is_carriable(area)

# --- Holding ---
func release_held_object(can_kick := true) -> void:
	await holding_module.release_held_object(can_kick)

func held_object_kick() -> void:
	holding_module.held_object_kick()

func play_kick_animation() -> void:
	await holding_module.play_kick_animation()

func pickup_object(object) -> void:
	await holding_module.pickup_object(object)

# --- Combat ---
func bump_ceiling() -> void:
	combat_module.bump_ceiling()

func refresh_hitbox() -> void:
	await combat_module.refresh_hitbox()

func crush_check() -> void:
	combat_module.crush_check()

func force_crouch_check() -> void:
	combat_module.force_crouch_check()

func spiky_jump() -> void:
	combat_module.spiky_jump()

func bounce_off() -> void:
	combat_module.bounce_off()

func spin_bounce_off(enemy := false) -> void:
	combat_module.spin_bounce_off(enemy)

func bounce_point_rel(point_position := Vector2.ZERO, score := true) -> void:
	combat_module.bounce_point_rel(point_position, score)

func summon_flash_particle(offset := Vector2.ZERO) -> void:
	combat_module.summon_flash_particle(offset)

func slam_attack() -> void:
	await combat_module.slam_attack()
