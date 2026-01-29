extends Node2D

@onready var CardScene: PackedScene = preload("res://scenes/Card.tscn")
@onready var back_texture: Texture2D = preload("res://assets/back/back_black_basic_white.png")
@onready var HitButton = $UI/hit
@onready var StandButton = $UI/stand
@onready var MoneyLabel = $UI/money_label
@onready var BetLabel = $UI/bet_label
@onready var ResultLabel = $UI/ResultLabel
@onready var deck_pos: Vector2 = $UI/Deck.global_position

var player_money: int = 1000
var current_bet: int = 0
var deck: Array = []
var player_hand: Array = []
var dealer_hand: Array = []
var dealer_hidden_card: Node = null
var game_over := true

# Table positions
var player_start_pos := Vector2(500, 400)
var dealer_start_pos := Vector2(500, 200)

# Card spacing (adjust these to control spacing between cards)
var player_card_spacing := 160
var dealer_card_spacing := 160

func _ready():
    update_ui()
    HitButton.disabled = true
    StandButton.disabled = true
    $UI/MainMenu.connect("pressed", Callable(self, "_on_main_menu_button_pressed"))
# ---------------------------------------
# Helper to convert ranks like "K" -> "king"
func rank_name(rank: String) -> String:
    match rank:
        "J": return "jack"
        "Q": return "queen"
        "K": return "king"
        "A": return "ace"
        _:
            return rank

# ---------------------------------------
# Build a full 52-card deck
func create_deck():
    var suits = ["clubs", "diamonds", "hearts", "spades"]
    var ranks = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

    deck.clear()
    for suit in suits:
        for rank in ranks:
            var rank_str = rank_name(rank)
            var texture_path = "res://assets/front/%s_%s_white.png" % [rank_str, suit]
            var texture: Texture2D = load(texture_path)
            if texture:
                deck.append({
                    "rank": rank,
                    "suit": suit,
                    "texture": texture
                })
            else:
                push_error("Missing texture: %s" % texture_path)

func shuffle_deck():
    deck.shuffle()

# ---------------------------------------
# Check if hand is blackjack (Ace + 10-value card)
func is_blackjack(hand: Array) -> bool:
    if hand.size() != 2:
        return false
    var ranks = [hand[0]["rank"], hand[1]["rank"]]
    return ("A" in ranks) and (("10" in ranks) or ("J" in ranks) or ("Q" in ranks) or ("K" in ranks))

# ---------------------------------------
func deal_opening_hands():
    # Clear old cards (all Node2Ds except UI)
    for child in get_children():
        if child is Node2D and child != $UI:
            child.queue_free()

    player_hand.clear()
    dealer_hand.clear()
    dealer_hidden_card = null

    # Deal 2 cards to player
    for i in range(2):
        var card_info = deck.pop_back()
        deal_card(card_info, player_start_pos + Vector2(i * player_card_spacing, 0), true)
        player_hand.append(card_info)

    # Deal 2 cards to dealer, first hidden, second face up
    for i in range(2):
        var card_info = deck.pop_back()
        var face_up = (i == 1)
        var card = deal_card(card_info, dealer_start_pos + Vector2(i * dealer_card_spacing, 0), face_up)
        dealer_hand.append(card_info)
        if not face_up:
            dealer_hidden_card = card  # store reference to hidden card node

    # Check for player blackjack immediately
    if is_blackjack(player_hand):
        print("Blackjack! You win!")
        var dealer_score = calculate_hand_value(dealer_hand)
        payout(21, dealer_score)
        end_game()

# ---------------------------------------
func deal_card(card_info: Dictionary, target_pos: Vector2, flip_face_up := true) -> Node:
    var card = CardScene.instantiate()
    add_child(card)
    card.global_position = deck_pos
    card.back_texture = back_texture
    card.set_card_data(card_info.rank, card_info.suit, card_info.texture)

    var tween = get_tree().create_tween()
    tween.tween_property(card, "global_position", target_pos, 0.4)

    if flip_face_up:
        tween.tween_callback(Callable(card, "flip"))

    return card

# ---------------------------------------
func calculate_hand_value(hand: Array) -> int:
    var total = 0
    var aces = 0
    for card in hand:
        var rank = card["rank"]
        if rank == "A":
            aces += 1
            total += 11
        elif rank in ["J", "Q", "K"]:
            total += 10
        else:
            total += int(rank)

    while total > 21 and aces > 0:
        total -= 10
        aces -= 1

    return total

