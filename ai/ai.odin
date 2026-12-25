package ai

import "core:math/rand"

import "../app"

Pick_Result :: struct {
	move:       app.Move,
	ok:         bool,
	plies:      int,
}

pick_random :: proc(g: ^app.Game) -> Pick_Result {
	moves: [dynamic]app.Move
	defer delete(moves)
	app.all_legal_moves(g, &moves)

	res: Pick_Result
	res.plies = len(moves)
	if len(moves) == 0 {
		return res
	}

	idx := rand.int_max(len(moves))
	res.move = moves[idx]
	res.ok = true
	return res
}
