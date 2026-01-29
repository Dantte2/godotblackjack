extends Node2D

@export var front_texture: Texture2D
@export var back_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var area: Area2D = $Area2D

var is_face_up: bool = false
var rank: String = ""
var suit: String = ""
var held: bool = false


# ----------------------------------------------------
# Setup
# ----------------------------------------------------
func _ready():
    # Make sure the Area2D can detect clicks
    if not area.has_signal("input_event"):
        push_error("Card Area2D is missing input_event signal!")
    else:
        area.connect("input_event", Callable(self, "_on_area_input_event"))

    # Make sure card starts neutral
    sprite.modulate = Color(1, 1, 1)
    held = false


# ----------------------------------------------------
# Set card data and reset visuals
# ----------------------------------------------------
func set_card_data(_rank: String, _suit: String, _front: Texture2D):
    rank = _rank
    suit = _suit
    front_texture = _front
    sprite.texture = back_texture
    is_face_up = false
    held = false
    sprite.modulate = Color(1, 1, 1)


# ----------------------------------------------------
# Flip animation (for blackjack or poker reveal)
# ----------------------------------------------------
func flip():
    var tween = get_tree().create_tween()
    var original_scale_x = sprite.scale.x

    tween.tween_property(sprite, "scale:x", 0, 0.15)
    tween.tween_callback(Callable(self, "_on_flip_midpoint"))
    tween.tween_property(sprite, "scale:x", original_scale_x, 0.15)


func _on_flip_midpoint():
    is_face_up = !is_face_up
    sprite.texture = front_texture if is_face_up else back_texture


# ----------------------------------------------------
# Mouse click detection
# ----------------------------------------------------
func _on_area_input_event(viewport, event, shape_idx):
    if not is_face_up:
        return  # can't hold face-down cards

    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        toggle_hold()


# ----------------------------------------------------
# Toggle hold state with animation & color feedback
# ----------------------------------------------------
func toggle_hold():
    held = !held
    var tween = get_tree().create_tween()

    if held:
        # Lift the card slightly & give it a greenish tint
        tween.tween_property(self, "position:y", position.y - 20, 0.1)
        sprite.modulate = Color(0.8, 1.0, 0.8)
    else:
        # Drop the card back & reset color
        tween.tween_property(self, "position:y", position.y + 20, 0.1)
        sprite.modulate = Color(1, 1, 1)
