extends Node2D
signal done(instance: Node2D)
var animation: AnimationPlayer
func _ready() -> void:
	animation = AnimationPlayer.new()
	add_child(animation)
	var library := AnimationLibrary.new()
	library.add_animation("score_pop",preload("res://score_pop.tres"))
	animation.add_animation_library("",library)
	animation.animation_finished.connect(func(_name): done.emit(self))
func play() -> void:
	animation.play("score_pop")
	animation.seek(0,true)
