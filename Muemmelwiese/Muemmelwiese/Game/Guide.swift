import SwiftUI

/// „Erste Schritte“: ein Leitfaden, der neue Spielerinnen und Spieler Schritt für Schritt durch die Station führt.
/// Jeder Schritt erklärt, was zu tun ist und wo – und bringt eine kleine Belohnung.
enum GuideStep: Int, CaseIterable {
    case zaehmen, maehen, futtern, buersten, impfen, foto, posten, deko, vermitteln, ausbau

    enum Action { case hand, mower, food, brush, map, camera, hoppelgram, shop, adoption }

    var title: String {
        switch self {
        case .zaehmen: "Gewinne das Vertrauen deines ersten Fundtiers"
        case .maehen: "Mäh den langen Rasen – das gibt Heu"
        case .futtern: "Füttere ein Kaninchen"
        case .buersten: "Bürste ein Kaninchen"
        case .impfen: "Lass ein Kaninchen impfen"
        case .foto: "Mach ein schönes Foto"
        case .posten: "Poste ein Foto auf Hoppelgram"
        case .deko: "Stell Deko oder Spielzeug auf"
        case .vermitteln: "Vermittle dein erstes Kaninchen"
        case .ausbau: "Bau die Station aus"
        }
    }

    var how: String {
        switch self {
        case .zaehmen: "Fundtiere sind ängstlich. Leg Futter neben sie (Futter-Werkzeug) oder streichle sie langsam mit der Hand. Hat es einen Wunsch, erfülle ihn – ist der Kreis voll, zieht es ein."
        case .maehen: "Wähle unten „Rasen“ → Mähen und wisch über hohes Gras. Gemähter Rasen wird zu Heu für Regentage und Winter."
        case .futtern: "Tippe ein Kaninchen an und wähle „Füttern“ – oder nimm das Futter-Werkzeug und tippe neben es auf die Wiese."
        case .buersten: "Nimm die Bürste und wisch sanft übers Fell. Gründliche Pflege mit Krallen und Gesundheitscheck gibt es im Pflegeraum."
        case .impfen: "Nur geimpfte Kaninchen dürfen in ein neues Zuhause. Öffne die Dorfkarte und geh zu Dr. Wagner in die Praxis."
        case .foto: "Wähle die Kamera und tippe auf ein Kaninchen. Glückliche, gepflegte Kaninchen in schöner Umgebung geben mehr Sterne."
        case .posten: "Öffne Hoppelgram und teile dein Foto. Je schöner das Foto, desto mehr Menschen melden sich für eine Adoption."
        case .deko: "Kauf in der Tierhandlung Deko oder Spielzeug und stell es mit „Gestalten“ auf. Spielzeug macht glücklich, Gemütlichkeit lockt seltene Gäste."
        case .vermitteln: "Ist ein Kaninchen satt, glücklich, gepflegt, gesund und geimpft, bekommt es ein Haus-Schild. Unter „Vermittlung“ wartet ein passender Mensch."
        case .ausbau: "Im Baumarkt auf der Dorfkarte baust du Gehege, Heuboden, Innengehege und mehr."
        }
    }

    var symbol: String {
        switch self {
        case .zaehmen: "heart.fill"
        case .maehen: "scissors"
        case .futtern: "carrot.fill"
        case .buersten: "comb.fill"
        case .impfen: "syringe.fill"
        case .foto: "camera.fill"
        case .posten: "photo.on.rectangle.angled"
        case .deko: "teddybear.fill"
        case .vermitteln: "house.and.flag.fill"
        case .ausbau: "hammer.fill"
        }
    }

    var button: (String, Action) {
        switch self {
        case .zaehmen: ("Hand nehmen", .hand)
        case .maehen: ("Mäher nehmen", .mower)
        case .futtern: ("Futter nehmen", .food)
        case .buersten: ("Bürste nehmen", .brush)
        case .impfen: ("Zur Dorfkarte", .map)
        case .foto: ("Kamera nehmen", .camera)
        case .posten: ("Hoppelgram öffnen", .hoppelgram)
        case .deko: ("Zur Tierhandlung", .shop)
        case .vermitteln: ("Vermittlung öffnen", .adoption)
        case .ausbau: ("Zur Dorfkarte", .map)
        }
    }

