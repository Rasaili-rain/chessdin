package ui

import "core:fmt"
import rl "vendor:raylib"

import "../app"

Piece_Draw_Proc :: #type proc(data: rawptr, dst: rl.Rectangle, kind: app.Piece_Kind, color: app.Color_Side, scale: f32)

draw_side_dot :: proc(x, y, radius: f32, side: app.Color_Side) {
	fill := side == .White ? WHITE_DOT : BLACK_DOT
	border := side == .White ? rl.Color{70, 70, 65, 255} : rl.Color{200, 200, 195, 255}
	rl.DrawCircleV(rl.Vector2{x, y}, radius, fill)
	rl.DrawCircleLinesV(rl.Vector2{x, y}, radius, border)
}

format_clock :: proc(seconds: f32) -> cstring {
	s := int(seconds + 0.999)
	if s < 0 { s = 0 }
	min := s / 60
	sec := s % 60
	return fmt.ctprintf("%02d:%02d", min, sec)
}

draw_clock_row :: proc(font: ^Font, x, y, w: f32, side: app.Color_Side, seconds: f32, active: bool, flagged: bool) {
	h: f32 = 44
	bg := rl.Color{28, 27, 24, 255}
	border := PANEL_BORDER
	if active { bg = rl.Color{48, 56, 40, 255}; border = ACCENT }
	if flagged { bg = rl.Color{72, 34, 30, 255}; border = DANGER }
	rl.DrawRectangleRounded(rl.Rectangle{x, y, w, h}, 0.2, 8, bg)
	rl.DrawRectangleRoundedLinesEx(rl.Rectangle{x, y, w, h}, 0.2, 8, 1.5, border)

	draw_side_dot(x + 18, y + h/2, 8, side)
	name: cstring = side == .White ? "White" : "Black"
	draw_text(font, name, x + 34, y + 12, 16, TEXT_MUTED)
	clock := format_clock(seconds)
	tw := measure_text(font, clock, 24)
	draw_text(font, clock, x + w - tw - 14, y + 9, 24, TEXT_MAIN)
}

draw_turn_badge :: proc(font: ^Font, x, y, w: f32, g: ^app.Game, white_mode, black_mode: Player_Mode, ai_pending: bool, flagged: app.Color_Side) {
	h: f32 = 52
	bg := g.side == .White ? rl.Color{232, 232, 225, 255} : rl.Color{52, 50, 46, 255}
	fg := g.side == .White ? rl.Color{35, 35, 32, 255} : TEXT_MAIN
	border := ACCENT
	if flagged != .None { border = DANGER }
	rl.DrawRectangleRounded(rl.Rectangle{x, y, w, h}, 0.2, 8, bg)
	rl.DrawRectangleRoundedLinesEx(rl.Rectangle{x, y, w, h}, 0.2, 8, 2, border)

	draw_side_dot(x + 20, y + h/2, 9, g.side)

	label: cstring = g.side == .White ? "WHITE TO MOVE" : "BLACK TO MOVE"
	if flagged == .White { label = "WHITE FLAGGED" }
	else if flagged == .Black { label = "BLACK FLAGGED" }
	draw_text(font, label, x + 40, y + 8, 20, fg)

	mode := side_mode(g.side, white_mode, black_mode)
	sub: cstring = mode == .AI ? "AI thinking..." : "Human"
	if mode == .AI && !ai_pending {
		sub = "AI (random)"
	}
	if flagged != .None { sub = "Time out" }
	sub_col := g.side == .White ? rl.Color{70, 70, 65, 255} : TEXT_MUTED
	draw_text(font, sub, x + 40, y + 30, 13, sub_col)
}

draw_player_card :: proc(font: ^Font, x, y, w: f32, side: app.Color_Side, mode: Player_Mode, active: bool) -> bool {
	h: f32 = 64
	bg := active ? PANEL_BG_ALT : rl.Color{32, 31, 28, 255}
	border := active ? ACCENT : PANEL_BORDER
	rl.DrawRectangleRounded(rl.Rectangle{x, y, w, h}, 0.15, 8, bg)
	rl.DrawRectangleRoundedLinesEx(rl.Rectangle{x, y, w, h}, 0.15, 8, active ? 2 : 1, border)

	draw_side_dot(x + 18, y + 20, 9, side)
	name: cstring = side == .White ? "White" : "Black"
	draw_text(font, name, x + 36, y + 10, 20, TEXT_MAIN)

	status: cstring = active ? "to move" : "waiting"
	status_col := active ? ACCENT : TEXT_MUTED
	draw_text(font, status, x + 36, y + 36, 13, status_col)

	// toggle button
	btn_w: f32 = 118
	btn_h: f32 = 34
	btn_x := x + w - btn_w - 10
	btn_y := y + (h - btn_h) / 2
	return draw_button(button(btn_x, btn_y, btn_w, btn_h, mode_label(mode)), font)
}

