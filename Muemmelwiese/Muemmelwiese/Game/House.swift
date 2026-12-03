import SwiftUI

/// „Dein Haus“: erscheint, wenn man das Haus antippt – alle Räume und Ausbauten an einem Ort.
struct HouseMenuSheet: View {
    let game: GardenGame
    let openBaumarkt: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        NavigationStack {
            List {
                Section {
                    room(title: "Innengehege",
                         detail: game.stage(.innengehege) > 0
                            ? (game.indoorRabbits.isEmpty ? "Wärmelampen, Stroh und Heuraufe – gerade ist niemand drin"
                                                          : "\(game.indoorRabbits.count) wärm\(game.indoorRabbits.count == 1 ? "t" : "en") sich auf")
                            : "Noch nicht gebaut – im Baumarkt erhältlich",
                         symbol: "lightbulb.max.fill",
                         available: game.stage(.innengehege) > 0) { open { game.showsIndoorRoom = true } }
                    room(title: "Wintergarten",
                         detail: game.hasConservatory
                            ? (game.conservatoryRabbits.isEmpty ? "Sonne, Pflanzen und ein Weidenkorb – gerade ist niemand drin"
                                                                : "\(game.conservatoryRabbits.count) sonn\(game.conservatoryRabbits.count == 1 ? "t" : "en") sich")
                            : "Noch nicht gebaut – im Baumarkt oder mit dem Landhaus",
                         symbol: "sun.max.fill",
                         available: game.hasConservatory) { open { game.showsConservatory = true } }
                } header: {
                    Text("Räume")
                }

                Section {
                    room(title: "Station ausbauen", detail: "Gehege, Heuboden, Innengehege, Wintergarten und mehr",
                         symbol: "hammer.fill", available: true) {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openBaumarkt() }
                    }
                } footer: {
                    Text("Haus-Stile wie Landhaus oder Hasenschloss gibt es in der Tierhandlung unter „Haus-Stil“.")
                }
            }
            .navigationTitle(game.save.home.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }

    /// Erst das Menü schließen, dann den Raum öffnen (sonst überlagern sich die Fenster)
    private func open(_ action: @escaping () -> Void) {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: action)
    }

    private func room(title: String, detail: String, symbol: String, available: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(available ? MTheme.carrotDeep : MTheme.inkMuted)
                    .frame(width: 44, height: 44)
                    .background(MTheme.linenRaised, in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(available ? MTheme.ink : MTheme.inkMuted)
                    Text(detail).font(.caption).foregroundStyle(MTheme.inkSecondary)
                }
                Spacer()
                if available { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(MTheme.inkMuted) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!available)
    }
}
