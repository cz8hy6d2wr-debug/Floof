import SwiftUI

// MARK: - Level-Abzeichen

struct LevelBadge: View {
    let level: Int
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(.black.opacity(0.12), lineWidth: 4)
            Circle().trim(from: 0, to: progress)
                .stroke(MTheme.carrotDeep, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: -2) {
                Text("Lv").font(.system(size: 8, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                Text("\(level)").font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
            }
        }
        .frame(width: 38, height: 38)
        .padding(3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stationslevel \(level)")
    }
}

/// Kleiner runder Knopf mit Zähler.
struct CountButton: View {
    let symbol: String
    let count: Int
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.headline).frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .linen(in: .circle)
        // Die Zahl liegt außerhalb des Glas-Kreises, damit sie nicht abgeschnitten wird.
        .overlay(alignment: .topTrailing) {
            if count > 0 {
                Text("\(count)")
                    .font(.caption2.weight(.semibold)).foregroundStyle(.white)
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, 4).frame(minWidth: 18, minHeight: 18)
                    .background(MTheme.carrotDeep, in: .capsule)
                    .offset(x: 4, y: -4)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityLabel(count > 0 ? "\(label), \(count) neu" : label)
    }
}

// MARK: - Station: Level & Aufgaben

struct StationSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 14) {
                            LevelBadge(level: game.level, progress: Double(game.xp) / Double(max(game.xpForNext, 1)))
                                .scaleEffect(1.3).frame(width: 60, height: 60)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Stationslevel \(game.level)").font(.title3.weight(.semibold))
                                Text("\(game.xp) / \(game.xpForNext) Erfahrung").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        ProgressView(value: Double(game.xp), total: Double(max(game.xpForNext, 1))).tint(MTheme.carrotDeep)
                        if let next = Progression.nextUnlock(after: game.level) {
                            Label("Ab Level \(next.level): \(next.items.joined(separator: ", "))", systemImage: "lock.open.fill")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        HStack {
                            stat("\(game.stationResidents.count)/\(game.capacity)", "Schützlinge", "hare.fill")
                            stat("\(game.keptRabbits.count)/\(game.keepCapacity)", "eigene", "heart.circle.fill")
                            stat("\(game.adoptions.count)", "vermittelt", "house.and.flag.fill")
                            stat("\(game.followers)", "Follower", "person.3.fill")
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    ForEach(game.quests) { q in
                        HStack(spacing: 12) {
                            Image(systemName: q.claimed ? "checkmark.circle.fill" : q.goal.symbol)
                                .font(.title3)
                                .foregroundStyle(q.claimed ? MTheme.leaf : MTheme.carrot)
                                .frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(q.text).font(.subheadline.weight(.semibold))
                                    .strikethrough(q.claimed)
                                ProgressView(value: Double(q.progress), total: Double(q.target)).tint(MTheme.leaf)
                                HStack(spacing: 8) {
                                    Text("\(q.progress)/\(q.target)").monospacedDigit()
                                    Label("\(q.stars)", systemImage: "star.fill").foregroundStyle(MTheme.star)
                                    Text("+\(q.xp) EP")
                                    if let food = q.bonusFood {
                                        Label("\(q.bonusAmount)", systemImage: food.symbol).foregroundStyle(food.tint)
                                    }
                                }
                                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if q.done && !q.claimed {
                                Button("Abholen") { game.claimQuest(q.id) }
                                    .buttonStyle(.glassProminent).tint(MTheme.leaf)
                            } else if !q.done && game.canReroll {
                                Button { game.rerollQuest(q.id) } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                                    .buttonStyle(.glass)
                                    .accessibilityLabel("Aufgabe tauschen")
                            }
                        }
                    }
                } header: {
                    Text("Aufgaben für heute")
                } footer: {
                    Text(game.canReroll ? "Eine Aufgabe pro Tag kannst du tauschen. Um Mitternacht gibt es neue."
                                        : "Um Mitternacht gibt es neue Aufgaben.")
                }

                Section("So funktioniert die Station") {
                    step("hare.fill", "Fundtiere kommen an – ängstlich, hungrig, manchmal mit besonderem Bedarf. Gewinne ihr Vertrauen.")
                    step("heart.fill", "Päppel sie auf: satt, gut gelaunt, zutraulich, gebürstet und eingewöhnt = vermittlungsbereit.")
                    step("comb.fill", "Bürsten nicht vergessen: Angora und Löwenkopf verfilzen schnell, im Frühling und Herbst ist Fellwechsel.")
                    step("camera.fill", "Mach schöne Fotos (Luftsprung, goldene Stunde, Deko im Bild) und poste sie auf Hoppelgram.")
                    step("envelope.fill", "Menschen, die deine Posts sehen, fragen an. Wähle passende Schützlinge aus.")
                    step("house.and.flag.fill", "Nach der Vermittlung kommen Postkarten aus dem neuen Zuhause – und Platz für das nächste Fundtier.")
                    step("heart.fill", "Kaninchen, die viel Zeit miteinander verbringen, werden unzertrennlich – Partner werden nur zusammen vermittelt.")
                    step("heart.circle.fill", "Einige darfst du für immer behalten: Sie leben in deinem eigenen Gehege, bringen doppelt Sterne und beruhigen Neuankömmlinge.")
                }
            }
            .navigationTitle("Station")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func stat(_ value: String, _ title: String, _ symbol: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).foregroundStyle(MTheme.carrot)
            Text(value).font(.headline).monospacedDigit()
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func step(_ symbol: String, _ text: String) -> some View {
        Label { Text(text).font(.subheadline) } icon: { Image(systemName: symbol).foregroundStyle(MTheme.carrot) }
    }
}

