extends Control  # or whatever your root node type is

func _ready():
    $VBoxContainer/blackjack.connect("pressed", Callable(self, "_on_blackjack_pressed"))
    $VBoxContainer/poker.connect("pressed", Callable(self, "_on_poker_pressed"))
    $VBoxContainer/quit.connect("pressed", Callable(self, "_on_quit_pressed"))

func _on_blackjack_pressed():
    get_tree().change_scene("res://scenes/main_scene.tscn")

func _on_poker_pressed():
    get_tree().change_scene_to_file("res://scenes/poker.tscn")

func _on_quit_pressed():
    get_tree().quit()
