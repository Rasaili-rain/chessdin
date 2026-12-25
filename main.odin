package main

import "core:math/rand"
import "core:mem"
import rl "vendor:raylib"

import "ai"
import "app"
import "audio"
import "board"
import "fx"
import "pieces"
import "ui"

WINDOW_W :: 1400
WINDOW_H :: 860
AI_DELAY_MIN_SEC :: 0.20
AI_DELAY_MAX_SEC :: 1.20

UI_State :: struct {
	selected:      app.Square,
	targets:       [dynamic]app.Move,
	dragging:      bool,
	drag_from:     app.Square,
	drag_piece:    app.Piece,
	pending_promo: bool,
	promo_from:    app.Square,
	promo_to:      app.Square,
	promo_moves:   [dynamic]app.Move, // legal moves matching promo_from/promo_to
}

init_ui :: proc() -> UI_State {
	s: UI_State
	s.selected = app.NO_SQ
	s.drag_from = app.NO_SQ
	s.promo_from = app.NO_SQ
	s.promo_to = app.NO_SQ
	s.targets = make([dynamic]app.Move)
	s.promo_moves = make([dynamic]app.Move)
	return s
}

destroy_ui :: proc(s: ^UI_State) {
	delete(s.targets)
	delete(s.promo_moves)
}

clear_selection :: proc(s: ^UI_State) {
	s.selected = app.NO_SQ
	s.dragging = false
	s.drag_from = app.NO_SQ
	s.drag_piece = app.Piece{}
	s.pending_promo = false
	s.promo_from = app.NO_SQ
	s.promo_to = app.NO_SQ
	clear(&s.targets)
	clear(&s.promo_moves)
}

needs_promotion :: proc(m: app.Move) -> bool {
	return m.moved.kind == .Pawn && m.promotion != .None
}

find_target_move :: proc(s: ^UI_State, to: app.Square) -> (app.Move, bool) {
	for m in s.targets {
		if app.sq_eq(m.to, to) {
			return m, true
		}
	}
	return app.Move{}, false
}

begin_promotion :: proc(s: ^UI_State, m: app.Move) {
	s.pending_promo = true
	s.promo_from = m.from
	s.promo_to = m.to
	clear(&s.promo_moves)
	// collect all promo options for this from/to
	for t in s.targets {
		if app.sq_eq(t.from, m.from) && app.sq_eq(t.to, m.to) && t.promotion != .None {
			append(&s.promo_moves, t)
		}
	}
}

clock_initial :: proc(cfg: ui.Clock_Config) -> f32 {
	return f32(cfg.minutes * 60)
}

reset_clocks :: proc(white, black: ^f32, cfg: ui.Clock_Config) {
	white^ = clock_initial(cfg)
	black^ = clock_initial(cfg)
}

ai_random_delay :: proc() -> f32 {
	return rand.float32_range(AI_DELAY_MIN_SEC, AI_DELAY_MAX_SEC)
}

side_clock :: proc(side: app.Color_Side, white_time, black_time: ^f32) -> ^f32 {
	return side == .White ? white_time : black_time
}

apply_time_increment :: proc(clock_started: bool, side: app.Color_Side, cfg: ui.Clock_Config, white_time, black_time: ^f32) {
	if !clock_started || cfg.increment <= 0 { return }
	if side == .White {
		white_time^ += f32(cfg.increment)
	} else if side == .Black {
		black_time^ += f32(cfg.increment)
	}
}

