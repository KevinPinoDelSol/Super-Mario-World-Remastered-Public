## Handles a [Player]'s power-up states: transformations, damage, death,
## bubble respawn, star invincibility, mega mushroom and ice freezing.
##
## Instantiated by [Player] in `_init()` as `power_module`. [Player] calls
## [method handle_power_state] every frame and delegates power-up, damage and
## death actions to this class. Also used by power-up items and player states.
class_name PlayerPower
extends RefCounted

const GOAL_POST_POWER_REWARD = preload("res://Instances/Parts/goal_post_power_reward.tscn")
const ICE_BLOCK = preload("res://Instances/Prefabs/Interactables/ice_block.tscn")
const BIG = preload("res://Resources/PlayerPowerUpState/Big.tres")

var player: Player


func _init(p_player: Player) -> void:
	player = p_player


func level_finish_powerup_reward() -> void:
	if player.riding_yoshi:
		if is_instance_valid(player.yoshi_stored) == false:
			return

		if player.yoshi_stored is HeldObject:
			GameManager.add_life(1, player.global_position)
			player.yoshi_module.yoshi_swallow_item()
			return

	if not player.holding:
		return

	var node = GOAL_POST_POWER_REWARD.instantiate()
	node.global_position = player.held_object.global_position
	node.power_up = player.power_state
	node.is_one_up = player.held_object.reward_life
	SoundManager.play_sfx(SoundManager.magic, player)
	if player.power_state.power_down == null:
		node.power_up = load(CoopManager.BIG)

	ParticleManager.summon_particle(
		ParticleManager.PUFF_SPR, player.held_object.global_position
	)
	player.held_object.queue_free()
	player.add_sibling(node)


func power_up(power: PlayerPowerUpState) -> void:
	if power == null:
		return

	player.player.vibrate_controller(1, 0.2)
	GameManager.add_score(1000, true, player.global_position)
	if power.power_sfx_override:
		SoundManager.play_sfx(power.power_sfx_override, player)
	else:
		player.play_sfx("powerup")

	if player.is_mega:
		GameManager.add_item(power)
		return

	if power == player.power_state or power.power_tier < player.power_state.power_tier:
		GameManager.add_item(power)
		return

	if power.power_tier <= player.power_state.power_tier:
		GameManager.add_item(player.power_state)

	await power_up_animation(player.power_state, power)
	if player.state_machine.state.power_state:
		player.state_machine.transition_to("Normal")

	player.set_power_state(power)
	await player.get_tree().create_timer(0.5, false).timeout
	player.can_crush = true


func power_up_animation(old_power, new_power) -> void:
	player.can_crush = false
	var grow_animation := false
	if new_power.transform_animation:
		play_power_transform_animation()
		return

	var frames_dir = (
		"res://Resources/PlayerSpriteFrames/"
		+ player.character.character_name
		+ "/"
	)
	var old_frames = load(frames_dir + old_power.sprite_frame_name + ".tres")
	var new_frames = load(frames_dir + new_power.sprite_frame_name + ".tres")
	if is_instance_valid(new_frames):
		if new_frames.has_animation(player.sprite.animation) == false:
			player.sprite.animation = "Fall"
			player.current_animation = "Fall"

	await player.get_tree().process_frame
	if old_power.hitbox_size != new_power.hitbox_size:
		grow_animation = true
		player.sprite.process_mode = Node.PROCESS_MODE_ALWAYS
		player.sprite.speed_scale = 1
		player.sprite_speed_scale = 1
		player.sprite.play("Grow")

	player.sprite.show()
	player.get_tree().paused = true
	if not grow_animation:
		for i in 4:
			player.sprite.sprite_frames = old_frames
			await player.get_tree().create_timer(0.07).timeout
			player.sprite.sprite_frames = new_frames
			await player.get_tree().create_timer(0.07).timeout
	else:
		player.sprite.sprite_frames = old_frames
		await player.get_tree().create_timer(0.3, true).timeout
		player.sprite.sprite_frames = new_frames
		player.sprite.stop()
		player.sprite.play("Grow")
		await player.get_tree().create_timer(0.4, true).timeout

	player.current_animation = "Idle"
	player.sprite.process_mode = Node.PROCESS_MODE_INHERIT
	player.get_tree().paused = false


