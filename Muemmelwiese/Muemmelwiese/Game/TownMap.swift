import SwiftUI

/// Orte im Dorf Mümmelhausen.
enum TownLocation: String, CaseIterable, Identifiable {
    case station, tierhandlung, baumarkt, tierarzt, edith, feld, markt
    var id: String { rawValue }

    var title: String {
        switch self {
        case .station: "Deine Station"
        case .tierhandlung: "Hoppel & Co."
        case .baumarkt: "Hammer & Heu"
        case .tierarzt: "Praxis Dr. Wagner"
        case .edith: "Ediths Haus"
        case .feld: "Feld & Waldrand"
        case .markt: "Marktplatz"
        }
    }

    var subtitle: String {
        switch self {
        case .station: "Mümmelwiese"
        case .tierhandlung: "Tierhandlung"
        case .baumarkt: "Baumarkt"
        case .tierarzt: "Tierarzt"
        case .edith: "Nachbarin"
        case .feld: "Sammeln"
        case .markt: "Vermittlungsstand"
        }
    }

    var symbol: String {
        switch self {
        case .station: "house.fill"
        case .tierhandlung: "bag.fill"
        case .baumarkt: "hammer.fill"
        case .tierarzt: "cross.case.fill"
        case .edith: "cup.and.saucer.fill"
        case .feld: "leaf.fill"
        case .markt: "storefront.fill"
        }
    }

    var tint: Color {
        switch self {
        case .station: Color(hex: 0xB4503F)
        case .tierhandlung: Color(hex: 0x3E8E5A)
        case .baumarkt: Color(hex: 0xE07B2A)
        case .tierarzt: Color(hex: 0x2F8F83)
        case .edith: Color(hex: 0xC2588A)
        case .feld: Color(hex: 0x6E9A3E)
        case .markt: Color(hex: 0x3F7FC9)
        }
    }

    /// Lage auf der Karte (0…1)
    var position: CGPoint {
        switch self {
        case .station: CGPoint(x: 0.27, y: 0.74)
        case .tierhandlung: CGPoint(x: 0.7, y: 0.36)
        case .baumarkt: CGPoint(x: 0.78, y: 0.6)
        case .tierarzt: CGPoint(x: 0.36, y: 0.32)
        case .edith: CGPoint(x: 0.16, y: 0.5)
        case .feld: CGPoint(x: 0.72, y: 0.84)
        case .markt: CGPoint(x: 0.5, y: 0.53)
        }
    }
}

