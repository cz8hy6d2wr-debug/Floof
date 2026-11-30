import SwiftUI

// MARK: - Jahres-Events

/// Feste im Jahr – sie richten sich nach dem echten Kalender.
enum GardenEvent: String, Codable, CaseIterable, Identifiable {
    case ostern, kuerbisfest, weihnachten
    var id: String { rawValue }

    var title: String {
        switch self {
        case .ostern: "Ostern"
        case .kuerbisfest: "Kürbisfest"
        case .weihnachten: "Weihnachten"
        }
    }

    var symbol: String {
        switch self {
        case .ostern: "oval.portrait.fill"
        case .kuerbisfest: "leaf.fill"
        case .weihnachten: "gift.fill"
        }
    }

    var tint: Color {
        switch self {
        case .ostern: Color(hex: 0xE58BC1)
        case .kuerbisfest: Color(hex: 0xE8772E)
        case .weihnachten: Color(hex: 0xC8343A)
        }
    }

    /// Was auf der Wiese versteckt liegt und eingesammelt wird.
    var token: String {
        switch self {
        case .ostern: "Ostereier"
        case .kuerbisfest: "Kürbisse"
        case .weihnachten: "Plätzchen"
        }
    }

    var tokenSingular: String {
        switch self {
        case .ostern: "Osterei"
        case .kuerbisfest: "Kürbis"
        case .weihnachten: "Plätzchen"
        }
    }

    var flowerKind: GardenFlower.Kind {
        switch self {
        case .ostern: .osterei
        case .kuerbisfest: .kuerbis
        case .weihnachten: .plaetzchen
        }
    }

    /// Kurzer, ehrlicher Hinweis zum Fest – für echte Kaninchen.
    var message: String {
        switch self {
        case .ostern: "Frohe Ostern. Im Gras sind bunte Eier versteckt. Übrigens: Kaninchen sind kein Ostergeschenk – nach Ostern landen viele im Tierheim. Gut, dass es deine Station gibt."
        case .kuerbisfest: "Kürbisfest. Auf der Wiese liegen kleine Kürbisse. Echte Kaninchen dürfen nur wenig Kürbis naschen – und Feuerwerk oder Lärm macht ihnen Angst."
        case .weihnachten: "Advent, Advent. Öffne jeden Tag ein Türchen und sammle Plätzchen auf der Wiese. Und denk dran: Ein Kaninchen ist ein Familienmitglied, kein Geschenk unterm Baum."
        }
    }

    /// Deko, die es nur zu diesem Fest gibt (bezahlt wird mit den gesammelten Sachen).
    var decor: [DecorKind] {
        switch self {
        case .ostern: [.osternest, .eierbaum]
        case .kuerbisfest: [.kuerbislaterne, .strohballen]
        case .weihnachten: [.weihnachtsbaum, .schneemann]
        }
    }

    // MARK: Kalender

    /// Ostersonntag nach der Gaußschen Osterformel (gregorianisch).
    static func easter(year y: Int) -> DateComponents {
        let a = y % 19, b = y / 100, c = y % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return DateComponents(year: y, month: month, day: day)
    }

    /// Welches Fest gerade ist – oder nil.
    static func current(_ date: Date = .now) -> GardenEvent? {
        if let forced = GardenDemo.event { return forced }
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return nil }
        if m == 12 && d <= 26 { return .weihnachten }
        if (m == 10 && d >= 24) || (m == 11 && d <= 2) { return .kuerbisfest }
        if let sunday = cal.date(from: easter(year: y)), let today = cal.date(from: DateComponents(year: y, month: m, day: d)) {
            let diff = cal.dateComponents([.day], from: sunday, to: today).day ?? 99
            if (-7...7).contains(diff) { return .ostern }
        }
        return nil
    }

    /// Wann das nächste Fest beginnt (für die Vorschau im Event-Fenster).
    static func upcoming(_ date: Date = .now) -> (GardenEvent, Date)? {
        let cal = Calendar(identifier: .gregorian)
        var day = cal.startOfDay(for: date)
        for _ in 0..<370 {
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            if let e = current(day), e != current(date) { return (e, day) }
        }
        return nil
    }
}

// MARK: - Adventskalender

struct AdventGift {
    var food: GardenFoodKind?
    var amount: Int
    var stars: Int
    var text: String

