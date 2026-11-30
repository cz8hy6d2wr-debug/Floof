import SwiftUI

// MARK: - Kaninhop: Training und Turnier

extension GardenRabbit {
    /// Kaninhop-Können 0…100
    var sportValue: Double { sport ?? 0 }
}

/// Ein Lauf über den Parcours. Die Logik läuft in einem eigenen Takt, gezeichnet wird aus dem aktuellen Stand.
@MainActor
@Observable
final class ParcoursRun {
    enum Phase: Equatable { case ready, running, done }

    let rabbitID: UUID
    let look: RabbitLook
    let sport: Double
    let tournament: Bool
    var phase: Phase = .ready
    /// Ergebnis: saubere Sprünge, gerissene Stangen, Zeit
    var clean = 0
    var knocked = 0
    var place: Int?
    var rivals: [(String, Int)] = []
    var score = 0

    @ObservationIgnored var t: Double = 0
    @ObservationIgnored var jumpStart: Double?
    @ObservationIgnored var hurdleState: [Int] = []      // 0 offen, 1 sauber, 2 gerissen
    @ObservationIgnored var stumbleUntil: Double = 0
    @ObservationIgnored var dust: [(x: Double, t: Double)] = []

    let hurdleCount: Int
    let spacing: Double = 260
    let speed: Double
    let hurdleHeight: Double
    var jumpHeight: Double { 62 + sport * 0.25 }
    let airTime = 0.62
    var trackLength: Double { 260 + Double(hurdleCount) * spacing + 120 }

    init(rabbit: GardenRabbit, tournament: Bool) {
        rabbitID = rabbit.id
        look = rabbit.look
        sport = rabbit.sportValue
        self.tournament = tournament
        hurdleCount = tournament ? 8 : 6
        speed = tournament ? 205 : 175
        hurdleHeight = tournament ? 44 : 36
        hurdleState = Array(repeating: 0, count: hurdleCount)
    }

    func hurdleX(_ i: Int) -> Double { 360 + Double(i) * spacing }
    var x: Double { t * speed - (stumbleUntil > t ? (stumbleUntil - t) * 40 : 0) }

    /// Wie weit der Sprung ist (0…1), sonst nil
    var jumpProgress: Double? {
        guard let js = jumpStart else { return nil }
        let u = (t - js) / airTime
        return u >= 0 && u <= 1 ? u : nil
    }

    /// Höhe über dem Boden (Sprungbogen)
    var height: Double {
        guard let js = jumpStart else { return 0 }
        let u = (t - js) / airTime
        guard u >= 0, u <= 1 else { return 0 }
        return sin(u * .pi) * jumpHeight
    }

    func tap() {
        switch phase {
        case .ready: phase = .running
        case .running:
            if jumpStart == nil || t - (jumpStart ?? 0) > airTime { jumpStart = t }
        case .done: break
        }
    }

    func step(_ dt: Double) {
        guard phase == .running else { return }
        t += dt
        if let js = jumpStart, t - js > airTime {
            dust.append((x, t)); jumpStart = nil
        }
        for i in 0..<hurdleCount where hurdleState[i] == 0 {
            let hx = hurdleX(i)
            if x >= hx - 6 {
                if height >= hurdleHeight - 6 { hurdleState[i] = 1; clean += 1 }
                else { hurdleState[i] = 2; knocked += 1; stumbleUntil = t + 0.35 }
            }
        }
        dust.removeAll { t - $0.t > 0.6 }
        if x > trackLength { phase = .done }
    }

    /// Rat für den richtigen Moment: die nächste Hürde in Sprungweite
    var jumpWindow: Bool {
        guard jumpStart == nil else { return false }
        for i in 0..<hurdleCount where hurdleState[i] == 0 {
            let d = hurdleX(i) - x
            let ideal = speed * airTime * 0.5
            return abs(d - ideal) < 34
        }
        return false
    }
}

extension GardenGame {
    var canTournamentToday: Bool { save.tournamentDay != Self.dayKey() && level >= 3 }

