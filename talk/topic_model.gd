class_name TopicModel
extends Resource
## What TopicEar has learned: how strongly every piece of a question speaks for
## every topic, as one byte each. tools/teach_topics.gd writes it.

@export var topics := PackedStringArray()
@export var buckets := 8192
## 128 means nothing, more speaks for the topic and less against it.
@export var weights := PackedByteArray()
## What one step of such a byte is worth.
@export var scale := 1.0
## How often a topic comes up when nothing else is known.
@export var lean := PackedFloat32Array()