    static func forDay(_ day: Int) -> AdventGift {
        switch day {
        case 24: return AdventGift(food: .moehre, amount: 5, stars: 100, text: "Frohe Weihnachten: 100 ★ und 5 Möhren")
        case 6: return AdventGift(food: .apfelchips, amount: 4, stars: 20, text: "Nikolaus: 4 Apfelchips und 20 ★")
        case 12, 18: return AdventGift(food: nil, amount: 0, stars: 40, text: "40 ★")
        default:
            let foods: [GardenFoodKind] = [.heu, .zweige, .kraeuter, .petersilie, .timothyKissen, .dill, .kamille, .knabberrolle, .basilikum, .melisse]
            let f = foods[day % foods.count]
            let n = f == .heu ? 15 : (f == .zweige ? 4 : 3)
            return AdventGift(food: f, amount: n, stars: 10, text: "\(n)× \(f.title) und 10 ★")
        }
    }
}

// MARK: - Spiel-Logik

extension GardenGame {
    var activeEvent: GardenEvent? { cachedEvent }

    func eventTokens(_ e: GardenEvent) -> Int { save.eventTokens?[e.rawValue] ?? 0 }

    /// Einmal pro Sekunde: Fest beginnt oder endet, Sachen auf der Wiese verstecken.
    func eventTick() {
        cachedEvent = GardenEvent.current()
        guard !isDemo || GardenDemo.event != nil else { return }
        let event = activeEvent
        let key = event.map { "\($0.rawValue)-\(Calendar.current.component(.year, from: .now))" }
        // Nach dem Fest verschwinden übrig gebliebene Eier, Kürbisse, Plätzchen.
        if event == nil, save.flowers.contains(where: { $0.kind.isEventItem }) {
            save.flowers.removeAll { $0.kind.isEventItem }
        }
        guard let event, let key else { return }
        if save.eventGreeted != key {
            save.eventGreeted = key
            showBanner(event.message, symbol: event.symbol, duration: 9)
        }
        let items = save.flowers.filter { $0.kind == event.flowerKind }.count
        if items < 5, Double.random(in: 0...1) < 1.0 / 12 { spawnEventItem(event) }   // alle 3 s geprüft → etwa alle 36 s
    }

    func spawnEventItem(_ event: GardenEvent) {
        let candidates = save.grass.indices.filter { cellCenter($0).y < maxY - 0.02 && cellCenter($0).y > 0.14 }
        guard let cell = candidates.randomElement() else { return }
        let c = cellCenter(cell)
        save.flowers.append(GardenFlower(kind: event.flowerKind,
                                         x: c.x + .random(in: -0.04...0.04),
                                         y: c.y + .random(in: -0.025...0.025)))
    }

    /// Ein Osterei, Kürbis oder Plätzchen eingesammelt.
    func collectEventItem(_ kind: GardenFlower.Kind, at p: CGPoint) {
        guard let event = GardenEvent.allCases.first(where: { $0.flowerKind == kind }) else { return }
        var tokens = save.eventTokens ?? [:]
        let golden = Double.random(in: 0...1) < 0.1
        let n = golden ? 3 : 1
        tokens[event.rawValue, default: 0] += n
        save.eventTokens = tokens
        track(.sammeln, n)
        gainXP(2)
        burst(.confetti, at: p, count: golden ? 30 : 12, color: event.tint)
        floatLabel(golden ? "Goldenes \(event.tokenSingular) +3" : "+1 \(event.tokenSingular)", at: p)
        if golden { notify.notificationOccurred(.success) }
        hudTick &+= 1
    }

    /// Fest-Deko gegen gesammelte Eier, Kürbisse oder Plätzchen.
    func buyEventDecor(_ kind: DecorKind) {
        guard let event = kind.event, let price = kind.eventPrice, eventTokens(event) >= price,
              save.owned(kind) < kind.limit else { return }
        var tokens = save.eventTokens ?? [:]
        tokens[event.rawValue] = eventTokens(event) - price
        save.eventTokens = tokens
        save.decorStock[kind.rawValue] = save.stock(kind) + 1
        tool = .gestalten
        notify.notificationOccurred(.success)
        showBanner("\(kind.title) gekauft – stell es mit „Gestalten“ auf", symbol: kind.symbol, duration: 4)
        hudTick &+= 1
        persist()
    }

