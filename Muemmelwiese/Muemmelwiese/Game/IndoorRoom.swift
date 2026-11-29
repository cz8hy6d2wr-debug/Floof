import SwiftUI

/// Blick ins Innengehege: Holzwände, Strohboden, glühende Wärmelampen – darunter wärmen sich die Kaninchen auf.
/// Wer friert, kommt von selbst herein; wer wieder warm ist, hoppelt zurück auf die Wiese.
struct IndoorRoomView: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 24, paused: scenePhase != .active)) { timeline in
                Canvas(opaque: true) { ctx, size in
                    IndoorRenderer.draw(game, in: &ctx, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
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
        let inside = game.indoorRabbits
        let ink = Color(hex: 0x2A2118)
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Label("Zur Wiese", systemImage: "chevron.left").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).frame(height: 40)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Innengehege").font(MTheme.title(19))
                    Text("\(inside.count) von \(game.indoorCapacity) warmen Plätzen").font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
            }
            Spacer()
            VStack(alignment: .leading, spacing: 10) {
                if game.indoorCapacity == 0 {
                    Label("Noch keine Wärmelampen. Das Innengehege baust du im Baumarkt auf der Dorfkarte.",
                          systemImage: "hammer.fill")
                        .font(.subheadline).foregroundStyle(ink)
                } else {
                    Label("Wer draußen friert, kommt von selbst herein. Ist es wieder warm und draußen mild, geht es zurück auf die Wiese.",
                          systemImage: "lightbulb.max.fill")
                        .font(.footnote).foregroundStyle(ink.opacity(0.8))
                    if inside.isEmpty {
                        Text(game.coldness > 0 ? "Gerade wärmt sich niemand auf." : "Draußen ist es mild – alle sind auf der Wiese.")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                    }
                    ForEach(inside) { r in
                        HStack(spacing: 10) {
                            RabbitPortrait(look: r.look, size: 34, sleeping: true)
                            Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                            Spacer()
                            Image(systemName: "thermometer.medium").foregroundStyle(Color(hex: 0xE0782E))
                            ProgressView(value: r.warmthValue, total: 100).tint(Color(hex: 0xE0782E)).frame(width: 90)
                            Text("\(Int(r.warmthValue)) %").font(.caption.monospacedDigit()).foregroundStyle(ink.opacity(0.7))
                        }
                    }
                }
            }
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 22).fill(Color(hex: 0xFBF6EC).opacity(0.96))
                    .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
        .frame(maxWidth: 600)
    }
}