/// Die Dorfkarte im Vollbild – Gebäude antippen und hineingehen.
struct TownMapView: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var open: TownLocation?
    @State private var size: CGSize = .zero

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 20, paused: scenePhase != .active)) { timeline in
                Canvas(opaque: true) { ctx, s in
                    TownRenderer.draw(game, in: &ctx, size: s, time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .ignoresSafeArea()

            // Ortsschilder zum Antippen
            ForEach(TownLocation.allCases) { place in
                Button {
                    if place == .station { dismiss() } else { open = place }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: place.symbol).foregroundStyle(place.tint)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(place.title).font(.caption.weight(.bold)).lineLimit(1)
                            Text(badge(for: place) ?? place.subtitle)
                                .font(.caption2.weight(badge(for: place) == nil ? .regular : .bold))
                                .foregroundStyle(badge(for: place) == nil ? Color.secondary : place.tint)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .overlay(alignment: .topTrailing) {
                        if badge(for: place) != nil {
                            Circle().fill(Color(hex: 0xE74C3C)).frame(width: 9, height: 9).offset(x: 3, y: -3)
                        }
                    }
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(.white.opacity(0.55)).interactive(), in: .capsule)
                .position(x: place.position.x * size.width, y: place.position.y * size.height + 42 * scaleUnit)
                .accessibilityLabel("\(place.title), \(place.subtitle)")
            }

            VStack {
                HStack(spacing: 10) {
                    Button { dismiss() } label: {
                        Label("Zur Station", systemImage: "chevron.left").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).frame(height: 40)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Mümmelhausen").font(MTheme.title(20))
                        HStack(spacing: 8) {
                            Label("\(game.inventory.sterne)", systemImage: "star.fill").foregroundStyle(MTheme.star)
                            if let t = game.temperature { Text("\(Int(t.rounded()))°") }
                        }
                        .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .glassEffect(.regular, in: .rect(cornerRadius: 18))
                }
                .padding(.horizontal, 22).padding(.top, 8)
                Spacer()
            }
        }
        .preferredColorScheme(.light)
        .statusBarHidden()
        .onAppear { game.coverDepth += 1 }
        .onDisappear { game.coverDepth = max(0, game.coverDepth - 1) }
        .sheet(item: $open) { place in
            Group {
                switch place {
                case .tierhandlung: GardenShop(game: game, mode: .tierhandlung)
                case .baumarkt: GardenShop(game: game, mode: .baumarkt)
                case .tierarzt: VetSheet(game: game)
                case .edith: EdithSheet(game: game)
                case .feld: ForageSheet(game: game)
                case .markt: MarketSheet(game: game)
                case .station: EmptyView()
                }
            }
.presentationSizing(.form)
        }
        // Deko gekauft → direkt zurück auf die Wiese zum Aufstellen
        .onChange(of: game.tool) { _, tool in
            if tool == .gestalten { open = nil; dismiss() }
        }
    }

    private var scaleUnit: CGFloat { max(0.8, min(size.width, size.height) / 420) }

    /// Hinweis am Ortsschild, wenn dort etwas wartet.
    private func badge(for place: TownLocation) -> String? {
        let _ = game.hudTick
        switch place {
        case .edith: return game.edithGiftReady ? "Geschenk wartet!" : nil
        case .feld: return Date.now >= game.forageReadyAt ? "Sammeln möglich" : nil
        case .markt: return game.marketReady && !game.stationResidents.isEmpty ? "Stand aufbauen" : nil
        case .tierarzt:
            let n = game.save.rabbits.filter { ($0.illness != nil && $0.illnessFound == true) || $0.teethValue >= 85
                || (!$0.isVisitor && $0.vaccinated != true) }.count
            return n > 0 ? "\(n) Termin\(n == 1 ? "" : "e")" : nil
        default: return nil
        }
    }
}

// MARK: - Orte