draw_status_block :: proc(font: ^Font, x, y0, w: f32, g: ^app.Game, flagged: app.Color_Side) -> f32 {
	y := y0
	check := app.in_check(g.board, g.side)
	has_moves := app.has_any_legal_move(g)

	status: cstring = "In progress"
	status_col := TEXT_MUTED
	if flagged == .White {
		status = "Time - Black wins"
		status_col = DANGER
	} else if flagged == .Black {
		status = "Time - White wins"
		status_col = DANGER
	} else if check && !has_moves {
		status = g.side == .White ? "Checkmate - Black wins" : "Checkmate - White wins"
		status_col = DANGER
	} else if !has_moves {
		status = "Stalemate - Draw"
		status_col = rl.GOLD
	} else if check {
		status = "Check!"
		status_col = DANGER
	}

	draw_text(font, "Status", x, y, 14, TEXT_MUTED)
	y += 20
	draw_text(font, status, x, y, 18, status_col)
	y += 30

	info := fmt.ctprintf("Move: %d    Halfmove: %d", g.fullmove, g.halfmove)
	draw_text(font, info, x, y, 14, TEXT_MUTED)
	y += 22
	return y
}

piece_value :: proc(k: app.Piece_Kind) -> int {
	switch k {
	case .Pawn: return 1
	case .Knight: return 3
	case .Bishop: return 3
	case .Rook: return 5
	case .Queen: return 9
	case .King: return 0
	case .None: return 0
	}
	return 0
}

draw_captured_row :: proc(font: ^Font, draw_piece: Piece_Draw_Proc, draw_data: rawptr, x, y0, w: f32, g: ^app.Game, captured_side: app.Color_Side, label: cstring) {
	// captured_side = color of pieces that were captured (shown as icons)
	y := y0
	draw_text(font, label, x, y, 13, TEXT_MUTED)
	y += 18

	px := x
	count := 0
	mat := 0
	for m in g.history {
		cap := m.captured
		if m.was_en_passant {
			// captured pawn
			cap = app.Piece{kind = .Pawn, color = captured_side}
		}
		if cap.kind == .None || cap.color != captured_side { continue }
		dst := rl.Rectangle{px, y, 20, 20}
		if draw_piece != nil { draw_piece(draw_data, dst, cap.kind, cap.color, 1.0) }
		px += 16
		count += 1
		mat += piece_value(cap.kind)
		if px > x + w - 24 {
			px = x
			y += 18
		}
	}

	if count == 0 {
		draw_text(font, "-", x, y, 14, TEXT_MUTED)
	} else {
		// small material total
		mat_txt := fmt.ctprintf("(%d)", mat)
		draw_text(font, mat_txt, x + w - 34, y + 2, 12, TEXT_MUTED)
	}
}

draw_captured_block :: proc(font: ^Font, draw_piece: Piece_Draw_Proc, draw_data: rawptr, x, y0, w: f32, g: ^app.Game) -> f32 {
	y := y0
	draw_text(font, "Captured", x, y, 16, TEXT_MUTED)
	y += 22
	// white pieces captured by black
	draw_captured_row(font, draw_piece, draw_data, x, y, w, g, .White, "White pieces lost")
	y += 44
	draw_captured_row(font, draw_piece, draw_data, x, y, w, g, .Black, "Black pieces lost")
	y += 44
	return y
}

