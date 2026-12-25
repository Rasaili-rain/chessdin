package fx

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

Shake :: struct {
	time_left: f32,
	duration:  f32,
	strength:  f32,
}

Particle :: struct {
	pos:      rl.Vector2,
	vel:      rl.Vector2,
	life:     f32,
	max_life: f32,
	size:     f32,
	color:    rl.Color,
}

FX :: struct {
	shake:     Shake,
	particles: [dynamic]Particle,
}

init :: proc() -> FX {
	f: FX
	f.particles = make([dynamic]Particle, 0, 256)
	return f
}

destroy :: proc(f: ^FX) {
	delete(f.particles)
}

reset :: proc(f: ^FX) {
	f.shake = Shake{}
	clear(&f.particles)
}

trigger_shake :: proc(f: ^FX, strength, duration: f32) {
	// keep stronger shake
	if strength >= f.shake.strength || f.shake.time_left <= 0 {
		f.shake.strength = strength
		f.shake.duration = duration
		f.shake.time_left = duration
	}
}

spawn_particles :: proc(f: ^FX, origin: rl.Vector2, count: int, color: rl.Color, speed_min, speed_max, size_min, size_max, life_min, life_max: f32) {
	for _ in 0 ..< count {
		if len(f.particles) >= 512 { return }
		ang := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(speed_min, speed_max)
		life := rand.float32_range(life_min, life_max)
		p: Particle
		p.pos = origin
		p.vel = rl.Vector2{math.cos(ang) * speed, math.sin(ang) * speed}
		p.life = life
		p.max_life = life
		p.size = rand.float32_range(size_min, size_max)
		p.color = color
		append(&f.particles, p)
	}
}

burst_capture :: proc(f: ^FX, origin: rl.Vector2) {
	spawn_particles(f, origin, 18, rl.Color{240, 220, 170, 255}, 40, 220, 2, 5, 0.2, 0.55)
	spawn_particles(f, origin, 10, rl.Color{120, 120, 110, 255}, 20, 120, 2, 4, 0.15, 0.4)
}

burst_move :: proc(f: ^FX, origin: rl.Vector2) {
	spawn_particles(f, origin, 6, rl.Color{210, 210, 200, 180}, 15, 70, 1.5, 3, 0.12, 0.25)
}

burst_check :: proc(f: ^FX, origin: rl.Vector2) {
	spawn_particles(f, origin, 20, rl.Color{240, 100, 90, 220}, 30, 180, 2, 4.5, 0.2, 0.5)
}

burst_mate :: proc(f: ^FX, origin: rl.Vector2) {
	spawn_particles(f, origin, 36, rl.Color{255, 215, 120, 255}, 60, 320, 3, 6, 0.5, 1.2)
	spawn_particles(f, origin, 28, rl.Color{140, 220, 120, 255}, 50, 280, 2, 5, 0.4, 1.0)
}

update :: proc(f: ^FX, dt: f32) {
	if f.shake.time_left > 0 {
		f.shake.time_left -= dt
		if f.shake.time_left < 0 { f.shake.time_left = 0 }
	}

	i := 0
	for i < len(f.particles) {
		p := &f.particles[i]
		p.life -= dt
		if p.life <= 0 {
			unordered_remove(&f.particles, i)
			continue
		}
		// simple drag + gravity
		p.vel.x *= 0.96
		p.vel.y = p.vel.y*0.96 + 220*dt
		p.pos.x += p.vel.x * dt
		p.pos.y += p.vel.y * dt
		i += 1
	}
}

camera_offset :: proc(f: ^FX) -> rl.Vector2 {
	if f.shake.time_left <= 0 || f.shake.duration <= 0 {
		return rl.Vector2{0, 0}
	}
	t := f.shake.time_left / f.shake.duration
	mag := f.shake.strength * t
	return rl.Vector2{
		rand.float32_range(-mag, mag),
		rand.float32_range(-mag, mag),
	}
}

particle_count :: proc(f: ^FX) -> int {
	return len(f.particles)
}

shake_amount :: proc(f: ^FX) -> f32 {
	if f.shake.time_left <= 0 || f.shake.duration <= 0 { return 0 }
	return f.shake.strength * (f.shake.time_left / f.shake.duration)
}

draw :: proc(f: ^FX) {
	for p in f.particles {
		t := p.life / p.max_life
		alpha := u8(255 * t)
		c := p.color
		c.a = alpha
		rl.DrawCircleV(p.pos, p.size, c)
	}
}
