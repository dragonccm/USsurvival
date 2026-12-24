class_name MusicTrack
extends Resource
## Một bản nhạc nền. Số đo lấy từ ffmpeg (EBU R128) và phổ; không sửa file, chỉ bù âm lượng lúc phát.

const TARGET_LUFS := -22.0 ## chừa chỗ để hai bản chồng nhau lúc chuyển vẫn không vỡ tiếng

@export var id: StringName
@export var title: String
@export_file("*.ogg") var path: String ## đường dẫn chứ không phải tài nguyên: chỉ nạp khi sắp phát
@export var length := 0.0 ## giây
@export var loudness := TARGET_LUFS ## LUFS cả bài
@export var peak := 0.0 ## dBTP
@export var cues: Array[float] = [] ## chỗ nhạc mạnh để vào khi đánh nhau, dùng xoay vòng
@export var body_end := 0.0 ## đánh nhau mà tới đây (đoạn kết lắng xuống) thì vòng về cue kế; 0 = hết bài


func gain_db() -> float:
	return TARGET_LUFS - loudness