    /// Ergebnis eines Laufs verbuchen
    func finishParcours(_ run: ParcoursRun) {
        guard let i = save.rabbits.firstIndex(where: { $0.id == run.rabbitID }) else { return }
        var r = save.rabbits[i]
        let total = run.hurdleCount
        if run.tournament {
            save.tournamentDay = Self.dayKey()
            let mine = Int(Double(run.clean) / Double(total) * 70 + r.sportValue * 0.3)
            let names = ["Flitzi (Familie Berger)", "Speedy (Hof Kaya)", "Lotte (Jonas)", "Blitz (WG Sonnenhof)", "Hopsi (Pia)"].shuffled()
            run.rivals = (0..<3).map { (names[$0], Int.random(in: 38...78) + level * 2) }
            run.score = mine
            let better = run.rivals.filter { $0.1 > mine }.count
            run.place = better + 1
            let reward = [80, 40, 20, 5][min(better, 3)]
            inventory.sterne += reward
            if better == 0 { save.trophies = (save.trophies ?? 0) + 1 }
            gainXP(20 + (3 - min(better, 3)) * 10)
            showBanner("Turnier: Platz \(better + 1) für \(r.name) – +\(reward) ★", symbol: "trophy.fill", duration: 5)
        } else {
            let gain = Double(run.clean) * 3 - Double(run.knocked)
            r.sport = min(100, max(0, r.sportValue + max(1, gain)))
            gainXP(6 + run.clean)
        }
        r.energy = max(0, r.energy - (run.tournament ? 18 : 12))
        r.mood = min(100, r.mood + Double(run.clean) * 1.5)
        if !r.isVisitor { r.friendship = min(100, r.friendship + 2) }
        save.rabbits[i] = r
        notify.notificationOccurred(.success)
        hudTick &+= 1
        persist()
    }
}

// MARK: - Ansicht

