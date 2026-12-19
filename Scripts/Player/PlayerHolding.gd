## Manages a [Player] holding, releasing and kicking a [HeldObject].
##
## Instantiated by [Player] in `_init()` as `holding_module`. [Player] calls
## [method handle_holding] every frame and delegates pickup and release
## actions to this class.
class_name PlayerHolding
extends RefCounted

var player: Player


func _init(p_player: Player) -> void:
	player = p_player


func release_held_object(can_kick := true) -> void:
	player.spinning = false
	player.hold_position_animations.play("RESET")
	await player.get_tree().physics_frame
	
	if is_instance_valid(player.held_object):
		player.held_object.velocity.x += (player.velocity.x / 1.25)
		player.hold_position.remote_path = ""
		if player.held_object.is_on_wall() or player.player.is_on_wall():
			player.held_object.global_position.x = player.global_position.x
		else:
			var dir := player.player.direction
			if player.player.input_direction != 0:
				dir = player.player.input_direction
			player.held_object.global_position.x = (
				player.global_position.x + (8 * dir)
			)

		player.held_object.let_go()
		if Input.is_action_pressed(
			CoopManager.get_player_input_str("move_down", player.player_id)
		):
			player.held_object.velocity.y = 0
		elif can_kick:
			held_object_kick()

	player.can_pickup = false
	player.holding = false
	player.held_item_scene = null
	player.held_object = null
	await player.get_tree().create_timer(0.1, false).timeout
	player.can_pickup = true


func held_object_kick() -> void:
	if is_instance_valid(player.held_object):
		player.held_object.kick_object()
		if player.held_object.is_on_wall() or player.player.is_on_wall():
			player.held_object.global_position.x = player.global_position.x

	player.vibrate_controller(0.5)
	play_kick_animation()


func play_kick_animation() -> void:
	await player.get_tree().physics_frame
	if player.holding or player.carrying or player.riding_yoshi:
		return

	player.animation_override = "Kick"
	await player.get_tree().create_timer(0.2, false).timeout
	player.animation_override = ""


func pickup_object(object) -> void:
	if (
		player.holding
		or player.carrying
		or player.carried
		or player.riding_yoshi
		or player.can_pickup == false
	):
		return

	player.holding = true
	player.held_object = object
	player.held_object.player = player
	player.held_object.velocity = Vector2.ZERO
	player.held_object.picked_up.emit()
	player.hold_position_animations.play("RESET")
	object.held = true
	player.animation_override = "HoldCrouch"
	
	await player.get_tree().create_timer(0.1, false).timeout
	player.animation_override = ""


func handle_holding() -> void:
	if player.crouching or player.power_state.hitbox_size == "Small":
		player.hold_position.position.y = 16
	else:
		player.hold_position.position.y = 14

	if player.player.spinning:
		player.hold_position_animations.play("Spin")
	elif player.hold_position_animations.current_animation != "":
		player.hold_position_animations.stop()

	player.player.holding = is_instance_valid(player.held_object)
	if player.player.current_animation == "FaceForward":
		player.player.hold_position.position.x = 0
		player.player.hold_position.z_index = 1
	else:
		player.player.hold_position.position.x = 8

	if is_instance_valid(player.player.held_object):
		player.player.held_object.held = true
		player.hold_position.remote_path = (
			player.hold_position.get_path_to(player.player.held_object)
		)
		if player.player.input_direction != 0:
			player.player.held_object.direction = player.player.input_direction

		if player.player.turning:
			player.player.held_object.z_index = 1
		else:
			player.player.held_object.z_index = -1

		player.player.held_object.z_index += player.player.z_index
		player.player.held_object.z_index += player.hold_position.z_index * 2
	else:
		player.hold_position.remote_path = ""
