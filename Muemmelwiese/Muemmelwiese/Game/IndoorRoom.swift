import SwiftUI

// MARK: - Ausstattung

/// Was man ins Innengehege stellen kann – jedes Teil hat eine echte Wirkung.
enum IndoorItem: String, CaseIterable, Identifiable, Codable {
    case strohbett, heuraufe, wassernapf, kuschelhoehle, waermeplatte, teppich, lichterkette, kraeutertopf, spielecke
    var id: String { rawValue }

    var title: String {
        switch self {
        case .strohbett: "Strohbetten"
        case .heuraufe: "Heuraufe"
        case .wassernapf: "Wassernapf"
        case .kuschelhoehle: "Kuschelhöhle"
        case .waermeplatte: "Wärmeplatten"
        case .teppich: "Flickenteppich"
        case .lichterkette: "Lichterkette"
        case .kraeutertopf: "Kräutertöpfe"
        case .spielecke: "Spielecke"
        }
    }

    var effect: String {
        switch self {
        case .strohbett: "Weiche Nester unter jeder Lampe – sie erholen sich doppelt so schnell."
        case .heuraufe: "Sie fressen drinnen Heu aus deinem Vorrat und bleiben länger – gut für die Zähne."
        case .wassernapf: "Frisches Wasser: Hunger sinkt drinnen langsamer, die Laune steigt."
        case .kuschelhoehle: "Filzhöhle zum Reinkuscheln – wärmt 25 % schneller."
        case .waermeplatte: "Sanft warme Platten unter den Nestern – wärmt 50 % schneller."
        case .teppich: "Bunt und gemütlich. +3 Gemütlichkeit."
        case .lichterkette: "Warmes Licht an der Wand. +4 Gemütlichkeit, bessere Laune."
        case .kraeutertopf: "Auf der Fensterbank wachsen Kräuter: jeden Tag 2 Petersilie und 1 Basilikum."
        case .spielecke: "Tunnel und Ball – wer warm ist, macht drinnen Freudensprünge."
        }
    }

    var symbol: String {
        switch self {
        case .strohbett: "bed.double.fill"
        case .heuraufe: "square.stack.3d.down.forward.fill"
        case .wassernapf: "drop.fill"
        case .kuschelhoehle: "house.fill"
        case .waermeplatte: "heat.waves"
        case .teppich: "rectangle.fill"
        case .lichterkette: "sparkles"
        case .kraeutertopf: "leaf.fill"
        case .spielecke: "teddybear.fill"
        }
    }

    var price: Int {
        switch self {
        case .strohbett: 40
        case .heuraufe: 60
        case .wassernapf: 30
        case .kuschelhoehle: 90
        case .waermeplatte: 140
        case .teppich: 50
        case .lichterkette: 70
        case .kraeutertopf: 110
        case .spielecke: 80
        }
    }

    var unlockLevel: Int {
        switch self {
        case .strohbett, .wassernapf, .heuraufe: 2
        case .teppich, .kuschelhoehle: 3
        case .lichterkette, .spielecke: 4
        case .waermeplatte, .kraeutertopf: 5
        }
    }

    var cozy: Int {
        switch self {
        case .teppich: 3
        case .lichterkette: 4
        case .kuschelhoehle, .spielecke: 2
        default: 1
        }
    }
}

extension GardenGame {
    func hasIndoor(_ item: IndoorItem) -> Bool { save.indoorItems?.contains(item.rawValue) == true }

    var indoorCozy: Int { IndoorItem.allCases.reduce(0) { $0 + (hasIndoor($1) ? $1.cozy : 0) } }

    /// Wie schnell es unter den Lampen warm wird (pro Sekunde).
    var indoorWarmRate: Double {
        0.6 * (1 + 0.3 * Double(max(stage(.innengehege) - 1, 0)))
            * (hasIndoor(.waermeplatte) ? 1.5 : 1) * (hasIndoor(.kuschelhoehle) ? 1.25 : 1)
    }

    func buyIndoor(_ item: IndoorItem) {
        guard stage(.innengehege) > 0, !hasIndoor(item), level >= item.unlockLevel, inventory.sterne >= item.price else { return }
        inventory.sterne -= item.price
        save.indoorItems = (save.indoorItems ?? []) + [item.rawValue]
        notify.notificationOccurred(.success)
        showBanner("\(item.title) im Innengehege aufgebaut", symbol: item.symbol, duration: 4)
        gainXP(8)
        hudTick &+= 1
        persist()
    }

