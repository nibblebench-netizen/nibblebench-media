import SwiftUI

@main struct MoonWhaleApp: App {
    var body: some Scene { WindowGroup { GameView().statusBarHidden().persistentSystemOverlays(.hidden) } }
}

struct GameView: View {
    @StateObject private var g = Game()
    var body: some View {
        ZStack {
            TimelineView(.animation) { tl in
                Canvas { c, size in g.tick(tl.date); Scene_(g: g, c: c, s: size).draw() }
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !g.hold { g.press(true) } }.onEnded { _ in g.press(false) })
            VStack(spacing: 10) {
                if g.mode == .play { Text("\(g.score)").font(.system(size: 64, weight: .bold, design: .rounded)).padding(.top, 24) }
                if g.mode == .ready {
                    Text("Moon Whale").font(.system(size: 52, weight: .heavy, design: .rounded)).padding(.top, 120)
                    Text("Hold to dive. Let go to leap.\nEat the stars before sunrise.").font(.system(size: 20, weight: .medium, design: .rounded)).multilineTextAlignment(.center).opacity(0.85)
                }
                if g.mode == .over {
                    Text("Good morning").font(.system(size: 46, weight: .heavy, design: .rounded)).padding(.top, 120)
                    Text("\(g.score) stars eaten").font(.system(size: 28, weight: .bold, design: .rounded))
                    Text("Best \(g.best)   Tap to sleep again").font(.system(size: 18, weight: .medium, design: .rounded)).opacity(0.85)
                }
                Spacer()
            }
            .foregroundStyle(.white).shadow(color: .black.opacity(0.35), radius: 8, y: 2).allowsHitTesting(false)
        }
    }
}

struct Scene_ {
    let g: Game
    var c: GraphicsContext
    let s: CGSize

