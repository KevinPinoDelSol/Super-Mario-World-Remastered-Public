## Handles a [Player]'s Yoshi interactions: mounting, dismounting, eating and
## spitting items, tongue usage, berries and flight.
##
## Instantiated by [Player] in `_init()` as `yoshi_module`. [Player] calls
## [method handle_yoshi] every frame and delegates Yoshi actions from the
## player states in `Scripts/Classes/States/Player/` to this class.
class_name PlayerYoshi
extends RefCounted

const FIRE_BREATH_SINGLE = preload("res://Instances/Prefabs/Projectiles/fire_breath_single.tscn")
const FIRE_BREATH = preload("res://Instances/Prefabs/Projectiles/fire_breath.tscn")
const YOSHI_CLOUD = preload("res://Instances/Prefabs/Interactables/yoshi_cloud.tscn")
const MUSHROOM_ITEM = preload("res://Instances/Prefabs/Items/mushroom_item.tscn")
const YOSHI_EGG = preload("res://Instances/Prefabs/Items/yoshi_egg.tscn")
const berry_max_values := [10, 1, 2]

var player: Player


func _init(p_player: Player) -> void:
	player = p_player


func handle_yoshi(_delta: float) -> void:
	player.yoshi.colour = player.yoshi_colour
	if player.riding_yoshi:
		player.yoshi.wings.visible = player.yoshi_flying
		player.yoshi.visible = player.sprite.visible
		player.sprite.global_position = player.yoshi_mario_point.global_position - Vector2(0, 8)
	else:
		player.yoshi.hide()
		player.sprite.position.y = -16

	if is_instance_valid(player.yoshi_stored):
		player.yoshi_head.frame = 4

	CoopManager.yoshi_colours[player.player_id] = player.yoshi_colour
	if player.yoshi_item:
		if player.yoshi_item is Player:
			player.yoshi_item.yoshi_eaten = true

		player.yoshi_item.global_position = player.player.yoshi_tongue_node.global_position

	if not player.turning:
		player.yoshi.scale.x = player.player.sprite.scale.x


func check_yoshi_item(item = null) -> void:
	player.yoshi_animation_override = ""
	player.animation_override = ""
	player.yoshi_tongue = false
	player.stand_yoshi_tongue = false
	disable_yoshi_abilities()
	if item == null:
		return

	if item is Player:
		player.yoshi_stored = player.yoshi_item
		player.yoshi_item.remove_from_game()

	if item is FlashingShell:
		player.yoshi_flying = true
		player.yoshi_stomp = true

	if item is KoopaShell or item is KoopaTroopa:
		if item.colour == 3 or player.yoshi_colour == 2:
			player.yoshi_flying = true
		if item.colour == 2 or player.yoshi_colour == 3:
			player.yoshi_stomp = true

	if item is PowerUp or item is Coin or item is PhysicsCoin:
		item.global_position = player.global_position - Vector2(0, 16)
	elif item is Enemy and item.can_hurt:
		match item.yoshi_behavior:
			"Swallow":
				item.queue_free()
				yoshi_swallow_item()
			"Spit":
				player.yoshi_stored = item.duplicate()
				item.queue_free()
	elif item is YoshiBerry:
		yoshi_berry_eat(item.colour)
	elif item is HeldObject:
		player.yoshi_stored = item.duplicate()
		item.queue_free()

	player.yoshi_item = null


func disable_yoshi_abilities() -> void:
	if not player.yoshi_perma_fly:
		player.yoshi_flying = false

	player.yoshi_stomp = false


func yoshi_berry_eat(colour := 0) -> void:
	player.yoshi_item.queue_free()
	add_yoshi_berry(colour)
	yoshi_swallow_item()
	player.get_tree().paused = true
	await player.get_tree().create_timer(0.1).timeout
	player.get_tree().paused = false


