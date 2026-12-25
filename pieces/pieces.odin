package pieces

import rl "vendor:raylib"

import "../app"
import "../ui"

Textures :: struct {
	wK: rl.Texture2D,
	wQ: rl.Texture2D,
	wR: rl.Texture2D,
	wB: rl.Texture2D,
	wN: rl.Texture2D,
	wP: rl.Texture2D,
	bK: rl.Texture2D,
	bQ: rl.Texture2D,
	bR: rl.Texture2D,
	bB: rl.Texture2D,
	bN: rl.Texture2D,
	bP: rl.Texture2D,
}

set_filter :: proc(t: rl.Texture2D) {
	if t.id != 0 {
		rl.SetTextureFilter(t, .BILINEAR)
	}
}

load :: proc() -> Textures {
	t: Textures
	t.wK = rl.LoadTexture("assets/pieces/classic/wK.png")
	t.wQ = rl.LoadTexture("assets/pieces/classic/wQ.png")
	t.wR = rl.LoadTexture("assets/pieces/classic/wR.png")
	t.wB = rl.LoadTexture("assets/pieces/classic/wB.png")
	t.wN = rl.LoadTexture("assets/pieces/classic/wN.png")
	t.wP = rl.LoadTexture("assets/pieces/classic/wP.png")
	t.bK = rl.LoadTexture("assets/pieces/classic/bK.png")
	t.bQ = rl.LoadTexture("assets/pieces/classic/bQ.png")
	t.bR = rl.LoadTexture("assets/pieces/classic/bR.png")
	t.bB = rl.LoadTexture("assets/pieces/classic/bB.png")
	t.bN = rl.LoadTexture("assets/pieces/classic/bN.png")
	t.bP = rl.LoadTexture("assets/pieces/classic/bP.png")

	set_filter(t.wK)
	set_filter(t.wQ)
	set_filter(t.wR)
	set_filter(t.wB)
	set_filter(t.wN)
	set_filter(t.wP)
	set_filter(t.bK)
	set_filter(t.bQ)
	set_filter(t.bR)
	set_filter(t.bB)
	set_filter(t.bN)
	set_filter(t.bP)
	return t
}

unload :: proc(t: ^Textures) {
	rl.UnloadTexture(t.wK)
	rl.UnloadTexture(t.wQ)
	rl.UnloadTexture(t.wR)
	rl.UnloadTexture(t.wB)
	rl.UnloadTexture(t.wN)
	rl.UnloadTexture(t.wP)
	rl.UnloadTexture(t.bK)
	rl.UnloadTexture(t.bQ)
	rl.UnloadTexture(t.bR)
	rl.UnloadTexture(t.bB)
	rl.UnloadTexture(t.bN)
	rl.UnloadTexture(t.bP)
}

texture_for :: proc(t: Textures, kind: app.Piece_Kind, side: app.Color_Side) -> rl.Texture2D {
	if side == .White {
		switch kind {
		case .King:   return t.wK
		case .Queen:  return t.wQ
		case .Rook:   return t.wR
		case .Bishop: return t.wB
		case .Knight: return t.wN
		case .Pawn:   return t.wP
		case .None:
		}
	} else if side == .Black {
		switch kind {
		case .King:   return t.bK
		case .Queen:  return t.bQ
		case .Rook:   return t.bR
		case .Bishop: return t.bB
		case .Knight: return t.bN
		case .Pawn:   return t.bP
		case .None:
		}
	}
	return rl.Texture2D{}
}

texture_for_piece :: proc(t: Textures, p: app.Piece) -> rl.Texture2D {
	return texture_for(t, p.kind, p.color)
}

draw_texture :: proc(tex: rl.Texture2D, dst: rl.Rectangle, scale: f32 = 0.92) {
	if tex.id == 0 { return }
	src := rl.Rectangle{0, 0, f32(tex.width), f32(tex.height)}
	// scale + center in square (keeps piece proportions, gives breathing room)
	w := dst.width * scale
	h := dst.height * scale
	d := rl.Rectangle{
		dst.x + (dst.width - w) / 2,
		dst.y + (dst.height - h) / 2,
		w,
		h,
	}
	rl.DrawTexturePro(tex, src, d, rl.Vector2{0, 0}, 0, rl.WHITE)
}

draw_board_pieces :: proc(board: app.Board, t: Textures, l: ui.Layout, hide: app.Square) {
	for rank in 0 ..< 8 {
		for file in 0 ..< 8 {
			if rank == hide.rank && file == hide.file { continue }
			p := board[rank][file]
			if p.kind == .None || p.color == .None { continue }
			tex := texture_for_piece(t, p)
			draw_texture(tex, ui.square_to_rect(l, app.Square{rank = rank, file = file}))
		}
	}
}

draw_dragged :: proc(t: Textures, p: app.Piece, l: ui.Layout, mouse: rl.Vector2) {
	tex := texture_for_piece(t, p)
	if tex.id == 0 { return }
	size := l.square
	dst := rl.Rectangle{mouse.x - size/2, mouse.y - size/2, size, size}
	// soft shadow
	rl.DrawCircleV(rl.Vector2{mouse.x + 2, mouse.y + size*0.22}, size*0.28, rl.Color{0, 0, 0, 45})
	draw_texture(tex, dst, 0.96)
}