func damage() -> void:
	if player.can_hurt == false:
		return

	if player.invincible:
		return

	if player.riding_yoshi:
		player.yoshi_module.yoshi_hurt()
		return

	if player.power_state.power_down == null:
		die()
		return

	if player.yoshi_eaten:
		return

	if player.power_state == player.small_power_state:
		die()
		return

	player.vibrate_controller(1)
	player.sprite.show()
	player.can_slip = true
	player.disable_damage()
	if player.has_flag("CapeFlying"):
		player.power_script.spin_out()
		return

	if GameManager.reserved_item:
		if (
			player.power_state.power_down.power_tier
			< GameManager.reserved_item.power_tier
			and SettingsManager.settings_file.auto_item_drop
		):
			GameManager.drop_current_held_item()

	if player.state_machine.state.power_state:
		player.state_machine.transition_to("Normal")

	player.play_sfx("powerdown")
	if SettingsManager.settings_file.player_damage_style == 0:
		await power_up_animation(player.power_state, player.power_state.power_down)
		player.set_power_state(player.power_state.power_down)
	else:
		await power_up_animation(player.power_state, load(CoopManager.SMALL))
		player.set_power_state(load(CoopManager.SMALL))


func die(force := false) -> void:
	if player.dead:
		return

	if player.can_hurt == false and force == false:
		return

	if player.state_machine.state.name == "NoClip":
		return

	if player.yoshi_eaten:
		return

	if player.carried:
		player.carrying_player.carry_let_go()

	player.vibrate_controller(1)
	player.release_held_object(false)
	player.carry_let_go()
	if player.riding_yoshi:
		player.yoshi_dismount(true)

	if is_instance_valid(player.held_object):
		player.held_object.let_go()

	player.timer_frozen = true
	player.dead = true
	GameManager.run_states = {}
	player.state_machine.transition_to("Dead")


func bubble_respawn() -> void:
	player.add_to_game()
	var screen_center = player.get_viewport().get_camera_2d().get_screen_center_position()
	var offset = Vector2(randi_range(-240, 240), randi_range(-120, 120) / 2)
	player.global_position = screen_center + offset
	
	player.animation_player.play("BubbleGrow")
	player.state_machine.transition_to("BubbleRevive")
	CoopManager.alive_players.erase(player.player_id)
	CoopManager.game_overed_players.erase(player.player_id)


func set_power_state(power: PlayerPowerUpState) -> void:
	player.power_state = power
	for i in player.power_states:
		i.queue_free()

	for i in player.power_sprite_extras:
		i.queue_free()

	player.power_sprite_extras = []
	if is_instance_valid(player.power_script):
		player.power_script.queue_free()

	await player.get_tree().process_frame
	for i in power.sprite_extras:
		if player.character.power_sprite_extra_replaces.has(i):
			create_power_sprite_extra(player.character.power_sprite_extra_replaces[i])
		else:
			create_power_sprite_extra(i)

	if is_instance_valid(power.power_script):
		create_power_script_node(power)

	if player.state_machine.state.power_state:
		var state_del = player.state_machine.state
		state_del.queue_free()
		player.state_machine.transition_to("Normal")

	player.current_animation = "Idle"
	player.sprite.stop()
	player.sprite.play()


func disable_damage(animation := true) -> void:
	player.can_hurt = false
	if animation:
		play_flash_animation()

	await player.get_tree().create_timer(2, false).timeout
	player.refresh_hitbox()
	player.can_hurt = true


func play_power_transform_animation() -> void:
	player.get_tree().paused = true
	player.sprite.hide()
	ParticleManager.summon_particle(
		ParticleManager.PUFF_SPR, player.global_position - Vector2(0, 16)
	)
	await player.get_tree().create_timer(0.5, true).timeout
	
	player.current_animation = "Idle"
	player.sprite.show()
	player.get_tree().paused = false


