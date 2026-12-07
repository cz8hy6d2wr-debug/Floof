import SwiftUI

/// Wildtiere auf der Wiese: nachts ein Igel, tagsüber Vögel im kurzen Gras – und nach Regen ein Regenbogen.
/// Sie gehören nicht zur Station, sie kommen und gehen, wie sie wollen.
struct Critter {
    enum Kind { case igel, amsel, spatz, rotkehlchen }
    enum State { case walk, sniff, curled, landing, peck, fly }
    var kind: Kind
    var x: Double
    var y: Double
    /// Höhe über dem Boden in Punkten (für fliegende Vögel)
    var z: CGFloat = 0
    var dir: Double
    var state: State
    var timer: Double
    var stay: Double
    var vz: CGFloat = 0
    var vx: Double = 0

    var isBird: Bool { kind != .igel }
}

struct Wildlife {
    var critters: [Critter] = []
    var nextHedgehog: Double = 20
    var nextBirds: Double = 12
    var wasRaining = false
    var rainbowStart: Double = -1000
    /// Nacht, in der der Igel schon etwas dagelassen hat (einmal pro Nacht)
    var giftNight = ""
    var feathersToday = 0
    var featherDay = ""
    var soundTimer: Double = 0
}

extension GardenGame {
    static let rainbowDuration: Double = 120

    /// 0…1 – wie deutlich der Regenbogen gerade steht
    var rainbowStrength: Double {
        let t = clock - wildlife.rainbowStart
        guard t >= 0, t < Self.rainbowDuration else { return 0 }
        return min(1, t / 8) * min(1, (Self.rainbowDuration - t) / 20) * (1 - rainAmount)
    }

    func updateWildlife(_ dt: Double) {
        // Klangkulisse mit Tageszeit und Regen versorgen
        wildlife.soundTimer -= dt
        if wildlife.soundTimer <= 0 {
            wildlife.soundTimer = 0.5
            SoundScape.shared.update(daylight: daylight, rain: rainAmount)
        }

        if isDemo && !demoWildlifeDone { setupDemoWildlife() }

        // Regenbogen: Regen hört tagsüber auf
        if wildlife.wasRaining && !raining && daylight > 0.6 { wildlife.rainbowStart = clock }
        wildlife.wasRaining = raining

        // Igel: nachts, nicht im Winter (da hält er Winterschlaf)
        if isNight, season != .winter, clock > wildlife.nextHedgehog,
           !wildlife.critters.contains(where: { $0.kind == .igel }) {
            wildlife.nextHedgehog = clock + .random(in: 90...240)
            let fromLeft = Bool.random()
            wildlife.critters.append(Critter(kind: .igel, x: fromLeft ? -0.06 : 1.06, y: .random(in: 0.3...max(0.35, maxY * 0.92)),
                                             dir: fromLeft ? 1 : -1, state: .walk, timer: 0, stay: .random(in: 2...5)))
        }
        // Vögel: am Tag, ohne Regen
        let birdWeather = daylight > 0.6 && rainAmount < 0.2 && !raining
        if birdWeather, clock > wildlife.nextBirds, wildlife.critters.filter(\.isBird).count < 2 {
            wildlife.nextBirds = clock + .random(in: 35...90)
            spawnBirds()
        }

        let rabbitsOut = save.rabbits.filter { !$0.isAway && !$0.isIndoors && !$0.isInConservatory }
        for i in wildlife.critters.indices.reversed() {
            var c = wildlife.critters[i]
            c.timer += dt
            switch c.state {
            case .walk:
                c.x += c.dir * 0.022 * dt
                if c.timer > c.stay { c.state = .sniff; c.timer = 0; c.stay = .random(in: 1.5...3.5) }
                if !isNight && c.x > 0 && c.x < 1 { c.dir = c.x < 0.5 ? -1 : 1 } // es wird hell: schnell weg
            case .sniff:
                if c.timer > c.stay { c.state = .walk; c.timer = 0; c.stay = .random(in: 2.5...6) }
            case .curled:
                if c.timer > c.stay { c.state = .walk; c.timer = 0; c.stay = .random(in: 3...6) }
            case .landing:
                c.z = max(0, c.z - CGFloat(dt) * 140)
                c.x += c.vx * dt
                if c.z <= 0 { c.state = .peck; c.timer = 0; c.vx = 0 }
            case .peck:
                // kleine Hüpfer, picken, umschauen
                if Double.random(in: 0...1) < dt * 0.9 {
                    c.dir = Bool.random() ? 1 : -1
                    c.x = min(0.97, max(0.03, c.x + c.dir * .random(in: 0.006...0.015)))
                    c.y = min(maxY, max(0.12, c.y + .random(in: -0.008...0.008)))
                }
                let tooClose = !isDemo && rabbitsOut.contains { abs($0.x - c.x) < 0.07 && abs($0.y - c.y) < 0.05 }
                if c.timer > c.stay || !birdWeather || tooClose { takeOff(&c) }
            case .fly:
                c.z += c.vz * CGFloat(dt)
                c.vz += CGFloat(dt) * 60
                c.x += c.vx * dt
            }
            let gone = (c.kind == .igel && (c.x < -0.1 || c.x > 1.1)) || (c.state == .fly && c.z > 700)
            if gone { wildlife.critters.remove(at: i) } else { wildlife.critters[i] = c }
        }
    }