    var reward: Int { [10, 10, 10, 15, 15, 15, 20, 20, 40, 40][rawValue] }

    func matches(_ e: QuestEvent) -> Bool {
        switch (self, e) {
        case (.zaehmen, .zaehmen), (.maehen, .maehen), (.futtern, .futtern), (.foto, .foto),
             (.posten, .posten), (.deko, .deko), (.vermitteln, .vermitteln), (.impfen, .impfen), (.ausbau, .ausbau):
            return true
        case (.buersten, .buersten): return true
        default: return false
        }
    }
}

extension GardenGame {
    /// Aktueller Schritt des Leitfadens – nil, wenn alles geschafft oder ausgeblendet ist.
    var guideStep: GuideStep? {
        guard !isDemo, save.guideHidden != true else { return nil }
        return GuideStep(rawValue: save.guide ?? 0)
    }

    /// Wird bei jedem Spiel-Ereignis aufgerufen.
    func advanceGuide(_ event: QuestEvent) {
        guard let step = guideStep, step.matches(event) else { return }
        completeGuideStep(step)
    }

    /// Schritte, die in alten Spielständen längst erledigt sind, werden still übersprungen.
    func skipFinishedGuideSteps() {
        guard var step = guideStep else { return }
        while alreadyDone(step), let next = GuideStep(rawValue: step.rawValue + 1) {
            save.guide = next.rawValue
            step = next
        }
        if alreadyDone(step), step == GuideStep.allCases.last { save.guide = GuideStep.allCases.count }
    }

    private func alreadyDone(_ step: GuideStep) -> Bool {
        switch step {
        case .zaehmen: residents.count > 0 || (save.adoptions?.isEmpty == false)
        case .vermitteln: save.adoptions?.isEmpty == false
        case .ausbau: !(save.upgrades ?? [:]).isEmpty
        case .posten: save.posts?.isEmpty == false
        case .impfen: save.rabbits.contains { $0.vaccinated == true }
        case .deko: !save.decor.isEmpty
        default: false
        }
    }

    private func completeGuideStep(_ step: GuideStep) {
        inventory.sterne += step.reward
        gainXP(10 + step.rawValue * 3)
        save.guide = step.rawValue + 1
        notify.notificationOccurred(.success)
        if let next = GuideStep(rawValue: step.rawValue + 1) {
            showBanner("Geschafft! +\(step.reward) ★ – Nächster Schritt: \(next.title)", symbol: "checkmark.seal.fill", duration: 5)
        } else {
            showBanner("Leitfaden komplett! Du leitest jetzt eine richtige Auffangstation 🐰 +\(step.reward) ★", symbol: "rosette", duration: 7)
        }
        skipFinishedGuideSteps()
        hudTick &+= 1
    }

    func hideGuide(_ hidden: Bool) {
        save.guideHidden = hidden ? true : nil
        hudTick &+= 1
    }
}

/// Kompakte Karte „Nächster Schritt“ unter der Stationsleiste – antippen klappt die Erklärung auf.
struct GuideCard: View {
    let game: GardenGame
    let perform: (GuideStep.Action) -> Void
    @State private var expanded = false

    var body: some View {
        let _ = game.hudTick
        if let step = game.guideStep {
            VStack(alignment: .leading, spacing: 8) {
                Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: step.symbol)
                            .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(MTheme.carrot.gradient, in: .circle)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Schritt \(step.rawValue + 1) von \(GuideStep.allCases.count) · +\(step.reward) ★")
                                .font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                            Text(step.title).font(.footnote.weight(.semibold))
                                .lineLimit(expanded ? 3 : 1).minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: expanded ? "chevron.up" : "questionmark.circle")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                if expanded {
                    Text(step.how).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button(step.button.0) { perform(step.button.1); expanded = false }
                            .buttonStyle(.glassProminent).tint(MTheme.carrot)
                        Spacer()
                        Button("Ausblenden") { game.hideGuide(true) }
                            .font(.caption).foregroundStyle(.secondary).buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .glassEffect(.regular.tint(.white.opacity(0.2)), in: .rect(cornerRadius: 18))
            .accessibilityElement(children: .contain)
        }
    }
}