main :: proc() {
	rl.SetConfigFlags({.WINDOW_RESIZABLE})
	rl.InitWindow(WINDOW_W, WINDOW_H, "chessdin")
	defer rl.CloseWindow()
	rl.SetTargetFPS(120)
	rl.SetWindowMinSize(1120, 740)
	rl.SetExitKey(.KEY_NULL) // keep ESC for UI; window close still works

	tex := pieces.load()
	defer pieces.unload(&tex)

	font := ui.load_font()
	defer ui.unload_font(&font)

	snd := audio.load()
	defer audio.unload(&snd)

	g := app.new_game()
	defer app.destroy_game(&g)

	state := init_ui()
	defer destroy_ui(&state)

	board_cache := board.init_cache()
	defer board.destroy_cache(&board_cache)

	effects := fx.init()
	defer fx.destroy(&effects)

	white_mode := ui.Player_Mode.Human
	black_mode := ui.Player_Mode.AI
	ai_timer: f32 = 0
	ai_delay: f32 = ai_random_delay()
	dbg := ui.Debug_Info{show = true}

	clock_cfg := ui.Clock_Config{minutes = 5, increment = 0}
	white_time: f32 = clock_initial(clock_cfg)
	black_time: f32 = clock_initial(clock_cfg)
	clock_started := false
	game_started := false // start menu/config visible first
	flagged: app.Color_Side = .None

	for !rl.WindowShouldClose() {
		mem.free_all(context.temp_allocator)
		dt := rl.GetFrameTime()
		layout := ui.calc_layout()

		if rl.IsKeyPressed(.F3) {
			dbg.show = !dbg.show
		}

		// start/config menu
		if !game_started {
			fx.update(&effects, dt)

			rl.BeginDrawing()
			rl.ClearBackground(ui.UI_BG)
			// draw board behind menu for vibe
			rl.BeginMode2D(rl.Camera2D{offset = fx.camera_offset(&effects), target = {0, 0}, rotation = 0, zoom = 1})
			board.draw(layout, &g, app.NO_SQ, state.targets, &board_cache)
			board.draw_coords(layout, &font)
			pieces.draw_board_pieces(g.board, tex, layout, app.NO_SQ)
			fx.draw(&effects)
			rl.EndMode2D()

			action := ui.draw_start_menu(layout, &font, &clock_cfg, white_mode, black_mode)
			rl.EndDrawing()

			if action.start {
				reset_clocks(&white_time, &black_time, clock_cfg)
				clock_started = false
				flagged = .None
				ai_timer = 0
				ai_delay = ai_random_delay()
				game_started = true
				audio.play(&snd, snd.tap)
				fx.burst_mate(&effects, ui.square_center(layout, app.Square{rank = 4, file = 4}))
			}
			if action.toggle_white {
				white_mode = ui.toggle_mode(white_mode)
				audio.play(&snd, snd.tap)
			}
			if action.toggle_black {
				black_mode = ui.toggle_mode(black_mode)
				audio.play(&snd, snd.tap)
			}
			if action.inc_min { clock_cfg.minutes = min(clock_cfg.minutes + 1, 60); audio.play(&snd, snd.tap) }
			if action.dec_min { clock_cfg.minutes = max(clock_cfg.minutes - 1, 1); audio.play(&snd, snd.tap) }
			if action.inc_inc { clock_cfg.increment = min(clock_cfg.increment + 1, 30); audio.play(&snd, snd.tap) }
			if action.dec_inc { clock_cfg.increment = max(clock_cfg.increment - 1, 0); audio.play(&snd, snd.tap) }
			if action.preset_1 { clock_cfg.minutes = 1; clock_cfg.increment = 0; audio.play(&snd, snd.tap) }
			if action.preset_3 { clock_cfg.minutes = 3; clock_cfg.increment = 2; audio.play(&snd, snd.tap) }
			if action.preset_5 { clock_cfg.minutes = 5; clock_cfg.increment = 0; audio.play(&snd, snd.tap) }
			if action.preset_10 { clock_cfg.minutes = 10; clock_cfg.increment = 0; audio.play(&snd, snd.tap) }
			continue
		}

		// running clock
		if clock_started && !app.game_over(&g) && flagged == .None {
			active := side_clock(g.side, &white_time, &black_time)
			active^ -= dt
			if active^ <= 0 {
				active^ = 0
				flagged = g.side
				audio.play(&snd, snd.wrong)
				fx.trigger_shake(&effects, 10, 0.25)
				fx.burst_check(&effects, ui.square_center(layout, app.find_king(g.board, g.side)))
			}
		}

		handle_input(&g, &state, layout, &snd, &white_mode, &black_mode, &ai_timer, &ai_delay, &effects, &clock_started, &clock_cfg, &white_time, &black_time, &flagged)

		// AI turn (random legal move, random delay for visibility)
		ai_pending := false
		if flagged == .None && !state.pending_promo && !state.dragging && !app.game_over(&g) {
			mode := ui.side_mode(g.side, white_mode, black_mode)
			if mode == .AI {
				ai_pending = true
				ai_timer += dt
				if ai_timer >= ai_delay {
					t0 := rl.GetTime()
					res := ai.pick_random(&g)
					t1 := rl.GetTime()
					dbg.last_ai_ms = (t1 - t0) * 1000.0
					dbg.last_ai_plies = res.plies
					if res.ok {
						mover := g.side
						app.apply_move(&g, res.move)
						apply_time_increment(clock_started, mover, clock_cfg, &white_time, &black_time)
						clock_started = true
						audio.play_move(&snd, &g, res.move)
						spawn_move_fx(&effects, layout, &g, res.move)
						clear_selection(&state)
						dbg.ai_moves_total += 1
					}
					ai_timer = 0
					ai_delay = ai_random_delay()
				}
			} else {
				ai_timer = 0
			}
		} else {
			ai_timer = 0
		}

		fx.update(&effects, dt)
		dbg.particles = fx.particle_count(&effects)
		dbg.shake = fx.shake_amount(&effects)

		// track board-cache rebuilds (cache rebuild happens in board.draw)
		if !board_cache.valid || board_cache.square != layout.square {
			dbg.cache_rebuilds += 1
		}

		cam_offset := fx.camera_offset(&effects)

		rl.BeginDrawing()
		rl.ClearBackground(ui.UI_BG)

		rl.BeginMode2D(rl.Camera2D{offset = cam_offset, target = {0, 0}, rotation = 0, zoom = 1})

		hide := state.dragging ? state.drag_from : app.NO_SQ
		board.draw(layout, &g, state.selected, state.targets, &board_cache)
		board.draw_coords(layout, &font)
		pieces.draw_board_pieces(g.board, tex, layout, hide)

		// dragged piece on top
		if state.dragging && state.drag_piece.kind != .None {
			pieces.draw_dragged(tex, state.drag_piece, layout, rl.GetMousePosition())
		}

		fx.draw(&effects)
		rl.EndMode2D()

				action := ui.draw_left_panel(&g, layout, &font, draw_piece_icon, &tex, white_mode, black_mode, ai_pending, white_time, black_time, flagged, clock_cfg.increment, ai_delay)
		if action.undo {
			if app.undo_move(&g) { audio.play(&snd, snd.tap) }
			clear_selection(&state)
			ai_timer = 0
		}
		if action.redo {
			if app.redo_move(&g) { audio.play(&snd, snd.tap) }
			clear_selection(&state)
			ai_timer = 0
		}
		if action.new_game {
			app.destroy_game(&g)
			g = app.new_game()
			clear_selection(&state)
			fx.reset(&effects)
			audio.play(&snd, snd.tap)
			reset_clocks(&white_time, &black_time, clock_cfg)
			clock_started = false
			flagged = .None
			ai_timer = 0
			ai_delay = ai_random_delay()
			game_started = false // back to config
		}
		if action.fullscreen {
			rl.ToggleBorderlessWindowed()
		}
		if action.toggle_white {
			white_mode = ui.toggle_mode(white_mode)
			audio.play(&snd, snd.tap)
			ai_timer = 0
		}
		if action.toggle_black {
			black_mode = ui.toggle_mode(black_mode)
			audio.play(&snd, snd.tap)
			ai_timer = 0
		}

		ui.draw_move_history(&g, layout, &font)
		ui.draw_debug_overlay(layout, &font, &dbg, white_mode, black_mode, ai_delay)

		// promotion picker overlay
		if state.pending_promo {
			draw_promotion_overlay(&g, &state, layout, tex, &font)
		}

		rl.EndDrawing()
	}
}
spawn_move_fx :: proc(effects: ^fx.FX, layout: ui.Layout, g: ^app.Game, m: app.Move) {
	from := ui.square_center(layout, m.from)
	to := ui.square_center(layout, m.to)

	fx.burst_move(effects, to)
	fx.burst_move(effects, from)

	if m.captured.kind != .None || m.was_en_passant {
		fx.burst_capture(effects, to)
		fx.trigger_shake(effects, 6, 0.14)
	} else {
		fx.trigger_shake(effects, 2, 0.06)
	}

	if m.was_castle {
		fx.burst_move(effects, from)
		fx.trigger_shake(effects, 4, 0.10)
	}

	if m.promotion != .None {
		fx.burst_capture(effects, to)
	}

	if app.in_check(g.board, g.side) {
		k := app.find_king(g.board, g.side)
		if app.sq_valid(k) {
			kpos := ui.square_center(layout, k)
			if !app.has_any_legal_move(g) {
				fx.burst_mate(effects, kpos)
				fx.burst_capture(effects, to)
				fx.trigger_shake(effects, 12, 0.30)
			} else {
				fx.burst_check(effects, kpos)
				fx.trigger_shake(effects, 7, 0.16)
			}
		}
	} else if app.game_over(g) {
		// stalemate
		fx.trigger_shake(effects, 4, 0.12)
		fx.burst_move(effects, to)
	}
}