func yoshi_spit_item() -> void:
	if is_instance_valid(player.yoshi_stored) == false:
		return

	if player.riding_yoshi == false:
		player.yoshi_stored == null
		return

	if player.yoshi_stored is HeldObject:
		if player.yoshi_stored.spit_item_override != null:
			player.yoshi_stored = player.yoshi_stored.spit_item_override.instantiate()

	if player.yoshi_stored is Enemy:
		_resolve_enemy_spit_item(player.yoshi_stored)

	if player.yoshi_stored is Player:
		player.yoshi_stored.yoshi_eaten = false
		player.yoshi_stored.add_to_game()
		player.yoshi_stored.global_position = player.global_position - Vector2(0, 4)
		player.yoshi_stored.state_machine.transition_to("Thrown")
	else:
		var spit_offset := Vector2(16 * player.direction, -16)
		player.yoshi_stored.global_position = player.global_position + spit_offset
		if player.test_move(
			player.global_transform, Vector2(player.player.direction, 0)
		):
			player.yoshi_stored.global_position = (
				player.global_position - Vector2(0, 16)
			)

	if player.yoshi_stored is Player:
		player.yoshi_stored.out_of_game = false
	else:
		player.get_parent().add_child(player.yoshi_stored)

	player.get_node("YoshiFlySFX").stop()
	disable_yoshi_abilities()
	player.yoshi_stored.direction = player.direction
	player.head_animations.play("Spit")
	
	if player.yoshi_stored is CharacterBody2D:
		player.yoshi_stored.velocity.x = 200 * player.direction

	if player.yoshi_stored is HeldObject:
		player.yoshi_stored.kick_forward()
		player.yoshi_stored.velocity += player.player.velocity
		player.yoshi_stored.moving = true

	if player.yoshi_stored is Shell:
		player.yoshi_stored.shell_moving = true

	SoundManager.play_sfx(SoundManager.yoshi_spit, player)
	player.yoshi_stored = null


func _resolve_enemy_spit_item(enemy: Enemy) -> void:
	if enemy.spit_item == null:
		return

	var shell_colour := 0
	if enemy is KoopaTroopa:
		shell_colour = enemy.colour

	player.yoshi_stored = enemy.spit_item.instantiate()
	if player.yoshi_stored is KoopaShell:
		player.yoshi_stored.colour = shell_colour
		if player.yoshi_colour == 1:
			if player.power_state.state_name == "Fire":
				player.yoshi_stored = FIRE_BREATH.instantiate()
			else:
				player.yoshi_stored = FIRE_BREATH_SINGLE.instantiate()


func yoshi_swallow_item() -> void:
	player.player.vibrate_controller(0.6)
	player.yoshi_stored = null
	player.yoshi_item = null
	SoundManager.play_sfx(SoundManager.yoshi_gulp, player)
	SoundManager.play_sfx(SoundManager.coin, player)
	GameManager.add_coin(1)
	player.head_animations.play("Swallow")


func yoshi_use_tongue() -> void:
	if player.yoshi_tongue:
		return

	if player.yoshi_stored != null:
		yoshi_spit_item()
		return

	player.turning = false
	if player.player.input_direction != 0:
		player.player.direction = player.player.input_direction
		player.player.facing_direction = player.player.input_direction
	else:
		player.direction = player.player.facing_direction

	player.yoshi.scale.x = player.player.direction
	SoundManager.play_sfx(SoundManager.yoshi_eat, player.player)
	player.yoshi_tongue = true
	player.yoshi_animations.play("RESET")
	player.player.facing_direction = player.direction
	player.yoshi_animations.stop()
	player.player.animation_override = "YoshiPunch"
	player.player.yoshi_animation_override = "Tongue"


func yoshi_mount(_yosh: Yoshi) -> void:
	if player.can_ride_yoshi == false:
		return

	player.vibrate_controller(0.8)
	if player.holding:
		player.release_held_object(false)

	if player.carrying:
		player.carry_module.throw()

	disable_yoshi_abilities()
	CoopManager.player_yoshis[player.player_id] = true
	Yoshi.yoshi_amount += 1
	player.velocity = Vector2.ZERO
	
	var valid_state := true
	if ["LevelFinish", "FinishWait", "Freeze"].has(
		player.state_machine.state.name
	) == false:
		player.state_machine.transition_to("Freeze", {"Gravity" = true})
		player.yoshi_animations.play("Crouch")
	else:
		valid_state = false

	player.velocity.x = 0
	player.riding_yoshi = true
	player.can_ride_yoshi = false
	CoopManager.yoshi_colours[player.player_id] = player.yoshi_colour
	if player.yoshi_stored != null:
		check_yoshi_item(player.yoshi_stored)

	await player.get_tree().create_timer(0.1, false).timeout
	if valid_state:
		player.state_machine.transition_to("Normal")