    private var demoWildlifeDone: Bool { wildlife.nextHedgehog < 0 }

    /// Für Bildschirmfotos: Tiere stehen schon da.
    private func setupDemoWildlife() {
        wildlife.nextHedgehog = -1
        wildlife.nextBirds = .infinity
        if isNight, season != .winter {
            wildlife.critters.append(Critter(kind: .igel, x: 0.56, y: 0.62, dir: -1, state: .sniff, timer: 0, stay: 1e9))
        } else if daylight > 0.6 {
            wildlife.critters.append(Critter(kind: .amsel, x: 0.42, y: 0.5, dir: 1, state: .peck, timer: 0, stay: 1e9))
            wildlife.critters.append(Critter(kind: .spatz, x: 0.6, y: 0.44, dir: -1, state: .peck, timer: 0, stay: 1e9))
            if GardenDemo.screen == "day" { wildlife.rainbowStart = clock - 30 }
        }
    }

    private func spawnBirds() {
        // kurz gemähtes Gras ist am liebsten – da finden sie Würmer und Krabbeltiere
        var spots: [Int] = []
        for k in save.grass.indices where save.grass[k] < 0.45 {
            let c = cellCenter(k)
            if c.y > 0.15 && c.y < maxY && c.x > 0.05 && c.x < 0.95 { spots.append(k) }
        }
        let center = spots.randomElement().map(cellCenter) ?? CGPoint(x: .random(in: 0.2...0.8), y: .random(in: 0.3...0.6))
        let kinds: [Critter.Kind] = season == .winter ? [.rotkehlchen, .amsel, .spatz] : [.spatz, .spatz, .amsel, .rotkehlchen]
        let kind = kinds.randomElement()!
        let n = kind == .spatz ? Int.random(in: 1...3) : 1
        for k in 0..<n {
            let dir: Double = Bool.random() ? 1 : -1
            wildlife.critters.append(Critter(kind: kind,
                                             x: center.x + Double(k) * 0.03 - dir * 0.12, y: center.y + .random(in: -0.02...0.02),
                                             z: 260, dir: dir, state: .landing, timer: 0, stay: .random(in: 18...45),
                                             vx: dir * 0.12 * 140 / 260))
        }
    }

    private func takeOff(_ c: inout Critter) {
        c.state = .fly
        c.timer = 0
        c.vz = .random(in: 120...170)
        c.dir = Bool.random() ? 1 : -1
        c.vx = c.dir * .random(in: 0.25...0.4)
    }

