class_name CreditsSection
extends Resource
## One block of the credits: a heading, an optional joke under it, and a list
## of jobs. Everyone in CreditsDef.people gets every job.

@export var title: String = "Production"
## A small line under the heading ("" = none).
@export var note: String = ""
@export var jobs: PackedStringArray = PackedStringArray()
## A little picture above the heading (a ShopIcons name; "" = none).
@export var picture: StringName = &""
