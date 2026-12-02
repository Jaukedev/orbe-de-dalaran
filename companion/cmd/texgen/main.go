// texgen draws the Orbe de Dalaran textures (scrying-orb buttons and the orb icon)
// as 32-bit TGA files, the format the WoW client loads from an addon folder.
//
//	go run ./cmd/texgen <addon Media folder>
package main

import (
	"fmt"
	"image"
	"image/png"
	"math"
	"os"
	"path/filepath"
)

type rgba struct{ r, g, b, a float64 } // 0..1

type img struct {
	w, h int
	px   []rgba
}

func newImg(w, h int) *img { return &img{w, h, make([]rgba, w*h)} }

func (m *img) set(x, y int, c rgba) { m.px[y*m.w+x] = c }

// writeTGA writes an uncompressed 32-bit TGA with a top-left origin.
func (m *img) writeTGA(path string) error {
	hdr := make([]byte, 18)
	hdr[2] = 2 // uncompressed true colour
	hdr[12], hdr[13] = byte(m.w), byte(m.w>>8)
	hdr[14], hdr[15] = byte(m.h), byte(m.h>>8)
	hdr[16] = 32
	hdr[17] = 8 | 0x20 // 8 alpha bits, top-left origin
	buf := make([]byte, 0, len(hdr)+m.w*m.h*4)
	buf = append(buf, hdr...)
	for _, c := range m.px {
		buf = append(buf, b8(c.b), b8(c.g), b8(c.r), b8(c.a))
	}
	return os.WriteFile(path, buf, 0o644)
}

func b8(v float64) byte { return byte(math.Round(clamp(v) * 255)) }

func clamp(v float64) float64 { return math.Max(0, math.Min(1, v)) }

func mix(a, b rgba, t float64) rgba {
	t = clamp(t)
	return rgba{a.r + (b.r-a.r)*t, a.g + (b.g-a.g)*t, a.b + (b.b-a.b)*t, a.a + (b.a-a.a)*t}
}

func smooth(e0, e1, x float64) float64 {
	t := clamp((x - e0) / (e1 - e0))
	return t * t * (3 - 2*t)
}

// mist is a cheap, deterministic swirl: layered sines bent around the centre.
func mist(x, y, cx, cy float64) float64 {
	dx, dy := x-cx, y-cy
	r := math.Hypot(dx, dy)
	a := math.Atan2(dy, dx) + r*0.09
	v := math.Sin(a*3+r*0.15)*0.5 + math.Sin(x*0.11+math.Cos(y*0.17)*2)*0.3 + math.Sin((x+y)*0.05+a*2)*0.2
	return 0.5 + 0.5*v
}

var (
	gold      = rgba{0.86, 0.68, 0.30, 1}
	goldDark  = rgba{0.38, 0.25, 0.08, 1}
	voidCol   = rgba{0.07, 0.03, 0.18, 1}
	arcane    = rgba{0.42, 0.22, 0.85, 1}
	arcaneHot = rgba{0.78, 0.62, 1.00, 1}
)

type state struct {
	name                 string
	glow, dark, grey     float64
	highlightOnly        bool
}

// button draws a 256x64 capsule: a gold rim around violet scrying glass.
// The Lua side slices it in three (32 | 192 | 32) so it stretches cleanly.
func button(s state) *img {
	const w, h = 256, 64
	m := newImg(w, h)
	cy := float64(h) / 2
	rad := 26.0 // capsule radius
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			fx, fy := float64(x)+0.5, float64(y)+0.5
			// distance to the capsule's spine, from x=rad+4 to x=w-rad-4
			sx := math.Max(rad+4, math.Min(float64(w)-rad-4, fx))
			d := math.Hypot(fx-sx, fy-cy) // 0 at spine
			edge := rad - d               // >0 inside
			if edge < -1.5 {
				m.set(x, y, rgba{})
				continue
			}
			alpha := smooth(-1.5, 0.5, edge)
			if s.highlightOnly {
				// additive glow: bright in the middle, fading to the rim
				g := smooth(0, rad, edge) * 0.55
				m.set(x, y, rgba{0.70, 0.50, 1.0, g * alpha})
				continue
			}
			var c rgba
			switch {
			case edge < 3.5: // gold rim with a bevel
				t := edge / 3.5
				bevel := 0.5 + 0.5*math.Sin(t*math.Pi)
				c = mix(goldDark, gold, bevel)
				if fy < cy {
					c = mix(c, rgba{1, 0.93, 0.70, 1}, 0.25*bevel)
				}
			case edge < 5: // dark inner groove
				c = mix(goldDark, voidCol, (edge-3.5)/1.5)
			default: // the orb glass
				depth := smooth(5, rad, edge) // 0 at groove, 1 at centre line
				mi := mist(fx, fy, float64(w)/2, cy)
				c = mix(voidCol, arcane, depth*0.85)
				c = mix(c, arcaneHot, math.Pow(mi, 3)*depth*(0.55+s.glow))
				// centre glow
				core := math.Exp(-math.Pow((fx-float64(w)/2)/(float64(w)*0.33), 2) - math.Pow((fy-cy)/14, 2))
				c = mix(c, arcaneHot, core*(0.35+s.glow*0.6))
				// glossy band near the top
				if fy < cy-4 {
					gloss := smooth(cy-4, cy-16, fy) * 0.28
					c = mix(c, rgba{1, 1, 1, 1}, gloss)
				}
				// sparkles
				hsh := math.Sin(fx*12.9898+fy*78.233) * 43758.5453
				if f := hsh - math.Floor(hsh); f > 0.995 {
					c = mix(c, rgba{1, 1, 1, 1}, 0.8*depth)
				}
			}
			if s.dark > 0 {
				c = mix(c, rgba{0, 0, 0, 1}, s.dark)
			}
			if s.grey > 0 {
				l := c.r*0.3 + c.g*0.59 + c.b*0.11
				c = mix(c, rgba{l, l, l, 1}, s.grey)
			}
			c.a = alpha
			m.set(x, y, c)
		}
	}
	return m
}

