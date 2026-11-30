// Stand-ins for the surface the debug bar draws through. They cover the
// window's output size, the camera override, the anchor's font, the text
// alignment with its two enums, the two draw
// calls, the text palette binding and its release, text measured at six
// pixels per character and ten per line, the pixel sprite, the palette
// sprite with its index and draw kind, the color constants, and the key
// codes the hotkey names resolve to. None exists on the probe VM, and a bare
// name it cannot resolve throws, so the sprite, the colors, and the key codes
// are globals. Every draw call is recorded so a body can read the text back.
// This chunk goes after the console stand-in (it borrows its anchor) and ahead
// of the prelude.

global.__test_draw = { font: undefined, cameras: [], halign: undefined, valign: undefined, boxes: [], texts: [], kinds: [], resets: 0, lut_texture: undefined };
global.__test_output = [1920, 1080];
global.__test_draw_throws = false;

function window_get_output_dimensions() { return global.__test_output; }
function draw_camera_override_camera(x, y, w, h) {
    array_push(global.__test_draw.cameras, [x, y, w, h]);
}
function draw_set_font(font) { global.__test_draw.font = font; }
function draw_set_halign(align) { global.__test_draw.halign = align; }
function draw_set_valign(align) { global.__test_draw.valign = align; }
function draw_sprite_stretched_ext(sprite, sub, x, y, w, h, color, alpha) {
    array_push(global.__test_draw.boxes, { sprite: sprite, x: x, y: y, w: w, h: h, color: color, alpha: alpha });
}
function draw_text_with_color(x, y, text, xscale, yscale, color, alpha) {
    if (global.__test_draw_throws) { throw "draw boom"; }
    array_push(global.__test_draw.texts, { x: x, y: y, text: text, color: color, alpha: alpha });
}
function string_width(text) { return string_length(text) * 6; }
function string_height(text) { return 10; }
function shader_set_texture(uniform, texture, slot, size_uniform) { global.__test_draw.lut_texture = texture; }
function gpu_set_draw_kind(kind, u, v, index) { array_push(global.__test_draw.kinds, { kind: kind, u: u, v: v, index: index }); }
function gpu_reset_draw_kind() { global.__test_draw.resets += 1; }
function sprite_get_uvs(sprite, sub) { return [0.5, 0.25]; }

global.spr_pixel = "spr_pixel";
global.c_black = 0;
global.c_white = 16777215;
global.vk_f7 = 118;
global.vk_f8 = 119;
global.vk_f9 = 120;
global.vk_f10 = 121;
global.vk_pageup = 33;
global.vk_pagedown = 34;
global.spr_ui_generic_font_lut = "spr_ui_generic_font_lut";
global.CommonLutIndex = { WhitePureBlack: 13 };
global.DrawKind = { AnchorText: 1 };
global.HorizontalOffset = { Left: 10, Middle: 11, Right: 12 };
global.VerticalOffset = { Top: 20, Middle: 21, Bottom: 22 };

global.__anchor.get_text_font = function() { return "test_font"; };

function test_draw_clear() {
    global.__test_draw.boxes = [];
    global.__test_draw.texts = [];
    global.__test_draw.kinds = [];
    global.__test_draw.resets = 0;
    global.__test_draw.lut_texture = undefined;
    global.__test_draw.cameras = [];
    global.__test_draw.halign = undefined;
    global.__test_draw.valign = undefined;
}

// The bindings a mod registered, by trigger code.
function test_binding_count(mod_name, code) {
    var count = 0;
    var bindings = global[$ "__mmapi_binding_hotkeys"];
    if (bindings == undefined) { return 0; }
    for (var i = 0; i < array_length(bindings); i++) {
        var entry = bindings[i];
        if (entry.mod_name != mod_name) { continue; }
        var parts = entry.binding.parts;
        if (parts[array_length(parts) - 1].code == code) { count += 1; }
    }
    return count;
}
