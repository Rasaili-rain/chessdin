package ui

import "core:fmt"
import rl "vendor:raylib"

import "../app"

UI_BG :: rl.Color{22, 21, 18, 255}
PANEL_BG :: rl.Color{38, 36, 33, 255}
PANEL_BG_ALT :: rl.Color{46, 44, 40, 255}
PANEL_BORDER :: rl.Color{70, 66, 60, 255}
TEXT_MAIN :: rl.Color{236, 236, 230, 255}
TEXT_MUTED :: rl.Color{170, 168, 160, 255}
ACCENT :: rl.Color{118, 150, 86, 255}
ACCENT_SOFT :: rl.Color{118, 150, 86, 90}
DANGER :: rl.Color{220, 80, 70, 255}
SELECTED_TINT :: rl.Color{246, 246, 105, 140}
TARGET_TINT :: rl.Color{30, 30, 30, 75}
CHECK_TINT :: rl.Color{220, 70, 60, 140}
WHITE_DOT :: rl.Color{240, 240, 235, 255}
BLACK_DOT :: rl.Color{35, 35, 35, 255}

FONT_PATH :: "assets/fonts/JetBrainsMono-Regular.ttf"
FONT_SIZE :: 64

Font :: struct {
	font:  rl.Font,
	ready: bool,
}

Player_Mode :: enum {
	Human,
	AI,
}

Clock_Config :: struct {
	minutes:   int,
	increment: int, // seconds
}

Panel_Action :: struct {
	undo:         bool,
	redo:         bool,
	new_game:     bool,
	fullscreen:   bool,
	toggle_white: bool,
	toggle_black: bool,
}

Start_Action :: struct {
	start:        bool,
	toggle_white: bool,
	toggle_black: bool,
	inc_min:      bool,
	dec_min:      bool,
	inc_inc:      bool,
	dec_inc:      bool,
	preset_1:     bool,
	preset_3:     bool,
	preset_5:     bool,
	preset_10:    bool,
}

Layout :: struct {
	board_x: f32,
	board_y: f32,
	square:  f32,
	left_x:  f32,
	left_y:  f32,
	left_w:  f32,
	left_h:  f32,
	right_x: f32,
	right_y: f32,
	right_w: f32,
	right_h: f32,
	margin:  f32,
}

Debug_Info :: struct {
	show:           bool,
	last_ai_ms:     f64,
	last_ai_plies:  int,
	ai_moves_total: int,
	cache_rebuilds: int,
	particles:      int,
	shake:          f32,
}

mode_label :: proc(m: Player_Mode) -> cstring {
	switch m {
	case .Human: return "Human"
	case .AI:    return "AI (random)"
	}
	return "Human"
}

side_name :: proc(side: app.Color_Side) -> cstring {
	return side == .White ? "White" : "Black"
}

side_mode :: proc(side: app.Color_Side, white_mode, black_mode: Player_Mode) -> Player_Mode {
	return side == .White ? white_mode : black_mode
}

toggle_mode :: proc(m: Player_Mode) -> Player_Mode {
	return m == .Human ? .AI : .Human
}

clock_label :: proc(cfg: Clock_Config) -> cstring {
	return fmt.ctprintf("%d+%d", cfg.minutes, cfg.increment)
}

load_font :: proc() -> Font {
	f: Font
	f.font = rl.LoadFontEx(FONT_PATH, FONT_SIZE, nil, 0)
	f.ready = f.font.texture.id != 0
	if f.ready {
		rl.SetTextureFilter(f.font.texture, .BILINEAR)
	}
	return f
}

unload_font :: proc(f: ^Font) {
	if f.ready {
		rl.UnloadFont(f.font)
		f.ready = false
	}
}

draw_text :: proc(f: ^Font, text: cstring, x, y: f32, size: f32, color: rl.Color) {
	// round positions for crisper glyph edges
	px := f32(i32(x))
	py := f32(i32(y))
	if f.ready {
		rl.DrawTextEx(f.font, text, rl.Vector2{px, py}, size, 0, color)
	} else {
		rl.DrawText(text, i32(px), i32(py), i32(size), color)
	}
}

measure_text :: proc(f: ^Font, text: cstring, size: f32) -> f32 {
	if f.ready {
		v := rl.MeasureTextEx(f.font, text, size, 0)
		return v.x
	}
	return f32(rl.MeasureText(text, i32(size)))
}

Button :: struct {
	rect:  rl.Rectangle,
	label: cstring,
}

button :: proc(x, y, w, h: f32, label: cstring) -> Button {
	return Button{rect = rl.Rectangle{x, y, w, h}, label = label}
}

draw_button :: proc(b: Button, font: ^Font) -> bool {
	mouse := rl.GetMousePosition()
	hover := rl.CheckCollisionPointRec(mouse, b.rect)
	bg := hover ? rl.Color{68, 66, 60, 255} : rl.Color{52, 50, 46, 255}
	rl.DrawRectangleRounded(b.rect, 0.25, 8, bg)
	rl.DrawRectangleRoundedLinesEx(b.rect, 0.25, 8, 1.5, hover ? ACCENT : PANEL_BORDER)

	font_size: f32 = 17
	tw := measure_text(font, b.label, font_size)
	tx := b.rect.x + (b.rect.width - tw)/2
	ty := b.rect.y + (b.rect.height - font_size)/2
	draw_text(font, b.label, tx, ty, font_size, TEXT_MAIN)

	return hover && rl.IsMouseButtonPressed(.LEFT)
}

calc_layout :: proc() -> Layout {
	sw := f32(rl.GetScreenWidth())
	sh := f32(rl.GetScreenHeight())
	margin: f32 = 20
	side_w: f32 = 300
	gap: f32 = 20

	board_area_w := sw - side_w*2 - margin*2 - gap*2
	board_area_h := sh - margin*2
	sq := min(board_area_w, board_area_h) / 8
	if sq < 40 { sq = 40 }

	board_w := sq * 8
	board_h := sq * 8
	board_x := margin + side_w + gap + (board_area_w - board_w) / 2
	board_y := margin + (board_area_h - board_h) / 2

	return Layout{
		board_x = board_x,
		board_y = board_y,
		square = sq,
		left_x = margin,
		left_y = margin,
		left_w = side_w,
		left_h = sh - margin*2,
		right_x = board_x + board_w + gap,
		right_y = margin,
		right_w = side_w,
		right_h = sh - margin*2,
		margin = margin,
	}
}

screen_to_square :: proc(l: Layout, pos: rl.Vector2) -> (app.Square, bool) {
	if pos.x < l.board_x || pos.y < l.board_y {
		return app.NO_SQ, false
	}
	fx := (pos.x - l.board_x) / l.square
	fy := (pos.y - l.board_y) / l.square
	file := int(fx)
	rank := int(fy)
	if file < 0 || file > 7 || rank < 0 || rank > 7 {
		return app.NO_SQ, false
	}
	if pos.x >= l.board_x + l.square*8 || pos.y >= l.board_y + l.square*8 {
		return app.NO_SQ, false
	}
	return app.Square{rank = rank, file = file}, true
}

square_to_rect :: proc(l: Layout, sq: app.Square) -> rl.Rectangle {
	return rl.Rectangle{
		l.board_x + f32(sq.file)*l.square,
		l.board_y + f32(sq.rank)*l.square,
		l.square,
		l.square,
	}
}

square_center :: proc(l: Layout, sq: app.Square) -> rl.Vector2 {
	r := square_to_rect(l, sq)
	return rl.Vector2{r.x + r.width/2, r.y + r.height/2}
}
