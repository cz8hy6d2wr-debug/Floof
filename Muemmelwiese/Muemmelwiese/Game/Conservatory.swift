import SwiftUI

/// Der Wintergarten von innen: Glaswände mit Blick nach draußen, Sonnenstrahlen, Terrakotta-Fliesen,
/// Topfpflanzen und ein Korb – hier sonnen sich die Kaninchen, wann immer sie mögen.
struct ConservatoryView: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / Double(game.lowPower ? 15 : 24), paused: scenePhase != .active)) { tl in
                Canvas(opaque: true) { ctx, size in
                    ConservatoryRenderer.draw(game, in: &ctx, size: size, time: tl.date.timeIntervalSinceReferenceDate)
                }
            }
            .ignoresSafeArea()
            hud
        }
        .preferredColorScheme(.light)
        .statusBarHidden()
        .onAppear { game.coverDepth += 1 }
        .onDisappear { game.coverDepth = max(0, game.coverDepth - 1) }
    }

    private var hud: some View {
        let _ = game.hudTick
        let guests = game.conservatoryRabbits
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Label("Zur Wiese", systemImage: "chevron.left").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).frame(height: 40)
                }
                .buttonStyle(.plain)
                .linen(in: .capsule)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Wintergarten").font(MTheme.title(19))
                    Text(guests.isEmpty ? "Gerade ist niemand hier" : "\(guests.count) sonn\(guests.count == 1 ? "t" : "en") sich")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
                .linen(in: .rect(cornerRadius: 16))
            }
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: "sun.max.fill").foregroundStyle(Color(hex: 0xE8A33A))
                Text(guests.isEmpty ? "Die Kaninchen kommen von selbst zum Sonnen und Ausruhen – mal kurz, mal länger."
                                    : guests.map(\.name).formatted(.list(type: .and)) + " " + (guests.count == 1 ? "döst" : "dösen") + " in der Sonne.")
                    .font(.footnote).foregroundStyle(MTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .linen(in: .rect(cornerRadius: 20))
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: 600)
    }
}

