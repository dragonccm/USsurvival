class_name DevArgs
## Đọc tham số sau "--" trên dòng lệnh: --ten=gia_tri

static var forced := {} ## test chạy Main thật thì ghi vào đây (kèm save=chỗ_tạm), kẻo Main tưởng là người chơi thật


static func parse() -> Dictionary:
	var out := forced.duplicate()
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out
