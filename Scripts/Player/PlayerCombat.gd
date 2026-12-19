## Resolves block bumps, enemy and player contact, and combat moves (spin
## attack, fence punch, ground pound and stomp bounces) for a [Player].
##
## Instantiated by [Player] in `_init()` as `combat_module`. [Player] calls
## [method check_for_collisions] every physics frame and forwards hitbox area
## callbacks to this class.
class_name PlayerCombat
extends RefCounted

var player: Player


func _init(p_player: Player) -> void:
	player = p_player


func bump_ceiling() -> void:
	player.can_bump = false
	player.vibrate_controller(0.5)
	player.play_sfx("bump")


func refresh_hitbox() -> void:
	player.hitbox_area.set_deferred("monitoring", false)
	player.hitbox_area.set_deferred("monitorable", false)
	for i in 2:
		await player.get_tree().physics_frame

	player.hitbox_area.set_deferred("monitorable", true)
	player.hitbox_area.set_deferred("monitoring", true)


func check_for_collisions() -> void:
	var direction_strings = ["Up", "Down", "Left", "Right"]
	var direction_vectors = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	if player.carried:
		return

	for i in 4:
		var current_string: String = direction_strings[i]
		var current_vector: Vector2 = direction_vectors[i]
		var collision = player.move_and_collide(
			(current_vector / 2) + (player.velocity * player.vardelta), true, 0.08
		)
		if is_instance_valid(collision) == false:
			continue

		if collision.get_collider() is Block:
			if current_vector.dot(-collision.get_normal()) <= 0.25:
				continue

			if is_valid_collision(collision, current_string):
				collision.get_collider().block_hit(current_string)
				return


func is_valid_collision(
	collision: KinematicCollision2D, direction_string := ""
) -> bool:
	var valid := false
	var collider = collision.get_collider()
	if collider is Block:
		collider.player = player
		
		if (
			(direction_string == "Left" or direction_string == "Right")
			and collider.enable_side_hits
		):
			if player.spin_attacking:
				valid = true
		elif direction_string == "Down" and collider.enable_ground_pounds:
			if collider.can_hit and player.ground_pounding:
				if player.power_state.hitbox_size == "Regular":
					collider.ground_pounded.emit()
				valid = true
				collider.on_ground_pound(player)
		elif direction_string == "Up":
			if player.velocity.y < 100:
				valid = true

	return valid


func crush_check() -> void:
	if CoopManager.pipe_exiting or player.out_of_game:
		return

	if player.can_jump == false:
		return

	if player.player.is_on_floor():
		force_crouch_check()

	var crush_check_node = player.get_node("CrushCheck")
	if crush_check_node.test_move(
		player.global_transform, Vector2.ZERO, null, 0
	) == false:
		return

	var on_floor := player.player.is_on_floor()
	var on_wall := player.player.is_on_wall()
	var on_ceiling := player.player.is_on_ceiling()
	if on_floor == false and on_wall and on_ceiling == false:
		player.die(true)
	elif on_floor == false and on_wall == false and on_ceiling:
		player.die(true)


func force_crouch_check() -> void:
	var force_check = player.get_node("ForceCrouchCheck")
	player.force_crouch = (
		force_check.test_move(force_check.global_transform, Vector2.UP * 2)
		and player.power_state.hitbox_size == "Regular"
	)


func spin_attack_area_entered(area: Area2D) -> void:
	if area.owner is Enemy:
		var enemy = area.owner as Enemy
		if enemy.can_cape_damage:
			enemy.player = player
			enemy.melee_attack()
			return
	elif area.owner is Shell:
		var shell = area.owner as Shell
		shell.velocity.x = 0
		shell.velocity.y = -400
		shell.moving = false
		shell.shell_moving = false
		shell.can_pickup = true
		shell.flipped = true


func fence_punch_area_entered(area: Area2D) -> void:
	if area.owner is Enemy:
		area.owner.damage()
		SoundManager.play_sfx(SoundManager.kick, player)


func slam_attack() -> void:
	player.player.vibrate_controller()
	GameManager.shake_camera(30)
	SoundManager.play_sfx(SoundManager.bullet, player.player)
	ParticleManager.summon_particle(
		ParticleManager.GROUND_POUND_IMPACT, player.player.global_position
	)
	
	var slam_shape: CollisionShape2D = player.get_node(
		"SlamHitbox/CollisionShape2D"
	)
	slam_shape.set_deferred("disabled", false)
	for i in 3:
		await player.get_tree().physics_frame

	slam_shape.set_deferred("disabled", true)


func slam_hitbox_area_entered(area: Area2D) -> void:
	if area.owner is Enemy and area.owner.is_on_floor():
		area.owner.melee_attack()

	if area.owner is HeldObject:
		if area.owner.destructable and area.owner.held == false:
			area.owner.die()


func spiky_jump() -> void:
	player.player.vibrate_controller(0.6)
	if (
		Input.is_action_pressed(
			CoopManager.get_player_input_str("jump", player.player_id)
		)
		or Input.is_action_pressed(
			CoopManager.get_player_input_str("spin_jump", player.player_id)
		)
	):
		player.velocity.y = -300
		player.gravity = player.jump_gravity
	else:
		player.velocity.y = -200

	summon_flash_particle()
	SoundManager.play_sfx(SoundManager.stomp, player)