    /// Tippen auf ein Wildtier. Gibt true zurück, wenn eins getroffen wurde.
    func tapWildlife(_ p: CGPoint) -> Bool {
        let hit = wildlife.critters.indices.first { i in
            let c = wildlife.critters[i]
            guard c.state != .fly else { return false }
            let s = screen(c.x, c.y)
            let r = (c.isBird ? 26 : 32) * scale(atY: c.y)
            return hypot(p.x - s.x, p.y - (s.y - c.z - 8 * scale(atY: c.y))) < r
        }
        guard let i = hit else { return false }
        var c = wildlife.critters[i]
        let sp = screen(c.x, c.y)
        if c.isBird {
            // alle Vögel in der Nähe fliegen mit auf
            for k in wildlife.critters.indices where wildlife.critters[k].isBird && wildlife.critters[k].state != .fly {
                takeOff(&wildlife.critters[k])
            }
            light.impactOccurred()
            let today = Date.now.formatted(.iso8601.year().month().day())
            if wildlife.featherDay != today { wildlife.featherDay = today; wildlife.feathersToday = 0 }
            if wildlife.feathersToday < 8, Double.random(in: 0...1) < 0.35 {
                wildlife.feathersToday += 1
                inventory.sterne += 1
                floatLabel("Feder +1 ★", at: CGPoint(x: sp.x, y: sp.y - 20))
                hudTick &+= 1
            }
            return true
        }
        // Igel rollt sich ein
        c.state = .curled
        c.timer = 0
        c.stay = .random(in: 3.5...6)
        wildlife.critters[i] = c
        light.impactOccurred()
        let night = Date.now.addingTimeInterval(-12 * 3600).formatted(.iso8601.year().month().day())
        if wildlife.giftNight != night, Double.random(in: 0...1) < 0.5 {
            wildlife.giftNight = night
            inventory.loewenzahn += 1
            floatLabel("Der Igel hat Löwenzahn dagelassen +1", at: CGPoint(x: sp.x, y: sp.y - 30))
            hudTick &+= 1
        } else {
            floatLabel("Pssst – nur gucken", at: CGPoint(x: sp.x, y: sp.y - 30))
        }
        return true
    }
}

// MARK: - Zeichnen

extension GardenRenderer {
    @MainActor
    static func drawWildlife(_ game: GardenGame, _ ctx: inout GraphicsContext, time: Double) {
        for (n, c) in game.wildlife.critters.enumerated() {
            let base = game.screen(c.x, c.y)
            let s = game.scale(atY: c.y) * 0.9
            let p = CGPoint(x: base.x, y: base.y - c.z)
            if c.z < 40 {
                // Schatten am Boden
                let a = 0.22 * (1 - c.z / 40)
                ctx.fill(Path(ellipseIn: CGRect(x: base.x - 9 * s, y: base.y - 2 * s, width: 18 * s, height: 4.5 * s)), with: .color(.black.opacity(a)))
            }
            if c.isBird { drawBird(c, at: p, s: s, &ctx, time: time + Double(n)) } else { drawHedgehog(c, at: p, s: s, &ctx, time: time) }
        }
    }

