import SwiftUI

// Moon Whale: hold to dive, let go to leap, eat the stars before sunrise.
let nightLength = 60.0
let gulp = 46.0

struct Star { var x: Double; var y: Double; var eaten = false; var big = false }
struct Boat { var x: Double; var hit = false }
struct Drop { var x: Double; var y: Double; var vx: Double; var vy: Double; var life: Double }
struct Pop { var x: Double; var y: Double; var text: String; var life: Double }

struct Rand { // same numbers every time, so that every night is the same
    var s: UInt64
    mutating func next() -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double((s >> 33) & 0xFFFFFF) / Double(0x1000000)
    }
}

final class Game: ObservableObject {
    enum Mode { case ready, play, over }
    @Published var mode: Mode = .ready
    @Published var score = 0
    var best = UserDefaults.standard.integer(forKey: "best")
    var t = 0.0, clock = 0.0, x = 0.0, y = -60.0, vy = 0.0, tilt = 0.0
    var hold = false
    var stars: [Star] = [], boats: [Boat] = [], drops: [Drop] = [], pops: [Pop] = []
    var last: Date?
    let auto = ProcessInfo.processInfo.arguments.contains("-autopilot")
    var rnd = Rand(s: 7)

    func start() {
        t = 0; x = 0; y = -60; vy = 0; score = 0
        drops = []; pops = []; stars = []; boats = []
        var r = Rand(s: 21)
        var px = 420.0
        while px < 17000 {
            let top = 120 + r.next() * 190
            let n = 3 + Int(r.next() * 4)
            for i in 0..<n {
                let f = Double(i) / Double(max(1, n - 1)) * 2 - 1
                stars.append(Star(x: px + Double(i) * 52, y: top - f * f * 60))
            }
            if r.next() < 0.35 { stars.append(Star(x: px + Double(n) * 26, y: top + 85, big: true)) }
            if r.next() < 0.45 { boats.append(Boat(x: px + 430)) }
            px += 480 + r.next() * 260
        }
        mode = .play
    }

    func press(_ down: Bool) {
        if down && mode != .play { if mode == .ready || t > nightLength + 1.2 { start() } }
        hold = down
    }

    func tick(_ now: Date) {
        let dt = min(0.05, max(0, now.timeIntervalSince(last ?? now)))
        last = now
        clock += dt
        if auto { pilot() }
        if mode == .over { t += dt }
        guard mode == .play else { if mode == .ready { y = -34 + sin(clock * 1.7) * 9; tilt = cos(clock * 1.7) * 0.1 }; return }
        var left = dt
        while left > 0 { let h = min(left, 1.0 / 120); step(h); left -= h }
    }

    func pilot() {
        if mode == .ready { if clock > 2.5 { start() }; return }
        if mode == .over { return }
        // dive while the next stars are still ahead, let go in time to meet them
        let next = stars.first { !$0.eaten && $0.x > x + 40 }
        let gap = (next?.x ?? 9999) - x
        if y < 0 { hold = gap > 235 && y > -250 } else { hold = vy < 0 }
    }

    func step(_ h: Double) {
        t += h
        x += 262 * h
        let wasUnder = y < 0
        if y < 0 {
            vy += (hold ? -980 : 1500 + min(300, -y) * 3.2) * h
            vy *= 1 - 0.9 * h
            if y < -270 { y = -270; vy = max(vy, 0) }
        } else { vy -= (hold ? 1350 : 760) * h }
        vy = min(720, max(-760, vy))
        y += vy * h
        if wasUnder != (y < 0) { splash(abs(vy)) }
        let want = atan2(vy, 420)
        tilt += (want - tilt) * min(1, h * 9)
        for i in stars.indices where !stars[i].eaten {
            let dx = stars[i].x - x, dy = stars[i].y - y
            if dx * dx + dy * dy < gulp * gulp {
                stars[i].eaten = true
                let n = stars[i].big ? 5 : 1
                score += n
                pops.append(Pop(x: stars[i].x, y: stars[i].y, text: "+\(n)", life: 0.8))
            }
        }
        for i in boats.indices where !boats[i].hit && abs(boats[i].x - x) < 44 && y > -26 && y < 40 {
            boats[i].hit = true
            score = max(0, score - 3)
            pops.append(Pop(x: boats[i].x, y: 90, text: "-3", life: 1))
        }
        for i in drops.indices { drops[i].x += drops[i].vx * h; drops[i].y += drops[i].vy * h; drops[i].vy -= 700 * h; drops[i].life -= h }
        drops.removeAll { $0.life <= 0 || $0.y < -6 }
        for i in pops.indices { pops[i].life -= h; pops[i].y += 60 * h }
        pops.removeAll { $0.life <= 0 }
        if t >= nightLength {
            mode = .over; hold = false
            if score > best { best = score; UserDefaults.standard.set(best, forKey: "best") }
        }
    }

    func splash(_ v: Double) {
        for _ in 0..<Int(8 + v / 28) {
            let a = (rnd.next() - 0.5) * 2
            drops.append(Drop(x: x + a * 34, y: 2, vx: 130 + a * 190, vy: 90 + rnd.next() * v * 0.62, life: 1.3))
        }
    }
}
