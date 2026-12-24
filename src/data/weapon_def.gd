class_name WeaponDef
extends Resource
## Đồ cầm tay: vũ khí và dụng cụ. Mỗi phần tử combo là một nhát trong chuỗi.

enum Style {
	MELEE,
	BOW, ## chuột phải giương, chuột trái buông tên
}

@export var id: StringName
@export var display_name: String
@export var damage: Dictionary[StringName, float] = {&"slash": 18.0}
@export var stagger := 22.0
@export var knockback := 2.5
@export var reach := 2.1
@export var arc_deg := 110.0
@export var stamina_cost := 12.0
@export var combo: Array[StringName] = [&"attack", &"attack_2", &"attack_3"] ## tên clip
@export var combo_damage: Array[float] = [1.0, 1.1, 1.7]
@export var hit_time: Array[float] = [0.37, 0.34, 0.46] ## giây kể từ đầu clip
@export var chain_time: Array[float] = [0.52, 0.50, 0.85] ## từ lúc này được ra nhát kế

@export_group("Dụng cụ")
@export var style := Style.MELEE
@export var job: StringName ## &"dig" đào đất, &"mine" phá đá và mạch quặng, &"fell" đốn cây, &"light" soi sáng và mồi lửa
@export var fell_power := 1.0 ## mỗi nhát vào thân cây tính bằng chừng này nhát rìu râu
@export var mine_power := 1.0 ## cũng vậy với đá
@export var work_clips: Array[StringName] = [] ## clip khi làm việc với cây, đá, đất; rỗng thì theo mặc định của rìu
@export var status: EffectDef ## trạng thái gây ra khi đánh trúng

@export_group("Cầm")
@export var model: StringName = &"axe" ## assets/models/<model>.glb
@export var shield := true ## tay trái cầm khiên; cung cần cả hai tay
@export var hand_left := false ## cung nằm ở tay trái

@export_group("Cung")
@export var draw_time := 0.75 ## giây giương hết cỡ
@export var arrow_speed := 46.0
@export var ammo: StringName

@export_group("Đỡ đòn")
@export var block_power := 22.0 ## sát thương chặn được khi đỡ thường
@export var block_stamina := 0.8 ## thể lực mất trên mỗi điểm sát thương chặn
@export var parry_window := 0.20 ## giây đầu sau khi giơ khiên
@export var parry_stagger := 100.0
