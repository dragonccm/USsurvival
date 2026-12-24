class_name GrazerMind
extends AnimalMind
## Hươu nai: ăn theo con đầu đàn, thấy lạ thì ngẩng lên, một con chạy là cả đàn chạy. Mọi luật đã ở lớp cha.


func rest_clip() -> StringName:
	# Con đầu đàn đứng canh nhiều hơn ăn.
	var watchful := a.pack != null and a.pack.leader() == a
	return &"eat" if randf() < (0.4 if watchful else 0.75) else ([&"idle", &"idle_2"] as Array[StringName]).pick_random()
