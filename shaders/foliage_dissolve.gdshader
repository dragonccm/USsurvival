shader_type spatial;
// Lá, cỏ, dương xỉ: cắt alpha, đung đưa theo gió, xuyên sáng rẻ bằng BACKLIGHT.
// Dùng cho cây đang đổ: rã thành từng ô vuông viền sáng. Bản riêng vì discard làm chậm mọi đá, thân cây khác.
#define DISSOLVE
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/foliage_body.gdshaderinc"