handle_input :: proc(g: ^app.Game, state: ^UI_State, layout: ui.Layout, snd: ^audio.Audio, white_mode, black_mode: ^ui.Player_Mode, ai_timer, ai_delay: ^f32, effects: ^fx.FX, clock_started: ^bool, clock_cfg: ^ui.Clock_Config, white_time, black_time: ^f32, flagged: ^app.Color_Side) {
	// hotkeys
	ctrl := rl.IsKeyDown(.LEFT_CONTROL) || rl.IsKeyDown(.RIGHT_CONTROL)
	shift := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT)

	if rl.IsKeyPressed(.F11) {
		rl.ToggleBorderlessWindowed()
	}
	if rl.IsKeyPressed(.N) {
		app.destroy_game(g)
		g^ = app.new_game()
		clear_selection(state)
		fx.reset(effects)
		audio.play(snd, snd.tap)
		reset_clocks(white_time, black_time, clock_cfg^)
		clock_started^ = false
		flagged^ = .None
		ai_timer^ = 0
		ai_delay^ = ai_random_delay()
		return
	}
	if rl.IsKeyPressed(.W) && !ctrl {
		white_mode^ = ui.toggle_mode(white_mode^)
		audio.play(snd, snd.tap)
		ai_timer^ = 0
	}
	if rl.IsKeyPressed(.B) && !ctrl {
		black_mode^ = ui.toggle_mode(black_mode^)
		audio.play(snd, snd.tap)
		ai_timer^ = 0
	}
	if ctrl && rl.IsKeyPressed(.Z) && shift {
		if app.redo_move(g) { audio.play(snd, snd.tap) }
		clear_selection(state)
		ai_timer^ = 0
		return
	}
	if ctrl && rl.IsKeyPressed(.Z) {
		if app.undo_move(g) { audio.play(snd, snd.tap) }
		clear_selection(state)
		ai_timer^ = 0
		return
	}
	if ctrl && rl.IsKeyPressed(.Y) {
		if app.redo_move(g) { audio.play(snd, snd.tap) }
		clear_selection(state)
		ai_timer^ = 0
		return
	}
	if !ctrl && rl.IsKeyPressed(.Z) {
		if app.undo_move(g) { audio.play(snd, snd.tap) }
		clear_selection(state)
		ai_timer^ = 0
		return
	}
	if !ctrl && rl.IsKeyPressed(.Y) {
		if app.redo_move(g) { audio.play(snd, snd.tap) }
		clear_selection(state)
		ai_timer^ = 0
		return
	}

	if flagged^ != .None || app.game_over(g) {
		state.dragging = false
		return
	}

	if state.pending_promo {
		handle_promo_click(g, state, layout, snd, ai_timer, ai_delay, effects, clock_started, clock_cfg, white_time, black_time)
		return
	}

	// block human input when AI is to move
	if ui.side_mode(g.side, white_mode^, black_mode^) == .AI {
		// allow cancel drag state just in case
		state.dragging = false
		return
	}

	mouse := rl.GetMousePosition()

	// start drag / click
	if rl.IsMouseButtonPressed(.LEFT) {
		sq, ok := ui.screen_to_square(layout, mouse)
		if ok {
			// if clicking a target, move
			if app.sq_valid(state.selected) {
				m, found := find_target_move(state, sq)
				if found {
					if needs_promotion(m) {
						begin_promotion(state, m)
						audio.play(snd, snd.tap)
						return
					}
					mover := g.side
					app.apply_move(g, m)
					apply_time_increment(clock_started^, mover, clock_cfg^, white_time, black_time)
					clock_started^ = true
					audio.play_move(snd, g, m)
					spawn_move_fx(effects, layout, g, m)
					clear_selection(state)
					ai_timer^ = 0
					ai_delay^ = ai_random_delay()
					return
				}
			}

			// select piece of side to move
			p := app.piece_at(g.board, sq)
			if p.kind != .None && p.color == g.side {
				state.selected = sq
				state.drag_from = sq
				state.drag_piece = p
				state.dragging = true
				app.legal_moves_from(g, sq, &state.targets)
				audio.play(snd, snd.tap, 0.98, 1.04)
				return
			}

			// clicked empty/enemy not a target
			clear_selection(state)
		}
		// click outside board: ignore (buttons handled after)
	}

	// release drag -> attempt drop
	if rl.IsMouseButtonReleased(.LEFT) && state.dragging {
		state.dragging = false
		sq, ok := ui.screen_to_square(layout, mouse)
		if ok {
			if app.sq_eq(sq, state.drag_from) {
				// treat as click selection (already selected)
				state.drag_piece = app.Piece{}
				return
			}
			m, found := find_target_move(state, sq)
			if found {
				if needs_promotion(m) {
					state.drag_piece = app.Piece{}
					begin_promotion(state, m)
					audio.play(snd, snd.tap)
					return
				}
				mover := g.side
				app.apply_move(g, m)
				apply_time_increment(clock_started^, mover, clock_cfg^, white_time, black_time)
				clock_started^ = true
				audio.play_move(snd, g, m)
				spawn_move_fx(effects, layout, g, m)
				clear_selection(state)
				ai_timer^ = 0
				ai_delay^ = ai_random_delay()
				return
			}
			// dropped on friendly piece -> switch selection
			p := app.piece_at(g.board, sq)
			if p.kind != .None && p.color == g.side {
				state.selected = sq
				state.drag_from = sq
				state.drag_piece = app.Piece{}
				app.legal_moves_from(g, sq, &state.targets)
				return
			}
		}
		// invalid drop: keep selection for click-click
		state.drag_piece = app.Piece{}
	}
}