struct VetSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "stethoscope").font(.largeTitle).foregroundStyle(TownLocation.tierarzt.tint)
                            .frame(width: 64, height: 64).background(TownLocation.tierarzt.tint.opacity(0.12), in: .circle)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Praxis \(GardenGame.vetName)").font(.headline)
                            Text("„Kommen Sie rein! Impfungen, Zähne, Ohren – wir kümmern uns um alles.“")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    ForEach(game.save.rabbits) { r in
                        HStack(spacing: 12) {
                            RabbitPortrait(look: r.look, size: 46)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(r.isVisitor ? "Neuankömmling" : r.name).font(.subheadline.weight(.semibold))
                                HStack(spacing: 6) {
                                    Label(r.vaccinated == true ? "geimpft" : "nicht geimpft",
                                          systemImage: r.vaccinated == true ? "checkmark.shield.fill" : "shield.slash")
                                        .foregroundStyle(r.vaccinated == true ? MTheme.leaf : .secondary)
                                    if let ill = r.illness, r.illnessFound == true {
                                        Label(ill.title, systemImage: ill.symbol).foregroundStyle(Color(hex: 0xC0392B))
                                    } else if r.teethValue >= 60 {
                                        Label("Zähne lang", systemImage: "mouth.fill").foregroundStyle(Color(hex: 0xA65E1E))
                                    }
                                }
                                .font(.caption2.weight(.semibold))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 6) {
                                if (r.illness != nil && r.illnessFound == true) || r.teethValue >= 60 {
                                    Button("Behandeln \(game.vetCost(r)) ★") { _ = game.treat(r.id) }
                                        .buttonStyle(.glassProminent).tint(Color(hex: 0xD9534F))
                                        .disabled(game.inventory.sterne < game.vetCost(r))
                                }
                                if r.vaccinated != true && !r.isVisitor {
                                    Button("Impfen \(GardenGame.vaccineCost) ★") { game.vaccinate(r.id) }
                                        .buttonStyle(.glassProminent).tint(TownLocation.tierarzt.tint)
                                        .disabled(game.inventory.sterne < GardenGame.vaccineCost)
                                }
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }
                } header: {
                    Text("Deine Kaninchen")
                } footer: {
                    Text("Vermittelt wird nur, wer gegen RHD und Myxomatose geimpft und gesund ist. Neuankömmlinge werden geimpft, sobald sie eingezogen sind. Versteckte Krankheiten findest du beim Gesundheitscheck im Pflegeraum.")
                }
            }
            .navigationTitle("Tierarzt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

struct EdithSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var gift: String?

    var body: some View {
        let _ = game.hudTick
        let tip = GardenGame.edithTips[(Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 0) % GardenGame.edithTips.count]
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: "figure.seated.side").font(.largeTitle).foregroundStyle(TownLocation.edith.tint)
                            .frame(width: 64, height: 64).background(TownLocation.edith.tint.opacity(0.12), in: .circle)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Edith").font(.headline)
                            Text("„Ach, schön, dass du vorbeischaust! Setz dich, der Tee ist gleich fertig.“")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Ediths Tipp des Tages") {
                    Label(tip, systemImage: "lightbulb.fill").font(.subheadline)
                }
                Section {
                    if let gift {
                        Label("Edith hat dir \(gift) mitgegeben 💛", systemImage: "gift.fill").foregroundStyle(MTheme.leaf)
                    } else if game.edithGiftReady {
                        Button {
                            gift = game.claimEdithGift()
                        } label: {
                            Label("Ediths Geschenk annehmen", systemImage: "gift.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).tint(TownLocation.edith.tint)
                    } else {
                        Label("Morgen hat Edith wieder etwas für dich.", systemImage: "clock").foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Wenn im Winter Heu und Zweige ausgehen, bringt Edith sie dir auch vorbei.")
                }
            }
            .navigationTitle("Ediths Haus")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

struct ForageSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var result: (found: [String], rabbit: Bool)?

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    Label("Am Feldrand wächst Löwenzahn, im Wald liegen Apfelzweige – und manchmal versteckt sich ein Kaninchen, das jemand ausgesetzt hat.",
                          systemImage: "leaf.fill")
                        .font(.subheadline)
                }
                Section {
                    if let result {
                        Label("Gefunden: " + result.found.joined(separator: ", "), systemImage: "basket.fill").foregroundStyle(MTheme.leaf)
                        if result.rabbit {
                            Label("Ein Fundtier saß im Gebüsch! Es wartet jetzt auf deiner Wiese.", systemImage: "hare.fill")
                                .foregroundStyle(MTheme.carrot).font(.subheadline.weight(.semibold))
                        }
                    } else if Date.now >= game.forageReadyAt {
                        Button {
                            result = game.forage()
                        } label: {
                            Label("Sammeln gehen", systemImage: "figure.walk").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).tint(TownLocation.feld.tint)
                    } else {
                        Label("Wieder möglich \(game.forageReadyAt.formatted(.relative(presentation: .named)))", systemImage: "clock")
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Alle 2 Stunden. Im Winter gibt es keinen Löwenzahn, dafür mehr Zweige; im Herbst liegt Heu auf den gemähten Wiesen.")
                }
            }
            .navigationTitle("Feld & Waldrand")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

struct MarketSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var added: Int?

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    Label("Auf dem Marktplatz lernen Menschen deine Schützlinge persönlich kennen. Einmal am Tag kannst du einen Vermittlungsstand aufbauen.",
                          systemImage: "storefront.fill")
                        .font(.subheadline)
                }
                Section {
                    if let added {
                        Label(added > 0 ? "\(added) neue Interessenten und viele neue Follower! 💌" : "Heute war leider niemand Passendes da.",
                              systemImage: "envelope.fill")
                            .foregroundStyle(added > 0 ? MTheme.leaf : .secondary)
                    } else if game.stationResidents.isEmpty {
                        Label("Du hast gerade keine Schützlinge zum Vorstellen.", systemImage: "hare").foregroundStyle(.secondary)
                    } else if game.marketReady {
                        Button {
                            added = game.holdMarketDay()
                        } label: {
                            Label("Vermittlungsstand aufbauen", systemImage: "tent.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).tint(TownLocation.markt.tint)
                    } else {
                        Label("Morgen ist wieder Markttag.", systemImage: "clock").foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Neue Anfragen findest du in der Vermittlung (Briefumschlag oben).")
                }
            }
            .navigationTitle("Marktplatz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

// MARK: - Zeichnung der Karte

@MainActor
enum TownRenderer {
    static func draw(_ game: GardenGame, in ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let W = size.width, H = size.height
        let u = max(0.8, min(W, H) / 420)
        let night = CGFloat(1 - game.daylight)
        let snow = CGFloat(game.snowCover)
        let season = game.season
        func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * W, y: p.y * H) }
        func ellipse(_ c: CGPoint, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h))
        }

        // Landschaft
        let grassTop = season == .winter ? Color(hex: 0x9DB07A) : (season == .herbst ? Color(hex: 0x9DBA5E) : Color(hex: 0x8CC266))
        let grassBottom = season == .winter ? Color(hex: 0x6E8456) : Color(hex: 0x5E9A44)
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [grassTop, grassBottom]),
                                                                                 startPoint: .zero, endPoint: CGPoint(x: W * 0.3, y: H)))
        // Wiesenflecken
        var patches = Path()
        for k in 0..<60 {
            let c = CGPoint(x: GardenRenderer.hash(k, 401) * W, y: GardenRenderer.hash(k, 402) * H)
            let r = (10 + GardenRenderer.hash(k, 403) * 30) * u
            patches.addEllipse(in: CGRect(x: c.x - r, y: c.y - r * 0.6, width: r * 2, height: r * 1.2))
        }
        ctx.fill(patches, with: .color(Color(hex: 0xB6DA8A).opacity(0.18)))

        // Fluss
        var river = Path()
        river.move(to: CGPoint(x: -20, y: H * 0.12))
        river.addCurve(to: CGPoint(x: W * 0.55, y: H * 0.2), control1: CGPoint(x: W * 0.2, y: H * 0.02), control2: CGPoint(x: W * 0.35, y: H * 0.26))
        river.addCurve(to: CGPoint(x: W + 20, y: H * 0.1), control1: CGPoint(x: W * 0.75, y: H * 0.14), control2: CGPoint(x: W * 0.9, y: H * 0.04))
        ctx.stroke(river, with: .color(Color(hex: 0x6E9F4E)), style: StrokeStyle(lineWidth: 34 * u, lineCap: .round))
        ctx.stroke(river, with: .color(game.isFreezing ? Color(hex: 0xCFE3EE) : Color(hex: 0x5DA3D9)), style: StrokeStyle(lineWidth: 24 * u, lineCap: .round))
        ctx.stroke(river, with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 2 * u, lineCap: .round, dash: [10 * u, 18 * u],
                                                                                dashPhase: CGFloat(time * 12)))
        // Brücke
        let bridge = pt(CGPoint(x: 0.44, y: 0.17))
        ctx.fill(Path(roundedRect: CGRect(x: bridge.x - 16 * u, y: bridge.y - 22 * u, width: 32 * u, height: 44 * u), cornerRadius: 4 * u),
                 with: .color(Color(hex: 0xA8784A)))
        var planks = Path()
        for k in 0..<7 {
            let y = bridge.y - 20 * u + CGFloat(k) * 6.5 * u
            planks.move(to: CGPoint(x: bridge.x - 16 * u, y: y)); planks.addLine(to: CGPoint(x: bridge.x + 16 * u, y: y))
        }
        ctx.stroke(planks, with: .color(Color(hex: 0x7A5230).opacity(0.6)), lineWidth: 1)

        // Straßen: alle Wege führen zum Marktplatz
        let hub = pt(TownLocation.markt.position)
        var roads = Path()
        for place in TownLocation.allCases where place != .markt {
            let p = pt(place.position)
            roads.move(to: hub)
            roads.addQuadCurve(to: p, control: CGPoint(x: (hub.x + p.x) / 2 + (p.y - hub.y) * 0.25, y: (hub.y + p.y) / 2 - (p.x - hub.x) * 0.15))
        }
        roads.move(to: hub)
        roads.addQuadCurve(to: bridge, control: CGPoint(x: hub.x - 30 * u, y: (hub.y + bridge.y) / 2))
        ctx.stroke(roads, with: .color(Color(hex: 0xBFA37A)), style: StrokeStyle(lineWidth: 16 * u, lineCap: .round))
        ctx.stroke(roads, with: .color(Color(hex: 0xE4CFA4)), style: StrokeStyle(lineWidth: 12 * u, lineCap: .round))

        // Bäume (Wald rechts unten dichter)
        var trees: [(CGPoint, CGFloat)] = []
        for k in 0..<46 {
            var p = CGPoint(x: GardenRenderer.hash(k, 411), y: 0.22 + GardenRenderer.hash(k, 412) * 0.78)
            if k < 16 { p = CGPoint(x: 0.82 + GardenRenderer.hash(k, 413) * 0.2, y: 0.7 + GardenRenderer.hash(k, 414) * 0.3) }
            if TownLocation.allCases.contains(where: { hypot($0.position.x - p.x, ($0.position.y - p.y) * 1.3) < 0.13 }) { continue }
            trees.append((pt(p), (9 + GardenRenderer.hash(k, 415) * 7) * u))
        }
        for (p, r) in trees.sorted(by: { $0.0.y < $1.0.y }) { drawTree(&ctx, at: p, r: r, season: season, snow: snow) }

        // Gebäude
        drawStation(&ctx, at: pt(TownLocation.station.position), u: u, snow: snow)
        drawShop(&ctx, at: pt(TownLocation.tierhandlung.position), u: u, snow: snow)
        drawHardware(&ctx, at: pt(TownLocation.baumarkt.position), u: u, snow: snow)
        drawVet(&ctx, at: pt(TownLocation.tierarzt.position), u: u, snow: snow)
        drawCottage(&ctx, at: pt(TownLocation.edith.position), u: u, snow: snow, time: time)
        drawField(&ctx, at: pt(TownLocation.feld.position), u: u, season: season, snow: snow)
        drawMarket(&ctx, at: hub, u: u, time: time)

        // Wolkenschatten ziehen über die Karte
        for k in 0..<4 {
            let x = CGFloat((Double(GardenRenderer.hash(k, 421)) * Double(W + 300) + time * 8).truncatingRemainder(dividingBy: Double(W + 300))) - 150
            let y = GardenRenderer.hash(k, 422) * H
            ctx.fill(ellipse(CGPoint(x: x, y: y), 160 * u, 80 * u), with: .color(.black.opacity(0.06)))
        }
        // Schnee und Nacht
        if snow > 0.05 {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(Double(snow) * 0.35)))
        }
        if night > 0.05 {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0B1438).opacity(Double(night) * 0.5)))
            // Fenster leuchten
            for place in TownLocation.allCases where place != .feld && place != .markt {
                let p = pt(place.position)
                ctx.fill(ellipse(CGPoint(x: p.x, y: p.y - 10 * u), 60 * u, 40 * u),
                         with: .radialGradient(Gradient(colors: [Color(hex: 0xFFC56E).opacity(0.4 * Double(night)), .clear]),
                                               center: CGPoint(x: p.x, y: p.y - 10 * u), startRadius: 0, endRadius: 30 * u))
            }
        }
    }

    private static func shadow(_ ctx: inout GraphicsContext, _ c: CGPoint, _ w: CGFloat, _ u: CGFloat) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - w / 2 + 4 * u, y: c.y - 4 * u, width: w, height: 12 * u)), with: .color(.black.opacity(0.18)))
    }

    private static func roof(_ ctx: inout GraphicsContext, _ rect: CGRect, peak: CGFloat, color: Color, snow: CGFloat) {
        var r = Path()
        r.move(to: CGPoint(x: rect.minX - 6, y: rect.minY + 2))
        r.addLine(to: CGPoint(x: rect.midX, y: rect.minY - peak))
        r.addLine(to: CGPoint(x: rect.maxX + 6, y: rect.minY + 2))
        r.closeSubpath()
        ctx.fill(r, with: .color(color))
        if snow > 0.1 { ctx.fill(r, with: .color(.white.opacity(Double(snow) * 0.8))) }
    }

    static func drawTree(_ ctx: inout GraphicsContext, at p: CGPoint, r: CGFloat, season: Season, snow: CGFloat) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.8, y: p.y - r * 0.2, width: r * 1.8, height: r * 0.6)), with: .color(.black.opacity(0.15)))
        ctx.fill(Path(CGRect(x: p.x - r * 0.12, y: p.y - r * 0.9, width: r * 0.24, height: r * 0.9)), with: .color(Color(hex: 0x6B4B33)))
        let colors: (UInt32, UInt32) = switch season {
        case .herbst: (0xC8702A, 0xE3A23C)
        case .winter: (0x6B6155, 0x8F877C)
        case .fruehling: (0x5A9A40, 0x9CCB6A)
        case .sommer: (0x3E7A32, 0x6EA24E)
        }
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r * 2.4, width: r * 2, height: r * 1.9)), with: .color(Color(hex: colors.0)))
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.75, y: p.y - r * 2.4, width: r * 1.2, height: r * 1.1)), with: .color(Color(hex: colors.1)))
        if snow > 0.2 {
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.8, y: p.y - r * 2.45, width: r * 1.6, height: r * 0.7)),
                     with: .color(.white.opacity(Double(snow) * 0.9)))
        }
    }

    private static func drawStation(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, snow: CGFloat) {
        shadow(&ctx, c, 90 * u, u)
        // Gehege mit Kaninchen-Punkten
        let pen = CGRect(x: c.x + 14 * u, y: c.y - 14 * u, width: 44 * u, height: 18 * u)
        ctx.fill(Path(roundedRect: pen, cornerRadius: 3 * u), with: .color(Color(hex: 0xA6D47A)))
        ctx.stroke(Path(roundedRect: pen, cornerRadius: 3 * u), with: .color(Color(hex: 0x8E6440)), lineWidth: 2 * u)
        for (dx, col) in [(CGFloat(10), 0x9C7653), (24, 0xF6F2EB), (36, 0x3B3634)] as [(CGFloat, UInt32)] {
            ctx.fill(Path(ellipseIn: CGRect(x: pen.minX + dx * u, y: pen.midY - 2 * u, width: 6 * u, height: 4 * u)), with: .color(Color(hex: col)))
        }
        let body = CGRect(x: c.x - 34 * u, y: c.y - 30 * u, width: 44 * u, height: 30 * u)
        ctx.fill(Path(body), with: .color(Color(hex: 0xB4503F)))
        ctx.fill(Path(CGRect(x: body.midX - 8 * u, y: body.maxY - 18 * u, width: 16 * u, height: 18 * u)), with: .color(Color(hex: 0x7E2F24)))
        ctx.stroke(Path(body), with: .color(.white), lineWidth: 1.6 * u)
        roof(&ctx, body, peak: 18 * u, color: Color(hex: 0x6B3A2A), snow: snow)
        // Schild mit Herz
        let heart = ctx.resolve(Text(Image(systemName: "heart.fill")).font(.system(size: 9 * u)).foregroundStyle(.white))
        ctx.draw(heart, at: CGPoint(x: body.midX, y: body.minY - 6 * u))
    }

    private static func drawShop(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, snow: CGFloat) {
        shadow(&ctx, c, 70 * u, u)
        let body = CGRect(x: c.x - 30 * u, y: c.y - 34 * u, width: 60 * u, height: 34 * u)
        ctx.fill(Path(body), with: .color(Color(hex: 0xF3E6CF)))
        roof(&ctx, body, peak: 14 * u, color: Color(hex: 0x3E8E5A), snow: snow)
        // gestreifte Markise
        for k in 0..<6 {
            let x = body.minX + CGFloat(k) * 10 * u
            ctx.fill(Path(CGRect(x: x, y: body.minY + 6 * u, width: 10 * u, height: 7 * u)),
                     with: .color(k % 2 == 0 ? Color(hex: 0x3E8E5A) : .white))
        }
        ctx.fill(Path(CGRect(x: body.minX + 6 * u, y: body.minY + 16 * u, width: 26 * u, height: 14 * u)), with: .color(Color(hex: 0x9FD3F2)))
        ctx.fill(Path(ellipseIn: CGRect(x: body.minX + 10 * u, y: body.minY + 22 * u, width: 8 * u, height: 6 * u)), with: .color(Color(hex: 0xE2722B)))
        ctx.fill(Path(CGRect(x: body.maxX - 20 * u, y: body.minY + 14 * u, width: 12 * u, height: 20 * u)), with: .color(Color(hex: 0x6B4429)))
    }

    private static func drawHardware(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, snow: CGFloat) {
        shadow(&ctx, c, 84 * u, u)
        let body = CGRect(x: c.x - 40 * u, y: c.y - 30 * u, width: 80 * u, height: 30 * u)
        ctx.fill(Path(body), with: .color(Color(hex: 0xA9A6A0)))
        ctx.fill(Path(CGRect(x: body.minX, y: body.minY, width: body.width, height: 7 * u)), with: .color(Color(hex: 0xE07B2A)))
        if snow > 0.1 { ctx.fill(Path(CGRect(x: body.minX, y: body.minY - 2 * u, width: body.width, height: 3 * u)), with: .color(.white)) }
        ctx.fill(Path(CGRect(x: body.midX - 12 * u, y: body.maxY - 18 * u, width: 24 * u, height: 18 * u)), with: .color(Color(hex: 0x5D5A55)))
        // Holzstapel
        for k in 0..<3 {
            ctx.fill(Path(roundedRect: CGRect(x: body.maxX + 2 * u, y: c.y - CGFloat(k + 1) * 5 * u, width: 16 * u, height: 4.5 * u), cornerRadius: 2 * u),
                     with: .color(Color(hex: 0xC99A6B)))
        }
        let hammer = ctx.resolve(Text(Image(systemName: "hammer.fill")).font(.system(size: 10 * u)).foregroundStyle(.white))
        ctx.draw(hammer, at: CGPoint(x: body.midX, y: body.minY + 3.5 * u))
    }

    private static func drawVet(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, snow: CGFloat) {
        shadow(&ctx, c, 70 * u, u)
        let body = CGRect(x: c.x - 30 * u, y: c.y - 32 * u, width: 60 * u, height: 32 * u)
        ctx.fill(Path(body), with: .color(.white))
        roof(&ctx, body, peak: 12 * u, color: Color(hex: 0x3F6E9A), snow: snow)
        ctx.fill(Path(CGRect(x: body.midX - 3 * u, y: body.minY + 6 * u, width: 6 * u, height: 16 * u)), with: .color(Color(hex: 0x2F8F83)))
        ctx.fill(Path(CGRect(x: body.midX - 8 * u, y: body.minY + 11 * u, width: 16 * u, height: 6 * u)), with: .color(Color(hex: 0x2F8F83)))
        for dx in [-20.0, 14.0] {
            ctx.fill(Path(CGRect(x: c.x + CGFloat(dx) * u, y: body.minY + 10 * u, width: 8 * u, height: 8 * u)), with: .color(Color(hex: 0x9FD3F2)))
        }
        ctx.stroke(Path(body), with: .color(Color(hex: 0xC9C4BA)), lineWidth: 1)
    }

    private static func drawCottage(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, snow: CGFloat, time: Double) {
        shadow(&ctx, c, 60 * u, u)
        let body = CGRect(x: c.x - 22 * u, y: c.y - 24 * u, width: 44 * u, height: 24 * u)
        ctx.fill(Path(body), with: .color(Color(hex: 0xF1D9B8)))
        // Reetdach
        roof(&ctx, body, peak: 18 * u, color: Color(hex: 0xC9A04E), snow: snow)
        ctx.fill(Path(CGRect(x: body.maxX - 12 * u, y: body.minY - 20 * u, width: 6 * u, height: 12 * u)), with: .color(Color(hex: 0x9C5B48)))
        // Rauch
        for k in 0..<3 {
            let t = (time * 0.4 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: body.maxX - 9 * u + CGFloat(sin(t * 6)) * 4 * u, y: body.minY - 22 * u - CGFloat(t) * 26 * u)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4 * u, y: p.y - 4 * u, width: 8 * u, height: 8 * u)), with: .color(.white.opacity(0.5 * (1 - t))))
        }
        ctx.fill(Path(CGRect(x: body.midX - 5 * u, y: body.maxY - 13 * u, width: 10 * u, height: 13 * u)), with: .color(Color(hex: 0x6B4429)))
        // Blumen vor dem Haus
        for k in 0..<6 {
            let x = body.minX + CGFloat(k) * 8 * u + 2 * u
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: c.y + 1 * u, width: 4 * u, height: 4 * u)),
                     with: .color([Color(hex: 0xF27A9B), Color(hex: 0xF7D154), Color(hex: 0xB07CE8)][k % 3]))
        }
    }

    private static func drawField(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, season: Season, snow: CGFloat) {
        let rect = CGRect(x: c.x - 50 * u, y: c.y - 24 * u, width: 80 * u, height: 32 * u)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 6 * u), with: .color(season == .winter ? Color(hex: 0xA39A86) : Color(hex: 0x9C7A4E)))
        var rows = Path()
        for k in 0..<6 {
            let y = rect.minY + CGFloat(k + 1) * rect.height / 7
            rows.move(to: CGPoint(x: rect.minX + 4 * u, y: y)); rows.addLine(to: CGPoint(x: rect.maxX - 4 * u, y: y))
        }
        ctx.stroke(rows, with: .color(season == .herbst ? Color(hex: 0xD9B44A) : (season == .winter ? Color(hex: 0xE8EEF2) : Color(hex: 0x7DB85A))),
                   lineWidth: 2.4 * u)
        // Löwenzahn am Rand
        if season != .winter {
            for k in 0..<5 {
                ctx.fill(Path(ellipseIn: CGRect(x: rect.minX + CGFloat(k) * 16 * u, y: rect.maxY + 4 * u, width: 4 * u, height: 4 * u)),
                         with: .color(Color(hex: 0xF4C51C)))
            }
        }
    }

    private static func drawMarket(_ ctx: inout GraphicsContext, at c: CGPoint, u: CGFloat, time: Double) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 48 * u, y: c.y - 26 * u, width: 96 * u, height: 52 * u)), with: .color(Color(hex: 0xD9C7A4)))
        // Pflaster
        var stones = Path()
        for k in 0..<30 {
            let a = Double(k) / 30 * 2 * .pi
            let r = CGFloat(0.4 + Double(GardenRenderer.hash(k, 431)) * 0.55)
            stones.addEllipse(in: CGRect(x: c.x + CGFloat(cos(a)) * 44 * u * r - 2 * u, y: c.y + CGFloat(sin(a)) * 23 * u * r - 1.5 * u,
                                         width: 4 * u, height: 3 * u))
        }
        ctx.fill(stones, with: .color(Color(hex: 0xB8A684).opacity(0.7)))
        // Brunnen
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 12 * u, y: c.y - 7 * u, width: 24 * u, height: 14 * u)), with: .color(Color(hex: 0x9AA0A6)))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9 * u, y: c.y - 5 * u, width: 18 * u, height: 10 * u)), with: .color(Color(hex: 0x7CC0E8)))
        let jet = 0.5 + 0.5 * sin(time * 5)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2 * u, y: c.y - (10 + 4 * CGFloat(jet)) * u, width: 4 * u, height: 10 * u)),
                 with: .color(.white.opacity(0.7)))
        // Marktstände
        for (dx, color) in [(CGFloat(-34), Color(hex: 0xE24A5A)), (30, Color(hex: 0x3F7FC9)), (-4, Color(hex: 0xF0B429))] {
            let x = c.x + dx * u, y = c.y + (dx == -4 ? 18 : -8) * u
            ctx.fill(Path(CGRect(x: x - 9 * u, y: y - 6 * u, width: 18 * u, height: 8 * u)), with: .color(Color(hex: 0xC99A6B)))
            var tent = Path()
            tent.move(to: CGPoint(x: x - 11 * u, y: y - 6 * u)); tent.addLine(to: CGPoint(x: x, y: y - 16 * u))
            tent.addLine(to: CGPoint(x: x + 11 * u, y: y - 6 * u)); tent.closeSubpath()
            ctx.fill(tent, with: .color(color))
        }
    }
}
