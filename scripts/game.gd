extends Node
## Global game state (autoload "Game"): treasury and UI messages.

signal gold_changed(gold: int)
signal message(text: String)

var gold: int = 400


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func spend(amount: int) -> bool:
	if gold < amount:
		message.emit("Nema dovoljno zlata!")
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


func say(text: String) -> void:
	message.emit(text)
