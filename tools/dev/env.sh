# Đường dẫn công cụ; ghi đè bằng biến môi trường nếu bạn chuyển chỗ.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_linux.x86_64}"
BLENDER="${BLENDER:-$HOME/Downloads/blender-5.3.1-linux-x64/blender}"
export BLENDER_USER_RESOURCES="$ROOT/.tools/blender_user"
