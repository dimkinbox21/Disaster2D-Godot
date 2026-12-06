@tool
extends Node2D

@export var sprite_name := ""
@export var image_index := 0.0
@export var image_xscale := 1.0
@export var image_yscale := 1.0
@export var sprite_rotation := 0.0
@export var depth := 0.0
@export var gm_visible := true
@export var gm_name := ""
@export var properties: Dictionary = {}
var source: Dictionary = {}
var section := ""
