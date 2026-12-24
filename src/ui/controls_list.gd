class_name ControlsList
extends GridContainer
## Bảng phím điều khiển: bản gọn cho gợi ý đầu game, bản đủ trong menu tạm dừng.

const ROWS := [
	["W A S D", "Di chuyển"], ["Shift", "Chạy nước rút"], ["Space", "Nhảy"], ["Q", "Né lộn"],
	["Chuột trái", "Vung rìu; xẻng đào"], ["Chuột phải", "Đỡ; giữ khi cầm xẻng để đắp"], ["1 – 4", "Niệm phép"], ["R  F", "Phép học từ saga"], ["5 – 9", "Ăn uống"],
	["E", "Tương tác"], ["Tab", "Túi đồ"], ["X", "Vòng đồ nghề"], ["C", "Chế tạo"], ["B", "Xây nhà"], ["Esc", "Tạm dừng"],
]
const MORE_ROWS := [["Ctrl", "Đi bộ / chạy"], ["Con lăn", "Xa gần camera"], ["F3", "Số đo"], ["F4", "Mức đồ hoạ"]]


func _init(font_size: int, full: bool) -> void:
	columns = 2
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 5)
	for row: Array in ROWS + MORE_ROWS if full else ROWS:
		var cap := KeyCap.new(row[0], font_size)
		cap.size_flags_horizontal = Control.SIZE_SHRINK_END
		add_child(cap)
		var action := NorseStyle.label(font_size, NorseStyle.BONE)
		action.text = row[1]
		add_child(action)