draw_left_panel :: proc(g: ^app.Game, l: Layout, font: ^Font, draw_piece: Piece_Draw_Proc, draw_data: rawptr, white_mode, black_mode: Player_Mode, ai_pending: bool, white_time, black_time: f32, flagged: app.Color_Side, increment: int, ai_delay: f32) -> Panel_Action {
	a: Panel_Action
	panel := rl.Rectangle{l.left_x, l.left_y, l.left_w, l.left_h}
	rl.DrawRectangleRounded(panel, 0.02, 8, PANEL_BG)
	rl.DrawRectangleRoundedLinesEx(panel, 0.02, 8, 1, PANEL_BORDER)

	x := l.left_x + 16
	y := l.left_y + 16
	w := l.left_w - 32

	draw_text(font, "CHESSDIN", x, y, 34, TEXT_MAIN)
	y += 42
	draw_text(font, "Odin + Raylib", x, y, 14, TEXT_MUTED)
	y += 28

	draw_turn_badge(font, x, y, w, g, white_mode, black_mode, ai_pending, flagged)
	y += 64

	draw_text(font, fmt.ctprintf("Clock  +%ds/move", increment), x, y, 14, TEXT_MUTED)
	y += 20
	draw_clock_row(font, x, y, w, .White, white_time, g.side == .White && !app.game_over(g) && flagged == .None, flagged == .White)
	y += 50
	draw_clock_row(font, x, y, w, .Black, black_time, g.side == .Black && !app.game_over(g) && flagged == .None, flagged == .Black)
	y += 56

	draw_text(font, "Players", x, y, 16, TEXT_MUTED)
	y += 22
	a.toggle_white = draw_player_card(font, x, y, w, .White, white_mode, g.side == .White && !app.game_over(g) && flagged == .None)
	y += 72
	a.toggle_black = draw_player_card(font, x, y, w, .Black, black_mode, g.side == .Black && !app.game_over(g) && flagged == .None)
	y += 78

	rl.DrawLineEx(rl.Vector2{x, y}, rl.Vector2{x + w, y}, 1, PANEL_BORDER)
	y += 12
	y = draw_status_block(font, x, y, w, g, flagged)
	y += 8

	rl.DrawLineEx(rl.Vector2{x, y}, rl.Vector2{x + w, y}, 1, PANEL_BORDER)
	y += 12
	y = draw_captured_block(font, draw_piece, draw_data, x, y, w, g)
	y += 6

	rl.DrawLineEx(rl.Vector2{x, y}, rl.Vector2{x + w, y}, 1, PANEL_BORDER)
	y += 12

	bh: f32 = 38
	gap: f32 = 8
	a.undo = draw_button(button(x, y, w, bh, "Undo (Z / Ctrl+Z)"), font)
	y += bh + gap
	a.redo = draw_button(button(x, y, w, bh, "Redo (Y / Ctrl+Y)"), font)
	y += bh + gap
	a.new_game = draw_button(button(x, y, w, bh, "New Game (N)"), font)
	y += bh + gap
	a.fullscreen = draw_button(button(x, y, w, bh, "Fullscreen (F11)"), font)
	y += bh + 12

	rl.DrawLineEx(rl.Vector2{x, y}, rl.Vector2{x + w, y}, 1, PANEL_BORDER)
	y += 10
	draw_text(font, "Controls", x, y, 14, TEXT_MAIN)
	y += 20
	hints := [5]cstring{
		"Drag or click-click to move",
		"W/B: toggle side AI/Human",
		"Z undo, Y redo, N new game",
		"F11 fullscreen, F3 debug",
		"Promotion: pick piece popup",
	}
	for h in hints {
		draw_text(font, h, x, y, 12, TEXT_MUTED)
		y += 16
	}
	_ = ai_delay
	return a
}