func bounce_off() -> void:
	player.vibrate_controller(0.5)
	player.fluttering = false
	if Input.is_action_pressed(
		CoopManager.get_player_input_str("jump", player.player_id)
	):
		player.velocity.y = -330
	else:
		player.velocity.y = -180


func spin_bounce_off(enemy := false) -> void:
	player.vibrate_controller(1)
	var jump_pressed = Input.is_action_pressed(
		CoopManager.get_player_input_str("jump", player.player_id)
	) or Input.is_action_pressed(
		CoopManager.get_player_input_str("spin_jump", player.player_id)
	)
	if jump_pressed:
		player.velocity.y = -300
		player.gravity = player.jump_gravity
	elif enemy:
		player.velocity.y = -30
		player.gravity = player.fall_gravity
	else:
		player.velocity.y = -200
		player.gravity = player.fall_gravity


func bounce_point_rel(point_position := Vector2.ZERO, _score := true) -> void:
	player.fluttering = false
	SoundManager.play_sfx(SoundManager.stomp, player)
	var player_angle = point_position.angle_to_point(player.global_position)
	player.velocity.x = Vector2.from_angle(player_angle).x * 200
	summon_flash_particle()
	
	if Input.is_action_pressed(
		CoopManager.get_player_input_str("jump", player.player_id)
	):
		player.velocity.y = -300
		player.gravity = player.jump_gravity
	else:
		player.velocity.y = -200


func summon_flash_particle(offset := Vector2.ZERO) -> void:
	var node = player.flash.instantiate()
	node.global_position = player.player.global_position + offset
	player.player.add_sibling(node)


func player_collision_query(other: Player) -> void:
	if (
		other.state_machine.state.name == "Thrown"
		or other.state_machine.state.name == "Freeze"
		or other.is_on_floor()
	):
		return

	var old_player_bounce_state := "Normal"
	var old_state := "Normal"
	if player.state_machine.state.name == "LevelFinish":
		return

	if other.carried:
		return

	if other.can_hurt == false:
		return

	if (
		(other.velocity_lerp.y > 15 or player.velocity.y < 0)
		and player.global_position.y - 2 > other.global_position.y
	) == false:
		return

	SoundManager.play_sfx(SoundManager.spring, player, 0.8)
	player.velocity = Vector2.ZERO
	other.state_machine.transition_to("Freeze", {"Gravity" = true})
	player.state_machine.transition_to("Freeze", {"Animating" = true})
	player.current_animation = "LookDown"
	player.sprite.play("LookDown")
	player.sprite.animation = "LookDown"
	player.animation_override = "LookDown"
	player.animation_player.play("Squish")
	
	await player.get_tree().create_timer(0.05, false).timeout
	other.global_position.y -= 4
	other.state_machine.transition_to(old_player_bounce_state)
	await player.get_tree().physics_frame
	other.bounce_off()
	player.animation_override = ""
	player.state_machine.transition_to(old_state)
	player.velocity.y = 100


func enemy_collision_query(enemy: Enemy, enemy_area: Area2D) -> void:
	if player.yoshi_item == enemy:
		return

	if enemy.is_yoshi_item:
		return

	enemy.player = player
	
	if player.invincible or (player.sliding and enemy.can_slide_damage):
		player.play_sfx("kick")
		player.add_jump_combo()
		enemy.die()
		return

	if enemy.kickable:
		player.play_kick_animation()
		player.play_sfx("kick")
		enemy.die()
		return

	if player.attacking and player.can_damage and enemy.can_cape_damage:
		if player.can_hurt:
			player.play_sfx("kick")
			enemy.die()
			return
	elif player.ground_pounding and not enemy.spiky_top:
		if enemy.can_hurt:
			if enemy.can_ground_pound:
				enemy.ground_pound_die()
			else:
				enemy.damage()
	elif (
		Vector2.UP.dot(
			enemy_area.global_position.direction_to(player.global_position)
		)
		>= 0.25
		and enemy.can_jump_on
		and not player.carried
	):
		_handle_enemy_stomp(enemy)
	elif player.can_damage and enemy.can_damage:
		player.damage()


func _handle_enemy_stomp(enemy: Enemy) -> void:
	if player.spin_jumping or player.riding_yoshi:
		_handle_spin_jump_on_enemy(enemy)
	elif enemy.can_hurt and not enemy.spiky_top:
		if enemy.can_stomp_on:
			enemy.damage()
			summon_flash_particle()
			if enemy.player_bounce_off:
				player.add_jump_combo()

		if enemy.player_bounce_off:
			bounce_off()
	elif enemy.can_damage:
		player.damage()


func _handle_spin_jump_on_enemy(enemy: Enemy) -> void:
	if enemy.spiky_top:
		spiky_jump()
	elif enemy.can_hurt:
		if enemy.can_spin_kill:
			enemy.spin_die()
			spin_bounce_off(not player.riding_yoshi)
		else:
			summon_flash_particle()
			enemy.damage()
			if enemy.player_bounce_off:
				if enemy.can_add_score:
					player.play_sfx("kick")
				bounce_off()
