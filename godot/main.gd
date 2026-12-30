extends Node2D

func _ready():
	if '--server' in OS.get_cmdline_user_args():
		add_child(load('res://server.gd').new())
	else:
		add_child(load('res://client.gd').new())