draw_start_menu :: proc(l: Layout, font: ^Font, cfg: ^Clock_Config, white_mode, black_mode: Player_Mode) -> Start_Action {
	a: Start_Action

	// dim
	rl.DrawRectangle(0, 0, i32(rl.GetScreenWidth()), i32(rl.GetScreenHeight()), rl.Color{0, 0, 0, 120})

	w: f32 = 520
	h: f32 = 420
	x := f32(rl.GetScreenWidth())/2 - w/2
	y := f32(rl.GetScreenHeight())/2 - h/2
	panel := rl.Rectangle{x, y, w, h}
	rl.DrawRectangleRounded(panel, 0.04, 10, rl.Color{34, 33, 30, 250})
	rl.DrawRectangleRoundedLinesEx(panel, 0.04, 10, 2, PANEL_BORDER)

	px := x + 28
	py := y + 24
	draw_text(font, "CHESSDIN", px, py, 38, TEXT_MAIN)
	py += 46
	draw_text(font, "Choose sides and clock, then start.", px, py, 15, TEXT_MUTED)
	py += 36

	// sides
	draw_text(font, "White", px, py + 8, 18, TEXT_MAIN)
	a.toggle_white = draw_button(button(px + 80, py, 150, 38, mode_label(white_mode)), font)
	draw_text(font, "Black", px + 260, py + 8, 18, TEXT_MAIN)
	a.toggle_black = draw_button(button(px + 340, py, 150, 38, mode_label(black_mode)), font)
	py += 62

	// clock
	draw_text(font, "Clock (minutes + increment)", px, py, 16, TEXT_MUTED)
	py += 28
	a.dec_min = draw_button(button(px, py, 44, 40, "-"), font)
	draw_text(font, fmt.ctprintf("%d min", cfg.minutes), px + 58, py + 9, 20, TEXT_MAIN)
	a.inc_min = draw_button(button(px + 150, py, 44, 40, "+"), font)

	a.dec_inc = draw_button(button(px + 250, py, 44, 40, "-"), font)
	draw_text(font, fmt.ctprintf("+%d s", cfg.increment), px + 306, py + 9, 20, TEXT_MAIN)
	a.inc_inc = draw_button(button(px + 392, py, 44, 40, "+"), font)
	py += 58

	// presets
	draw_text(font, "Presets", px, py, 14, TEXT_MUTED)
	py += 22
	bw: f32 = 96
	gap: f32 = 10
	a.preset_1 = draw_button(button(px, py, bw, 38, "1+0"), font)
	a.preset_3 = draw_button(button(px + (bw+gap)*1, py, bw, 38, "3+2"), font)
	a.preset_5 = draw_button(button(px + (bw+gap)*2, py, bw, 38, "5+0"), font)
	a.preset_10 = draw_button(button(px + (bw+gap)*3, py, bw, 38, "10+0"), font)
	py += 64

	a.start = draw_button(button(px, py, w - 56, 50, "Start Game"), font)
	py += 62
	draw_text(font, "Tip: AI moves have random delay (0.2-1.2s).", px, py, 13, TEXT_MUTED)

	return a
}

draw_debug_overlay :: proc(l: Layout, font: ^Font, dbg: ^Debug_Info, white_mode, black_mode: Player_Mode, ai_delay: f32) {
	if !dbg.show { return }

	w: f32 = 320
	h: f32 = 210
	x := l.right_x + l.right_w - w - 10
	y := l.right_y + l.right_h - h - 10
	if x < l.right_x + 10 {
		x = l.right_x + 10
	}

	bg := rl.Rectangle{x, y, w, h}
	rl.DrawRectangleRounded(bg, 0.08, 8, rl.Color{12, 12, 12, 220})
	rl.DrawRectangleRoundedLinesEx(bg, 0.08, 8, 1, rl.Color{90, 90, 90, 255})

	pad: f32 = 10
	tx := x + pad
	ty := y + pad
	draw_text(font, "Debug (F3)", tx, ty, 15, ACCENT)
	ty += 24

	fps := rl.GetFPS()
	frame_ms := rl.GetFrameTime() * 1000
	draw_text(font, fmt.ctprintf("FPS: %d   Frame: %.2f ms", fps, frame_ms), tx, ty, 14, TEXT_MAIN)
	ty += 22

	draw_text(font, fmt.ctprintf("AI last: %.3f ms  plies: %d", dbg.last_ai_ms, dbg.last_ai_plies), tx, ty, 14, TEXT_MAIN)
	ty += 22

	draw_text(font, fmt.ctprintf("AI next delay: %.2f s", ai_delay), tx, ty, 13, TEXT_MUTED)
	ty += 20

	wm := mode_label(white_mode)
	bm := mode_label(black_mode)
	draw_text(font, fmt.ctprintf("AI moves: %d  W:%s B:%s", dbg.ai_moves_total, wm, bm), tx, ty, 13, TEXT_MUTED)
	ty += 20

	draw_text(font, fmt.ctprintf("Board cache rebuilds: %d", dbg.cache_rebuilds), tx, ty, 13, TEXT_MUTED)
	ty += 20

	draw_text(font, fmt.ctprintf("FX particles: %d  shake: %.1f", dbg.particles, dbg.shake), tx, ty, 13, TEXT_MUTED)
}

