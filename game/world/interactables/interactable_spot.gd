class_name InteractableSpot
extends Area2D

signal interacted(interactor: Node2D)


func interact(interactor: Node2D) -> void:
	interacted.emit(interactor)