func play_flash_animation() -> void:
	for i in 20:
		player.sprite.show()
		await player.get_tree().create_timer(0.05, false).timeout
		player.sprite.hide()
		await player.get_tree().create_timer(0.05, false).timeout

	player.sprite.show()


func super_star() -> void:
	player.star_warning_played = false
	MusicPlayer.super_star()
	player.invincible = true
	player.is_star = true
	player.starman_timer.stop()
	player.starman_timer.start()
	
	await player.starman_timer.timeout
	GameManager.star_ended.emit()
	player.invincible = false
	player.is_star = false


func handle_power_state() -> void:
	var frames_dir = (
		"res://Resources/PlayerSpriteFrames/"
		+ player.character.character_name
		+ "/"
	)
	player.sprite_frame_dir = frames_dir + player.power_state.sprite_frame_name + ".tres"
	player.sprite.sprite_frames = load(player.sprite_frame_dir)
	player.sprite.speed_scale = player.sprite_speed_scale
	player.sprite_speed_scale = clamp(player.sprite_speed_scale, 1, 99999)
	for i in player.power_sprite_extras:
		if player.character.power_sprite_extra_offsets.has(i.extra_name):
			i.position = player.character.power_sprite_extra_offsets[i.extra_name]

	if player.sprite.sprite_frames != null:
		if player.sprite.sprite_frames.has_animation(player.current_animation):
			if player.sprite.animation != player.current_animation:
				player.sprite.play(player.current_animation)

	var big_collision_enabled := false
	if player.riding_yoshi:
		big_collision_enabled = not player.crouching
	elif not player.crouching:
		big_collision_enabled = player.power_state.hitbox_size == "Regular"

	player.big_collision_box.set_deferred("disabled", not big_collision_enabled)
	player.big_hitbox.set_deferred("disabled", not big_collision_enabled)
	
	var corner_wrap := false
	if not player.crouching:
		if not player.is_on_floor():
			corner_wrap = true

	for i in [player.get_node("CornerSlideL"), player.get_node("CornerSlideR")]:
		i.position.y = -30 if player.power_state.hitbox_size == "Regular" else -24
		i.set_deferred("disabled", not corner_wrap)


func create_power_script_node(power: PlayerPowerUpState) -> void:
	for i in power.states:
		player.state_machine.add_state(i)

	var node = PowerScript.new()
	var script = power.power_script
	if player.character.power_state_script_replace.has(power.power_script):
		script = player.character.power_state_script_replace[power.power_script]

	node.set_script(script)
	player.add_child(node)
	player.power_script = node


func create_power_sprite_extra(scene: PackedScene) -> void:
	var node = scene.instantiate()
	player.power_up_extras.add_child(node)
	if player.character.power_sprite_extra_offsets.has(node.extra_name):
		node.position += player.character.power_sprite_extra_offsets[node.extra_name]

	node.player = player
	player.power_sprite_extras.append(node)


func ice_freeze() -> void:
	player.state_machine.transition_to("Freeze", {"Animating" = true})
	var node = ICE_BLOCK.instantiate()
	node.global_position = player.global_position
	node.size = Vector2(1.5, 2)
	node.frozen_target = player
	player.player.set_collision_mask_value(1, false)
	player.player.set_collision_layer_value(1, false)
	GameManager.current_level.add_child(node)


func mega_mushroom_grow() -> void:
	player.player.sprite_speed_scale = 1
	player.player.sprite.speed_scale = 1
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.animation_player.play("MegaGrow")
	player.set_power_state(BIG)
	player.state_machine.transition_to("Freeze", {"Animating" = true})
	player.sprite.play("MegaGrow")
	player.animation_override = "MegaGrow"
	player.current_animation = "MegaGrow"
	SoundManager.play_sfx(SoundManager.mega_mushroom, player)
	MusicPlayer.mega_mushroom()
	player.get_tree().paused = true
	player.is_mega = true
	player.invincible = true
	
	await player.get_tree().create_timer(1).timeout
	player.get_tree().paused = false
	player.animation_override = ""
	player.state_machine.transition_to("Normal")
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.get_node("MegaTimer").start()
