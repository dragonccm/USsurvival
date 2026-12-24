class_name MusicMood
extends Resource
## Một hoàn cảnh và những bản nhạc hợp với nó. Thêm hoặc đổi nhạc = sửa .tres trong data/music/moods.

@export var id: StringName
@export var tracks: Array[StringName] = []
@export var fight := false ## vào ngay ở chỗ mạnh, lặp tới khi đánh xong
@export var eager := false ## không chờ hết khoảng lặng
@export var fade := 6.0 ## giây chuyển sang tâm trạng này
@export var gap := Vector2(45.0, 110.0) ## giây lặng sau mỗi bài
@export var trim_db := 0.0