    /// Kräutertöpfe auf der Fensterbank: einmal am Tag ernten (läuft im Stationstakt).
    func harvestHerbPots() {
        guard hasIndoor(.kraeutertopf), !isDemo else { return }
        let today = Self.dayKey()
        guard save.herbPotDay != today else { return }
        save.herbPotDay = today
        inventory[.petersilie] += 2
        inventory[.basilikum] += 1
        showBanner("Die Kräutertöpfe im Innengehege: 2 Petersilie und 1 Basilikum geerntet 🌿", symbol: "leaf.fill", duration: 5)
    }
}

// MARK: - Ansicht

/// Ein Kaninchen im Raum – mit Zeitpunkt, wann es hereinkam bzw. hinausging, damit man es hoppeln sieht.
struct IndoorEntry: Identifiable {
    let id: UUID
    var look: RabbitLook
    var slot: Int
    var enter: Double
    var leave: Double?
}

/// Blick ins Innengehege: Wer friert, hoppelt durch die Tür herein, zittert erst, kuschelt sich dann unter die Lampe
/// und streckt sich aus, wenn es warm ist. Ist es wieder warm und draußen mild, hoppelt es hinaus.
struct IndoorRoomView: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var entries: [IndoorEntry] = []
    @State private var showsShop = false
    @State private var expanded = false

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / Double(game.lowPower ? 15 : 30), paused: scenePhase != .active)) { timeline in
                Canvas(opaque: true) { ctx, size in
                    IndoorRenderer.draw(game, entries: entries, in: &ctx, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
            .ignoresSafeArea()
            hud
        }
        .preferredColorScheme(.light)
        .statusBarHidden()
        .onAppear {
            game.coverDepth += 1
            sync(initial: true)
        }
        .onDisappear { game.coverDepth = max(0, game.coverDepth - 1) }
        .onChange(of: game.hudTick) { sync(initial: false) }
        .sheet(isPresented: $showsShop) { IndoorShopSheet(game: game).presentationSizing(.form) }
    }

    /// Gleicht die Liste mit dem Spiel ab: Neue kommen durch die Tür, Gegangene hoppeln hinaus.
    private func sync(initial: Bool) {
        let now = Date.now.timeIntervalSinceReferenceDate
        let inside = game.indoorRabbits
        let ids = Set(inside.map(\.id))
        var list = entries.filter { $0.leave.map { now - $0 < IndoorRenderer.walk + 0.2 } ?? true }
        for i in list.indices where list[i].leave == nil && !ids.contains(list[i].id) { list[i].leave = now }
        for r in inside where !list.contains(where: { $0.id == r.id && $0.leave == nil }) {
            list.removeAll { $0.id == r.id }
            let used = Set(list.filter { $0.leave == nil }.map(\.slot))
            let slot = (0..<999).first { !used.contains($0) } ?? 0
            list.append(IndoorEntry(id: r.id, look: r.look, slot: slot, enter: initial ? now - 100 : now, leave: nil))
        }
        entries = list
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
                    Text(inside.isEmpty ? "\(game.stage(.innengehege)) Wärmelampe\(game.stage(.innengehege) == 1 ? "" : "n")" : "\(inside.count) wärm\(inside.count == 1 ? "t" : "en") sich auf").font(.caption.weight(.semibold))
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
                    // Kompakt, damit die Kaninchen im Raum gut zu sehen sind – aufklappen zeigt alle Details.
                    HStack(spacing: 10) {
                        Image(systemName: game.coldness > 0 ? "thermometer.snowflake" : "sun.max.fill")
                            .foregroundStyle(game.coldness > 0 ? Color(hex: 0x4D9DE0) : Color(hex: 0xE8A33A))
                        Text(inside.isEmpty ? (game.coldness > 0 ? "Gerade wärmt sich niemand auf" : "Draußen mild – alle auf der Wiese")
                             : "\(inside.count) wärm\(inside.count == 1 ? "t" : "en") sich auf")
                            .font(.footnote.weight(.semibold)).foregroundStyle(ink)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 6)
                        if !inside.isEmpty {
                            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                                Image(systemName: expanded ? "chevron.down" : "chevron.up")
                                    .font(.footnote.weight(.bold)).frame(width: 32, height: 32)
                            }
                            .buttonStyle(.bordered).tint(ink).controlSize(.small)
                            .accessibilityLabel(expanded ? "Details zuklappen" : "Details zeigen")
                        }
                        Button { showsShop = true } label: {
                            Label("Ausstatten", systemImage: "hammer.fill").font(.footnote.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent).tint(MTheme.carrot).controlSize(.small)
                    }
                    if expanded {
                        Text(game.coldness > 0 ? "Wer draußen friert, kommt von selbst herein." : "Wer warm ist, hoppelt wieder hinaus auf die Wiese.")
                            .font(.caption).foregroundStyle(ink.opacity(0.7))
                        ForEach(inside) { r in
                            HStack(spacing: 10) {
                                RabbitPortrait(look: r.look, size: 30, sleeping: r.warmthValue > 60)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                                    Text(IndoorRenderer.stateText(r.warmthValue)).font(.caption2).foregroundStyle(ink.opacity(0.6))
                                }
                                Spacer()
                                ProgressView(value: r.warmthValue, total: 100).tint(IndoorRenderer.warmthColor(r.warmthValue)).frame(width: 70)
                                Text("\(Int(r.warmthValue)) %").font(.caption.monospacedDigit()).foregroundStyle(ink.opacity(0.7))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 22).fill(Color(hex: 0xFBF6EC).opacity(0.94))
                    .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: 600)
    }
}