move_to_text :: proc(m: app.Move, buf: []u8) -> cstring {
	// coordinate notation: e2e4, promotion suffix
	files := "abcdefgh"
	ranks := "87654321"
	promo := ""
	if m.promotion == .Queen { promo = "q" }
	else if m.promotion == .Rook { promo = "r" }
	else if m.promotion == .Bishop { promo = "b" }
	else if m.promotion == .Knight { promo = "n" }

	if promo == "" {
		s := fmt.bprintf(buf, "%c%c%c%c",
			files[m.from.file], ranks[m.from.rank],
			files[m.to.file], ranks[m.to.rank])
		return fmt.ctprintf("%s", s)
	}
	s := fmt.bprintf(buf, "%c%c%c%c%s",
		files[m.from.file], ranks[m.from.rank],
		files[m.to.file], ranks[m.to.rank], promo)
	return fmt.ctprintf("%s", s)
}

draw_move_history :: proc(g: ^app.Game, l: Layout, font: ^Font) {
	panel := rl.Rectangle{l.right_x, l.right_y, l.right_w, l.right_h}
	rl.DrawRectangleRounded(panel, 0.02, 8, PANEL_BG)
	rl.DrawRectangleRoundedLinesEx(panel, 0.02, 8, 1, PANEL_BORDER)

	x := l.right_x + 16
	y := l.right_y + 16
	w := l.right_w - 32

	draw_text(font, "Moves", x, y, 26, TEXT_MAIN)
	y += 34
	draw_text(font, "White", x + 54, y, 13, TEXT_MUTED)
	draw_text(font, "Black", x + 150, y, 13, TEXT_MUTED)
	y += 20
	rl.DrawLineEx(rl.Vector2{x, y}, rl.Vector2{x + w, y}, 1, PANEL_BORDER)
	y += 10

	line_h: f32 = 24
	max_h := l.right_h - (y - l.right_y) - 54
	max_lines := int(max_h / line_h)
	if max_lines <= 0 { return }

	total := len(g.history)
	lines_count := (total + 1) / 2
	// show latest moves first: compute which line block to display so last is visible
	start_line := 0
	if lines_count > max_lines {
		start_line = lines_count - max_lines
	}

	visible_lines := lines_count - start_line
	row: f32 = 0
	for n in 0 ..< visible_lines {
		line_idx := (lines_count - 1 - n) // newest first
		if line_idx < start_line { break }
		i := line_idx * 2
		if i >= total { continue }

		move_no := line_idx + 1
		no_text := fmt.ctprintf("%d.", move_no)
		draw_text(font, no_text, x, y + row*line_h, 14, TEXT_MUTED)

		// highlight newest row
		if line_idx == lines_count-1 {
			hl := rl.Rectangle{x - 4, y + row*line_h - 2, w + 8, line_h}
			rl.DrawRectangleRounded(hl, 0.25, 6, rl.Color{118, 150, 86, 35})
		}

		// white move
		buf1: [32]u8
		white := move_to_text(g.history[i], buf1[:])
		w_col := TEXT_MAIN
		if i == total-1 {
			w_col = ACCENT
		}
		draw_text(font, white, x + 52, y + row*line_h, 15, w_col)

		// black move
		if i+1 < total {
			buf2: [32]u8
			black := move_to_text(g.history[i+1], buf2[:])
			b_col := TEXT_MAIN
			if i+1 == total-1 {
				b_col = ACCENT
			}
			draw_text(font, black, x + 148, y + row*line_h, 15, b_col)
		}

		row += 1
		if int(row) >= max_lines { break }
	}

	// last move summary
	if total > 0 {
		last := g.history[total-1]
		buf: [32]u8
		mt := move_to_text(last, buf[:])
		who: cstring = total%2 == 1 ? "White" : "Black"
		summary := fmt.ctprintf("Last: %s  %s", who, mt)
		sy := l.right_y + l.right_h - 52
		rl.DrawLineEx(rl.Vector2{x, sy - 10}, rl.Vector2{x + w, sy - 10}, 1, PANEL_BORDER)
		draw_text(font, summary, x, sy, 16, ACCENT)
		draw_text(font, "latest on top", x, sy + 22, 12, TEXT_MUTED)
	}
}