    /// Tauscht gesammelte Sachen in Sterne (5 → 8 ★), wenn man schon alles hat.
    func tradeEventTokens(_ event: GardenEvent) {
        guard eventTokens(event) >= 5 else { return }
        var tokens = save.eventTokens ?? [:]
        tokens[event.rawValue] = eventTokens(event) - 5
        save.eventTokens = tokens
        inventory.sterne += 8
        light.impactOccurred()
        hudTick &+= 1
    }

    // Adventskalender
    var adventDay: Int? {
        guard activeEvent == .weihnachten else { return nil }
        if GardenDemo.event != nil { return 12 }
        return min(24, Calendar.current.component(.day, from: .now))
    }

    func adventOpened(_ day: Int) -> Bool {
        let year = Calendar.current.component(.year, from: .now)
        return save.adventYear == year && (save.advent ?? []).contains(day)
    }

    func openAdvent(_ day: Int) {
        guard let today = adventDay, day <= today, !adventOpened(day) else { return }
        let year = Calendar.current.component(.year, from: .now)
        if save.adventYear != year { save.adventYear = year; save.advent = [] }
        save.advent = (save.advent ?? []) + [day]
        let gift = AdventGift.forDay(day)
        if let f = gift.food { inventory[f] += gift.amount }
        inventory.sterne += gift.stars
        notify.notificationOccurred(.success)
        showBanner("Türchen \(day): \(gift.text)", symbol: "gift.fill", duration: 4)
        hudTick &+= 1
        persist()
    }
}

extension GardenFlower.Kind {
    var isEventItem: Bool { self == .osterei || self == .kuerbis || self == .plaetzchen }
}

// MARK: - Event-Fenster