draw_promotion_overlay :: proc(g: ^app.Game, state: ^UI_State, layout: ui.Layout, tex: pieces.Textures, font: ^ui.Font) {
	// dim board
	board_rect := rl.Rectangle{layout.board_x, layout.board_y, layout.square * 8, layout.square * 8}
	rl.DrawRectangleRec(board_rect, rl.Color{0, 0, 0, 90})

	kinds := [4]app.Piece_Kind{.Queen, .Rook, .Bishop, .Knight}
	side := g.side
	// draw chooser near promotion file, oriented to side
	file := state.promo_to.file
	rank_anchor := side == .White ? 0 : 4
	x := layout.board_x + f32(file)*layout.square
	y := layout.board_y + f32(rank_anchor)*layout.square

	bg := rl.Rectangle{x - 6, y - 6, layout.square + 12, layout.square*4 + 12}
	rl.DrawRectangleRounded(bg, 0.08, 8, rl.Color{245, 245, 240, 250})
	rl.DrawRectangleRoundedLinesEx(bg, 0.08, 8, 2, ui.PANEL_BORDER)

	mouse := rl.GetMousePosition()
	for k, idx in kinds {
		r := rl.Rectangle{x, y + f32(idx)*layout.square, layout.square, layout.square}
		hover := rl.CheckCollisionPointRec(mouse, r)
		if hover {
			rl.DrawRectangleRounded(r, 0.15, 6, ui.ACCENT_SOFT)
		}
		ptex := pieces.texture_for(tex, k, side)
		pieces.draw_texture(ptex, r)
	}

	ui.draw_text(font, "Pick promotion", layout.left_x + 16, layout.left_y + layout.left_h - 34, 16, ui.TEXT_MUTED)
}