struct ParcoursView: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var run: ParcoursRun?
    @State private var chosen: UUID?

    var body: some View {
        ZStack {
            if let run {
                RunView(run: run, game: game) { self.run = nil }
            } else {
                chooser
            }
        }
        .preferredColorScheme(.light)
        .onAppear { game.coverDepth += 1 }
        .onDisappear { game.coverDepth = max(0, game.coverDepth - 1) }
    }

    private var chooser: some View {
        let _ = game.hudTick
        let athletes = game.residents.filter { !$0.isIndoors }
        return NavigationStack {
            List {
                Section {
                    Text("Kaninhop ist echter Kaninchensport: Die Kaninchen springen über kleine Hürden. Tippe auf den Bildschirm, kurz bevor dein Kaninchen eine Hürde erreicht. Training macht sportlicher – sportliche Kaninchen finden schneller ein Zuhause und bringen bei der Vermittlung mehr Sterne.")
                        .font(.footnote).foregroundStyle(MTheme.inkSecondary)
                }
                Section("Wer läuft?") {
                    if athletes.isEmpty {
                        Text("Noch keine Kaninchen in der Station.").foregroundStyle(.secondary)
                    }
                    ForEach(athletes) { r in
                        Button { chosen = r.id } label: {
                            HStack(spacing: 12) {
                                RabbitPortrait(look: r.look, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name).font(.headline).foregroundStyle(MTheme.ink)
                                    Text(r.energy < 30 ? "Zu müde – erst ausruhen" : "Kaninhop \(Int(r.sportValue)) %")
                                        .font(.caption).foregroundStyle(r.energy < 30 ? MTheme.carrotDeep : MTheme.inkMuted)
                                }
                                Spacer()
                                if chosen == r.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(MTheme.carrotDeep) }
                            }
                        }
                        .disabled(r.energy < 30)
                    }
                }
                Section {
                    Button {
                        if let r = athletes.first(where: { $0.id == chosen }) { run = ParcoursRun(rabbit: r, tournament: false) }
                    } label: {
                        Label("Training (6 Hürden)", systemImage: "figure.run").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(MTheme.carrotDeep)
                    .disabled(chosen == nil)
                    Button {
                        if let r = athletes.first(where: { $0.id == chosen }) { run = ParcoursRun(rabbit: r, tournament: true) }
                    } label: {
                        Label(game.canTournamentToday ? "Turnier am Marktplatz (8 Hürden)" : (game.level < 3 ? "Turnier ab Level 3" : "Heute schon angetreten"),
                              systemImage: "trophy.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(MTheme.ink)
                    .disabled(chosen == nil || !game.canTournamentToday)
                } footer: {
                    if let n = game.save.trophies, n > 0 { Text("Pokale in der Station: \(n)") }
                }
            }
            .navigationTitle("Kaninhop-Parcours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

private struct RunView: View {
    let run: ParcoursRun
    let game: GardenGame
    let onClose: () -> Void
    @State private var booked = false

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                Canvas(opaque: true) { ctx, size in
                    ParcoursRenderer.draw(run, in: &ctx, size: size, time: tl.date.timeIntervalSinceReferenceDate)
                }
            }
            .ignoresSafeArea()
            .contentShape(.rect)
            .onTapGesture { run.tap() }
            VStack {
                HStack {
                    Label("\(run.clean) sauber · \(run.knocked) gerissen", systemImage: "flag.checkered")
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(height: 40)
                        .linen(in: .capsule)
                    Spacer()
                    if run.phase != .running {
                        Button("Zurück") { onClose() }.font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).frame(height: 40).buttonStyle(.plain).linen(in: .capsule)
                    }
                }
                Spacer()
                if run.phase == .ready {
                    Text("Tippen zum Starten – und dann, kurz bevor eine Hürde kommt")
                        .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                        .padding(16).linen(in: .rect(cornerRadius: 16))
                }
                if run.phase == .done { result }
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
        .statusBarHidden()
        .task {
            // eigener Takt für Sprünge und Hürden
            var last = Date.now
            while !Task.isCancelled && run.phase != .done {
                try? await Task.sleep(for: .milliseconds(16))
                let now = Date.now
                run.step(min(0.05, now.timeIntervalSince(last)))
                last = now
            }
            if !booked, run.phase == .done { booked = true; game.finishParcours(run) }
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(run.tournament ? (run.place.map { "Platz \($0)" } ?? "Turnier") : "Training geschafft")
                .font(MTheme.title(20))
            Text("\(run.clean) von \(run.hurdleCount) Hürden sauber übersprungen")
                .font(.subheadline)
            if run.tournament {
                ForEach(Array(run.rivals.enumerated()), id: \.offset) { _, r in
                    HStack { Text(r.0).font(.footnote); Spacer(); Text("\(r.1) Punkte").font(.footnote.monospacedDigit()) }
                        .foregroundStyle(MTheme.inkSecondary)
                }
                HStack { Text("Dein Kaninchen").font(.footnote.weight(.semibold)); Spacer(); Text("\(run.score) Punkte").font(.footnote.monospacedDigit().weight(.semibold)) }
            } else {
                Text("Kaninhop-Können steigt mit jedem sauberen Sprung.").font(.footnote).foregroundStyle(MTheme.inkSecondary)
            }
            Button("Fertig") { onClose() }
                .buttonStyle(.borderedProminent).tint(MTheme.carrotDeep).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .linen(in: .rect(cornerRadius: 20))
    }
}

@MainActor
enum ParcoursRenderer {
    static func draw(_ run: ParcoursRun, in ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let W = size.width, H = size.height
        let ground = H * 0.68
        let u = max(0.9, min(W, H) / 400)
        let cam = run.x - Double(W) * 0.3 / Double(u)
        // Himmel und Hügel
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color(hex: 0x7FB6E6), Color(hex: 0xDDEFF7)]),
                                                                                startPoint: .zero, endPoint: CGPoint(x: 0, y: ground)))
        for layer in 0..<2 {
            var hill = Path()
            let base = ground - CGFloat(layer == 0 ? 90 : 50) * u
            hill.move(to: CGPoint(x: 0, y: ground))
            for k in 0...30 {
                let x = W * CGFloat(k) / 30
                let wx = Double(x) + cam * (layer == 0 ? 0.15 : 0.35) * Double(u)
                hill.addLine(to: CGPoint(x: x, y: base - CGFloat(sin(wx / 90) * 14 + sin(wx / 37) * 6) * u))
            }
            hill.addLine(to: CGPoint(x: W, y: ground)); hill.closeSubpath()
            ctx.fill(hill, with: .color(layer == 0 ? Color(hex: 0xA9C79A) : Color(hex: 0x83B06A)))
        }
        // Wiese mit Laufbahn
        ctx.fill(Path(CGRect(x: 0, y: ground, width: W, height: H - ground)), with: .linearGradient(Gradient(colors: [Color(hex: 0x6EA34E), Color(hex: 0x4E8A35)]),
                                                                                                    startPoint: CGPoint(x: 0, y: ground), endPoint: CGPoint(x: 0, y: H)))
        ctx.fill(Path(CGRect(x: 0, y: ground - 2, width: W, height: 14 * u)), with: .color(Color(hex: 0xB89A6A).opacity(0.55)))
        var tufts = Path()
        for k in 0..<60 {
            let wx = Double(k) * 37 - (cam.truncatingRemainder(dividingBy: 2220))
            let x = CGFloat(wx.truncatingRemainder(dividingBy: 2220)) * u
            guard x > -10, x < W + 10 else { continue }
            let y = ground + 18 * u + CGFloat(k % 7) * 9 * u
            tufts.move(to: CGPoint(x: x, y: y)); tufts.addLine(to: CGPoint(x: x - 2 * u, y: y - 7 * u))
            tufts.move(to: CGPoint(x: x, y: y)); tufts.addLine(to: CGPoint(x: x + 2 * u, y: y - 6 * u))
        }
        ctx.stroke(tufts, with: .color(Color(hex: 0x3D7A2A)), lineWidth: 1.2)

        func sx(_ wx: Double) -> CGFloat { CGFloat(wx - cam) * u }
        // Start- und Ziellinie
        for (wx, label) in [(200.0, "Start"), (run.trackLength - 40, "Ziel")] {
            let x = sx(wx)
            ctx.fill(Path(CGRect(x: x - 2 * u, y: ground - 70 * u, width: 4 * u, height: 70 * u)), with: .color(.white))
            let t = ctx.resolve(Text(label).font(.system(size: 13 * u, weight: .semibold, design: .rounded)).foregroundStyle(Color(hex: 0x2A2118)))
            ctx.draw(t, at: CGPoint(x: x, y: ground - 80 * u))
        }
        // Hürden: zwei Pfosten, rot-weiße Stange
        for i in 0..<run.hurdleCount {
            let x = sx(run.hurdleX(i))
            guard x > -40, x < W + 40 else { continue }
            let hh = CGFloat(run.hurdleHeight) * u
            for dx in [-14.0, 14.0] {
                ctx.fill(Path(CGRect(x: x + CGFloat(dx) * u - 2 * u, y: ground - hh - 10 * u, width: 4 * u, height: hh + 10 * u)), with: .color(Color(hex: 0xEDE6D6)))
            }
            let state = run.hurdleState[i]
            if state == 2 {
                // gerissen: Stange liegt am Boden
                var bar = Path()
                bar.move(to: CGPoint(x: x - 16 * u, y: ground - 2 * u)); bar.addLine(to: CGPoint(x: x + 14 * u, y: ground - 8 * u))
                ctx.stroke(bar, with: .color(Color(hex: 0xC8343A)), style: StrokeStyle(lineWidth: 4 * u, lineCap: .round))
            } else {
                let bar = CGRect(x: x - 16 * u, y: ground - hh - 2 * u, width: 32 * u, height: 4 * u)
                ctx.fill(Path(roundedRect: bar, cornerRadius: 2 * u), with: .color(.white))
                for k in 0..<4 where k % 2 == 0 {
                    ctx.fill(Path(CGRect(x: bar.minX + CGFloat(k) * 8 * u, y: bar.minY, width: 8 * u, height: bar.height)), with: .color(Color(hex: 0xC8343A)))
                }
                if state == 1 {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 6 * u, y: ground - hh - 22 * u, width: 12 * u, height: 12 * u)), with: .color(MTheme.leaf.opacity(0.85)))
                }
            }
        }
        // Staub beim Landen
        for d in run.dust {
            let age = run.t - d.t
            let x = sx(d.x)
            let r = CGFloat(4 + age * 20) * u
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: ground - r * 0.5, width: r * 2, height: r)), with: .color(Color(hex: 0xC9B48A).opacity(0.5 * (1 - age / 0.6))))
        }
        // Hinweis: jetzt springen
        if run.phase == .running && run.jumpWindow {
            let p = CGPoint(x: sx(run.x), y: ground - 70 * u)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 14 * u, y: p.y - 14 * u, width: 28 * u, height: 28 * u)), with: .color(MTheme.carrotDeep.opacity(0.85)))
            let t = ctx.resolve(Text(Image(systemName: "arrow.up")).font(.system(size: 14 * u, weight: .semibold)).foregroundStyle(.white))
            ctx.draw(t, at: p)
        }
        // Kaninchen
        var pose = RabbitPose()
        let h = run.height
        let running = run.phase == .running
        if h > 0 {
            let u2 = h / run.jumpHeight
            pose.stretch = 1 + 0.18 * CGFloat(u2)
            pose.earsBack = 0.7
        } else if running {
            // Galopp: kleine Hopser
            pose.lift = CGFloat(abs(sin(run.t * 11))) * 6
            pose.stretch = 1 + 0.08 * CGFloat(abs(sin(run.t * 11)))
            pose.earsBack = 0.4
        }
        if run.stumbleUntil > run.t { pose.earsBack = 0.2; pose.headDown = 0.4 }
        pose.breath = 1 + 0.02 * CGFloat(sin(time * 3))
        let rp = CGPoint(x: sx(run.x), y: ground - CGFloat(h) * u - pose.lift * u)
        let s = 1.15 * u * run.look.breed.bodyScale
        ctx.fill(Path(ellipseIn: CGRect(x: rp.x - 26 * s, y: ground - 3 * u, width: 52 * s, height: 7 * u)), with: .color(.black.opacity(0.2 * (1 - h / 140))))
        ctx.drawLayer { l in
            l.translateBy(x: rp.x, y: rp.y)
            l.scaleBy(x: s, y: s)
            // beim Absprung Nase hoch, bei der Landung Nase runter
            if let jp = run.jumpProgress { l.rotate(by: .radians((jp - 0.5) * 0.7)) }
            GardenRenderer.rabbitShape(&l, look: run.look, pose: pose)
        }
    }
}
