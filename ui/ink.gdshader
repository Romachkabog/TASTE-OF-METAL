shader_type canvas_item;
#include "res://ui/workshop.gdshaderinc"
void vertex() {
	COLOR.rgb = workshop_ink(COLOR.rgb);
}