// MARK: - Vermittlung

struct AdoptionSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var choosingFor: Adopter?
    @State private var chosen: Set<UUID> = []
    @State private var tab = 0

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            VStack(spacing: 0) {
            Picker("Bereich", selection: $tab) {
                Text("Anfragen (\(game.adopters.count))").tag(0)
                Text("Hoppelgram").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16).padding(.vertical, 8)
            if tab == 1 {
                HoppelgramFeed(game: game)
            } else {
            List {
                if game.adopters.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Noch keine Anfragen", systemImage: "envelope.open").font(.headline)
                            Text(game.posts.isEmpty
                                 ? "Interessenten finden deine Schützlinge über Hoppelgram. Mach ein schönes Foto (Werkzeug „Foto“) und poste es."
                                 : "Deine Posts sind online – die nächste Anfrage kommt bald. Bessere Fotos und mehr Follower bringen schneller Interessenten.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                ForEach(game.adopters) { adopter in
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                Image(systemName: adopter.symbol)
                                    .font(.title2).foregroundStyle(MTheme.carrot)
                                    .frame(width: 48, height: 48)
                                    .background(MTheme.carrot.opacity(0.12), in: .circle)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(adopter.name).font(.headline)
                                    if let via = adopter.viaPost {
                                        Text("Hat deinen Post von \(via) gesehen").font(.caption).foregroundStyle(MTheme.leaf)
                                    }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Label("\(adopter.stars)", systemImage: "star.fill").font(.subheadline.weight(.semibold)).foregroundStyle(MTheme.star)
                                    Text("bis \(adopter.expires.formatted(.relative(presentation: .named)))")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            Text(adopter.story).font(.subheadline)
                            let matches = game.stationResidents.filter { r in
                                blockReason(r, for: adopter) == nil && adopter.wishes.contains { $0.fits(r) }
                            }
                            Label(matches.isEmpty ? "Gerade kein passender Schützling bereit – siehe Pflegeplan"
                                                  : "Passt: " + matches.map(\.name).formatted(.list(type: .and)),
                                  systemImage: matches.isEmpty ? "hourglass" : "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(matches.isEmpty ? Color(hex: 0xC06A1E) : MTheme.leaf)
                            HStack(spacing: 6) {
                                Text(adopter.count == 2 ? "Sucht zwei Kaninchen:" : "Sucht ein Kaninchen:")
                                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                ForEach(adopter.wishes, id: \.self) { w in
                                    Text(w.text)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(MTheme.leaf.opacity(0.15), in: .capsule)
                                }
                            }
                            Button {
                                chosen = []
                                choosingFor = adopter
                            } label: {
                                Label("Schützlinge auswählen", systemImage: "hand.point.up.left.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.glassProminent).tint(MTheme.carrotDeep)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if !game.adoptions.isEmpty {
                    Section("Zuletzt vermittelt") {
                        ForEach(game.adoptions.prefix(3)) { rec in
                            HStack {
                                RabbitPortrait(look: rec.look, size: 40)
                                Text("\(rec.name) → \(rec.family)").font(.subheadline)
                            }
                        }
                    }
                }
            }
            }
            }
            .navigationTitle("Vermittlung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .sheet(item: $choosingFor) { adopter in
                chooser(for: adopter)
            }
        }
    }

    /// Warum dieses Kaninchen gerade nicht ausgewählt werden kann (nil = auswählbar).
    private func blockReason(_ r: GardenRabbit, for adopter: Adopter) -> String? {
        if !r.isReady { return game.readinessHint(r) ?? "Noch nicht vermittlungsbereit" }
        if let pid = r.partner, let partner = game.save.rabbits.first(where: { $0.id == pid }) {
            if adopter.count == 1 { return "Nur zusammen mit \(partner.name) – hier wird aber nur ein Kaninchen gesucht" }
            if !partner.isReady { return "Partner \(partner.name) ist noch nicht bereit" }
        }
        return nil
    }

    private func chooser(for adopter: Adopter) -> some View {
        let picked = game.stationResidents.filter { chosen.contains($0.id) }
        let missing = adopter.wishes.filter { w in !picked.contains { w.fits($0) } }
        let fits = adopter.fits(picked)
        return NavigationStack {
            List {
                Section {
                    ForEach(game.stationResidents) { r in
                        let fitting = adopter.wishes.contains { $0.fits(r) }
                        let reason = blockReason(r, for: adopter)
                        Button {
                            // Partner immer gemeinsam aus- und abwählen
                            let group = Set(r.partner.map { [r.id, $0] } ?? [r.id])
                            if chosen.contains(r.id) { chosen.subtract(group) }
                            else if chosen.count + group.count <= adopter.count { chosen.formUnion(group) }
                            else if adopter.count == 1 { chosen = group }
                        } label: {
                            HStack(spacing: 12) {
                                RabbitPortrait(look: r.look, size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name).font(.headline)
                                    Text("\(r.look.description) · \(r.personality.title)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    if let reason {
                                        Label(reason, systemImage: "exclamationmark.circle.fill")
                                            .font(.caption2.weight(.semibold)).foregroundStyle(Color(hex: 0xC06A1E))
                                    } else if fitting {
                                        Label("Passt zu den Wünschen", systemImage: "sparkles")
                                            .font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                                    } else {
                                        Label("Bereit, passt aber nicht zu den Wünschen", systemImage: "minus.circle")
                                            .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: chosen.contains(r.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(chosen.contains(r.id) ? MTheme.leaf : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(reason != nil)
                        .opacity(reason == nil ? 1 : 0.55)
                    }
                } header: {
                    Text("\(adopter.name) wünscht sich: " + adopter.wishes.map(\.text).joined(separator: ", "))
                } footer: {
                    Text(adopter.count == 2 ? "Zwei Schützlinge: Jeder Wunsch muss von mindestens einem erfüllt werden. Ein unzertrennliches Paar bringt 40 % Bonus."
                                            : "Ein Schützling, der alle Wünsche erfüllt. Partner werden nicht getrennt.")
                }
            }
            .safeAreaInset(edge: .bottom) {
                // Was fehlt noch? – immer sichtbar über dem Knopf
                VStack(spacing: 8) {
                    if fits {
                        Label("Passt: \(picked.map(\.name).formatted(.list(type: .and))) \(picked.count > 1 ? "ziehen" : "zieht") zu \(adopter.name).",
                              systemImage: "heart.fill")
                            .foregroundStyle(MTheme.leaf)
                    } else if picked.count < adopter.count {
                        Label(adopter.count - picked.count == 2 ? "Wähle zwei Kaninchen aus." : "Wähle noch ein Kaninchen aus.",
                              systemImage: "hand.point.up.left.fill")
                            .foregroundStyle(.secondary)
                    } else if !missing.isEmpty {
                        Label("Fehlt noch: " + missing.map(\.text).joined(separator: ", "), systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color(hex: 0xC06A1E))
                    }
                    Button {
                        if game.adopt(adopter.id, rabbits: Array(chosen)) {
                            choosingFor = nil
                            dismiss()
                        }
                    } label: {
                        Label("Vermitteln", systemImage: "house.and.flag.fill").frame(maxWidth: .infinity).padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent).tint(MTheme.carrotDeep)
                    .disabled(!fits)
                }
                .font(.footnote.weight(.semibold))
                .padding(14)
                .background(.bar)
            }
            .navigationTitle("Auswählen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { choosingFor = nil } }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Hoppelgram

struct HoppelgramSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HoppelgramFeed(game: game)
                .navigationTitle("Hoppelgram")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

/// Das Profil der Station mit allen Beiträgen.
struct HoppelgramFeed: View {
    let game: GardenGame

    var body: some View {
        let _ = game.hudTick
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    Image("Logo").resizable().scaledToFill().frame(width: 64, height: 64).clipShape(.circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("@muemmelwiese").font(.headline)
                        Text("Kaninchen-Auffangstation · Vermittlung mit Herz").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                HStack {
                    stat("\(game.posts.count)", "Beiträge")
                    stat("\(game.followers)", "Follower")
                    stat("\(game.posts.reduce(0) { $0 + $1.likes })", "Likes")
                }
                if game.posts.isEmpty {
                    Text("Noch keine Beiträge. Wähle das Werkzeug „Foto“ und tipp auf einen Schützling – Luftsprünge und die goldene Stunde geben die besten Bilder.")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding()
                }
                ForEach(game.posts) { post in
                    VStack(alignment: .leading, spacing: 8) {
                        if let image = game.photoImage(post.photo) {
                            Image(uiImage: image).resizable().scaledToFit().clipShape(.rect(cornerRadius: 14))
                                .overlay(alignment: .topTrailing) {
                                    if post.adopted {
                                        Label("Vermittelt", systemImage: "house.and.flag.fill")
                                            .font(.caption.weight(.semibold)).foregroundStyle(.white)
                                            .padding(.horizontal, 10).padding(.vertical, 4)
                                            .background(MTheme.leaf, in: .capsule).padding(8)
                                    }
                                }
                        }
                        HStack(spacing: 12) {
                            Label("\(post.likes)", systemImage: "heart.fill").foregroundStyle(Color(hex: 0xE84A6F))
                            Label("\(post.comments.count)", systemImage: "bubble.right.fill").foregroundStyle(.secondary)
                            Spacer()
                            HStack(spacing: 1) {
                                ForEach(0..<5) { i in
                                    Image(systemName: i < post.stars ? "star.fill" : "star").font(.caption2).foregroundStyle(MTheme.star)
                                }
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        Text(post.caption).font(.subheadline)
                        ForEach(post.comments.prefix(3), id: \.self) { c in
                            Text(c).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(post.created.formatted(.relative(presentation: .named))).font(.caption2).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .background(.background.secondary, in: .rect(cornerRadius: 18))
                }
            }
            .padding(16)
        }
    }

    private func stat(_ value: String, _ title: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Polaroid nach dem Foto

struct PhotoSheet: View {
    let game: GardenGame
    let photo: PhotoResult
    @State private var caption = 0

    var body: some View {
        let captions = SocialPost.captions.map { String(format: $0, photo.name) }
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 10) {
                        Image(uiImage: photo.image).resizable().scaledToFit()
                        HStack(spacing: 2) {
                            ForEach(0..<5) { i in
                                Image(systemName: i < photo.stars ? "star.fill" : "star").foregroundStyle(MTheme.star)
                            }
                        }
                        .font(.title3)
                        Text(photo.name).font(.system(.title3, design: .rounded, weight: .bold))
                    }
                    .padding(12)
                    .padding(.bottom, 8)
                    .background(.white, in: .rect(cornerRadius: 6))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .rotationEffect(.degrees(-2))
                    .padding(.horizontal, 24)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(photo.notes, id: \.self) { note in
                            Label(note, systemImage: "sparkle").font(.subheadline)
                        }
                        if photo.stars <= 2 {
                            Text("Tipp: Warte auf einen Luftsprung, fotografiere in der Dämmerung oder mit Deko im Bild.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if photo.name != "Neuankömmling" {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Text für den Beitrag").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            ForEach(captions.indices, id: \.self) { i in
                                Button { caption = i } label: {
                                    HStack(alignment: .top) {
                                        Image(systemName: caption == i ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(caption == i ? MTheme.carrot : .secondary)
                                        Text(captions[i]).font(.subheadline).multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Button {
                            game.post(photo, caption: captions[caption])
                        } label: {
                            Label("Auf Hoppelgram posten", systemImage: "paperplane.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).tint(MTheme.carrotDeep)
                    } else {
                        Text("Neuankömmlinge werden erst gepostet, wenn sie eingezogen sind.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            .navigationTitle("Foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Verwerfen") { game.photoResult = nil } }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Pflegeplan: was braucht welches Kaninchen?

/// Einfaches Umbruch-Layout für Chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
        return CGSize(width: width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

struct NeedChip: View {
    let need: CareNeed

    var body: some View {
        Label(need.title, systemImage: need.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(need.urgent ? Color(hex: 0xC0392B) : Color(hex: 0xA65E1E))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background((need.urgent ? Color(hex: 0xE74C3C) : Color(hex: 0xF0A04B)).opacity(0.15), in: .capsule)
    }
}

/// Statusabzeichen: Neuankömmling, vermittlungsbereit, eigenes Kaninchen …
struct StatusTag: View {
    let rabbit: GardenRabbit

    private var info: (text: String, symbol: String, color: Color) {
        if rabbit.isVisitor { return ("Neuankömmling", "sparkles", Color(hex: 0x3F8FE0)) }
        if rabbit.isKept { return ("Für immer zuhause", "heart.circle.fill", Color(hex: 0xE84A6F)) }
        if rabbit.isReady { return ("Vermittlungsbereit", "house.and.flag.fill", MTheme.leaf) }
        return ("In Pflege", "cross.case.fill", Color(hex: 0x8E7A66))
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(info.color).frame(width: 8, height: 8)
            Text(info.text)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(MTheme.ink)
        .lineLimit(1).fixedSize()
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(MTheme.linenRaised, in: .capsule)
    }
}

struct CarePlanSheet: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss
    @State private var careFor: CareTarget?
    @State private var expanded: UUID?

    struct CareTarget: Identifiable { let id: UUID }
    struct Row: Identifiable {
        let rabbit: GardenRabbit
        let needs: [CareNeed]
        var id: UUID { rabbit.id }
        var isUrgent: Bool { needs.contains(where: \.urgent) }
    }

    private var rows: [Row] {
        game.save.rabbits.map { Row(rabbit: $0, needs: game.needs(of: $0)) }
            .sorted { a, b in
                let ua = a.needs.filter(\.urgent).count, ub = b.needs.filter(\.urgent).count
                return ua != ub ? ua > ub : a.needs.count > b.needs.count
            }
    }

    var body: some View {
        let _ = game.hudTick
        let all = rows
        let urgent = all.filter(\.isUrgent)
        let soon = all.filter { !$0.isUrgent && !$0.needs.isEmpty }
        let fine = all.filter { $0.needs.isEmpty }
        NavigationStack {
            List {
                // kompakte Zusammenfassung in einer Zeile
                HStack(spacing: 6) {
                    counter(urgent.count, "dringend", Color(hex: 0xE74C3C))
                    counter(soon.count, "bald", Color(hex: 0xF0A04B))
                    counter(all.filter { $0.rabbit.isReady }.count, "bereit", MTheme.leaf)
                    counter(fine.count, "gut", Color(hex: 0x3F8FE0))
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)

                if all.isEmpty {
                    Text("Noch keine Kaninchen in der Station.").foregroundStyle(.secondary)
                }
                group("Dringend", urgent, Color(hex: 0xE74C3C))
                group("Braucht bald etwas", soon, Color(hex: 0xF0A04B))
                group("Alles bestens", fine, MTheme.leaf)
            }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 44)
            .navigationTitle("Pflegeplan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .fullScreenCover(item: $careFor) { t in CareRoomView(game: game, rabbitID: t.id) }
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ list: [Row], _ color: Color) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { row in rowView(row) }
            } header: {
                HStack(spacing: 6) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Text("\(title) · \(list.count)")
                }
            }
        }
    }

    private func rowView(_ row: Row) -> some View {
        let r = row.rabbit
        let open = expanded == r.id
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { expanded = open ? nil : r.id }
            } label: {
                HStack(spacing: 10) {
                    RabbitPortrait(look: r.look, size: 38)
                        .background(Circle().fill(r.rarity.color.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(r.isVisitor ? "Neuankömmling" : r.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                            statusIcon(r)
                            if game.partnerName(of: r) != nil { Image(systemName: "heart.circle").font(.caption2).foregroundStyle(MTheme.inkMuted) }
                        }
                        if let top = row.needs.first {
                            Text(top.title + (row.needs.count > 1 ? " +\(row.needs.count - 1)" : ""))
                                .font(.caption).foregroundStyle(top.urgent ? Color(hex: 0xC0392B) : Color(hex: 0xA65E1E)).lineLimit(1)
                        } else {
                            Text(r.isReady ? "Vermittlungsbereit" : "Alles bestens").font(.caption).foregroundStyle(MTheme.leaf)
                        }
                    }
                    Spacer(minLength: 4)
                    lights(r)
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if open {
                if !row.needs.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(row.needs) { n in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: n.symbol).font(.caption).frame(width: 16)
                                    .foregroundStyle(n.urgent ? Color(hex: 0xC0392B) : Color(hex: 0xA65E1E))
                                Text("\(Text(n.title).fontWeight(.semibold)) – \(n.how)").font(.caption)
                            }
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary, in: .rect(cornerRadius: 10))
                }
                HStack(spacing: 8) {
                    Button { game.tool = .hand; game.selectedID = r.id; dismiss() } label: {
                        Label("Zeigen", systemImage: "scope").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    Button { careFor = CareTarget(id: r.id) } label: {
                        Label("Pflegeraum", systemImage: "cross.case.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).tint(MTheme.leaf)
                }
                .font(.footnote.weight(.semibold))
            }
        }
        .padding(.vertical, 2)
    }

    /// Sechs kleine Ampeln: Futter, Laune, Fell, Krallen, Zähne, Gesundheit
    private func lights(_ r: GardenRabbit) -> some View {
        let health: Int = (r.illness != nil && r.illnessFound == true) ? 2 : ((!r.isVisitor && r.vaccinated != true) || r.illness != nil ? 1 : 0)
        let items: [(String, Int)] = [
            ("fork.knife", r.hunger < 30 ? 2 : (r.hunger < 55 ? 1 : 0)),
            ("face.smiling", r.mood < 30 ? 2 : (r.mood < 60 ? 1 : 0)),
            ("comb.fill", r.coatValue < 30 ? 2 : (r.coatValue < 50 ? 1 : 0)),
            ("scissors", r.clawValue >= 80 ? 2 : (r.clawValue >= 60 ? 1 : 0)),
            ("mouth.fill", r.teethValue >= 85 ? 2 : (r.teethValue >= 60 ? 1 : 0)),
            ("cross.case.fill", health),
        ]
        return HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { i in
                Image(systemName: items[i].0)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 17, height: 17)
                    .background([MTheme.leaf, Color(hex: 0xF0A04B), Color(hex: 0xE74C3C)][items[i].1], in: .circle)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zustand")
        .accessibilityValue(items.contains { $0.1 == 2 } ? "dringend" : (items.contains { $0.1 == 1 } ? "bald" : "gut"))
    }

    private func statusIcon(_ r: GardenRabbit) -> some View {
        let (symbol, color): (String, Color) = r.isVisitor ? ("sparkles", Color(hex: 0x3F8FE0))
            : (r.isKept ? ("heart.circle.fill", Color(hex: 0xE84A6F))
               : (r.isReady ? ("house.and.flag.fill", MTheme.leaf) : ("cross.case.fill", Color(hex: 0x8E7A66))))
        return Image(systemName: symbol).font(.caption2).foregroundStyle(color)
    }

    private func counter(_ n: Int, _ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Text("\(n)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(color)
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(color.opacity(0.1), in: .capsule)
    }
}