struct EventSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                if let event = game.activeEvent {
                    Section {
                        HStack(spacing: 14) {
                            EventTokenPortrait(event: event, size: 56)
                                .background(event.tint.opacity(0.15), in: .rect(cornerRadius: 16))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(game.eventTokens(event)) \(event.token)").font(.title3.weight(.semibold))
                                Text("Tippe sie auf der Wiese an. Manche sind golden und zählen dreifach.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text(event.message).font(.footnote)
                    } header: {
                        Text(event.title)
                    }

                    if let today = game.adventDay {
                        Section("Adventskalender") {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                                ForEach(1...24, id: \.self) { day in
                                    let opened = game.adventOpened(day)
                                    let ready = day <= today && !opened
                                    Button { game.openAdvent(day) } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(opened ? Color(hex: 0xF3E6CF) : (ready ? Color(hex: 0xC8343A) : Color(hex: 0x6E2A2E).opacity(0.55)))
                                            if opened {
                                                Image(systemName: "checkmark").font(.caption.weight(.semibold)).foregroundStyle(Color(hex: 0x8A6A44))
                                            } else {
                                                Text("\(day)").font(.headline.weight(.semibold)).foregroundStyle(.white)
                                            }
                                        }
                                        .frame(height: 44)
                                        .overlay(alignment: .topTrailing) {
                                            if ready { Circle().fill(Color(hex: 0xFFD54A)).frame(width: 9, height: 9).padding(4) }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!ready)
                                    .accessibilityLabel(opened ? "Türchen \(day), geöffnet" : "Türchen \(day)")
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    Section {
                        ForEach(event.decor) { kind in
                            let owned = game.save.owned(kind)
                            let price = kind.eventPrice ?? 0
                            HStack(spacing: 12) {
                                DecorPortrait(kind: kind, size: 52)
                                    .background(event.tint.opacity(0.12), in: .rect(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(kind.title).font(.headline)
                                    Text(kind.detail).font(.caption).foregroundStyle(.secondary)
                                    Text("Gemütlichkeit +\(kind.cozy) · \(owned) von \(kind.limit)")
                                        .font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                                }
                                Spacer()
                                Button {
                                    game.buyEventDecor(kind)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("\(price)").monospacedDigit()
                                        EventTokenPortrait(event: event, size: 20)
                                    }
                                }
                                .buttonStyle(.glassProminent).tint(MTheme.carrotDeep)
                                .disabled(game.eventTokens(event) < price || owned >= kind.limit)
                            }
                        }
                        HStack {
                            Text("5 \(event.token) in 8 ★ tauschen").font(.subheadline)
                            Spacer()
                            Button("Tauschen") { game.tradeEventTokens(event) }
                                .buttonStyle(.glass)
                                .disabled(game.eventTokens(event) < 5)
                        }
                    } header: {
                        Text("Fest-Deko")
                    } footer: {
                        Text("Fest-Deko gibt es nur während \(event == .weihnachten ? "der Weihnachtszeit" : "des Festes") – sie bleibt dir aber für immer.")
                    }
                } else {
                    Section {
                        Label("Gerade ist kein Fest.", systemImage: "calendar")
                        if let up = GardenEvent.upcoming() {
                            Text("Nächstes Fest: \(up.0.title) ab \(up.1.formatted(.dateTime.day().month(.wide)))")
                                .foregroundStyle(.secondary)
                        }
                    } footer: {
                        Text("Feste im Jahr: Ostern (eine Woche vor und nach Ostersonntag), Kürbisfest (24. Oktober – 2. November) und Weihnachten mit Adventskalender (1. – 26. Dezember).")
                    }
                }
            }
            .navigationTitle(game.activeEvent?.title ?? "Feste")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

/// Kleines Bild eines Ostereis, Kürbisses oder Plätzchens.
struct EventTokenPortrait: View {
    let event: GardenEvent
    var size: CGFloat = 40

    var body: some View {
        Canvas { ctx, sz in
            ctx.translateBy(x: sz.width / 2, y: sz.height * 0.78)
            ctx.scaleBy(x: sz.width / 34, y: sz.width / 34)
            EventRenderer.item(&ctx, kind: event.flowerKind, seed: 3, time: 0)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Zeichnen

enum EventRenderer {
    /// Eingesammeltes auf dem Boden bei (0, 0), Maßstab 1.
    static func item(_ ctx: inout GraphicsContext, kind: GardenFlower.Kind, seed: Int, time: Double) {
        let h = GardenRenderer.hash
        ctx.fill(Path(ellipseIn: CGRect(x: -9, y: -2.5, width: 18, height: 5)), with: .color(.black.opacity(0.18)))
        switch kind {
        case .osterei:
            let colors = ([0xE58BC1, 0x7EC8E3, 0xF2C230, 0x8DCB6A, 0xB79BD8, 0xF08A5D] as [UInt32]).map { Color(hex: $0) }
            let base = colors[seed % colors.count], stripe = colors[(seed + 2) % colors.count]
            let egg = Path(ellipseIn: CGRect(x: -7, y: -20, width: 14, height: 19))
            ctx.fill(egg, with: .color(base))
            var c2 = ctx
            c2.clip(to: egg)
            c2.fill(Path(CGRect(x: -8, y: -13, width: 16, height: 3.5)), with: .color(stripe))
            for k in 0..<3 {
                c2.fill(Path(ellipseIn: CGRect(x: -5 + CGFloat(k) * 4, y: -8, width: 2.6, height: 2.6)), with: .color(.white.opacity(0.85)))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: -4, y: -17, width: 3.5, height: 5)), with: .color(.white.opacity(0.35)))
        case .kuerbis:
            let orange = Color(hex: 0xE8772E), dark = Color(hex: 0xB9561C)
            for k in [-1.0, 1.0, 0.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: CGFloat(k) * 4.5 - 6, y: -15, width: 12, height: 14)), with: .color(k == 0 ? orange : dark))
            }
            ctx.fill(Path(roundedRect: CGRect(x: -1.2, y: -19, width: 2.4, height: 5), cornerRadius: 1), with: .color(Color(hex: 0x5E7A2E)))
            var leaf = Path()
            leaf.move(to: CGPoint(x: 1, y: -17)); leaf.addQuadCurve(to: CGPoint(x: 7, y: -19), control: CGPoint(x: 4, y: -22))
            ctx.stroke(leaf, with: .color(Color(hex: 0x6E9A3A)), lineWidth: 1.4)
        case .plaetzchen:
            // Stern-Plätzchen mit Zuckerguss
            var star = Path()
            for k in 0..<10 {
                let a = Double(k) / 10 * 2 * .pi - .pi / 2
                let r: CGFloat = k % 2 == 0 ? 9 : 4.2
                let pt = CGPoint(x: CGFloat(cos(a)) * r, y: -9 + CGFloat(sin(a)) * r)
                k == 0 ? star.move(to: pt) : star.addLine(to: pt)
            }
            star.closeSubpath()
            ctx.fill(star, with: .color(Color(hex: 0xD49A55)))
            ctx.stroke(star, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
            let sprinkle = [Color(hex: 0xC8343A), Color(hex: 0x3E8E3A), Color(hex: 0xF2C230)]
            for k in 0..<3 {
                ctx.fill(Path(ellipseIn: CGRect(x: -3 + h(seed, k, 1) * 5, y: -12 + h(seed, k, 2) * 5, width: 1.8, height: 1.8)), with: .color(sprinkle[k]))
            }
        default:
            break
        }
        // sanftes Funkeln, damit man sie im Gras findet
        let tw = 0.5 + 0.5 * sin(time * 3 + Double(seed))
        if tw > 0.85 {
            ctx.fill(Path(ellipseIn: CGRect(x: 4, y: -22, width: 3, height: 3)), with: .color(.white.opacity((tw - 0.85) * 6)))
        }
    }

    /// Fest-Schmuck am Haus: Lichterkette (Weihnachten), Kürbis-Laternen (Kürbisfest), Eiergirlande (Ostern).
    @MainActor
    static func hutchDecoration(_ game: GardenGame, _ ctx: inout GraphicsContext, time: Double) {
        guard let event = game.activeEvent else { return }
        let c = game.screen(GardenGame.hutch.x, GardenGame.hutch.y)
        let s = game.scale(atY: GardenGame.hutch.y) * 1.25
        let left = CGPoint(x: c.x - 46 * s, y: c.y - 56 * s), right = CGPoint(x: c.x + 46 * s, y: c.y - 56 * s)
        var cord = Path()
        cord.move(to: left)
        cord.addQuadCurve(to: right, control: CGPoint(x: c.x, y: c.y - 44 * s))
        ctx.stroke(cord, with: .color(Color(hex: 0x2E3A22)), lineWidth: 1.2 * s)
        let night = 1 - game.daylight
        let n = 9
        for k in 0..<n {
            let t = CGFloat(k) / CGFloat(n - 1)
            let x = left.x + (right.x - left.x) * t
            let y = left.y + (c.y - 44 * s - left.y) * 2 * 2 * t * (1 - t) * 0.5 + 2 * s
            switch event {
            case .weihnachten:
                let colors = [Color(hex: 0xFF4D4D), Color(hex: 0xFFD54A), Color(hex: 0x4DB6FF), Color(hex: 0x6EE07A)]
                let on = (Int(time * 2) + k) % 3 != 0
                let col = colors[k % colors.count]
                if on && night > 0.2 {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 6 * s, y: y - 4 * s, width: 12 * s, height: 12 * s)),
                             with: .radialGradient(Gradient(colors: [col.opacity(0.6 * night), .clear]), center: CGPoint(x: x, y: y + 2 * s), startRadius: 0, endRadius: 6 * s))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: x - 1.8 * s, y: y, width: 3.6 * s, height: 4.5 * s)), with: .color(on ? col : col.opacity(0.45)))
            case .ostern:
                let colors = ([0xE58BC1, 0x7EC8E3, 0xF2C230, 0x8DCB6A, 0xB79BD8] as [UInt32]).map { Color(hex: $0) }
                ctx.fill(Path(ellipseIn: CGRect(x: x - 2.4 * s, y: y, width: 4.8 * s, height: 6.4 * s)), with: .color(colors[k % colors.count]))
            case .kuerbisfest:
                if k % 2 == 0 {
                    let glow = 0.75 + 0.25 * sin(time * 5 + Double(k))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 3.2 * s, y: y, width: 6.4 * s, height: 5.6 * s)), with: .color(Color(hex: 0xE8772E)))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 1.4 * s, y: y + 2 * s, width: 2.8 * s, height: 1.6 * s)),
                             with: .color(Color(hex: 0xFFE38A).opacity(glow * (0.4 + 0.6 * night))))
                } else {
                    // Herbstblatt
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 2 * s, y: y, width: 4 * s, height: 3 * s)), with: .color(Color(hex: 0xC2512B)))
                }
            }
        }
    }
}
