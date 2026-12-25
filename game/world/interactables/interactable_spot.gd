class_name InteractableSpot
extends Area2D

signal interacted(interactor: Node2D)


func _ready() -> void:
	add_to_group("sanctuary_interactable")


func interact(interactor: Node2D) -> void:
	interacted.emit(interactor)
