package audio

import "core:math/rand"
import rl "vendor:raylib"

import "../app"

Audio :: struct {
	move:    rl.Sound,
	capture: rl.Sound,
	castle:  rl.Sound,
	check:   rl.Sound,
	tap:     rl.Sound,
	win:     rl.Sound,
	draw:    rl.Sound,
	wrong:   rl.Sound,
	enabled: bool,
}

load :: proc() -> Audio {
	a: Audio
	rl.InitAudioDevice()
	a.enabled = rl.IsAudioDeviceReady()
	if !a.enabled {
		return a
	}

	a.move = rl.LoadSound("assets/audio/move.wav")
	a.capture = rl.LoadSound("assets/audio/capture.wav")
	a.castle = rl.LoadSound("assets/audio/castle.wav")
	a.check = rl.LoadSound("assets/audio/check.wav")
	a.tap = rl.LoadSound("assets/audio/tap.wav")
	a.win = rl.LoadSound("assets/audio/win.wav")
	a.draw = rl.LoadSound("assets/audio/draw.wav")
	a.wrong = rl.LoadSound("assets/audio/wrong.wav")

	rl.SetSoundVolume(a.move, 0.8)
	rl.SetSoundVolume(a.capture, 0.9)
	rl.SetSoundVolume(a.castle, 0.8)
	rl.SetSoundVolume(a.check, 0.9)
	rl.SetSoundVolume(a.tap, 0.6)
	rl.SetSoundVolume(a.win, 0.9)
	rl.SetSoundVolume(a.draw, 0.9)
	rl.SetSoundVolume(a.wrong, 0.7)
	return a
}

unload :: proc(a: ^Audio) {
	if !a.enabled {
		return
	}
	rl.UnloadSound(a.move)
	rl.UnloadSound(a.capture)
	rl.UnloadSound(a.castle)
	rl.UnloadSound(a.check)
	rl.UnloadSound(a.tap)
	rl.UnloadSound(a.win)
	rl.UnloadSound(a.draw)
	rl.UnloadSound(a.wrong)
	rl.CloseAudioDevice()
	a.enabled = false
}

play :: proc(a: ^Audio, s: rl.Sound, pitch_min: f32 = 0.92, pitch_max: f32 = 1.08) {
	if a.enabled && s.frameCount > 0 {
		pitch := rand.float32_range(pitch_min, pitch_max)
		rl.SetSoundPitch(s, pitch)
		rl.PlaySound(s)
	}
}

play_move :: proc(a: ^Audio, g: ^app.Game, m: app.Move) {
	if !a.enabled { return }

	if m.was_castle {
		play(a, a.castle, 0.95, 1.05)
	} else if m.captured.kind != .None || m.was_en_passant {
		play(a, a.capture, 0.90, 1.10)
	} else {
		play(a, a.move, 0.94, 1.08)
	}

	// check / mate / draw cues
	if app.in_check(g.board, g.side) {
		if !app.has_any_legal_move(g) {
			play(a, a.win, 0.98, 1.02)
		} else {
			play(a, a.check, 0.96, 1.06)
		}
	} else if !app.has_any_legal_move(g) {
		play(a, a.draw, 0.98, 1.02)
	}
}
