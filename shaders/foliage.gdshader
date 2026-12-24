shader_type spatial;
// Lá, cỏ, dương xỉ: cắt alpha, đung đưa theo gió, xuyên sáng rẻ bằng BACKLIGHT.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/foliage_body.gdshaderinc"
