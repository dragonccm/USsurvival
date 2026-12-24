class_name MusicFacts
extends RefCounted
## Những gì nhạc cần biết về thế giới, chụp vài lần mỗi giây. Test tự điền.

var alive := true
var hour := 12.0
var night := 0.0
var weather: StringName = &"clear"
var hunters_near := 0 ## kẻ đang nhắm vào người chơi, trong tầm vào trận
var hunters_far := 0 ## như trên, trong tầm rộng hơn: còn kẻ nào thì trận chưa xong
var hearth_gap := INF ## m tới bếp gần nhất
var shrine_gap := INF ## m tới bệ rune còn rune gần nhất
var boss := false ## đang gọi hoặc đang đánh
var boss_falling := false ## vừa hạ xong, trái tim còn bay
var step: StringName = &"" ## khúc saga
