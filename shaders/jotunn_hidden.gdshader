shader_type spatial;
// Giấu một surface của lưới chung: gom mọi đỉnh về một điểm nên không tốn điểm ảnh nào.
render_mode unshaded, shadows_disabled;

void vertex() {
	POSITION = vec4(0.0, 0.0, -2.0, 1.0);
}