    private static func drawBird(_ c: Critter, at p: CGPoint, s: CGFloat, _ ctx: inout GraphicsContext, time: Double) {
        let (body, belly, beak): (Color, Color, Color) = switch c.kind {
        case .amsel: (Color(hex: 0x1F1B19), Color(hex: 0x2C2622), Color(hex: 0xE8A322))
        case .rotkehlchen: (Color(hex: 0x7A6A52), Color(hex: 0xD9662B), Color(hex: 0x2B2420))
        default: (Color(hex: 0x8A6A48), Color(hex: 0xD8C8AE), Color(hex: 0x3A3028))
        }
        let size: CGFloat = c.kind == .amsel ? 1.25 : 1
        let k = s * size
        var ctx2 = ctx
        ctx2.translateBy(x: p.x, y: p.y)
        ctx2.scaleBy(x: CGFloat(c.dir), y: 1)
        let flying = c.state == .fly || c.state == .landing
        // Picken: Kopf geht nach unten
        let peck = c.state == .peck ? max(0, sin(time * 7 + c.x * 40)) : 0
        let dip = peck > 0.6 ? 3 * k : 0
        // Schwanz
        var tail = Path()
        tail.move(to: CGPoint(x: -5 * k, y: -6 * k))
        tail.addLine(to: CGPoint(x: -12 * k, y: -9 * k + (flying ? 2 * k : 0)))
        tail.addLine(to: CGPoint(x: -11 * k, y: -5 * k))
        tail.closeSubpath()
        ctx2.fill(tail, with: .color(body))
        // Körper
        ctx2.fill(Path(ellipseIn: CGRect(x: -7 * k, y: -11 * k, width: 13 * k, height: 9 * k)), with: .color(body))
        ctx2.fill(Path(ellipseIn: CGRect(x: -2 * k, y: -8.5 * k, width: 8 * k, height: 6 * k)), with: .color(belly))
        // Kopf
        let head = CGPoint(x: 5 * k, y: -12 * k + dip)
        ctx2.fill(Path(ellipseIn: CGRect(x: head.x - 3.6 * k, y: head.y - 3.6 * k, width: 7.2 * k, height: 7.2 * k)),
                  with: .color(c.kind == .rotkehlchen ? belly : body))
        if c.kind == .rotkehlchen {
            ctx2.fill(Path(ellipseIn: CGRect(x: head.x - 3.6 * k, y: head.y - 3.8 * k, width: 6 * k, height: 3.4 * k)), with: .color(body))
        }
        var bk = Path()
        bk.move(to: CGPoint(x: head.x + 3 * k, y: head.y - 0.8 * k))
        bk.addLine(to: CGPoint(x: head.x + 6.2 * k, y: head.y + 0.4 * k + dip * 0.2))
        bk.addLine(to: CGPoint(x: head.x + 3 * k, y: head.y + 0.9 * k))
        bk.closeSubpath()
        ctx2.fill(bk, with: .color(beak))
        ctx2.fill(Path(ellipseIn: CGRect(x: head.x + 0.6 * k, y: head.y - 1.6 * k, width: 1.6 * k, height: 1.6 * k)), with: .color(.black))
        if c.kind == .amsel {
            ctx2.stroke(Path(ellipseIn: CGRect(x: head.x + 0.3 * k, y: head.y - 1.9 * k, width: 2.2 * k, height: 2.2 * k)), with: .color(beak), lineWidth: 0.6 * k)
        }
        // Flügel: im Flug schlagen, am Boden angelegt
        var wing = Path()
        if flying {
            let flap = sin(time * 26) * 9 * k
            wing.move(to: CGPoint(x: -3 * k, y: -9 * k))
            wing.addQuadCurve(to: CGPoint(x: -1 * k, y: -9 * k - 10 * k - flap), control: CGPoint(x: -6 * k, y: -15 * k - flap * 0.5))
            wing.addQuadCurve(to: CGPoint(x: 3 * k, y: -9 * k), control: CGPoint(x: 3 * k, y: -14 * k - flap * 0.5))
        } else {
            wing.addEllipse(in: CGRect(x: -6 * k, y: -10.5 * k, width: 9 * k, height: 5 * k))
        }
        ctx2.fill(wing, with: .color(mix(body, .black, 0.25)))
        if !flying {
            // Beinchen
            var legs = Path()
            legs.move(to: CGPoint(x: -0.5 * k, y: -2.5 * k)); legs.addLine(to: CGPoint(x: -1 * k, y: 0))
            legs.move(to: CGPoint(x: 1.8 * k, y: -2.5 * k)); legs.addLine(to: CGPoint(x: 2.2 * k, y: 0))
            ctx2.stroke(legs, with: .color(Color(hex: 0x6B5040)), lineWidth: 0.8 * k)
        }
    }

