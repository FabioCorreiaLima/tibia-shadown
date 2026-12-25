class_name PlayerClass
extends Resource
## What the menus show of a class; how it plays is in its VocationData.

@export var id: String
@export var title: String
@export_multiline var description: String
@export var texture_path: String = ""
## The part of the texture with the class standing still.
@export var texture_region: Rect2 = Rect2()
@export var vocation_data: VocationData


## The class's picture for cards and lists.
func portrait() -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(texture_path) as Texture2D
	atlas.region = texture_region
	return atlas
