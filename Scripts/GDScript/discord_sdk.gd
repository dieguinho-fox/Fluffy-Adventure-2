extends Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	discord_sdk.app_id = 1565403151505559652
	#discord_sdk.state = "Playing"
	
	discord_sdk.refresh()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
