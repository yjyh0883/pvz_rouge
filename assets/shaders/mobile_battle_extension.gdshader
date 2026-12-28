shader_type canvas_item;
render_mode unshaded;
uniform vec2 source_size = vec2(1703.0, 720.0);
uniform vec2 canvas_size = vec2(2743.0, 1170.0);
uniform vec2 source_offset = vec2(520.0, 130.0);
uniform bool roof_eave = false;
uniform vec4 visible_uv = vec4(-0.2, -0.15, 1.2, 1.3);
uniform vec2 origin_world = vec2(-151.0, 0.0);
varying vec4 vertex_tint;
void vertex() {
    vertex_tint = COLOR;
}
// Continue only the edge scenery, keeping every original lawn pixel registered
// to its original world coordinate. Ease the reflected edge into the margin.
float extend_edge(float v) {
    if (v < 0.0) {
        return 0.12 * (1.0 - exp(v * 5.0));
    }
    if (v > 1.0) {
        return 1.0 - 0.12 * (1.0 - exp((1.0 - v) * 5.0));
    }
    return v;
}
void fragment() {
    vec2 p = (UV * canvas_size - source_offset) / source_size;
    // Use the original non-playable scenery to fill wide margins. Keep
    // the lawn / roof grid and playable art at their original coordinates.
    float left_anchor = (120.0 - origin_world.x) / source_size.x;
    float right_anchor = (1120.0 - origin_world.x) / source_size.x;
    if (visible_uv.x < 0.0 && p.x < left_anchor) {
        p.x = left_anchor + (p.x - left_anchor) * left_anchor / (left_anchor - visible_uv.x);
    }
    if (visible_uv.z > 1.0 && p.x > right_anchor) {
        p.x = right_anchor + (p.x - right_anchor) * (1.0 - right_anchor) / (visible_uv.z - right_anchor);
    }
    if (roof_eave && visible_uv.w > 1.0) {
        // The roof has a sloped lower edge with a wall/window below it.
        // Expand that complete architectural strip rather than reflecting
        // the arch or pulling a single row of pixels into visible streaks.
        float wx = p.x * source_size.x + origin_world.x;
        float slope = max(0.0, 640.0 - max(60.0, wx)) * 0.285
                    + max(0.0, min(1260.0, wx) - 1040.0) * 0.25;
        float edge = min(700.0, 624.0 + slope);
        float roof_area = smoothstep(100.0, 180.0, wx) * (1.0 - smoothstep(1060.0, 1230.0, wx));
        edge = mix(535.0, edge, roof_area);
        float boundary = edge / source_size.y;
        if (p.y > boundary) {
            p.y = boundary + (p.y - boundary) * (1.0 - boundary) / (visible_uv.w - boundary);
        }
    }
    vec2 sample_uv = vec2(extend_edge(p.x), extend_edge(p.y));
    COLOR = texture(TEXTURE, sample_uv) * vertex_tint;
}
