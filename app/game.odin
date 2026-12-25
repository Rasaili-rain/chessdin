package app

Game :: struct {
	board:      Board,
	side:       Color_Side,
	castling:   [4]bool, // WK, WQ, BK, BQ
	en_passant: Square,  // NO_SQ if none
	halfmove:   int,
	fullmove:   int,
	history:    [dynamic]Move,
	redo:       [dynamic]Move,
	last_move:  Maybe(Move),
}

new_game :: proc() -> Game {
	g: Game
	g.board = init_board()
	g.side = .White
	g.castling = {true, true, true, true}
	g.en_passant = NO_SQ
	g.halfmove = 0
	g.fullmove = 1
	g.history = make([dynamic]Move)
	g.redo = make([dynamic]Move)
	g.last_move = nil
	return g
}

destroy_game :: proc(g: ^Game) {
	delete(g.history)
	delete(g.redo)
}

init_board :: proc() -> Board {
	b: Board
	back := [8]Piece_Kind{.Rook, .Knight, .Bishop, .Queen, .King, .Bishop, .Knight, .Rook}
	for file in 0..<8 {
		b[0][file] = Piece{kind = back[file], color = .Black}
		b[1][file] = Piece{kind = .Pawn, color = .Black}
		b[6][file] = Piece{kind = .Pawn, color = .White}
		b[7][file] = Piece{kind = back[file], color = .White}
	}
	return b
}

find_king :: proc(b: Board, side: Color_Side) -> Square {
	for r in 0..<8 {
		for f in 0..<8 {
			p := b[r][f]
			if p.kind == .King && p.color == side {
				return Square{r, f}
			}
		}
	}
	return NO_SQ
}

