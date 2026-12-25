package app

Color_Side :: enum {
	None,
	White,
	Black,
}

Piece_Kind :: enum {
	None,
	King,
	Queen,
	Rook,
	Bishop,
	Knight,
	Pawn,
}

Piece :: struct {
	kind:  Piece_Kind,
	color: Color_Side,
}

Board :: [8][8]Piece

Square :: struct {
	rank: int,
	file: int,
}

Move :: struct {
	from:            Square,
	to:              Square,
	moved:           Piece,
	captured:        Piece,
	promotion:       Piece_Kind, // .None if not promotion
	prev_castling:   [4]bool,    // WK, WQ, BK, BQ
	prev_en_passant: Square,     // NO_SQ if none
	prev_halfmove:   int,
	was_en_passant:  bool,
	was_castle:      bool,
}

NO_SQ :: Square{-1, -1}

sq_valid :: proc(s: Square) -> bool {
	return s.rank >= 0 && s.rank < 8 && s.file >= 0 && s.file < 8
}

sq_eq :: proc(a, b: Square) -> bool {
	return a.rank == b.rank && a.file == b.file
}

opposite :: proc(c: Color_Side) -> Color_Side {
	switch c {
	case .White: return .Black
	case .Black: return .White
	case .None:  return .None
	}
	return .None
}

side_name :: proc(side: Color_Side) -> string {
	return side == .White ? "White" : "Black"
}

piece_at :: proc(b: Board, s: Square) -> Piece {
	if !sq_valid(s) {
		return Piece{}
	}
	return b[s.rank][s.file]
}

set_piece :: proc(b: ^Board, s: Square, p: Piece) {
	if sq_valid(s) {
		b[s.rank][s.file] = p
	}
}

is_empty :: proc(b: Board, s: Square) -> bool {
	return sq_valid(s) && piece_at(b, s).kind == .None
}

is_enemy :: proc(b: Board, s: Square, side: Color_Side) -> bool {
	p := piece_at(b, s)
	return p.color != .None && p.color != side
}

is_friend :: proc(b: Board, s: Square, side: Color_Side) -> bool {
	p := piece_at(b, s)
	return p.color == side
}