    private static func drawHedgehog(_ c: Critter, at p: CGPoint, s: CGFloat, _ ctx: inout GraphicsContext, time: Double) {
        let k = s * 1.15
        var g = ctx
        g.translateBy(x: p.x, y: p.y)
        g.scaleBy(x: CGFloat(c.dir), y: 1)
        let spineDark = Color(hex: 0x4A3A2C), spineLight = Color(hex: 0xC8B396), face = Color(hex: 0xB99A78)
        if c.state == .curled {
            // eingerollte Stachelkugel, die leicht atmet
            let breathe = 1 + 0.03 * sin(time * 3)
            let r = 11 * k * breathe
            g.fill(Path(ellipseIn: CGRect(x: -r, y: -2 * r + 1 * k, width: 2 * r, height: 1.85 * r)), with: .color(spineDark))
            var spines = Path()
            for i in 0..<28 {
                let a = Double(i) / 28 * .pi * 2
                let cx = cos(a) * Double(r) * 0.85, cy = -Double(r) + sin(a) * Double(r) * 0.8
                spines.move(to: CGPoint(x: cx * 0.7, y: cy))
                spines.addLine(to: CGPoint(x: cx * 1.12, y: cy + sin(a) * 2))
            }
            g.stroke(spines, with: .color(spineLight.opacity(0.85)), lineWidth: 0.9 * k)
            return
        }
        let walking = c.state == .walk
        let bob = walking ? sin(time * 12) * 0.6 * k : 0
        let sniff = c.state == .sniff ? sin(time * 18) * 0.8 * k : 0
        // Beinchen
        var legs = Path()
        for (i, lx) in [-7.0, -3.0, 4.0, 8.0].enumerated() {
            let step = walking ? sin(time * 12 + Double(i) * 1.6) * 1.6 : 0
            legs.addEllipse(in: CGRect(x: (lx + step) * k - 1.4 * k, y: -2.6 * k, width: 2.8 * k, height: 2.8 * k))
        }
        g.fill(legs, with: .color(Color(hex: 0x5A4030)))
        // Gesicht (spitze Schnauze) unter dem Stachelkleid
        var head = Path()
        head.move(to: CGPoint(x: 5 * k, y: -11 * k + bob))
        head.addQuadCurve(to: CGPoint(x: 17 * k + sniff, y: -4.5 * k + bob), control: CGPoint(x: 13 * k, y: -10 * k + bob))
        head.addQuadCurve(to: CGPoint(x: 6 * k, y: -2.5 * k), control: CGPoint(x: 12 * k, y: -1.5 * k))
        head.closeSubpath()
        g.fill(head, with: .color(face))
        g.fill(Path(ellipseIn: CGRect(x: 15.8 * k + sniff, y: -5.8 * k + bob, width: 2.6 * k, height: 2.4 * k)), with: .color(Color(hex: 0x1C1612)))
        g.fill(Path(ellipseIn: CGRect(x: 10.5 * k, y: -8.6 * k + bob, width: 1.8 * k, height: 1.8 * k)), with: .color(Color(hex: 0x14100C)))
        g.fill(Path(ellipseIn: CGRect(x: 7.5 * k, y: -11.5 * k + bob, width: 2.6 * k, height: 2.2 * k)), with: .color(Color(hex: 0x8A6E54)))
        // Stachelkleid
        let back = CGRect(x: -13 * k, y: -15 * k + bob, width: 22 * k, height: 14 * k)
        g.fill(Path(ellipseIn: back), with: .linearGradient(Gradient(colors: [spineDark, Color(hex: 0x6A5440)]),
                                                             startPoint: CGPoint(x: 0, y: back.minY), endPoint: CGPoint(x: 0, y: back.maxY)))
        var spines = Path(), tips = Path()
        for i in 0..<34 {
            let u = Double(hash(i, 3)), v = Double(hash(i, 5))
            let a = Double.pi * (0.95 + u * 1.05)
            let cx = Double(back.midX) + cos(a) * Double(back.width) * 0.42 * (0.5 + v * 0.5)
            let cy = Double(back.midY) + sin(a) * Double(back.height) * 0.45 * (0.5 + v * 0.5)
            let dx = -0.9 - v * 0.3, dy = sin(a) * 0.9
            let len = 4.5 * Double(k)
            spines.move(to: CGPoint(x: cx, y: cy))
            spines.addLine(to: CGPoint(x: cx + dx * len, y: cy + dy * len * 0.7))
            tips.move(to: CGPoint(x: cx + dx * len * 0.65, y: cy + dy * len * 0.45))
            tips.addLine(to: CGPoint(x: cx + dx * len, y: cy + dy * len * 0.7))
        }
        g.stroke(spines, with: .color(Color(hex: 0x2E241C)), lineWidth: 0.9 * k)
        g.stroke(tips, with: .color(spineLight), lineWidth: 0.8 * k)
    }

    /// Regenbogen nach dem Regen – leicht durchscheinend über dem Horizont.
    @MainActor
    static func drawRainbow(_ game: GardenGame, _ ctx: inout GraphicsContext, size: CGSize, top: CGFloat) {
        let strength = game.rainbowStrength
        guard strength > 0.01 else { return }
        var g = ctx
        g.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: top)))
        let center = CGPoint(x: size.width * 0.66, y: top + size.width * 0.12)
        let radius = size.width * 0.62
        let band = max(3, size.width * 0.011)
        let colors: [UInt32] = [0xE0443C, 0xF08A3A, 0xF2D046, 0x6CC05A, 0x4A9BD8, 0x5A5FC0, 0x8A55B5]
        for (i, hex) in colors.enumerated() {
            var arc = Path()
            arc.addArc(center: center, radius: radius - CGFloat(i) * band, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            g.stroke(arc, with: .color(Color(hex: hex).opacity(0.32 * strength)), lineWidth: band + 0.5)
        }
        // weicher Schimmer innen
        var glow = Path()
        glow.addArc(center: center, radius: radius - band * 9, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        g.stroke(glow, with: .color(.white.opacity(0.08 * strength)), lineWidth: band * 4)
    }
}
