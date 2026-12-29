class_name Alveoles
extends RefCounted
## Réseau presque hexagonal couvrant toute la sphère (points de Fibonacci). Lecture seule après _init.
## Recherche directe : Keinert et al., « Spherical Fibonacci Mapping », 2015.

const OR := 1.618033988749895

var n := 0
var rayon := 1.0
var points := PackedVector3Array()
var hasard := PackedFloat32Array()  # un tirage par alvéole
var _fib := PackedInt32Array()


## espace : distance moyenne entre deux centres (m).
func _init(r: float, espace: float, graine: int) -> void:
	rayon = r
	n = maxi(int(4.0 * PI * r * r / (0.866 * espace * espace)), 24)
	points.resize(n)
	hasard.resize(n)
	var h := RandomNumberGenerator.new()
	h.seed = graine
	for i in n:
		var z := 1.0 - (2.0 * i + 1.0) / n
		var a := TAU * fposmod(i * (OR - 1.0), 1.0)
		var s := sqrt(1.0 - z * z)
		points[i] = Vector3(cos(a) * s, z, sin(a) * s)
		hasard[i] = h.randf()
	var x := 1
	var y := 1
	while x < 2 * n:
		_fib.append(x)
		var w := x + y
		x = y
		y = w


## (rang, distance au centre, distance au bord), en mètres.
func proche(d: Vector3) -> Vector3:
	var phi := atan2(d.z, d.x)
	var k := maxi(2, int(floorf(log(n * PI * sqrt(5.0) * maxf(1.0 - d.y * d.y, 1.0e-9)) / log(OR + 1.0))))
	var fk := pow(OR, k) / sqrt(5.0)
	var f0 := roundf(fk)
	var f1 := roundf(fk * OR)
	var ax := -2.0 * f0 / n
	var ay := -2.0 * f1 / n
	var bx := TAU * (fposmod((f0 + 1.0) * OR, 1.0) - (OR - 1.0))
	var by := TAU * (fposmod((f1 + 1.0) * OR, 1.0) - (OR - 1.0))
	var det := ay * bx - ax * by
	var w := d.y - (1.0 - 1.0 / n)
	var cx := floorf((phi * ay - w * by) / det)
	var cy := floorf((w * bx - phi * ax) / det)
	var mieux := 0
	var m := 9.0
	for q in 4:
		var z := ax * (cx + (q & 1)) + ay * (cy + (q >> 1)) + 1.0 - 1.0 / n
		z = clampf(z, -1.0, 1.0) * 2.0 - z
		var i := clampi(int(floorf(n * 0.5 - z * n * 0.5)), 0, n - 1)
		var e := d.distance_squared_to(points[i])
		if e < m:
			m = e
			mieux = i
	# Les voisines d'une alvéole sont à des nombres de Fibonacci de son rang.
	# On descend jusqu'à la plus proche, puis on garde la deuxième.
	var bord := 9.0
	for essai in 3:
		var c := points[mieux]
		var change := false
		bord = 9.0
		for f in _fib:
			if f * 60 < f0 * 10 or f > f1 * 5:
				continue
			for s: int in [mieux - f, mieux + f]:
				if s < 0 or s >= n:
					continue
				var e := d.distance_squared_to(points[s])
				if e < m:
					m = e
					mieux = s
					change = true
				elif not change:
					bord = minf(bord, (e - m) / (2.0 * points[s].distance_to(c)))
		if not change:
			break
	return Vector3(mieux, sqrt(m) * rayon, bord * rayon)
