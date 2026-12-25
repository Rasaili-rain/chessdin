# Roadmap - Odin + Raylib Chess (Display-first)

## Goal
Chess board + pieces in Odin/Raylib using `assets/`. Later: full chess rules + engine (minimax, alpha-beta).

## Decisions
- Assets: PNGs in `assets/pieces/` (`wP.png`, `bK.png`, ...). Also available: `assets/pieces/flat/`, `assets/pieces/classic/`.
- Input (later): click-click + drag-drop.
- First scope: display only (board + pieces + start position). No move logic.
- Later must-haves: FEN, undo, move history, human-vs-human, human-vs-AI, AI-vs-AI.

## Phase 0 - Setup
- Confirm Odin + Raylib build/run.
- Layout (same `main` package): `main.odin`, `board.odin`, `pieces.odin` (later: `input.odin`, `rules.odin`, `engine.odin`, `game.odin`).
- Window + draw loop OK.

## Phase 1 - Board (now)
- Draw 8x8 board (light/dark squares).
- Config: square size, colors, board origin, window size.
- Optional: rank/file labels.

## Phase 2 - Pieces / Display (now)
- Load piece textures from `assets/pieces/`.
- Piece model: type (`K,Q,R,B,N,P`) + color (`W,B`).
- Board state as 8x8 data.
- Render standard start position.
- Scale/center pieces to squares.

## Phase 3 - Input (later)
- Mouse <-> square mapping.
- Select/move: click-click and drag-drop.
- Highlights: selected, legal targets, last move, check.
- Promotion picker UI.

## Phase 4 - Rules / Game State (later)
- Legal move generation + king-safety.
- Special moves: castling, en passant, promotion.
- End states: checkmate, stalemate, basic draws.
- FEN import/export.
- Move history + undo/redo.
- Modes: human-vs-human, human-vs-AI, AI-vs-AI.

## Phase 5 - Engine (in progress)
- [x] UI: per-side mode toggle (Human / AI).
- [x] AI v0: random legal move.
- [ ] Minimax search.
- [ ] Alpha-beta pruning.
- [ ] Basic evaluation (material + piece-square).
- [ ] Move ordering.
- [ ] Depth limit / difficulty setting.
- [ ] Engine turn + "thinking" UI state.

## Phase 6 - Polish / Tests
- Move-gen/perft tests.
- New game, side choice, flip board.
- Resize handling, animation, sound (optional).

## Milestones
- M1 (now): Board renders; start position pieces render from `assets/pieces/`.
- M2: Legal moves + all modes/input styles work.
- M3: Engine plays legal moves (minimax + alpha-beta).