/// Ausstattung kaufen
struct IndoorShopSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    ForEach(IndoorItem.allCases) { item in
                        let owned = game.hasIndoor(item)
                        HStack(spacing: 12) {
                            Image(systemName: item.symbol)
                                .font(.title2).foregroundStyle(MTheme.carrot)
                                .frame(width: 52, height: 52)
                                .background(MTheme.carrot.opacity(0.12), in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.headline)
                                Text(item.effect).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if owned {
                                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(MTheme.leaf)
                            } else if game.level < item.unlockLevel {
                                Label("Lv \(item.unlockLevel)", systemImage: "lock.fill")
                                    .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            } else {
                                Button("\(item.price) ★") { game.buyIndoor(item) }
                                    .buttonStyle(.glassProminent).tint(MTheme.star)
                                    .disabled(game.inventory.sterne < item.price)
                            }
                        }
                    }
                } header: {
                    Label("\(game.inventory.sterne) Sterne", systemImage: "star.fill")
                } footer: {
                    Text("Mehr Wärmelampen (= mehr Plätze) baust du im Baumarkt auf der Dorfkarte.")
                }
            }
            .navigationTitle("Innengehege ausstatten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

// MARK: - Zeichnen

@MainActor
enum IndoorRenderer {
    /// Wie lange das Hereinhoppeln dauert (Sekunden)
    static let walk = 2.2

    static func warmthColor(_ w: Double) -> Color {
        w < 45 ? Color(hex: 0x4D9DE0) : (w < 80 ? Color(hex: 0xF2A33A) : Color(hex: 0xE0602E))
    }

    static func stateText(_ w: Double) -> String {
        w < 45 ? "zittert noch" : (w < 80 ? "kuschelt sich warm" : (w < 99 ? "schön warm" : "warm – bereit für draußen"))
    }

    struct Layout {
        let W: CGFloat, H: CGFloat, u: CGFloat, floorY: CGFloat
        var door: CGPoint { CGPoint(x: W * 0.07, y: floorY + H * 0.06) }
        func lampX(_ l: Int, of n: Int) -> CGFloat { W * (0.3 + 0.62 * (CGFloat(l) + 0.5) / CGFloat(max(n, 1))) }
        func slot(_ i: Int, lamps n: Int) -> CGPoint {
            // Unter den Lampen je zwei; alle weiteren kuscheln sich davor in Reihen zusammen.
            let cap = max(n, 1) * 2
            if i >= cap {
                let j = i - cap, row = j / 4, col = j % 4
                return CGPoint(x: W * (0.28 + 0.66 * (CGFloat(col) + 0.5) / 4) + (row % 2 == 0 ? 0 : 18 * u),
                               y: H * 0.72 + CGFloat(row) * H * 0.05)
            }
            let l = min(i / 2, max(n - 1, 0))
            let spread = min(W * 0.62 / CGFloat(max(n, 1)) * 0.24, 62 * u)
            return CGPoint(x: lampX(l, of: n) + (i % 2 == 0 ? -spread : spread), y: H * 0.62 + (i % 2 == 0 ? 0 : 8 * u))
        }
    }

    static func draw(_ game: GardenGame, entries: [IndoorEntry], in ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let W = size.width, H = size.height
        let L = Layout(W: W, H: H, u: max(0.8, min(W, H) / 400), floorY: H * 0.46)
        let u = L.u, floorY = L.floorY
        let lamps = max(game.stage(.innengehege), 0)

        drawRoom(game, L, &ctx, time: time)

        guard lamps > 0 else {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.25)))
            return
        }

        // Lampen mit Lichtkegel
        for l in 0..<lamps {
            let lx = L.lampX(l, of: lamps)
            let lampY = H * 0.19
            let flicker = 0.92 + 0.08 * sin(time * 7 + Double(l))
            var cone = Path()
            cone.move(to: CGPoint(x: lx - 14 * u, y: lampY + 10 * u))
            cone.addLine(to: CGPoint(x: lx + 14 * u, y: lampY + 10 * u))
            cone.addLine(to: CGPoint(x: lx + W * 0.16, y: H * 0.7))
            cone.addLine(to: CGPoint(x: lx - W * 0.16, y: H * 0.7))
            cone.closeSubpath()
            ctx.fill(cone, with: .linearGradient(Gradient(colors: [Color(hex: 0xFF8A3D).opacity(0.36 * flicker), Color(hex: 0xFF8A3D).opacity(0)]),
                                                 startPoint: CGPoint(x: lx, y: lampY), endPoint: CGPoint(x: lx, y: H * 0.7)))
            ctx.fill(Path(ellipseIn: CGRect(x: lx - W * 0.15, y: H * 0.555, width: W * 0.3, height: H * 0.12)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB060).opacity(0.45 * flicker), .clear]),
                                           center: CGPoint(x: lx, y: H * 0.615), startRadius: 0, endRadius: W * 0.15))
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
        }

        // Plätze: Wärmeplatte, Strohnest oder einfaches Kissen
        for i in 0..<(lamps * 2) {
            let p = L.slot(i, lamps: lamps)
            if game.hasIndoor(.waermeplatte) {
                let pulse = 0.75 + 0.25 * sin(time * 2 + Double(i))
                ctx.fill(Path(roundedRect: CGRect(x: p.x - 32 * u, y: p.y - 6 * u, width: 64 * u, height: 14 * u), cornerRadius: 7 * u),
                         with: .color(Color(hex: 0x8E3B2A)))
                ctx.fill(Path(roundedRect: CGRect(x: p.x - 29 * u, y: p.y - 4 * u, width: 58 * u, height: 10 * u), cornerRadius: 5 * u),
                         with: .color(Color(hex: 0xFF7A3A).opacity(0.55 * pulse)))
            }
            if game.hasIndoor(.strohbett) {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 30 * u, y: p.y - 8 * u, width: 60 * u, height: 16 * u)), with: .color(Color(hex: 0xC9A646)))
                var nest = Path()
                for k in 0..<16 {
                    let a = Double(k) / 16 * 2 * .pi
                    nest.move(to: CGPoint(x: p.x + CGFloat(cos(a)) * 22 * u, y: p.y + CGFloat(sin(a)) * 5 * u))
                    nest.addLine(to: CGPoint(x: p.x + CGFloat(cos(a + 0.5)) * 31 * u, y: p.y + CGFloat(sin(a + 0.5)) * 8 * u))
                }
                ctx.stroke(nest, with: .color(Color(hex: 0x9C7E2E)), lineWidth: 1.2)
            } else if !game.hasIndoor(.waermeplatte) {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 28 * u, y: p.y - 6 * u, width: 56 * u, height: 14 * u)),
                         with: .color(Color(hex: 0xE8D9B6).opacity(0.85)))
            }
        }

        // Kaninchen – von hinten nach vorn
        let byID = Dictionary(uniqueKeysWithValues: game.indoorRabbits.map { ($0.id, $0) })
        let sorted = entries.sorted { L.slot($0.slot, lamps: lamps).y < L.slot($1.slot, lamps: lamps).y }
        for e in sorted {
            drawRabbit(e, rabbit: byID[e.id], L, lamps: lamps, game: game, &ctx, time: time)
        }

        // Vorn auf dem Boden: Wassernapf, Spielecke
        if game.hasIndoor(.spielecke) {
            let p = CGPoint(x: W * 0.62, y: H * 0.76)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 34 * u, y: p.y - 4 * u, width: 68 * u, height: 10 * u)), with: .color(.black.opacity(0.15)))
            var arch = Path()
            arch.move(to: CGPoint(x: p.x - 30 * u, y: p.y))
            arch.addCurve(to: CGPoint(x: p.x + 30 * u, y: p.y), control1: CGPoint(x: p.x - 30 * u, y: p.y - 34 * u), control2: CGPoint(x: p.x + 30 * u, y: p.y - 34 * u))
            arch.closeSubpath()
            ctx.fill(arch, with: .color(Color(hex: 0x6FA3C8)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 33 * u, y: p.y - 16 * u, width: 8 * u, height: 16 * u)), with: .color(Color(hex: 0x2E4A5E)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x + 40 * u, y: p.y - 12 * u, width: 12 * u, height: 12 * u)), with: .color(Color(hex: 0xC69B5E)))
        }
        if game.hasIndoor(.wassernapf) {
            let p = CGPoint(x: W * 0.88, y: H * 0.75)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 18 * u, y: p.y - 6 * u, width: 36 * u, height: 12 * u)), with: .color(Color(hex: 0x3F7FC9)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 14 * u, y: p.y - 5 * u, width: 28 * u, height: 7 * u)), with: .color(Color(hex: 0x9ED2F5)))
            let glint = 0.5 + 0.5 * sin(time * 2)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 6 * u, y: p.y - 4 * u, width: 6 * u, height: 2 * u)), with: .color(.white.opacity(0.6 * glint)))
        }
        // warmer Gesamtschein
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFF8A3D).opacity(0.05)))
        _ = floorY
    }

    /// Wände, Tür, Fenster, Boden und die gekaufte Ausstattung an der Wand.
    private static func drawRoom(_ game: GardenGame, _ L: Layout, _ ctx: inout GraphicsContext, time: Double) {
        let W = L.W, H = L.H, u = L.u, floorY = L.floorY
        let h = GardenRenderer.hash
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
            let gx = h(k, 501, 0) * W, gy = h(k, 502, 0) * floorY
            grain.move(to: CGPoint(x: gx, y: gy)); grain.addQuadCurve(to: CGPoint(x: gx + 18 * u, y: gy + 1), control: CGPoint(x: gx + 9 * u, y: gy - 3))
        }
        ctx.stroke(grain, with: .color(Color(hex: 0x5A3B26).opacity(0.4)), lineWidth: 0.8)

        // Tür links (hier hoppeln sie herein und hinaus)
        let door = CGRect(x: W * 0.015, y: floorY - H * 0.2, width: W * 0.11, height: H * 0.2)
        ctx.fill(Path(roundedRect: door, cornerRadius: 6 * u), with: .color(Color(hex: 0x4A2F1E)))
        let outside = GardenRenderer.mix(Color(hex: 0x9CC8E8), Color(hex: 0x16224A), CGFloat(1 - game.daylight))
        let opening = door.insetBy(dx: 5 * u, dy: 5 * u).offsetBy(dx: 0, dy: 3 * u)
        ctx.fill(Path(roundedRect: opening, cornerRadius: 4 * u), with: .color(outside))
        let snowy = game.snowCover > 0.2 || game.snowAmount > 0.1
        ctx.fill(Path(CGRect(x: opening.minX, y: opening.maxY - opening.height * 0.3, width: opening.width, height: opening.height * 0.3)),
                 with: .color(snowy ? .white.opacity(0.9) : Color(hex: 0x6EA34E)))
        // Fenster mit Wetter
        let win = CGRect(x: W * 0.17, y: H * 0.15, width: W * 0.22, height: H * 0.12)
        ctx.fill(Path(roundedRect: win, cornerRadius: 4), with: .color(outside))
        if snowy {
            ctx.fill(Path(CGRect(x: win.minX, y: win.maxY - win.height * 0.3, width: win.width, height: win.height * 0.3)), with: .color(.white.opacity(0.9)))
            var flakes = Path()
            for k in 0..<12 {
                let fy = CGFloat((Double(h(k, 511, 0)) + time * 0.15).truncatingRemainder(dividingBy: 1))
                flakes.addEllipse(in: CGRect(x: win.minX + h(k, 512, 0) * win.width, y: win.minY + fy * win.height, width: 2.5, height: 2.5))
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
        // Fensterbank
        ctx.fill(Path(CGRect(x: win.minX - 6 * u, y: win.maxY + 2, width: win.width + 12 * u, height: 5 * u)), with: .color(Color(hex: 0xD8C3A0)))
        if game.hasIndoor(.kraeutertopf) {
            for k in 0..<3 {
                let px = win.minX + win.width * (0.2 + 0.3 * CGFloat(k))
                let base = win.maxY + 2
                ctx.fill(Path(CGRect(x: px - 6 * u, y: base - 10 * u, width: 12 * u, height: 10 * u)), with: .color(Color(hex: 0xC2643C)))
                let leaves = [Color(hex: 0x2F8F3A), Color(hex: 0x3E8E3A), Color(hex: 0x6BA84F)]
                let styles: [GardenRenderer.HerbStyle] = [.round, .round, .feathery]
                ctx.drawLayer { l in
                    l.translateBy(x: px, y: base - 9 * u)
                    l.scaleBy(x: u * 0.9, y: u * 0.9)
                    GardenRenderer.herbBunch(&l, seed: k * 13, leaf: leaves[k], style: styles[k], flower: nil)
                }
            }
        }

        // Lichterkette oben an der Wand
        if game.hasIndoor(.lichterkette) {
            var cord = Path()
            cord.move(to: CGPoint(x: W * 0.14, y: H * 0.09))
            var pts: [CGPoint] = []
            for k in 0...6 {
                let x0 = W * (0.14 + 0.13 * CGFloat(k))
                let mid = CGPoint(x: x0 + W * 0.065, y: H * 0.13)
                let end = CGPoint(x: x0 + W * 0.13, y: H * 0.09)
                cord.addQuadCurve(to: end, control: mid)
                pts.append(CGPoint(x: x0 + W * 0.065, y: H * 0.11))
            }
            ctx.stroke(cord, with: .color(Color(hex: 0x2E3A22)), lineWidth: 1.2)
            let colors = [Color(hex: 0xFFD54A), Color(hex: 0xFF9F5A), Color(hex: 0xFFF1C4)]
            for (k, p) in pts.enumerated() {
                let on = 0.7 + 0.3 * sin(time * 2.5 + Double(k))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 8 * u, y: p.y - 6 * u, width: 16 * u, height: 16 * u)),
                         with: .radialGradient(Gradient(colors: [colors[k % 3].opacity(0.5 * on), .clear]), center: CGPoint(x: p.x, y: p.y + 2 * u), startRadius: 0, endRadius: 8 * u))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2.2 * u, y: p.y, width: 4.4 * u, height: 5.5 * u)), with: .color(colors[k % 3].opacity(on)))
            }
        }

        // Heuraufe an der Wand
        if game.hasIndoor(.heuraufe) {
            let rack = CGRect(x: W * 0.76, y: floorY - H * 0.16, width: W * 0.19, height: H * 0.11)
            ctx.fill(Path(rack), with: .color(Color(hex: 0xD9BC62)))
            var bars = Path()
            for k in 0..<7 {
                let bx = rack.minX + CGFloat(k) * rack.width / 6
                bars.move(to: CGPoint(x: bx, y: rack.minY)); bars.addLine(to: CGPoint(x: bx, y: rack.maxY))
            }
            ctx.stroke(bars, with: .color(Color(hex: 0x5E3E26)), lineWidth: 3)
            ctx.fill(Path(CGRect(x: rack.minX - 4, y: rack.maxY, width: rack.width + 8, height: 6)), with: .color(Color(hex: 0x5E3E26)))
        }

        // Strohboden
        ctx.fill(Path(CGRect(x: 0, y: floorY, width: W, height: H - floorY)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0xC9A65A), Color(hex: 0xE3C77E)]),
                                       startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: H)))
        var straw = Path()
        for k in 0..<220 {
            let sx = h(k, 521, 0) * W
            let sy = floorY + h(k, 522, 0) * (H - floorY)
            let a = Double(h(k, 523, 0)) * .pi
            let len = (6 + h(k, 524, 0) * 10) * u
            straw.move(to: CGPoint(x: sx, y: sy))
            straw.addLine(to: CGPoint(x: sx + CGFloat(cos(a)) * len, y: sy + CGFloat(sin(a)) * len * 0.35))
        }
        ctx.stroke(straw, with: .color(Color(hex: 0xA8873E).opacity(0.7)), lineWidth: 1.1)
        ctx.fill(Path(CGRect(x: 0, y: floorY - 3, width: W, height: 6)), with: .color(Color(hex: 0x5E3E26)))

        // Teppich
        if game.hasIndoor(.teppich) {
            let rug = CGRect(x: W * 0.28, y: H * 0.54, width: W * 0.66, height: H * 0.15)
            ctx.fill(Path(ellipseIn: rug), with: .color(Color(hex: 0xB5524A)))
            ctx.fill(Path(ellipseIn: rug.insetBy(dx: 10 * u, dy: 6 * u)), with: .color(Color(hex: 0xE3B04B)))
            ctx.fill(Path(ellipseIn: rug.insetBy(dx: 22 * u, dy: 12 * u)), with: .color(Color(hex: 0x4E8FA8)))
            ctx.fill(Path(ellipseIn: rug.insetBy(dx: 34 * u, dy: 18 * u)), with: .color(Color(hex: 0xE8D9B6)))
        }
        // Kuschelhöhle links vorn
        if game.hasIndoor(.kuschelhoehle) {
            let p = CGPoint(x: W * 0.16, y: H * 0.7)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 36 * u, y: p.y - 5 * u, width: 72 * u, height: 12 * u)), with: .color(.black.opacity(0.15)))
            var dome = Path()
            dome.move(to: CGPoint(x: p.x - 32 * u, y: p.y))
            dome.addCurve(to: CGPoint(x: p.x + 32 * u, y: p.y), control1: CGPoint(x: p.x - 34 * u, y: p.y - 52 * u), control2: CGPoint(x: p.x + 34 * u, y: p.y - 52 * u))
            dome.closeSubpath()
            ctx.fill(dome, with: .color(Color(hex: 0x9A8FB8)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 13 * u, y: p.y - 24 * u, width: 26 * u, height: 24 * u)), with: .color(Color(hex: 0x3D3550)))
            var seam = Path()
            seam.move(to: CGPoint(x: p.x - 26 * u, y: p.y - 6 * u))
            seam.addQuadCurve(to: CGPoint(x: p.x + 26 * u, y: p.y - 6 * u), control: CGPoint(x: p.x, y: p.y - 44 * u))
            ctx.stroke(seam, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
    }

    /// Ein Kaninchen: hoppelt herein, zittert anfangs, kuschelt sich warm, streckt sich aus – und hoppelt wieder hinaus.
    private static func drawRabbit(_ e: IndoorEntry, rabbit: GardenRabbit?, _ L: Layout, lamps: Int, game: GardenGame,
                                   _ ctx: inout GraphicsContext, time: Double) {
        let u = L.u
        let slot = L.slot(e.slot, lamps: lamps)
        let warmth = rabbit?.warmthValue ?? 100
        var pose = RabbitPose()
        pose.coat = CGFloat(rabbit?.coatValue ?? 80)
        pose.claws = CGFloat(rabbit?.clawValue ?? 20)
        var p = slot
        var facing: CGFloat = e.slot % 2 == 0 ? 1 : -1
        var walking = false

        // Unterwegs: Tür ↔ Platz, in kleinen Hopsern
        let tIn = (time - e.enter) / walk
        if let leave = e.leave {
            let t = min(1, (time - leave) / walk)
            p = CGPoint(x: slot.x + (L.door.x - slot.x) * t, y: slot.y + (L.door.y - slot.y) * t)
            p.y -= abs(CGFloat(sin(t * .pi * 7))) * 10 * u
            facing = -1
            walking = true
            if t >= 1 { return }
        } else if tIn < 1 {
            let t = max(0, tIn)
            p = CGPoint(x: L.door.x + (slot.x - L.door.x) * t, y: L.door.y + (slot.y - L.door.y) * t)
            p.y -= abs(CGFloat(sin(t * .pi * 7))) * 10 * u
            facing = 1
            walking = true
        }

        let s = 2.2 * u * e.look.breed.bodyScale
        if !walking {
            if warmth < 45 {
                // zittert: schnelle kleine Bewegung, Ohren angelegt, Augen offen
                p.x += CGFloat(sin(time * 60 + Double(e.slot))) * 1.2 * u
                pose.earsBack = 0.7
                pose.stretch = 0.94
            } else if warmth < 80 {
                pose.eyesClosed = true
                pose.earsBack = 0.75
                pose.breath = 1 + 0.03 * CGFloat(sin(time * 1.6 + Double(e.slot)))
            } else {
                pose.eyesClosed = true
                pose.happy = true
                pose.earsBack = 0.85
                pose.flop = e.slot % 2 == 0
                pose.breath = 1 + 0.03 * CGFloat(sin(time * 1.4 + Double(e.slot)))
                // Spielecke: wer warm ist, macht ab und zu einen Freudensprung
                if game.hasIndoor(.spielecke), !pose.flop {
                    let cycle = (time + Double(e.slot) * 3).truncatingRemainder(dividingBy: 7)
                    if cycle < 0.6 { p.y -= CGFloat(sin(cycle / 0.6 * .pi)) * 26 * u; pose.flop = false; pose.eyesClosed = false }
                }
            }
            // warmer Schein ums Kaninchen, je wärmer, desto kräftiger
            let glow = 0.15 + 0.35 * min(1, warmth / 100)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 44 * s / 2.2, y: p.y - 50 * s / 2.2, width: 88 * s / 2.2, height: 60 * s / 2.2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFF9A4A).opacity(glow), .clear]),
                                           center: CGPoint(x: p.x, y: p.y - 14 * u), startRadius: 0, endRadius: 30 * s / 2.2 + 10 * u))
        }

        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 30 * s, y: p.y - 4 * s, width: 60 * s, height: 9 * s)),
                 with: .radialGradient(Gradient(colors: [.black.opacity(0.22), .clear]), center: p, startRadius: 0, endRadius: 30 * s))
        ctx.drawLayer { layer in
            layer.translateBy(x: p.x, y: p.y)
            layer.scaleBy(x: facing * s, y: s)
            GardenRenderer.rabbitShape(&layer, look: e.look, pose: pose)
        }
        guard !walking else { return }

        if warmth < 45 {
            // kalter Atem und kleine Zitter-Striche
            let phase = (time * 0.8 + Double(e.slot)).truncatingRemainder(dividingBy: 1)
            let nose = CGPoint(x: p.x + facing * 30 * s, y: p.y - 22 * s)
            ctx.fill(Path(ellipseIn: CGRect(x: nose.x + facing * CGFloat(phase) * 12 * u - 4 * u, y: nose.y - CGFloat(phase) * 8 * u - 3 * u,
                                            width: 8 * u, height: 6 * u)), with: .color(.white.opacity(0.6 * (1 - phase))))
            var brr = Path()
            for k in 0..<3 {
                let y = p.y - (14 + CGFloat(k) * 8) * s
                brr.move(to: CGPoint(x: p.x - facing * 30 * s, y: y)); brr.addLine(to: CGPoint(x: p.x - facing * 36 * s, y: y - 2 * u))
            }
            ctx.stroke(brr, with: .color(Color(hex: 0x9ED2F5)), lineWidth: 1.5)
        } else if warmth >= 80, Int(time * 0.5 + Double(e.slot)) % 4 == 0 {
            let rise = CGFloat((time * 0.5 + Double(e.slot)).truncatingRemainder(dividingBy: 1))
            let heart = ctx.resolve(Text(Image(systemName: "heart.fill")).font(.system(size: 11 * u)).foregroundStyle(Color(hex: 0xF27A9B).opacity(Double(1 - rise))))
            ctx.draw(heart, at: CGPoint(x: p.x + facing * 10 * s, y: p.y - 48 * s - rise * 16 * u))
        }

        // Wärme-Balken über dem Kopf
        let barW = 40 * u
        let bar = CGRect(x: p.x - barW / 2, y: p.y - 62 * s - 6 * u, width: barW, height: 5 * u)
        ctx.fill(Path(roundedRect: bar, cornerRadius: 2.5 * u), with: .color(.black.opacity(0.35)))
        ctx.fill(Path(roundedRect: CGRect(x: bar.minX, y: bar.minY, width: barW * CGFloat(warmth / 100), height: bar.height), cornerRadius: 2.5 * u),
                 with: .color(warmthColor(warmth)))
    }
}