@MainActor
enum IndoorRenderer {
    static func draw(_ game: GardenGame, in ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let W = size.width, H = size.height
        let floorY = H * 0.58
        let u = max(0.8, min(W, H) / 400)

        // Holzwände
        ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: floorY)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x6E4A30), Color(hex: 0x8E6440)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: floorY)))
        var planks = Path()
        var x: CGFloat = 0
        while x < W {
            planks.move(to: CGPoint(x: x, y: 0)); planks.addLine(to: CGPoint(x: x, y: floorY))
            x += 34 * u
        }
        ctx.stroke(planks, with: .color(Color(hex: 0x4E3322).opacity(0.6)), lineWidth: 1.5)
        var grain = Path()
        for k in 0..<40 {
            let gx = GardenRenderer.hash(k, 501) * W, gy = GardenRenderer.hash(k, 502) * floorY
            grain.move(to: CGPoint(x: gx, y: gy)); grain.addQuadCurve(to: CGPoint(x: gx + 18 * u, y: gy + 1), control: CGPoint(x: gx + 9 * u, y: gy - 3))
        }
        ctx.stroke(grain, with: .color(Color(hex: 0x5A3B26).opacity(0.4)), lineWidth: 0.8)

        // Fenster mit Wetter von draußen
        let win = CGRect(x: W * 0.07, y: H * 0.16, width: W * 0.26, height: H * 0.15)
        let outside = GardenRenderer.mix(Color(hex: 0x9CC8E8), Color(hex: 0x16224A), CGFloat(1 - game.daylight))
        ctx.fill(Path(roundedRect: win, cornerRadius: 4), with: .color(outside))
        if game.snowCover > 0.2 || game.snowAmount > 0.1 {
            ctx.fill(Path(CGRect(x: win.minX, y: win.maxY - win.height * 0.3, width: win.width, height: win.height * 0.3)), with: .color(.white.opacity(0.9)))
            var flakes = Path()
            for k in 0..<12 {
                let fy = CGFloat((Double(GardenRenderer.hash(k, 511)) + time * 0.15).truncatingRemainder(dividingBy: 1))
                flakes.addEllipse(in: CGRect(x: win.minX + GardenRenderer.hash(k, 512) * win.width, y: win.minY + fy * win.height, width: 2.5, height: 2.5))
            }
            ctx.fill(flakes, with: .color(.white))
        } else {
            ctx.fill(Path(CGRect(x: win.minX, y: win.maxY - win.height * 0.35, width: win.width, height: win.height * 0.35)),
                     with: .color(Color(hex: 0x6EA34E)))
        }
        ctx.stroke(Path(roundedRect: win, cornerRadius: 4), with: .color(Color(hex: 0xEADBC4)), lineWidth: 5)
        var cross = Path()
        cross.move(to: CGPoint(x: win.midX, y: win.minY)); cross.addLine(to: CGPoint(x: win.midX, y: win.maxY))
        ctx.stroke(cross, with: .color(Color(hex: 0xEADBC4)), lineWidth: 3)

        // Heuraufe an der Wand
        let rack = CGRect(x: W * 0.74, y: floorY - H * 0.16, width: W * 0.2, height: H * 0.12)
        ctx.fill(Path(rack), with: .color(Color(hex: 0xD9BC62)))
        var bars = Path()
        for k in 0..<7 {
            let bx = rack.minX + CGFloat(k) * rack.width / 6
            bars.move(to: CGPoint(x: bx, y: rack.minY)); bars.addLine(to: CGPoint(x: bx, y: rack.maxY))
        }
        ctx.stroke(bars, with: .color(Color(hex: 0x5E3E26)), lineWidth: 3)
        ctx.fill(Path(CGRect(x: rack.minX - 4, y: rack.maxY, width: rack.width + 8, height: 6)), with: .color(Color(hex: 0x5E3E26)))

        // Strohboden
        ctx.fill(Path(CGRect(x: 0, y: floorY, width: W, height: H - floorY)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0xC9A65A), Color(hex: 0xE3C77E)]),
                                       startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: H)))
        var straw = Path()
        for k in 0..<220 {
            let sx = GardenRenderer.hash(k, 521) * W
            let sy = floorY + GardenRenderer.hash(k, 522) * (H - floorY)
            let a = Double(GardenRenderer.hash(k, 523)) * .pi
            let len = (6 + GardenRenderer.hash(k, 524) * 10) * u
            straw.move(to: CGPoint(x: sx, y: sy))
            straw.addLine(to: CGPoint(x: sx + CGFloat(cos(a)) * len, y: sy + CGFloat(sin(a)) * len * 0.35))
        }
        ctx.stroke(straw, with: .color(Color(hex: 0xA8873E).opacity(0.7)), lineWidth: 1.1)
        ctx.fill(Path(CGRect(x: 0, y: floorY - 3, width: W, height: 6)), with: .color(Color(hex: 0x5E3E26)))

        // Wärmelampen mit Lichtkegel
        let lamps = max(game.stage(.innengehege), 0)
        let inside = game.indoorRabbits
        guard lamps > 0 else {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.25)))
            return
        }
        for l in 0..<lamps {
            let lx = W * (CGFloat(l) + 0.5) / CGFloat(lamps)
            let lampY = H * 0.24
            let flicker = 0.92 + 0.08 * sin(time * 7 + Double(l))
            // Lichtkegel auf dem Boden
            var cone = Path()
            cone.move(to: CGPoint(x: lx - 14 * u, y: lampY + 10 * u))
            cone.addLine(to: CGPoint(x: lx + 14 * u, y: lampY + 10 * u))
            cone.addLine(to: CGPoint(x: lx + W * 0.22, y: H * 0.86))
            cone.addLine(to: CGPoint(x: lx - W * 0.22, y: H * 0.86))
            cone.closeSubpath()
            ctx.fill(cone, with: .linearGradient(Gradient(colors: [Color(hex: 0xFF8A3D).opacity(0.38 * flicker), Color(hex: 0xFF8A3D).opacity(0)]),
                                                 startPoint: CGPoint(x: lx, y: lampY), endPoint: CGPoint(x: lx, y: H * 0.86)))
            ctx.fill(Path(ellipseIn: CGRect(x: lx - W * 0.2, y: H * 0.7, width: W * 0.4, height: H * 0.12)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB060).opacity(0.45 * flicker), .clear]),
                                           center: CGPoint(x: lx, y: H * 0.76), startRadius: 0, endRadius: W * 0.2))
            // Kabel, Schirm, glühende Birne
            var cord = Path()
            cord.move(to: CGPoint(x: lx, y: 0)); cord.addLine(to: CGPoint(x: lx, y: lampY - 12 * u))
            ctx.stroke(cord, with: .color(Color(hex: 0x2A2A2A)), lineWidth: 2)
            var shade = Path()
            shade.move(to: CGPoint(x: lx - 5 * u, y: lampY - 14 * u)); shade.addLine(to: CGPoint(x: lx + 5 * u, y: lampY - 14 * u))
            shade.addLine(to: CGPoint(x: lx + 18 * u, y: lampY + 6 * u)); shade.addLine(to: CGPoint(x: lx - 18 * u, y: lampY + 6 * u))
            shade.closeSubpath()
            ctx.fill(shade, with: .linearGradient(Gradient(colors: [Color(hex: 0x8A8F95), Color(hex: 0x4E5358)]),
                                                  startPoint: CGPoint(x: lx - 18 * u, y: 0), endPoint: CGPoint(x: lx + 18 * u, y: 0)))
            ctx.fill(Path(ellipseIn: CGRect(x: lx - 30 * u, y: lampY - 20 * u, width: 60 * u, height: 60 * u)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFF7A2E).opacity(0.55 * flicker), .clear]),
                                           center: CGPoint(x: lx, y: lampY + 8 * u), startRadius: 2, endRadius: 30 * u))
            ctx.fill(Path(ellipseIn: CGRect(x: lx - 8 * u, y: lampY + 1 * u, width: 16 * u, height: 12 * u)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF1C4), Color(hex: 0xFF6A1E)]),
                                           center: CGPoint(x: lx, y: lampY + 6 * u), startRadius: 0, endRadius: 9 * u))

            // Zwei Plätze unter jeder Lampe
            for slot in 0..<2 {
                let idx = l * 2 + slot
                let px = lx + (slot == 0 ? -1 : 1) * min(W / CGFloat(lamps) * 0.22, 70 * u)
                let py = H * 0.79 + (slot == 0 ? 0 : 10 * u)
                if idx < inside.count {
                    let r = inside[idx]
                    var pose = RabbitPose()
                    pose.eyesClosed = true
                    pose.happy = r.warmthValue > 80
                    pose.earsBack = 0.7
                    pose.flop = r.warmthValue > 90 && idx % 2 == 0
                    pose.breath = 1 + 0.03 * CGFloat(sin(time * 1.6 + Double(idx)))
                    pose.coat = CGFloat(r.coatValue)
                    pose.claws = CGFloat(r.clawValue)
                    let s = 2.3 * u * r.look.breed.bodyScale
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 34 * s, y: py - 5 * s, width: 68 * s, height: 10 * s)),
                             with: .radialGradient(Gradient(colors: [.black.opacity(0.25), .clear]),
                                                   center: CGPoint(x: px, y: py), startRadius: 0, endRadius: 34 * s))
                    ctx.drawLayer { layer in
                        layer.translateBy(x: px, y: py)
                        layer.scaleBy(x: (slot == 0 ? 1 : -1) * s, y: s)
                        GardenRenderer.rabbitShape(&layer, look: r.look, pose: pose)
                    }
                    // gelegentlich Zzz
                    if Int(time * 0.5 + Double(idx)) % 3 == 0 {
                        let z = ctx.resolve(Text("z").font(.system(size: 14 * u, weight: .heavy, design: .rounded)).foregroundStyle(.white.opacity(0.8)))
                        ctx.draw(z, at: CGPoint(x: px + 20 * s, y: py - 46 * s - CGFloat((time * 10).truncatingRemainder(dividingBy: 12))))
                    }
                } else {
                    // freier Platz: weiches Kissen
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 28 * u, y: py - 6 * u, width: 56 * u, height: 14 * u)),
                             with: .color(Color(hex: 0xE8D9B6).opacity(0.85)))
                    ctx.stroke(Path(ellipseIn: CGRect(x: px - 28 * u, y: py - 6 * u, width: 56 * u, height: 14 * u)),
                               with: .color(Color(hex: 0xB89A5E).opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
        }
        // warmer Gesamtschein
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFF8A3D).opacity(0.06)))
    }
}