@MainActor
enum ConservatoryRenderer {
    static func draw(_ game: GardenGame, in ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let W = size.width, H = size.height
        let u = max(0.8, min(W, H) / 400)
        let floorY = H * 0.6
        let day = CGFloat(game.daylight)
        let winter = game.season == .winter || game.snowCover > 0.2

        // Blick nach draußen: Himmel, Hügel, Garten
        let sky = GardenRenderer.mix(Color(hex: 0x16224A), Color(hex: 0x8EC3EA), day)
        ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: floorY)), with: .linearGradient(Gradient(colors: [sky, GardenRenderer.mix(sky, .white, 0.35)]),
                                                                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: floorY)))
        var hills = Path()
        hills.move(to: CGPoint(x: 0, y: floorY))
        for k in 0...24 {
            let x = W * CGFloat(k) / 24
            hills.addLine(to: CGPoint(x: x, y: floorY - H * 0.12 - CGFloat(sin(Double(k) * 0.7) * 10 + sin(Double(k) * 1.9) * 5) * u))
        }
        hills.addLine(to: CGPoint(x: W, y: floorY)); hills.closeSubpath()
        let hillC = winter ? Color(hex: 0xDDE6EA) : Color(hex: 0x86B06A)
        ctx.fill(hills, with: .color(GardenRenderer.mix(Color(hex: 0x1A2A28), hillC, day)))
        // Bäume draußen
        for k in 0..<7 {
            let x = W * (0.08 + 0.14 * CGFloat(k)), base = floorY - H * 0.08
            let h = (50 + CGFloat(k % 3) * 18) * u
            ctx.fill(Path(CGRect(x: x - 2 * u, y: base - h * 0.4, width: 4 * u, height: h * 0.4)), with: .color(GardenRenderer.mix(Color(hex: 0x111111), Color(hex: 0x5E4430), day)))
            let crown = winter ? Color(hex: 0x8A7E70).opacity(0.5) : Color(hex: 0x4E7E3A)
            ctx.fill(Path(ellipseIn: CGRect(x: x - h * 0.35, y: base - h, width: h * 0.7, height: h * 0.7)),
                     with: .color(GardenRenderer.mix(Color(hex: 0x0E1A14), crown, day)))
        }
        if game.snowAmount > 0.1 {
            var flakes = Path()
            for k in 0..<60 {
                let fy = CGFloat((Double(GardenRenderer.hash(k, 711)) + time * 0.08).truncatingRemainder(dividingBy: 1))
                flakes.addEllipse(in: CGRect(x: GardenRenderer.hash(k, 712) * W, y: fy * floorY, width: 2.5 * u, height: 2.5 * u))
            }
            ctx.fill(flakes, with: .color(.white.opacity(0.85)))
        }

        // Glasdach und Glaswände: Sprossen, leichte Spiegelung
        ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: floorY)), with: .color(Color(hex: 0xE3F3FA).opacity(0.14)))
        var frame = Path()
        let cols = 5
        for k in 0...cols {
            let x = W * CGFloat(k) / CGFloat(cols)
            frame.move(to: CGPoint(x: x, y: 0)); frame.addLine(to: CGPoint(x: x, y: floorY))
        }
        frame.move(to: CGPoint(x: 0, y: floorY * 0.42)); frame.addLine(to: CGPoint(x: W, y: floorY * 0.42))
        ctx.stroke(frame, with: .color(Color(hex: 0xF4F2EC)), lineWidth: 5 * u)
        var glint = Path()
        for k in 0..<cols {
            let x = W * (CGFloat(k) + 0.2) / CGFloat(cols)
            glint.move(to: CGPoint(x: x, y: floorY * 0.9)); glint.addLine(to: CGPoint(x: x + 30 * u, y: floorY * 0.5))
        }
        ctx.stroke(glint, with: .color(.white.opacity(0.25 * Double(day))), lineWidth: 6 * u)
        // Fensterbank
        ctx.fill(Path(CGRect(x: 0, y: floorY - 14 * u, width: W, height: 14 * u)), with: .color(Color(hex: 0xEDE6D6)))

        // Terrakotta-Fliesen mit Fugen
        ctx.fill(Path(CGRect(x: 0, y: floorY, width: W, height: H - floorY)), with: .linearGradient(Gradient(colors: [Color(hex: 0xC27A52), Color(hex: 0xA8613E)]),
                                                                                                    startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: H)))
        var grout = Path()
        var y = floorY
        var row = 0
        while y < H {
            let h = (16 + CGFloat(row) * 6) * u
            grout.move(to: CGPoint(x: 0, y: y)); grout.addLine(to: CGPoint(x: W, y: y))
            let tw = (40 + CGFloat(row) * 12) * u
            var x = CGFloat(row % 2) * tw / 2
            while x < W { grout.move(to: CGPoint(x: x, y: y)); grout.addLine(to: CGPoint(x: x, y: y + h)); x += tw }
            y += h; row += 1
        }
        ctx.stroke(grout, with: .color(Color(hex: 0x7A4A30).opacity(0.5)), lineWidth: 1.2)

        // Sonnenstrahlen durchs Glas auf den Boden
        if day > 0.3 {
            for k in 0..<3 {
                let x0 = W * (0.15 + 0.3 * CGFloat(k))
                var beam = Path()
                beam.move(to: CGPoint(x: x0, y: 0)); beam.addLine(to: CGPoint(x: x0 + W * 0.12, y: 0))
                beam.addLine(to: CGPoint(x: x0 + W * 0.3, y: H * 0.85)); beam.addLine(to: CGPoint(x: x0 + W * 0.1, y: H * 0.85))
                beam.closeSubpath()
                ctx.fill(beam, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF4D0).opacity(0.0), Color(hex: 0xFFE9A8).opacity(0.22 * Double(day))]),
                                                     startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x0 + W * 0.2, y: H * 0.85)))
            }
        }

        // Topfpflanzen an den Seiten
        let plants: [(CGFloat, CGFloat, GardenRenderer.HerbStyle, UInt32)] = [(0.08, 0.66, .round, 0x3E8E3A), (0.92, 0.68, .feathery, 0x6BA84F),
                                                                               (0.18, 0.9, .long, 0x5C8A3A), (0.85, 0.92, .round, 0x3FAF7A)]
        for (i, pl) in plants.enumerated() {
            let p = CGPoint(x: W * pl.0, y: H * pl.1)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 24 * u, y: p.y - 4 * u, width: 48 * u, height: 10 * u)), with: .color(.black.opacity(0.18)))
            var pot = Path()
            pot.move(to: CGPoint(x: p.x - 16 * u, y: p.y - 26 * u)); pot.addLine(to: CGPoint(x: p.x + 16 * u, y: p.y - 26 * u))
            pot.addLine(to: CGPoint(x: p.x + 12 * u, y: p.y)); pot.addLine(to: CGPoint(x: p.x - 12 * u, y: p.y)); pot.closeSubpath()
            ctx.fill(pot, with: .linearGradient(Gradient(colors: [Color(hex: 0xC9683C), Color(hex: 0x9A4A28)]),
                                                startPoint: CGPoint(x: p.x - 16 * u, y: 0), endPoint: CGPoint(x: p.x + 16 * u, y: 0)))
            ctx.drawLayer { l in
                l.translateBy(x: p.x, y: p.y - 24 * u)
                l.scaleBy(x: 3.2 * u, y: 3.2 * u)
                l.rotate(by: .radians(sin(time * 0.8 + Double(i)) * 0.03))
                GardenRenderer.herbBunch(&l, seed: i * 31 + 5, leaf: Color(hex: pl.3), style: pl.2, flower: i == 1 ? Color(hex: 0xF2C230) : nil)
            }
            // Topfrand vor den Stängeln (verdeckt das Bastband des Kräuterbüschels)
            ctx.fill(Path(roundedRect: CGRect(x: p.x - 18 * u, y: p.y - 30 * u, width: 36 * u, height: 8 * u), cornerRadius: 2 * u),
                     with: .color(Color(hex: 0xB55B33)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 15 * u, y: p.y - 31 * u, width: 30 * u, height: 4 * u)), with: .color(Color(hex: 0x4A3020)))
        }

        // Weidenkorb mit Kissen
        let basket = CGRect(x: W * 0.32, y: H * 0.74, width: W * 0.36, height: H * 0.08)
        ctx.fill(Path(ellipseIn: basket.insetBy(dx: -6 * u, dy: -2 * u).offsetBy(dx: 0, dy: 6 * u)), with: .color(.black.opacity(0.18)))
        ctx.fill(Path(ellipseIn: basket), with: .color(Color(hex: 0xC69B5E)))
        ctx.fill(Path(ellipseIn: basket.insetBy(dx: 10 * u, dy: 6 * u)), with: .color(Color(hex: 0xE9DCC3)))
        var weave = Path()
        for k in 0..<14 {
            let x = basket.minX + basket.width * CGFloat(k) / 14
            weave.move(to: CGPoint(x: x, y: basket.midY)); weave.addLine(to: CGPoint(x: x + 6 * u, y: basket.maxY - 2 * u))
        }
        ctx.stroke(weave, with: .color(Color(hex: 0x8E6A3A).opacity(0.6)), lineWidth: 1)

        // Gäste: liegen, dösen, putzen sich
        let guests = game.conservatoryRabbits
        let spots: [CGPoint] = [CGPoint(x: W * 0.5, y: H * 0.78), CGPoint(x: W * 0.28, y: H * 0.68), CGPoint(x: W * 0.72, y: H * 0.7),
                                CGPoint(x: W * 0.4, y: H * 0.9), CGPoint(x: W * 0.65, y: H * 0.92)]
        for (i, r) in guests.prefix(spots.count).enumerated() {
            let p = spots[i]
            var pose = RabbitPose()
            let phase = Int(time / 6 + Double(i)) % 3
            switch phase {
            case 0: pose.flop = true; pose.eyesClosed = true
            case 1: pose.groom = CGFloat(sin(time * 9)); pose.eyesClosed = true; pose.happy = true; pose.headDown = 0.25
            default: pose.eyesClosed = true; pose.happy = true; pose.earsBack = 0.8
            }
            pose.breath = 1 + 0.03 * CGFloat(sin(time * 1.5 + Double(i)))
            pose.coat = CGFloat(r.coatValue)
            let s = 1.25 * u * r.look.breed.bodyScale
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 30 * s, y: p.y - 4 * s, width: 60 * s, height: 9 * s)),
                     with: .radialGradient(Gradient(colors: [.black.opacity(0.22), .clear]), center: p, startRadius: 0, endRadius: 30 * s))
            ctx.drawLayer { l in
                l.translateBy(x: p.x, y: p.y)
                l.scaleBy(x: (i % 2 == 0 ? 1 : -1) * s, y: s)
                GardenRenderer.rabbitShape(&l, look: r.look, pose: pose)
            }
        }
        // warmer Gesamtschein
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFFD9A0).opacity(0.06 * Double(day))))
    }
}
