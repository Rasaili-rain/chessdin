package board

import rl "vendor:raylib"

import "../app"
import "../ui"

LIGHT_SQUARE :: rl.Color{238, 238, 210, 255}
DARK_SQUARE  :: rl.Color{118, 150, 86, 255}

Cache :: struct {
	tex:    rl.RenderTexture2D,
	valid:  bool,
	square: f32,
}

init_cache :: proc() -> Cache {
	return Cache{}
}

destroy_cache :: proc(c: ^Cache) {
	if c.valid {
		rl.UnloadRenderTexture(c.tex)
		c.valid = false
	}
}

ensure_cache :: proc(c: ^Cache, l: ui.Layout) -> bool {
	size := i32(l.square * 8)
	if size <= 0 { return false }

	if c.valid && c.square == l.square && c.tex.texture.width == size && c.tex.texture.height == size {
		return true
	}

	if c.valid {
		rl.UnloadRenderTexture(c.tex)
		c.valid = false
	}

	c.tex = rl.LoadRenderTexture(size, size)
	if !rl.IsRenderTextureValid(c.tex) {
		return false
	}

	rl.BeginTextureMode(c.tex)
	rl.ClearBackground(rl.BLANK)
	for rank in 0 ..< 8 {
		for file in 0 ..< 8 {
			is_light := (rank + file) % 2 == 0
			color := is_light ? LIGHT_SQUARE : DARK_SQUARE
			x := i32(f32(file) * l.square)
			y := i32(f32(rank) * l.square)
			rl.DrawRectangle(x, y, i32(l.square), i32(l.square), color)
		}
	}
	rl.EndTextureMode()

	c.square = l.square
	c.valid = true
	return true
}

draw :: proc(l: ui.Layout, g: ^app.Game, selected: app.Square, targets: [dynamic]app.Move, cache: ^Cache) {
	board_rect := rl.Rectangle{l.board_x, l.board_y, l.square * 8, l.square * 8}

	// cached board squares (one GPU texture draw instead of 64 rect draws each frame)
	if ensure_cache(cache, l) {
		src := rl.Rectangle{0, 0, f32(cache.tex.texture.width), -f32(cache.tex.texture.height)}
		dst := board_rect
		rl.DrawTexturePro(cache.tex.texture, src, dst, rl.Vector2{0, 0}, 0, rl.WHITE)
	} else {
		for rank in 0 ..< 8 {
			for file in 0 ..< 8 {
				is_light := (rank + file) % 2 == 0
				color := is_light ? LIGHT_SQUARE : DARK_SQUARE
				r := ui.square_to_rect(l, app.Square{rank = rank, file = file})
				rl.DrawRectangleRec(r, color)
			}
		}
	}

	// last move highlight
	if lm, ok := g.last_move.?; ok {
		rl.DrawRectangleRec(ui.square_to_rect(l, lm.from), rl.Color{246, 246, 105, 90})
		rl.DrawRectangleRec(ui.square_to_rect(l, lm.to), rl.Color{246, 246, 105, 120})
	}

	// selected
	if app.sq_valid(selected) {
		rl.DrawRectangleRec(ui.square_to_rect(l, selected), ui.SELECTED_TINT)
	}

	// check highlight
	if app.in_check(g.board, g.side) {
		k := app.find_king(g.board, g.side)
		if app.sq_valid(k) {
			rl.DrawRectangleRec(ui.square_to_rect(l, k), ui.CHECK_TINT)
		}
	}

	// targets
	for m in targets {
		r := ui.square_to_rect(l, m.to)
		cx := r.x + r.width/2
		cy := r.y + r.height/2
		if m.captured.kind != .None || m.was_en_passant {
			// capture ring
			rl.DrawRing(rl.Vector2{cx, cy}, r.width*0.38, r.width*0.48, 0, 360, 32, ui.TARGET_TINT)
		} else {
			rl.DrawCircleV(rl.Vector2{cx, cy}, r.width*0.14, ui.TARGET_TINT)
		}
	}

	// border
	rl.DrawRectangleLinesEx(board_rect, 2, rl.Color{50, 48, 44, 255})
}

draw_coords :: proc(l: ui.Layout, font: ^ui.Font) {
	font_size: f32 = 14
	for file in 0 ..< 8 {
		buf := [2]u8{u8('a' + file), 0}
		label := cstring(raw_data(buf[:]))
		x := l.board_x + f32(file)*l.square + l.square - 15
		y := l.board_y + 8*l.square - 18
		col := (file % 2 == 0) ? DARK_SQUARE : LIGHT_SQUARE
		ui.draw_text(font, label, x, y, font_size, col)
	}
	for rank in 0 ..< 8 {
		// rank label: 8 at top (rank 0) down to 1
		buf := [2]u8{u8('0' + (8 - rank)), 0}
		label := cstring(raw_data(buf[:]))
		x := l.board_x + 4
		y := l.board_y + f32(rank)*l.square + 3
		col := (rank % 2 == 0) ? DARK_SQUARE : LIGHT_SQUARE
		ui.draw_text(font, label, x, y, font_size, col)
	}
}