// orb draws the 64x64 scrying orb used for the minimap button and the window portrait.
func orb() *img {
	const n = 64
	m := newImg(n, n)
	c := float64(n) / 2
	r := 29.0
	for y := 0; y < n; y++ {
		for x := 0; x < n; x++ {
			fx, fy := float64(x)+0.5, float64(y)+0.5
			d := math.Hypot(fx-c, fy-c)
			edge := r - d
			if edge < -1.5 {
				m.set(x, y, rgba{})
				continue
			}
			alpha := smooth(-1.5, 0.5, edge)
			var col rgba
			if edge < 3 {
				col = mix(goldDark, gold, 0.5+0.5*math.Sin(edge/3*math.Pi))
			} else {
				depth := smooth(3, r, edge)
				mi := mist(fx*2.2, fy*2.2, c*2.2, c*2.2)
				col = mix(voidCol, arcane, depth)
				col = mix(col, arcaneHot, math.Pow(mi, 3)*depth*0.9)
				core := math.Exp(-(math.Pow(fx-c, 2) + math.Pow(fy-c, 2)) / 160)
				col = mix(col, arcaneHot, core*0.6)
				// specular highlight, upper left
				spec := math.Exp(-(math.Pow(fx-c+9, 2) + math.Pow(fy-c+10, 2)) / 30)
				col = mix(col, rgba{1, 1, 1, 1}, spec*0.85)
			}
			col.a = alpha
			m.set(x, y, col)
		}
	}
	return m
}

// badge: 32x32, el círculo del contador de respuestas sin leer: rubí con borde dorado.
func badge() *img {
	const n = 32
	m := newImg(n, n)
	c, r := float64(n)/2, 14.5
	ruby, rubyHot := rgba{0.55, 0.05, 0.10, 1}, rgba{0.95, 0.25, 0.25, 1}
	for y := 0; y < n; y++ {
		for x := 0; x < n; x++ {
			fx, fy := float64(x)+0.5, float64(y)+0.5
			edge := r - math.Hypot(fx-c, fy-c)
			if edge < -1.5 {
				continue
			}
			var col rgba
			if edge < 2.5 {
				col = mix(goldDark, gold, 0.5+0.5*math.Sin(edge/2.5*math.Pi))
			} else {
				col = mix(ruby, rubyHot, smooth(c+6, c-8, fy)) // más claro arriba
			}
			col.a = smooth(-1.5, 0.5, edge)
			m.set(x, y, col)
		}
	}
	return m
}

// tag: 128x32, la cinta de estado bajo el orbe flotante: oscura, translúcida, borde dorado fino.
func tag() *img {
	const w, h = 128, 32
	m := newImg(w, h)
	cy, rad := float64(h)/2, 13.0
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			fx, fy := float64(x)+0.5, float64(y)+0.5
			sx := math.Max(rad+2, math.Min(float64(w)-rad-2, fx))
			edge := rad - math.Hypot(fx-sx, fy-cy)
			if edge < -1.5 {
				continue
			}
			var col rgba
			if edge < 1.6 {
				col = mix(goldDark, gold, 0.6)
				col.a = smooth(-1.5, 0.5, edge)
			} else {
				col = mix(voidCol, rgba{0.02, 0.01, 0.05, 1}, smooth(cy-10, cy+10, fy))
				col.a = 0.82
			}
			m.set(x, y, col)
		}
	}
	return m
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: texgen <Media folder>")
		os.Exit(2)
	}
	dir := os.Args[1]
	if err := os.MkdirAll(dir, 0o755); err != nil {
		panic(err)
	}
	out := map[string]*img{
		"OrbButton-Up":        button(state{name: "up"}),
		"OrbButton-Down":      button(state{name: "down", dark: 0.35}),
		"OrbButton-Disabled":  button(state{name: "disabled", grey: 0.85, dark: 0.3}),
		"OrbButton-Highlight": button(state{name: "hl", highlightOnly: true}),
		"Orb":                 orb(),
		"Badge":               badge(),
		"Tag":                 tag(),
	}
	for name, m := range out {
		p := filepath.Join(dir, name+".tga")
		if err := m.writeTGA(p); err != nil {
			panic(err)
		}
		fmt.Println("wrote", p)
		if prev := os.Getenv("TEXGEN_PREVIEW"); prev != "" { // PNGs on a dark background, to look at
			if err := m.writePreview(filepath.Join(prev, name+".png")); err != nil {
				panic(err)
			}
		}
	}
}

func (m *img) writePreview(path string) error {
	out := image.NewNRGBA(image.Rect(0, 0, m.w, m.h))
	bg := rgba{0.12, 0.10, 0.09, 1}
	for i, c := range m.px {
		p := mix(bg, rgba{c.r, c.g, c.b, 1}, c.a)
		out.Pix[i*4], out.Pix[i*4+1], out.Pix[i*4+2], out.Pix[i*4+3] = b8(p.r), b8(p.g), b8(p.b), 255
	}
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	return png.Encode(f, out)
}
