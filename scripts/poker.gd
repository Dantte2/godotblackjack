extends Node2D

@onready var DealButton = $UI/DealButton
@onready var DrawButton = $UI/DrawButton
@onready var ResultLabel = $UI/ResultLabel
@onready var MoneyLabel = $UI/MoneyLabel
@onready var MainMenuButton = $UI/MainMenuButton
@onready var CardScene: PackedScene = preload("res://scenes/Card.tscn")

@onready var back_texture: Texture2D = preload("res://assets/back/back_black_basic_white.png")

var deck: Array = []
var player_hand: Array = []
var dealer_hand: Array = []
var player_money: int = 1000
var current_bet: int = 50
var game_stage: String = "idle"

var player_start_pos := Vector2(300, 400)
var dealer_start_pos := Vector2(300, 200)
var card_spacing := 150

func _ready():
    DealButton.connect("pressed", Callable(self, "_on_deal_pressed"))
    DrawButton.connect("pressed", Callable(self, "_on_draw_pressed"))
    MainMenuButton.connect("pressed", Callable(self, "_on_main_menu_pressed"))

    DrawButton.disabled = true
    update_ui()

# ----------------------------
# Update money / UI text
func update_ui():
    MoneyLabel.text = "Money: $" + str(player_money)

# ----------------------------
# Deck creation (same as blackjack)
func create_deck():
    var suits = ["clubs", "diamonds", "hearts", "spades"]
    var ranks = ["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
    deck.clear()
    for suit in suits:
        for rank in ranks:
            var texture_path = "res://assets/front/%s_%s_white.png" % [rank_name(rank), suit]
            var tex: Texture2D = load(texture_path)
            if tex:
                deck.append({"rank": rank, "suit": suit, "texture": tex})
            else:
                push_error("Missing texture: %s" % texture_path)
    deck.shuffle()

func rank_name(rank: String) -> String:
    match rank:
        "J": return "jack"
        "Q": return "queen"
        "K": return "king"
        "A": return "ace"
        _:
            return rank

# ----------------------------
# Deal 5 cards each
func _on_deal_pressed():
    create_deck()
    player_hand.clear()
    dealer_hand.clear()

    # Remove previous cards
    for child in get_children():
        if child is Node2D and child != $UI:
            child.queue_free()

    for i in range(5):
        player_hand.append(deck.pop_back())
        dealer_hand.append(deck.pop_back())

    show_hand(player_hand, player_start_pos, true)
    show_hand(dealer_hand, dealer_start_pos, false)

    ResultLabel.text = "Drawing phase..."
    game_stage = "draw"
    DrawButton.disabled = false
    DealButton.disabled = true

# ----------------------------
# Show hand visually (same as blackjack)
func show_hand(hand: Array, start_pos: Vector2, face_up: bool):
    for i in range(hand.size()):
        var card_info = hand[i]
        var card = CardScene.instantiate()
        add_child(card)
        card.global_position = start_pos + Vector2(i * card_spacing, 0)
        card.back_texture = back_texture
        card.set_card_data(card_info.rank, card_info.suit, card_info.texture)

        if face_up:
            card.flip()  # show face up
        else:
            card.flip()  # you can comment this out if you want dealer face-down

        # Only let the player click/hold their cards
        card.set_process_input(face_up)
        card.area.input_pickable = face_up

# ----------------------------
# Draw phase (skip discard for now)
func _on_draw_pressed():
    # Gather player's current card nodes
    var player_cards: Array = []
    for child in get_children():
        if child is Node2D and child != $UI and child.global_position.y == player_start_pos.y:
            player_cards.append(child)

    # Replace only unheld cards
    for i in range(player_cards.size()):
        var card_node = player_cards[i]
        if not card_node.held:
            # Replace this card with a new one from the deck
            if deck.size() > 0:
                player_hand[i] = deck.pop_back()

            # Remove the old card visually
            card_node.queue_free()

            # Add a new visual card node
            var new_card_info = player_hand[i]
            var new_card = CardScene.instantiate()
            add_child(new_card)
            new_card.global_position = player_start_pos + Vector2(i * card_spacing, 0)
            new_card.back_texture = back_texture
            new_card.set_card_data(new_card_info.rank, new_card_info.suit, new_card_info.texture)
            new_card.flip()  # show face-up
            new_card.set_process_input(true)
            new_card.area.input_pickable = true

        else:
            # Keep the held card's info the same in player_hand
            player_hand[i] = {
                "rank": card_node.rank,
                "suit": card_node.suit,
                "texture": card_node.front_texture
            }

    # ----- Dealer behavior -----
    var replace_count = randi_range(0, 2)
    for i in range(replace_count):
        var idx = randi_range(0, 4)
        dealer_hand[idx] = deck.pop_back()

    # Remove old dealer cards before showing new ones
    for child in get_children():
        if child is Node2D and child != $UI and child.global_position.y == dealer_start_pos.y:
            child.queue_free()

    show_hand(dealer_hand, dealer_start_pos, false)

    # ----- Evaluate hands -----
    var player_score = evaluate_hand(player_hand)
    var dealer_score = evaluate_hand(dealer_hand)

    if player_score > dealer_score:
        player_money += current_bet
        ResultLabel.text = "You Win!"
    elif player_score < dealer_score:
        player_money -= current_bet
        ResultLabel.text = "Dealer Wins!"
    else:
        ResultLabel.text = "Tie!"

    update_ui()
    DrawButton.disabled = true
    DealButton.disabled = false
    game_stage = "idle"


# ----------------------------
# Simple hand ranking system
func evaluate_hand(hand: Array) -> int:
    var rank_values = {"2":2,"3":3,"4":4,"5":5,"6":6,"7":7,"8":8,"9":9,"10":10,"J":11,"Q":12,"K":13,"A":14}
    var ranks = []
    var suits = []

    for card in hand:
        ranks.append(rank_values[card["rank"]])
        suits.append(card["suit"])

    ranks.sort()

    # Check flush (all suits same)
    var is_flush = true
    if suits.size() > 0:
        for s in suits:
            if s != suits[0]:
                is_flush = false
                break
    else:
        is_flush = false

    # Check straight
    var is_straight = true
    for i in range(1, ranks.size()):
        if ranks[i] != ranks[i - 1] + 1:
            is_straight = false
            break

    # Ace-low straight (A 2 3 4 5)
    if ranks == [2, 3, 4, 5, 14]:
        is_straight = true
        ranks = [1, 2, 3, 4, 5]

    # Count duplicates
    var counts = {}
    for r in ranks:
        counts[r] = counts.get(r, 0) + 1
    var values = counts.values()

    # Scoring hierarchy
    if is_straight and is_flush and ranks[-1] == 14:
        return 9 # Royal flush
    elif is_straight and is_flush:
        return 8 # Straight flush
    elif 4 in values:
        return 7 # Four of a kind
    elif 3 in values and 2 in values:
        return 6 # Full house
    elif is_flush:
        return 5
    elif is_straight:
        return 4
    elif 3 in values:
        return 3
    elif values.count(2) == 2:
        return 2 # Two pair
    elif 2 in values:
        return 1 # One pair
    else:
        return 0 # High card

# ----------------------------
func _on_main_menu_pressed():
    get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
