extends CharacterBody2D
var ball: RigidBody2D
var ai := false
var speed := 1080.0
var right := false
func _physics_process(delta: float) -> void:
	if not is_instance_valid(ball): return
	if ai:
		if absf(ball.position.y-position.y)>216: velocity = Vector2(0,signf(ball.position.y-position.y)*speed)
	else:
		var up := KEY_UP if right else KEY_W
		var down := KEY_DOWN if right else KEY_S
		velocity = Vector2(0,(float(Input.is_physical_key_pressed(down))-float(Input.is_physical_key_pressed(up)))*speed)
	var collision := move_and_collide(velocity*delta)
	if collision: velocity = velocity.bounce(collision.get_normal())