    func mix(_ a: [Double], _ b: [Double], _ f: Double) -> Color {
        Color(red: a[0] + (b[0] - a[0]) * f, green: a[1] + (b[1] - a[1]) * f, blue: a[2] + (b[2] - a[2]) * f)
    }
    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path { Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)) }

    func draw() {
        let W = s.width, H = s.height, k = min(1.5, max(1, W / 420))
        let sea = H * 0.62, wx = W * 0.3
        let day = g.mode == .ready ? 0 : pow(min(1, g.t / nightLength), 2.2)
        let sky = Gradient(colors: [mix([0.03, 0.04, 0.16], [0.30, 0.45, 0.80], day), mix([0.10, 0.10, 0.36], [0.98, 0.62, 0.50], day), mix([0.27, 0.20, 0.52], [1.0, 0.86, 0.62], day)])
        c.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: sea)))
        var r = Rand(s: 5)
        for _ in 0..<70 {
            let sx = r.next() * W, sy = r.next() * sea * 0.9, z = 1 + r.next() * 1.8
            c.fill(oval(sx, sy, z, z), with: .color(.white.opacity((0.35 + 0.35 * sin(g.clock * 2 + sx)) * (1 - day))))
        }
        // moon, sinking through the night
        let mx = W * 0.74, my = H * 0.17 + day * H * 0.42
        for i in 1...4 { c.fill(oval(mx, my, 92 * k + Double(i) * 34, 92 * k + Double(i) * 34), with: .color(Color(red: 1, green: 0.95, blue: 0.8).opacity(0.06))) }
        c.fill(oval(mx, my, 92 * k, 92 * k), with: .color(Color(red: 1, green: 0.96, blue: 0.84)))
        for (a, b, d) in [(-16.0, -10.0, 18.0), (14, 8, 24), (-6, 22, 11), (20, -20, 9)] { c.fill(oval(mx + a * k, my + b * k, d * k, d * k), with: .color(Color(red: 0.90, green: 0.84, blue: 0.70).opacity(0.7))) }
        // far islands with a lighthouse
        let far = mix([0.12, 0.11, 0.34], [0.72, 0.46, 0.55], day)
        for i in -1..<4 {
            let ix = Double(i) * 340 - (g.x * 0.12).truncatingRemainder(dividingBy: 340)
            var p = Path(); p.move(to: CGPoint(x: ix, y: sea)); p.addQuadCurve(to: CGPoint(x: ix + 250, y: sea), control: CGPoint(x: ix + 130, y: sea - 92)); p.closeSubpath()
            c.fill(p, with: .color(far))
            c.fill(Path(CGRect(x: ix + 120, y: sea - 82, width: 9, height: 42)), with: .color(far))
            c.fill(oval(ix + 124.5, sea - 84, 9, 9), with: .color(Color(red: 1, green: 0.85, blue: 0.4).opacity(0.5 + 0.5 * sin(g.clock * 1.6 + Double(i)))))
        }
        func wave(_ px: Double, _ n: Double) -> Double { sin((px + g.x * k) / 70 + n + g.clock) * 5 + sin((px + g.x * k) / 31 + n * 2) * 2 }
        func water(_ dy: Double, _ n: Double, _ col: Color) {
            var p = Path(); p.move(to: CGPoint(x: 0, y: H))
            for px in stride(from: 0.0, through: W + 12, by: 12) { p.addLine(to: CGPoint(x: px, y: sea + dy + wave(px, n))) }
            p.addLine(to: CGPoint(x: W + 12, y: H)); p.closeSubpath(); c.fill(p, with: .color(col))
        }
        water(-6, 1.3, mix([0.16, 0.20, 0.50], [0.86, 0.60, 0.62], day))
        for (i, q) in stride(from: 0.0, to: 7.0, by: 1).enumerated() { // moon path on the water
            let w = (70 - q * 6) * (0.8 + 0.2 * sin(g.clock * 3 + q))
            c.fill(oval(mx, sea + 6 + Double(i) * 13, w, 4), with: .color(Color(red: 1, green: 0.93, blue: 0.75).opacity(0.35 - q * 0.04)))
        }
        for b in g.boats { // sleeping fishing boats
            let bx = wx + (b.x - g.x) * k; if bx < -80 || bx > W + 80 { continue }
            let by = sea + wave(bx, 0) + (b.hit ? 6 : 0)
            var h = Path(); h.move(to: CGPoint(x: bx - 36 * k, y: by - 12)); h.addLine(to: CGPoint(x: bx + 38 * k, y: by - 12)); h.addLine(to: CGPoint(x: bx + 24 * k, y: by + 9)); h.addLine(to: CGPoint(x: bx - 26 * k, y: by + 9)); h.closeSubpath()
            c.fill(h, with: .color(Color(red: 0.80, green: 0.30, blue: 0.28)))
            c.fill(Path(CGRect(x: bx - 14 * k, y: by - 28, width: 24 * k, height: 17)), with: .color(Color(red: 0.95, green: 0.90, blue: 0.82)))
            c.fill(oval(bx, by - 20, 8, 8), with: .color(b.hit ? .yellow : Color(red: 0.25, green: 0.25, blue: 0.4)))
        }
        for q in g.stars where !q.eaten { // the food
            let sx = wx + (q.x - g.x) * k; if sx < -40 || sx > W + 40 { continue }
            let sy = sea - q.y * k, R = (q.big ? 20.0 : 12.0) * k * (1 + 0.08 * sin(g.clock * 5 + q.x))
            c.fill(oval(sx, sy, R * 3.4, R * 3.4), with: .color(Color(red: 1, green: 0.85, blue: 0.35).opacity(0.17)))
            var p = Path()
            for i in 0..<10 {
                let a = Double(i) * .pi / 5 - .pi / 2 + sin(g.clock + q.x) * 0.2, d = i % 2 == 0 ? R : R * 0.48
                let pt = CGPoint(x: sx + cos(a) * d, y: sy + sin(a) * d)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath(); c.fill(p, with: .color(q.big ? Color(red: 1, green: 0.65, blue: 0.35) : Color(red: 1, green: 0.87, blue: 0.40)))
        }
        whale(CGPoint(x: wx, y: sea - g.y * k), k)
        for d in g.drops { c.fill(oval(wx + (d.x - g.x) * k, sea - d.y * k, 7, 7), with: .color(.white.opacity(min(1, d.life)))) }
        water(10, 0, mix([0.07, 0.13, 0.40], [0.30, 0.50, 0.70], day).opacity(0.80))
        water(74, 2.1, mix([0.04, 0.08, 0.28], [0.20, 0.38, 0.60], day).opacity(0.75))
        for p in g.pops {
            c.draw(Text(p.text).font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundColor((p.text.hasPrefix("-") ? Color.red : .white).opacity(min(1, p.life * 2))), at: CGPoint(x: wx + (p.x - g.x) * k, y: sea - p.y * k - 24))
        }
        if g.mode == .play { // how much of the night is left
            c.fill(Path(roundedRect: CGRect(x: W * 0.2, y: H - 46, width: W * 0.6, height: 8), cornerRadius: 4), with: .color(.white.opacity(0.2)))
            c.fill(Path(roundedRect: CGRect(x: W * 0.2, y: H - 46, width: W * 0.6 * g.t / nightLength, height: 8), cornerRadius: 4), with: .color(Color(red: 1, green: 0.85, blue: 0.4)))
        }
    }

    func whale(_ at: CGPoint, _ k: Double) {
        var w = c
        w.translateBy(x: at.x, y: at.y); w.rotate(by: .radians(-g.tilt)); w.scaleBy(x: k, y: k)
        let body = Color(red: 0.36, green: 0.52, blue: 0.90), dark = Color(red: 0.25, green: 0.38, blue: 0.74), belly = Color(red: 0.90, green: 0.94, blue: 1)
        let flap = sin(g.clock * 7) * 7
        var tail = Path(); tail.move(to: CGPoint(x: -40, y: -2)); tail.addQuadCurve(to: CGPoint(x: -84, y: -22 + flap), control: CGPoint(x: -62, y: 0)); tail.addQuadCurve(to: CGPoint(x: -72, y: 2 + flap), control: CGPoint(x: -70, y: -8 + flap)); tail.addQuadCurve(to: CGPoint(x: -86, y: 18 + flap), control: CGPoint(x: -76, y: 10 + flap)); tail.addQuadCurve(to: CGPoint(x: -36, y: 12), control: CGPoint(x: -58, y: 16)); tail.closeSubpath()
        w.fill(tail, with: .color(dark))
        var b = Path(); b.move(to: CGPoint(x: 52, y: 2)); b.addCurve(to: CGPoint(x: -52, y: 2), control1: CGPoint(x: 50, y: -44), control2: CGPoint(x: -20, y: -42)); b.addCurve(to: CGPoint(x: 52, y: 2), control1: CGPoint(x: -20, y: 36), control2: CGPoint(x: 46, y: 38)); b.closeSubpath()
        w.fill(b, with: .color(body))
        var u = Path(); u.move(to: CGPoint(x: 51, y: 5)); u.addCurve(to: CGPoint(x: -34, y: 11), control1: CGPoint(x: 30, y: 13), control2: CGPoint(x: -4, y: 13)); u.addCurve(to: CGPoint(x: 51, y: 5), control1: CGPoint(x: -4, y: 33), control2: CGPoint(x: 44, y: 33)); u.closeSubpath()
        w.fill(u, with: .color(belly))
        var fin = Path(); fin.move(to: CGPoint(x: 8, y: 10)); fin.addQuadCurve(to: CGPoint(x: -16, y: 34 + flap * 0.6), control: CGPoint(x: 4, y: 30)); fin.addQuadCurve(to: CGPoint(x: -8, y: 10), control: CGPoint(x: -16, y: 18)); fin.closeSubpath()
        w.fill(fin, with: .color(dark))
        w.fill(oval(30, -7, 9, 10), with: .color(.white)); w.fill(oval(31.5, -6.5, 5.5, 6.5), with: .color(Color(red: 0.06, green: 0.06, blue: 0.2)))
        w.fill(oval(22, 4, 9, 5), with: .color(Color(red: 1, green: 0.6, blue: 0.7).opacity(0.6)))
    }
}