handle_promo_click :: proc(g: ^app.Game, state: ^UI_State, layout: ui.Layout, snd: ^audio.Audio, ai_timer, ai_delay: ^f32, effects: ^fx.FX, clock_started: ^bool, clock_cfg: ^ui.Clock_Config, white_time, black_time: ^f32) {
	if !rl.IsMouseButtonPressed(.LEFT) { return }
	mouse := rl.GetMousePosition()
	kinds := [4]app.Piece_Kind{.Queen, .Rook, .Bishop, .Knight}
	side := g.side
	file := state.promo_to.file
	rank_anchor := side == .White ? 0 : 4
	x := layout.board_x + f32(file)*layout.square
	y := layout.board_y + f32(rank_anchor)*layout.square

	for k, idx in kinds {
		r := rl.Rectangle{x, y + f32(idx)*layout.square, layout.square, layout.square}
		if rl.CheckCollisionPointRec(mouse, r) {
			// find matching move
			for m in state.promo_moves {
				if m.promotion == k {
					mover := g.side
					app.apply_move(g, m)
					apply_time_increment(clock_started^, mover, clock_cfg^, white_time, black_time)
					clock_started^ = true
					audio.play_move(snd, g, m)
					spawn_move_fx(effects, layout, g, m)
					clear_selection(state)
					ai_timer^ = 0
					ai_delay^ = ai_random_delay()
					return
				}
			}
		}
	}

	// click outside cancels promotion
	bg := rl.Rectangle{x - 6, y - 6, layout.square + 12, layout.square*4 + 12}
	if !rl.CheckCollisionPointRec(mouse, bg) {
		state.pending_promo = false
		clear(&state.promo_moves)
	}
}
draw_piece_icon :: proc(data: rawptr, dst: rl.Rectangle, kind: app.Piece_Kind, color: app.Color_Side, scale: f32) {
	texp := cast(^pieces.Textures)data
	t := pieces.texture_for(texp^, kind, color)
	pieces.draw_texture(t, dst, scale)
}