square_attacked :: proc(b: Board, sq: Square, by: Color_Side) -> bool {
	// pawns
	if by == .White {
		pawn_df := [2]int{-1, 1}
		for df in pawn_df {
			r := sq.rank + 1
			f := sq.file + df
			if r >= 0 && r < 8 && f >= 0 && f < 8 {
				p := b[r][f]
				if p.color == .White && p.kind == .Pawn {
					return true
				}
			}
		}
	} else if by == .Black {
		pawn_df := [2]int{-1, 1}
		for df in pawn_df {
			r := sq.rank - 1
			f := sq.file + df
			if r >= 0 && r < 8 && f >= 0 && f < 8 {
				p := b[r][f]
				if p.color == .Black && p.kind == .Pawn {
					return true
				}
			}
		}
	}

	// knights
	knight_d := [8][2]int{{-2, -1}, {-2, 1}, {-1, -2}, {-1, 2}, {1, -2}, {1, 2}, {2, -1}, {2, 1}}
	for d in knight_d {
		r := sq.rank + d[0]
		f := sq.file + d[1]
		if r < 0 || r >= 8 || f < 0 || f >= 8 { continue }
		p := b[r][f]
		if p.color == by && p.kind == .Knight {
			return true
		}
	}

	// kings
	for dr in -1 ..= 1 {
		for df in -1 ..= 1 {
			if dr == 0 && df == 0 { continue }
			r := sq.rank + dr
			f := sq.file + df
			if r < 0 || r >= 8 || f < 0 || f >= 8 { continue }
			p := b[r][f]
			if p.color == by && p.kind == .King {
				return true
			}
		}
	}

	// sliders: rook/queen
	rook_dirs := [4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
	for d in rook_dirs {
		r := sq.rank + d[0]
		f := sq.file + d[1]
		for r >= 0 && r < 8 && f >= 0 && f < 8 {
			p := b[r][f]
			if p.kind != .None {
				if p.color == by && (p.kind == .Rook || p.kind == .Queen) {
					return true
				}
				break
			}
			r += d[0]
			f += d[1]
		}
	}

	// sliders: bishop/queen
	bishop_dirs := [4][2]int{{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
	for d in bishop_dirs {
		r := sq.rank + d[0]
		f := sq.file + d[1]
		for r >= 0 && r < 8 && f >= 0 && f < 8 {
			p := b[r][f]
			if p.kind != .None {
				if p.color == by && (p.kind == .Bishop || p.kind == .Queen) {
					return true
				}
				break
			}
			r += d[0]
			f += d[1]
		}
	}

	return false
}

in_check :: proc(b: Board, side: Color_Side) -> bool {
	k := find_king(b, side)
	if !sq_valid(k) {
		return false
	}
	return square_attacked(b, k, opposite(side))
}

append_move :: proc(moves: ^[dynamic]Move, m: Move) {
	append(moves, m)
}

gen_pseudo_moves :: proc(g: ^Game, from: Square, moves: ^[dynamic]Move) {
	p := piece_at(g.board, from)
	if p.kind == .None || p.color != g.side {
		return
	}

	side := p.color
	dir := side == .White ? -1 : 1
	start_rank := side == .White ? 6 : 1
	promo_rank := side == .White ? 0 : 7

	add_pawn_move :: proc(g: ^Game, moves: ^[dynamic]Move, from, to: Square, p: Piece, promo_rank: int) {
		captured := piece_at(g.board, to)
		if to.rank == promo_rank {
			promos := [4]Piece_Kind{.Queen, .Rook, .Bishop, .Knight}
			for pk in promos {
				append_move(moves, Move{
					from = from, to = to, moved = p, captured = captured,
					promotion = pk,
					prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove,
				})
			}
		} else {
			append_move(moves, Move{
				from = from, to = to, moved = p, captured = captured,
				promotion = .None,
				prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove,
			})
		}
	}

	switch p.kind {
	case .Pawn:
		one := Square{from.rank + dir, from.file}
		if sq_valid(one) && is_empty(g.board, one) {
			add_pawn_move(g, moves, from, one, p, promo_rank)
			two := Square{from.rank + 2 * dir, from.file}
			if from.rank == start_rank && is_empty(g.board, two) {
				append_move(moves, Move{
					from = from, to = two, moved = p, captured = Piece{},
					promotion = .None,
					prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove,
				})
			}
		}
		// captures
		cap_df := [2]int{-1, 1}
		for df in cap_df {
			to := Square{from.rank + dir, from.file + df}
			if !sq_valid(to) { continue }
			if is_enemy(g.board, to, side) {
				add_pawn_move(g, moves, from, to, p, promo_rank)
			}
			// en passant
			if sq_eq(to, g.en_passant) && is_empty(g.board, to) {
				cap_sq := Square{from.rank, to.file}
				cap := piece_at(g.board, cap_sq)
				if cap.kind == .Pawn && cap.color != side {
					append_move(moves, Move{
						from = from, to = to, moved = p, captured = cap,
						promotion = .None,
						prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove,
						was_en_passant = true,
					})
				}
			}
		}

	case .Knight:
		deltas := [8][2]int{{-2, -1}, {-2, 1}, {-1, -2}, {-1, 2}, {1, -2}, {1, 2}, {2, -1}, {2, 1}}
		for d in deltas {
			to := Square{from.rank + d[0], from.file + d[1]}
			if !sq_valid(to) || is_friend(g.board, to, side) { continue }
			append_move(moves, Move{from = from, to = to, moved = p, captured = piece_at(g.board, to), promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove})
		}

	case .Bishop:
		gen_slider(g, from, p, moves, [][2]int{{1, 1}, {1, -1}, {-1, 1}, {-1, -1}})

	case .Rook:
		gen_slider(g, from, p, moves, [][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}})

	case .Queen:
		gen_slider(g, from, p, moves, [][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}})

	case .King:
		for dr in -1 ..= 1 {
			for df in -1 ..= 1 {
				if dr == 0 && df == 0 { continue }
				to := Square{from.rank + dr, from.file + df}
				if !sq_valid(to) || is_friend(g.board, to, side) { continue }
				append_move(moves, Move{from = from, to = to, moved = p, captured = piece_at(g.board, to), promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove})
			}
		}
		gen_castling(g, from, p, moves)

	case .None:
	}
}

gen_slider :: proc(g: ^Game, from: Square, p: Piece, moves: ^[dynamic]Move, dirs: [][2]int) {
	for d in dirs {
		r := from.rank + d[0]
		f := from.file + d[1]
		for r >= 0 && r < 8 && f >= 0 && f < 8 {
			to := Square{r, f}
			if is_friend(g.board, to, p.color) {
				break
			}
			append_move(moves, Move{from = from, to = to, moved = p, captured = piece_at(g.board, to), promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove})
			if is_enemy(g.board, to, p.color) {
				break
			}
			r += d[0]
			f += d[1]
		}
	}
}

gen_castling :: proc(g: ^Game, from: Square, p: Piece, moves: ^[dynamic]Move) {
	if in_check(g.board, p.color) { return }
	// King must be on home square
	if p.color == .White {
		if from.rank != 7 || from.file != 4 { return }
		// king side
		if g.castling[0] && is_empty(g.board, Square{7, 5}) && is_empty(g.board, Square{7, 6}) {
			if !square_attacked(g.board, Square{7, 5}, .Black) && !square_attacked(g.board, Square{7, 6}, .Black) {
				if piece_at(g.board, Square{7, 7}).kind == .Rook && piece_at(g.board, Square{7, 7}).color == .White {
					append_move(moves, Move{from = from, to = Square{7, 6}, moved = p, captured = {}, promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove, was_castle = true})
				}
			}
		}
		// queen side
		if g.castling[1] && is_empty(g.board, Square{7, 1}) && is_empty(g.board, Square{7, 2}) && is_empty(g.board, Square{7, 3}) {
			if !square_attacked(g.board, Square{7, 3}, .Black) && !square_attacked(g.board, Square{7, 2}, .Black) {
				if piece_at(g.board, Square{7, 0}).kind == .Rook && piece_at(g.board, Square{7, 0}).color == .White {
					append_move(moves, Move{from = from, to = Square{7, 2}, moved = p, captured = {}, promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove, was_castle = true})
				}
			}
		}
	} else {
		if from.rank != 0 || from.file != 4 { return }
		if g.castling[2] && is_empty(g.board, Square{0, 5}) && is_empty(g.board, Square{0, 6}) {
			if !square_attacked(g.board, Square{0, 5}, .White) && !square_attacked(g.board, Square{0, 6}, .White) {
				if piece_at(g.board, Square{0, 7}).kind == .Rook && piece_at(g.board, Square{0, 7}).color == .Black {
					append_move(moves, Move{from = from, to = Square{0, 6}, moved = p, captured = {}, promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove, was_castle = true})
				}
			}
		}
		if g.castling[3] && is_empty(g.board, Square{0, 1}) && is_empty(g.board, Square{0, 2}) && is_empty(g.board, Square{0, 3}) {
			if !square_attacked(g.board, Square{0, 3}, .White) && !square_attacked(g.board, Square{0, 2}, .White) {
				if piece_at(g.board, Square{0, 0}).kind == .Rook && piece_at(g.board, Square{0, 0}).color == .Black {
					append_move(moves, Move{from = from, to = Square{0, 2}, moved = p, captured = {}, promotion = .None, prev_castling = g.castling, prev_en_passant = g.en_passant, prev_halfmove = g.halfmove, was_castle = true})
				}
			}
		}
	}
}

make_move_on_board :: proc(g: ^Game, m: Move) {
	// move piece
	set_piece(&g.board, m.from, Piece{})
	placed := m.moved
	if m.promotion != .None {
		placed.kind = m.promotion
	}

	// en passant capture
	if m.was_en_passant {
		cap_sq := Square{m.from.rank, m.to.file}
		set_piece(&g.board, cap_sq, Piece{})
	}

	set_piece(&g.board, m.to, placed)

	// castling rook move
	if m.was_castle {
		if m.moved.color == .White && m.to.file == 6 {
			rook := piece_at(g.board, Square{7, 7})
			set_piece(&g.board, Square{7, 7}, Piece{})
			set_piece(&g.board, Square{7, 5}, rook)
		} else if m.moved.color == .White && m.to.file == 2 {
			rook := piece_at(g.board, Square{7, 0})
			set_piece(&g.board, Square{7, 0}, Piece{})
			set_piece(&g.board, Square{7, 3}, rook)
		} else if m.moved.color == .Black && m.to.file == 6 {
			rook := piece_at(g.board, Square{0, 7})
			set_piece(&g.board, Square{0, 7}, Piece{})
			set_piece(&g.board, Square{0, 5}, rook)
		} else if m.moved.color == .Black && m.to.file == 2 {
			rook := piece_at(g.board, Square{0, 0})
			set_piece(&g.board, Square{0, 0}, Piece{})
			set_piece(&g.board, Square{0, 3}, rook)
		}
	}

	// update castling rights
	update_castling :: proc(c: ^[4]bool, from, to: Square) {
		// king moves
		if from.rank == 7 && from.file == 4 { c[0] = false; c[1] = false }
		if from.rank == 0 && from.file == 4 { c[2] = false; c[3] = false }
		// rook moves/captures
		if (from.rank == 7 && from.file == 7) || (to.rank == 7 && to.file == 7) { c[0] = false }
		if (from.rank == 7 && from.file == 0) || (to.rank == 7 && to.file == 0) { c[1] = false }
		if (from.rank == 0 && from.file == 7) || (to.rank == 0 && to.file == 7) { c[2] = false }
		if (from.rank == 0 && from.file == 0) || (to.rank == 0 && to.file == 0) { c[3] = false }
	}
	update_castling(&g.castling, m.from, m.to)

	// en passant target
	g.en_passant = NO_SQ
	if m.moved.kind == .Pawn {
		if m.moved.color == .White && m.from.rank == 6 && m.to.rank == 4 {
			g.en_passant = Square{5, m.from.file}
		} else if m.moved.color == .Black && m.from.rank == 1 && m.to.rank == 3 {
			g.en_passant = Square{2, m.from.file}
		}
	}

	// halfmove / fullmove
	if m.moved.kind == .Pawn || m.captured.kind != .None {
		g.halfmove = 0
	} else {
		g.halfmove += 1
	}
	if g.side == .Black {
		g.fullmove += 1
	}

	g.side = opposite(g.side)
}

is_legal_move :: proc(g: ^Game, m: Move) -> bool {
	// simulate
	saved := g^
	// shallow copy board/state is fine (fixed arrays + value types); history/redo slices share backing but we won't touch them
	make_move_on_board(g, m)
	legal := !in_check(g.board, m.moved.color)
	// restore
	g.board = saved.board
	g.side = saved.side
	g.castling = saved.castling
	g.en_passant = saved.en_passant
	g.halfmove = saved.halfmove
	g.fullmove = saved.fullmove
	// history/redo/last_move unchanged
	return legal
}

append_legal_moves_from :: proc(g: ^Game, from: Square, out: ^[dynamic]Move) {
	pseudo: [dynamic]Move
	defer delete(pseudo)
	gen_pseudo_moves(g, from, &pseudo)
	for m in pseudo {
		if is_legal_move(g, m) {
			append(out, m)
		}
	}
}

legal_moves_from :: proc(g: ^Game, from: Square, out: ^[dynamic]Move) {
	clear(out)
	append_legal_moves_from(g, from, out)
}

all_legal_moves :: proc(g: ^Game, out: ^[dynamic]Move) {
	clear(out)
	for r in 0 ..< 8 {
		for f in 0 ..< 8 {
			sq := Square{r, f}
			p := piece_at(g.board, sq)
			if p.color != g.side { continue }
			append_legal_moves_from(g, sq, out)
		}
	}
}

has_any_legal_move :: proc(g: ^Game) -> bool {
	for r in 0 ..< 8 {
		for f in 0 ..< 8 {
			sq := Square{r, f}
			p := piece_at(g.board, sq)
			if p.color != g.side { continue }
			pseudo: [dynamic]Move
			gen_pseudo_moves(g, sq, &pseudo)
			for m in pseudo {
				if is_legal_move(g, m) {
					delete(pseudo)
					return true
				}
			}
			delete(pseudo)
		}
	}
	return false
}

game_over :: proc(g: ^Game) -> bool {
	return !has_any_legal_move(g)
}

apply_move :: proc(g: ^Game, m: Move) {
	// clear redo on new move
	clear(&g.redo)

	rec := m
	rec.prev_castling = m.prev_castling
	rec.prev_en_passant = m.prev_en_passant
	rec.prev_halfmove = m.prev_halfmove

	make_move_on_board(g, rec)
	append(&g.history, rec)
	g.last_move = rec
}

undo_move :: proc(g: ^Game) -> bool {
	if len(g.history) == 0 { return false }
	m := pop(&g.history)
	append(&g.redo, m)

	// rebuild by reversing (simpler to restore from move record)
	// undo board
	// move piece back
	moved := m.moved
	set_piece(&g.board, m.from, moved)
	// restore captured
	if m.was_en_passant {
		// captured pawn was on from.rank, to.file
		cap_sq := Square{m.from.rank, m.to.file}
		set_piece(&g.board, cap_sq, m.captured)
		set_piece(&g.board, m.to, Piece{})
	} else {
		set_piece(&g.board, m.to, m.captured)
	}

	// undo castle rook
	if m.was_castle {
		if m.moved.color == .White && m.to.file == 6 {
			rook := piece_at(g.board, Square{7, 5})
			set_piece(&g.board, Square{7, 5}, Piece{})
			set_piece(&g.board, Square{7, 7}, rook)
		} else if m.moved.color == .White && m.to.file == 2 {
			rook := piece_at(g.board, Square{7, 3})
			set_piece(&g.board, Square{7, 3}, Piece{})
			set_piece(&g.board, Square{7, 0}, rook)
		} else if m.moved.color == .Black && m.to.file == 6 {
			rook := piece_at(g.board, Square{0, 5})
			set_piece(&g.board, Square{0, 5}, Piece{})
			set_piece(&g.board, Square{0, 7}, rook)
		} else if m.moved.color == .Black && m.to.file == 2 {
			rook := piece_at(g.board, Square{0, 3})
			set_piece(&g.board, Square{0, 3}, Piece{})
			set_piece(&g.board, Square{0, 0}, rook)
		}
	}

	g.castling = m.prev_castling
	g.en_passant = m.prev_en_passant
	g.halfmove = m.prev_halfmove
	if g.side == .White {
		g.fullmove -= 1
	}
	g.side = opposite(g.side)

	if len(g.history) > 0 {
		g.last_move = g.history[len(g.history) - 1]
	} else {
		g.last_move = nil
	}
	return true
}

redo_move :: proc(g: ^Game) -> bool {
	if len(g.redo) == 0 { return false }
	m := pop(&g.redo)
	// apply without clearing redo; so do manual
	make_move_on_board(g, m)
	append(&g.history, m)
	g.last_move = m
	return true
}
