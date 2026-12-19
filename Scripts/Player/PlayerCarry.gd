## Handles a player picking up, carrying and throwing [CarryItem]s or other
## players.
##
## Owned and instantiated by [Player] in `_init()` as `carry_module`.
## [Player] calls [method handle_carrying] every frame and delegates grab and
## release actions to this class. Used by co-op interactions between players
## and by the carrying states.
class_name PlayerCarry
extends RefCounted

var player: Player


func _init(p_player: Player) -> void:
	player = p_player


func handle_carrying(_delta: float) -> void:
	player.carry_collision.set_deferred("disabled", not player.carrying)
	if not player.carrying:
		return

	player.carry_height = 24
	if is_instance_valid(player.carry_target) == false:
		player.carrying = false
		player.carried = false
		return

	if player.carry_target is Player:
		player.carry_target.direction = player.direction
		player.carry_target.facing_direction = player.direction
		player.carry_target.velocity = player.velocity

	_update_carry_height()
	
	if is_instance_valid(player.carry_target) == false:
		carry_let_go()
		return

	if player.carry_target is Player:
		player.carry_target.velocity = player.velocity

	if player.power_state.hitbox_size == "Regular":
		player.carry_position.position.y = -24
	else:
		player.carry_position.position.y = -16

	if player.carry_target is CarryItem:
		player.carry_target.carried = true

	player.carry_target.direction = player.direction
	if is_instance_valid(player.carry_target):
		player.carry_target.global_position = player.carry_position.global_position

	if Input.is_action_just_released(
		CoopManager.get_player_input_str("run", player.player_id)
	):
		throw()


func _update_carry_height() -> void:
	if player.power_state.hitbox_size == "Regular":
		player.carry_height += 8

	if player.carry_target is Player:
		if player.carry_target.power_state.hitbox_size == "Regular":
			player.carry_height += 30
		else:
			player.carry_height += 22

	if player.carry_target is IceBlock:
		player.carry_height += player.carry_target.size.y * 16

	player.carry_height -= 16
	player.carry_collision.shape.size.y = player.carry_height
	player.carry_collision.position.y = -(float(player.carry_height) / 2)


func carry_let_go() -> void:
	if player.carrying == false:
		return

	player.carrying = false
	if is_instance_valid(player.carry_target) == false:
		player.carry_target = null
		return

	player.carry_target.carried = false
	if player.carry_target is Player:
		player.carry_target.carrying_player = null

	player.carry_target.velocity.x = 50 * -player.direction
	player.carry_target.global_position += Vector2(-8 * player.direction, -2)
	player.carry_target = null


func throw() -> void:
	if player.carry_target is CarryItem:
		player.carry_target.throw()

	if player.carry_target is Player:
		player.carry_target.set_collision_layer_value(1, true)
		player.carry_target.set_collision_mask_value(1, true)
		if player.carry_target.state_machine.state.name != "PBalloon":
			player.carry_target.state_machine.transition_to("Thrown")
		player.carry_target.carrying_player = null
		player.carry_target.carried = false
		player.carry_target.velocity.x = 200 * player.direction

	player.carry_target.velocity.x += abs(player.velocity.x) * player.direction
	player.carry_target.global_position.y += 4
	player.carry_target.global_position.x += 2 * player.direction
	player.carrying = false
	player.animation_override = "Throw"
	SoundManager.play_sfx(SoundManager.throw, player)
	player.carry_target.velocity.y = 0
	player.carry_target = null
	
	await player.get_tree().create_timer(0.25, false).timeout
	player.animation_override = ""


func carry_grab(_target: Node2D) -> void:
	if player.riding_yoshi:
		return

	if player.holding:
		return

	if player.carrying:
		return

	if player.carried:
		return

	player.state_machine.transition_to("CarryCrouch")
	if player.carry_target is CarryItem or player.carry_target is Player:
		player.carry_target.carried = true

	if player.carry_target is Player:
		player.carry_target.carrying_player = player

	player.carrying = true


func is_carriable(area: Area2D) -> bool:
	var can_carry := false
	var node = area.owner
	
	if node is CarryItem:
		can_carry = true

	if node is Player and node != player and node.riding_yoshi == false:
		can_carry = true

	if can_carry:
		player.carry_target = node

	return can_carry