func yoshi_hurt() -> void:
	SoundManager.play_sfx(SoundManager.yoshi_hurt, player)
	player.disable_damage()
	yoshi_dismount(true)


func yoshi_dismount(hurt := false) -> void:
	if is_instance_valid(player.yoshi_stored):
		if player.yoshi_stored is Player:
			yoshi_spit_item()

	if is_instance_valid(player.yoshi_item):
		if player.yoshi_item is Enemy:
			player.yoshi_item.is_yoshi_item = false

	CoopManager.player_yoshis[player.player_id] = false
	player.riding_yoshi = false
	disable_yoshi_abilities()
	player.animation_override = ""
	player.yoshi_item = null
	player.fluttering = false
	player.yoshi_animation_override = ""
	player.yoshi_tongue = false
	player.global_position.y -= 8
	Yoshi.yoshi_amount -= 1
	spawn_dummy_yoshi(hurt)
	
	await player.get_tree().create_timer(0.5, false).timeout
	player.can_ride_yoshi = true


func spawn_dummy_yoshi(damaged := false) -> void:
	var yoshi_node = player.yoshi_scene.instantiate()
	yoshi_node.global_position = player.global_position
	yoshi_node.first_ride = false
	yoshi_node.colour = player.yoshi_colour
	yoshi_node.direction = player.facing_direction
	yoshi_node.yoshi_stored = player.yoshi_stored
	player.get_parent().call_deferred("add_child", (yoshi_node))
	
	await player.get_tree().process_frame
	if damaged:
		yoshi_node.state_machine.transition_to("Panic")


func is_valid_yoshi_item_types(node: Node) -> bool:
	return (
		node is Coin
		or (node is Enemy and node.yoshi_behavior != "None")
		or node is PowerUp
		or (node is HeldObject and node.yoshi_can_eat)
		or node is YoshiBerry
		or (
			node is Player
			and node != player
			and node.riding_yoshi == false
			and node.holding == false
			and node.carrying == false
		)
		or node is PhysicsCoin
	)


func yoshi_tongue_hit(area: Area2D) -> void:
	if is_instance_valid(player.yoshi_item) or player.yoshi_tongue == false:
		return

	if is_valid_yoshi_item_types(area.owner):
		player.yoshi_item = area.owner
		if player.yoshi_item is Enemy:
			player.yoshi_item.on_yoshi_tongue_grab()
			player.yoshi_item.is_yoshi_item = true

		if player.stand_yoshi_tongue:
			player.yoshi_animation_override = "StandTongueEat"
		else:
			player.yoshi_animation_override = "TongueEat"

		var tween = player.create_tween()
		tween.set_trans(tween.TRANS_CIRC)
		tween.tween_property(player.yoshi_tongue_node, "position:x", 14, 0.3)


func add_yoshi_berry(berry_colour := 0) -> void:
	player.yoshi_berries_eaten[berry_colour] += 1
	if berry_colour == 1:
		GameManager.time += 20

	if (
		player.yoshi_berries_eaten[berry_colour]
		>= berry_max_values[berry_colour]
	):
		all_berries_eaten(berry_colour)
		player.yoshi_berries_eaten[berry_colour] = 0


func all_berries_eaten(berry_colour := 0) -> void:
	var node = YOSHI_EGG.instantiate()
	node.velocity.x = -100 * player.facing_direction
	node.global_position = player.global_position - Vector2(0, 2)
	if berry_colour == 2:
		node.custom_item = YOSHI_CLOUD
	else:
		node.custom_item = MUSHROOM_ITEM

	player.add_sibling(node)


func yoshi_grab_wings() -> void:
	player.yoshi_flying = true
	player.yoshi_perma_fly = true
	for i in 16:
		player.set_collision_mask_value(i, false)

	var cam_pos_save = player.camera.get_screen_center_position()
	player.camera.top_level = true
	player.camera.global_position = cam_pos_save
	SoundManager.play_sfx(SoundManager.balloon, player)
	var tween = player.create_tween()
	tween.tween_property(player, "velocity:y", -500, 1)
	
	await player.get_tree().create_timer(1, false).timeout
	TransitionManager.transition_to_level(
		"res://Instances/Levels/Bonus/coin_heaven_1.tscn",
		GameManager.current_level,
		false,
		null,
		false,
		"Pixel"
	)