# ---------------------------------------
# Gameplay controls
func _on_hit_pressed():
    if game_over:
        return
    if deck.is_empty():
        print("Deck empty!")
        return

    var card_info = deck.pop_back()
    deal_card(card_info, player_start_pos + Vector2(player_hand.size() * player_card_spacing, 0), true)
    player_hand.append(card_info)

    var player_score = calculate_hand_value(player_hand)
    print("Player score: %d" % player_score)

    if player_score > 21:
        show_result_message("Dealer Wins", Color.RED)
        end_game()

func _on_stand_pressed():
    if game_over:
        return
    await dealer_turn()

# ---------------------------------------
func dealer_turn():
    # Reveal dealer’s hidden card first
    if dealer_hidden_card:
        dealer_hidden_card.flip()
        await get_tree().create_timer(0.6).timeout  # wait for flip animation

    var dealer_score = calculate_hand_value(dealer_hand)
    print("Dealer score: %d" % dealer_score)

    while dealer_score < 17:
        if deck.is_empty():
            break
        var card_info = deck.pop_back()
        deal_card(card_info, dealer_start_pos + Vector2(dealer_hand.size() * dealer_card_spacing, 0), true)
        dealer_hand.append(card_info)
        dealer_score = calculate_hand_value(dealer_hand)
        print("Dealer hits: %d" % dealer_score)
        await get_tree().create_timer(0.6).timeout

    var player_score = calculate_hand_value(player_hand)
    payout(player_score, dealer_score)
    end_game()

# ---------------------------------------
# Payout + UI updates
func show_result_message(text: String, color: Color = Color.WHITE):
    ResultLabel.text = text
    ResultLabel.modulate = color
    ResultLabel.visible = true
    
    # Animate fade in/out
    var tween = get_tree().create_tween()
    ResultLabel.modulate.a = 0
    tween.tween_property(ResultLabel, "modulate:a", 1.0, 0.4)
    tween.tween_interval(1.5)
    tween.tween_property(ResultLabel, "modulate:a", 0.0, 0.6)

func payout(player_score: int, dealer_score: int):
    if player_score > 21:
        show_result_message("You Lost", Color.RED)
        print("You bust! Lost $" + str(current_bet))
    elif dealer_score > 21 or player_score > dealer_score:
        var win = current_bet * 2
        player_money += win
        show_result_message("You Win", Color.GREEN)
        print("You win! +" + str(current_bet))
    elif player_score == dealer_score:
        player_money += current_bet
        show_result_message("Tie", Color.YELLOW)
        print("Push. Bet returned.")
    else:
        show_result_message("Dealer Wins", Color.RED)
        print("Dealer wins. -" + str(current_bet))

    current_bet = 0
    update_ui()

# ---------------------------------------
func end_game():
    game_over = true
    HitButton.disabled = true
    StandButton.disabled = true
    print("Round over! Place a new bet.")

# ---------------------------------------
# Betting system
func _on_bet_10_pressed():
    place_bet(10)

func _on_bet_50_pressed():
    place_bet(50)

func _on_bet_100_pressed():
    place_bet(100)

func place_bet(amount: int):
    if not game_over:
        print("Finish your current hand first!")
        return

    if player_money >= amount:
        current_bet = amount
        player_money -= amount
        print("Bet placed: $" + str(amount))
        start_new_round()
    else:
        print("Not enough money to bet $" + str(amount))

    update_ui()

func collect_cards():
    var flip_tweens = []
    var fly_tweens = []

    # Step 1: Flip only cards that are currently face-up
    for child in get_children():
        if child is Node2D and child != $UI and child.has_method("flip"):
            if child.is_face_up:  # only flip visible cards
                var flip_tween = get_tree().create_tween()
                flip_tween.tween_callback(Callable(child, "flip"))
                flip_tweens.append(flip_tween)

    # Wait for flips to complete (roughly 0.3s)
    if flip_tweens.size() > 0:
        await get_tree().create_timer(0.35).timeout

    # Step 2: Fly all cards back to the deck
    for child in get_children():
        if child is Node2D and child != $UI:
            var tween = get_tree().create_tween()
            tween.tween_property(child, "global_position", deck_pos, 0.4)
            tween.tween_callback(Callable(child, "queue_free"))
            fly_tweens.append(tween)

    # Wait for all to finish
    if fly_tweens.size() > 0:
        await fly_tweens[-1].finished

func start_new_round():
    game_over = false
    await collect_cards()
    create_deck()
    shuffle_deck()
    deal_opening_hands()
    HitButton.disabled = false
    StandButton.disabled = false

func update_ui():
    MoneyLabel.text = "Money: $" + str(player_money)
    BetLabel.text = "Current Bet: $" + str(current_bet)
    
func _on_main_menu_button_pressed():
    get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
