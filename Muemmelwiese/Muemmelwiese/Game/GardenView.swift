import SwiftUI
import UniformTypeIdentifiers

/// Mümmelwiese: ein Kaninchen-Spiel auf einer lebendigen Wiese.
///
/// Kaninchen hoppeln zufällig zu Besuch – gewöhnlich, selten, super selten oder legendär.
/// Mit Futter und vorsichtigem Streicheln fassen sie Vertrauen und ziehen ein.
/// Glückliche Kaninchen bringen Sterne; dafür gibt es Deko und größere Zuhause,
/// und je gemütlicher die Wiese, desto seltener die Gäste.
struct GardenView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var game = GardenGame()
    @State private var dragging = false
    @State private var showsAlbum = GardenDemo.isActive && GardenDemo.screen == "album"
    @State private var showsShop = GardenDemo.isActive && GardenDemo.screen == "shop"
    @State private var renamingID: UUID?
    @State private var newName = ""
    @State private var exporting = false
    @State private var exportDocument = SaveDocument(data: Data())
    @State private var importing = false
    @State private var confirmNewGame = false
    @State private var landscape = false
    @State private var showsStation = GardenDemo.isActive && GardenDemo.screen == "station"
    @State private var showsAdoption = GardenDemo.isActive && GardenDemo.screen == "adoption"
    @State private var showsHoppelgram = false
    @State private var showsMap = GardenDemo.isActive && GardenDemo.screen == "map"
    @State private var showsCarePlan = GardenDemo.isActive && GardenDemo.screen == "careplan"
    @State private var showsBaumarkt = false
    /// Zen-Modus: alles ausgeblendet außer der Wiese
    @State private var zen = false
    @State private var showsEvent = GardenDemo.isActive && GardenDemo.screen == "event"
    /// Faltbares iPhone aufgeklappt (Innendisplay ~4:3): Bedienung links und rechts vom Falz.
    @State private var unfolded = false
    /// Zwischenraum über dem Falz – hier liegt kein Knopf und kein Text.
    private let hingeGutter: CGFloat = 32
    @State private var showsSplash = !GardenDemo.isActive

    var body: some View {
        ZStack {
            // Feste, niedrige Bildrate statt 120 Hz ProMotion – spart den meisten Strom.
            TimelineView(.animation(minimumInterval: 1 / Double(game.frameRate), paused: scenePhase != .active || game.coverDepth > 0)) { timeline in
                Canvas(opaque: true) { ctx, size in
                    GardenRenderer.draw(game, in: &ctx, size: size,
                                        time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !dragging {
                            dragging = true
                            game.touchBegan(value.startLocation)
                        }
                        game.touchMoved(value.location)
                    }
                    .onEnded { value in
                        dragging = false
                        game.touchEnded(value.location)
                    }
            )
            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                game.size = $0
                // Zwei Hälften nur, wenn wirklich Platz dafür ist: breit genug (≥ 720 pt) und nicht hochkant.
                // Hochkant (z. B. iPad oder Foldable gedreht) gibt es das normale Hochformat in der Mitte.
                let w = $0.width, h = $0.height
                unfolded = w >= 720 && h >= 500 && w >= h * 0.9 && w <= h * 1.6
                landscape = !unfolded && w > h * 1.15
                game.unfolded = unfolded
            }
            .ignoresSafeArea()
            .accessibilityLabel("Mümmelwiese mit \(game.residents.count) Kaninchen")

            // Zen-Modus: nur die Wiese und ein kleiner Knopf zum Zurückkehren
            if zen { zenButton } else { hud }

            if showsSplash {
                SplashView()
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
                    .task {
                        try? await Task.sleep(for: .seconds(1.6))
                        withAnimation(.easeInOut(duration: 0.6)) { showsSplash = false }
                    }
            }
        }
        .preferredColorScheme(.light)
        .statusBarHidden()
        .task { await game.run() }
        .task { if !GardenDemo.isActive { await RealWeather.shared.refresh() } }
        .onAppear {
            // Screenshots im Querformat
            if GardenDemo.isActive, GardenDemo.screen == "landscape",
               let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
            }
        }
        .onChange(of: zen) { _, on in SoundScape.shared.setZen(on) }
        .task { SoundScape.shared.refreshRunning() }
        .onChange(of: scenePhase) { _, phase in
            game.isActive = phase == .active
            SoundScape.shared.setActive(phase == .active)
            if phase == .background { game.prepareForBackground() } else if phase != .active { game.persist() }
            if phase == .active { Task { await RealWeather.shared.refresh() } }
        }
        .sensoryFeedback(.selection, trigger: game.tool)
        .sheet(isPresented: $showsAlbum) { GardenAlbum(game: game).presentationSizing(.form) }
        .sheet(isPresented: $showsShop) { GardenShop(game: game, mode: .tierhandlung).presentationSizing(.form) }
        .sheet(isPresented: $showsStation) { StationSheet(game: game).presentationSizing(.form) }
        .sheet(isPresented: $showsAdoption) { AdoptionSheet(game: game).presentationSizing(.form) }
        .sheet(isPresented: $showsHoppelgram) { HoppelgramSheet(game: game).presentationSizing(.form) }
        .sheet(isPresented: $showsCarePlan) { CarePlanSheet(game: game).presentationSizing(.form) }
        .sheet(isPresented: $showsEvent) { EventSheet(game: game).presentationSizing(.form) }
        .fullScreenCover(isPresented: $showsMap) { TownMapView(game: game) }
        .fullScreenCover(isPresented: Binding(get: { game.showsIndoorRoom }, set: { game.showsIndoorRoom = $0 })) { IndoorRoomView(game: game) }
        .fullScreenCover(isPresented: Binding(get: { game.showsParcours }, set: { game.showsParcours = $0 })) { ParcoursView(game: game) }
        .fullScreenCover(isPresented: Binding(get: { game.showsConservatory }, set: { game.showsConservatory = $0 })) { ConservatoryView(game: game) }
        .sheet(isPresented: Binding(get: { game.showsHouseMenu }, set: { game.showsHouseMenu = $0 })) {
            HouseMenuSheet(game: game) { showsBaumarkt = true }
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsBaumarkt) { GardenShop(game: game, mode: .baumarkt).presentationSizing(.form) }
        .confirmationDialog("Was soll hier wachsen?", isPresented: Binding(get: { game.plantingSlot != nil }, set: { if !$0 { game.plantingSlot = nil } }),
                            titleVisibility: .visible) {
            ForEach(GardenCrop.all) { kind in
                Button(GardenCrop.note(kind)) { if let slot = game.plantingSlot { game.plant(kind, in: slot) } }
            }
            Button("Abbrechen", role: .cancel) { game.plantingSlot = nil }
        } message: {
            Text(game.season == .winter ? "Im Winter wächst draußen nichts – mit Wintergarten langsam. Gießen verdoppelt das Tempo, Schnecken bitte umsetzen."
                 : "Gießen verdoppelt das Tempo und bringt eine Extra-Ernte. Bei Regen und nachts kommen Schnecken – antippen zum Umsetzen.")
        }
        .sheet(item: Binding(get: { game.photoResult }, set: { game.photoResult = $0 })) { photo in
            PhotoSheet(game: game, photo: photo).presentationSizing(.form)
        }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "Mümmelwiese \(Date.now.formatted(.dateTime.day().month().year()))") { result in
            if case .success = result { game.showBanner("In Dateien gesichert", symbol: "checkmark.circle.fill", duration: 3) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { _ = game.load(from: url) }
        }
        .alert("Neues Spiel beginnen?", isPresented: $confirmNewGame) {
            Button("Neu beginnen", role: .destructive) { game.newGame() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Deine Wiese und alle Kaninchen werden ersetzt. Sichere den Spielstand vorher in Dateien, wenn du ihn behalten möchtest.")
        }
        .alert("Wie soll es heißen?", isPresented: Binding(get: { renamingID != nil }, set: { if !$0 { renamingID = nil } })) {
            TextField("Name", text: $newName)
            Button("Sichern") { if let id = renamingID { game.rename(id, to: newName) } }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    // MARK: - Oberfläche

    private var hud: some View {
        hudContent
            // Die Bedienung ist immer genau so breit wie der Bildschirm – ein zu breites Element kann
            // die ganze Ansicht nicht mehr seitlich verschieben oder abschneiden.
            .containerRelativeFrame([.horizontal, .vertical])
    }

    private var hudContent: some View {
        Group {
            if unfolded {
                // Aufgeklappt: zwei gleich breite Hälften, der Spalt dazwischen liegt genau auf dem Falz.
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: hingeGutter) {
                        topBar.frame(maxWidth: .infinity)
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                stationBar
                                albumButton
                            }
                            guideCard
                            bannerView
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom, spacing: hingeGutter) {
                        VStack(spacing: 10) { panels }
                            .frame(maxWidth: .infinity, alignment: .bottom)
                        toolbar(vertical: false)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 14)
            } else if landscape {
                // Querformat: Infos links, Werkzeuge senkrecht am rechten Rand, Wiese in voller Breite.
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        topBar
                        stationBar
                        guideCard
                        bannerView
                        Spacer(minLength: 0)
                        panels
                    }
                    .frame(maxWidth: 430, alignment: .leading)
                    Spacer(minLength: 0)
                    toolbar(vertical: true)
                        .frame(width: 70)
                        .frame(maxHeight: .infinity, alignment: .center)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 10) {
                    topBar
                    stationBar
                    guideCard
                    bannerView
                    Spacer(minLength: 0)
                    panels
                    toolbar(vertical: false)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .frame(maxWidth: 560)
            }
        }
        .animation(.spring(duration: 0.35), value: game.banner)
        .animation(.spring(duration: 0.35), value: game.selectedID)
        .animation(.spring(duration: 0.3), value: game.tool)
    }

    /// Wetter von draußen und Jahreszeit
    private var weatherChip: some View {
        let isDay = game.daylight > 0.4
        return HStack(spacing: 6) {
            if let kind = game.weatherKind {
                Image(systemName: kind.symbol(isDay: isDay)).symbolRenderingMode(.multicolor)
                if let t = game.temperature { Text("\(Int(t.rounded()))°").monospacedDigit() }
                // Bei einem Fest wird es in der Leiste eng – dann nur Symbol und Temperatur.
                if game.activeEvent == nil { Text(kind.title).foregroundStyle(.secondary) }
            }
            if game.activeEvent == nil || game.weatherKind == nil {
                Image(systemName: game.season.symbol).foregroundStyle(MTheme.leaf)
                    .accessibilityLabel(game.season.title)
            }
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 10).frame(height: 36)
        .linen(in: .capsule)
        .accessibilityElement(children: .combine)
    }

    /// Station: Level, Wetter, Aufgaben, Vermittlung, Hoppelgram.
    private var stationBar: some View {
        let _ = game.hudTick
        return HStack(spacing: 6) {
            Button { showsStation = true } label: {
                LevelBadge(level: game.level, progress: Double(game.xp) / Double(max(game.xpForNext, 1)))
            }
            .buttonStyle(.plain)
            .linen(in: .circle)
            weatherChip.layoutPriority(-1)   // gibt als Erstes Platz ab
            Spacer(minLength: 0)
            if let event = game.activeEvent {
                Button { showsEvent = true } label: {
                    HStack(spacing: 4) {
                        EventTokenPortrait(event: event, size: 22)
                        Text("\(game.eventTokens(event))").font(.caption.weight(.semibold)).monospacedDigit()
                    }
                    .padding(.horizontal, 8).frame(height: 36)
                }
                .buttonStyle(.plain)
                .linen(in: .capsule)
                .overlay(alignment: .topTrailing) {
                    if game.adventDay.map({ !game.adventOpened($0) }) ?? false {
                        Circle().fill(MTheme.carrotDeep).frame(width: 8, height: 8).offset(x: 3, y: -3).allowsHitTesting(false)
                    }
                }
                .accessibilityLabel("\(event.title): \(game.eventTokens(event)) \(event.token)")
            }
            CountButton(symbol: "checklist", count: game.claimableQuests, label: "Aufgaben") { showsStation = true }
            CountButton(symbol: "envelope.fill", count: game.adopters.count, label: "Vermittlung") { showsAdoption = true }
            CountButton(symbol: "list.clipboard.fill", count: game.urgentCount, label: "Pflegeplan") { showsCarePlan = true }
        }
    }

    /// Leitfaden „Erste Schritte“ – nur solange keine Kaninchen-Karte offen ist, damit es nicht zu voll wird.
    @ViewBuilder private var guideCard: some View {
        if game.selectedID == nil, game.tool != .gestalten {
            GuideCard(game: game) { action in
                switch action {
                case .hand: game.tool = .hand
                case .mower: game.tool = .maeher
                case .food: game.tool = .futter
                case .brush: game.tool = .buerste
                case .camera: game.tool = .foto
                case .map: showsMap = true
                case .hoppelgram: showsHoppelgram = true
                case .shop: showsShop = true
                case .adoption: showsAdoption = true
                }
            }
        }
    }

    /// Im Zen-Modus bleibt nur dieser kleine Knopf – oben rechts, halb durchsichtig.
    private var zenButton: some View {
        VStack {
            HStack {
                Spacer()
                Button { withAnimation(.easeInOut(duration: 0.35)) { zen = false } } label: {
                    Image(systemName: "leaf.fill").font(.footnote.weight(.semibold)).frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .linen(in: .circle)
                .opacity(0.8)
                .accessibilityLabel("Zen-Modus beenden")
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .transition(.opacity)
    }

    @ViewBuilder private var bannerView: some View {
        if let banner = game.banner {
            Label(banner.text, systemImage: banner.symbol)
                .font(.footnote.weight(.medium))
                .imageScale(.small)
                .lineLimit(2)
                .minimumScaleFactor(0.9)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .linen(in: .rect(cornerRadius: 14))
                .transition(.move(edge: .top).combined(with: .opacity))
                .id(banner.id)
        }
    }

    @ViewBuilder private var panels: some View {
        if game.tool == .gestalten {
            decorBar.transition(.move(edge: .bottom).combined(with: .opacity))
        } else if let rabbit = selectedRabbit {
            RabbitCard(rabbit: rabbit, game: game, compact: landscape) {
                newName = rabbit.name
                renamingID = rabbit.id
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(rabbit.id)
        }
        if game.tool == .futter { foodPicker.transition(.scale(scale: 0.9).combined(with: .opacity)) }
        if game.tool == .maeher || game.tool == .giesskanne { lawnPicker.transition(.scale(scale: 0.9).combined(with: .opacity)) }
    }

    private var selectedRabbit: GardenRabbit? {
        _ = game.hudTick
        return game.selectedRabbit
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Menu {
                Button { showsMap = true } label: { Label("Dorfkarte Mümmelhausen", systemImage: "map.fill") }
                Button { game.showsParcours = true } label: { Label("Kaninhop-Parcours", systemImage: "figure.run") }
                Button { showsEvent = true } label: { Label(game.activeEvent.map { "Fest: \($0.title)" } ?? "Feste im Jahr", systemImage: "party.popper.fill") }
                if game.save.guideHidden == true, (game.save.guide ?? 0) < GuideStep.allCases.count {
                    Button { game.hideGuide(false) } label: { Label("Erste Schritte einblenden", systemImage: "signpost.right.fill") }
                }
                Button { showsAlbum = true } label: { Label("Mümmel-Album", systemImage: "book.pages.fill") }
                Section {
                    Button { game.saveNow() } label: {
                        Label {
                            Text("Jetzt speichern")
                            Text(game.lastSavedAt.map { "Zuletzt \($0.formatted(date: .omitted, time: .shortened))" }
                                 ?? "Speichert auch automatisch")
                        } icon: { Image(systemName: "square.and.arrow.down.fill") }
                    }
                    Button {
                        exportDocument = SaveDocument(data: game.snapshot())
                        exporting = true
                    } label: { Label("In Dateien sichern …", systemImage: "folder.fill") }
                    Button { importing = true } label: { Label("Spielstand laden …", systemImage: "tray.and.arrow.down.fill") }
                }
                Section {
                    Toggle(isOn: Binding(get: { RealWeather.shared.enabled }, set: { RealWeather.shared.enabled = $0 })) {
                        Label("Wetter von draußen", systemImage: "cloud.sun.fill")
                    }
                    Toggle(isOn: Binding(get: { GardenGame.notificationsEnabled },
                                         set: { GardenGame.notificationsEnabled = $0; if $0 { game.requestNotificationPermission() } })) {
                        Label("Mitteilung bei seltenen Gästen", systemImage: "bell.badge.fill")
                    }
                    Toggle(isOn: Binding(get: { SoundScape.soundsEnabled }, set: { SoundScape.soundsEnabled = $0 })) {
                        Label("Geräusche", systemImage: "speaker.wave.2.fill")
                    }
                    Toggle(isOn: Binding(get: { SoundScape.musicEnabled }, set: { SoundScape.musicEnabled = $0 })) {
                        Label("Musik im Zen-Modus", systemImage: "music.note")
                    }
                }
                Section {
                    Button(role: .destructive) { confirmNewGame = true } label: { Label("Neues Spiel …", systemImage: "arrow.counterclockwise") }
                }
            } label: {
                Image(systemName: "line.3.horizontal").font(.headline).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .linen(in: .circle)
            .accessibilityLabel("Menü: Shop und Spielstand")

            Button {
                game.tool = .hand
                game.selectedID = nil
                withAnimation(.easeInOut(duration: 0.35)) { zen = true }
            } label: {
                Image(systemName: "leaf").font(.headline).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .linen(in: .circle)
            .accessibilityLabel("Zen-Modus: nur die Wiese")

            Spacer(minLength: 0)
            // Passt die volle Leiste nicht, nimmt sie eine engere Fassung – sie wird nie breiter als der Platz.
            ViewThatFits(in: .horizontal) {
                inventoryBar(spacing: 8, font: .subheadline, padding: 16)
                inventoryBar(spacing: 6, font: .footnote, padding: 12)
                inventoryBar(spacing: 4, font: .caption, padding: 8)
            }
            .layoutPriority(1)
            .animation(.snappy, value: game.inventory)
            Spacer(minLength: 0)

            // Aufgeklappt sitzt das Album rechts vom Falz neben dem Wetter.
            if !unfolded { albumButton }
        }
        .padding(.top, 8)
    }

    /// Vorrat: Futter und Sterne mit ganzen Zahlen in einer Leinen-Kapsel.
    private func inventoryBar(spacing: CGFloat, font: Font, padding: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(game.availableFoods.filter { !$0.isSnack }) { kind in
                HStack(spacing: 2) {
                    Image(systemName: kind.symbol).foregroundStyle(kind.tint).shadow(color: .black.opacity(0.35), radius: 0.6, y: 0.6)
                    Text("\(game.inventory[kind])").monospacedDigit().contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(game.inventory[kind]) \(kind.title)")
            }
            HStack(spacing: 2) {
                Image(systemName: "star.fill").foregroundStyle(Color(hex: 0xE3A000)).shadow(color: .black.opacity(0.35), radius: 0.6, y: 0.6)
                Text("\(game.inventory.sterne)").monospacedDigit().contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(game.inventory.sterne) Sterne")
        }
        .font(font.weight(.semibold))
        .imageScale(.small)
        .foregroundStyle(MTheme.ink)
        .lineLimit(1)
        .fixedSize()                     // Zahlen nie abschneiden – ViewThatFits wählt die passende Größe
        .padding(.horizontal, padding).frame(height: 44)
        .linen(in: .capsule)
    }

    /// Dorfkarte: Tierhandlung, Baumarkt, Tierarzt, Edith, Feld und Marktplatz
    private var albumButton: some View {
        Button { showsMap = true } label: {
            Image(systemName: "map.fill").font(.headline).frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .linen(in: .circle)
        .accessibilityLabel("Dorfkarte")
    }

    private var foodPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
            ForEach(game.availableFoods) { kind in
                Button { game.foodChoice = kind } label: {
                    Label("\(kind.title) · \(game.inventory[kind])", systemImage: kind.symbol)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).frame(height: 36)
                }
                .buttonStyle(.plain)
                .linen(in: .capsule, active: game.foodChoice == kind)
            }
        }
        .padding(.horizontal, 2)
        }
        .scrollClipDisabled()
    }

    /// Gestalten: gekaufte Deko auswählen und auf die Wiese tippen, Aufgestelltes verschieben oder einpacken.
    /// Gestalten: gut lesbares Feld auf hellem Grund – Deko wählen, auf die Wiese tippen, Aufgestelltes verschieben oder einpacken.
    private var decorBar: some View {
        let _ = game.hudTick
        let stock = DecorKind.allCases.filter { game.save.stock($0) > 0 }
        let selected = game.selectedDecorID.flatMap { id in game.save.decor.first { $0.id == id } }
        let ink = Color(hex: 0x2A2118)
        return VStack(alignment: .leading, spacing: 12) {
            // Kopfzeile
            HStack(spacing: 8) {
                Label("Gestalten", systemImage: "paintbrush.fill")
                    .font(.headline).foregroundStyle(ink)
                Spacer(minLength: 0)
                Label("\(game.cozy)", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold)).foregroundStyle(MTheme.leaf)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(MTheme.leaf.opacity(0.12), in: .capsule)
                    .accessibilityLabel("Gemütlichkeit \(game.cozy)")
                Button { showsShop = true } label: {
                    Label("Deko kaufen", systemImage: "bag.fill").font(.footnote.weight(.semibold))
                }
                .buttonStyle(.borderedProminent).tint(MTheme.carrotDeep).controlSize(.small)
            }

            // Auswahl oder Anleitung
            if let selected {
                HStack(spacing: 12) {
                    DecorPortrait(kind: selected.kind, size: 44)
                        .background(Circle().fill(MTheme.leaf.opacity(0.12)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selected.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                        Text("Mit dem Finger ziehen, um es zu verschieben").font(.caption).foregroundStyle(ink.opacity(0.65))
                    }
                    Spacer(minLength: 0)
                    Button { game.packAway(selected.id) } label: {
                        Label("Einpacken", systemImage: "shippingbox.fill").font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.bordered).tint(ink).controlSize(.small)
                    Button { game.selectedDecorID = nil } label: { Image(systemName: "checkmark").font(.footnote.weight(.semibold)) }
                        .buttonStyle(.borderedProminent).tint(MTheme.leaf).controlSize(.small)
                        .accessibilityLabel("Fertig")
                }
                .padding(10)
                .background(.white, in: .rect(cornerRadius: 14))
            } else {
                HStack(spacing: 8) {
                    Image(systemName: game.placing == nil ? "hand.point.up.left.fill" : "hand.tap.fill")
                        .foregroundStyle(MTheme.carrot)
                    Text(stock.isEmpty ? "Noch keine Deko auf Lager – kauf welche oder zieh Aufgestelltes an einen neuen Platz."
                         : (game.placing.map { "Tipp auf die Wiese, um \($0.title) aufzustellen." }
                            ?? "Wähle unten eine Deko – oder tipp Aufgestelltes an, um es zu verschieben."))
                        .font(.subheadline).foregroundStyle(ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Lager als Kacheln
            if !stock.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(stock) { kind in
                            let active = game.placing == kind
                            Button {
                                game.placing = active ? nil : kind
                                game.selectedDecorID = nil
                            } label: {
                                VStack(spacing: 4) {
                                    DecorPortrait(kind: kind, size: 46)
                                    Text(kind.title).font(.caption.weight(.semibold)).foregroundStyle(ink)
                                        .lineLimit(1).minimumScaleFactor(0.75)
                                    Text("\(game.save.stock(kind))× auf Lager").font(.caption2).foregroundStyle(ink.opacity(0.6))
                                }
                                .frame(width: 86, height: 100)
                                .background(.white, in: .rect(cornerRadius: 14))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 14)
                                        .strokeBorder(active ? MTheme.leaf : ink.opacity(0.1), lineWidth: active ? 3 : 1)
                                }
                                .overlay(alignment: .topTrailing) {
                                    if active {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(MTheme.leaf).padding(5)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 24).fill(Color(hex: 0xFBF6EC).opacity(0.97))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        }
        .environment(\.colorScheme, .light)
    }

    private func toolbar(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return Group {
            layout {
                // Mähen und Gießen teilen sich den Platz „Rasen“ (Umschalter darüber).
                ForEach([GardenTool.hand, .buerste, .maeher, .futter, .foto, .gestalten]) { tool in
                    let isLawn = tool == .maeher
                    let active = isLawn ? (game.tool == .maeher || game.tool == .giesskanne) : game.tool == tool
                    Button { select(isLawn && active ? game.tool : tool) } label: {
                        VStack(spacing: 4) {
                            Image(systemName: isLawn && game.tool == .giesskanne ? GardenTool.giesskanne.symbol : tool.symbol)
                                .font(.system(size: 18, weight: .semibold))
                            // Beschriftung bleibt immer innerhalb der Form (schrumpft bei Bedarf)
                            Text(isLawn ? "Rasen" : tool.title)
                                .font(.system(size: 10, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .allowsTightening(true)
                        }
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: vertical ? 46 : 54)
                        .clipShape(.rect(cornerRadius: 16))
                        .foregroundStyle(active ? Color.white : MTheme.ink)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .linen(in: .rect(cornerRadius: 16), active: active)
                    .accessibilityLabel(isLawn ? "Rasen" : tool.title)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
    }

    private var lawnPicker: some View {
        HStack(spacing: 8) {
            ForEach([GardenTool.maeher, .giesskanne]) { tool in
                Button { select(tool) } label: {
                    Label(tool.title, systemImage: tool.symbol)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 16).frame(height: 36)
                }
                .buttonStyle(.plain)
                .linen(in: .capsule, active: game.tool == tool)
            }
        }
    }

    private func select(_ tool: GardenTool) {
        game.tool = tool
        if tool != .gestalten { game.placing = nil; game.selectedDecorID = nil }
        switch tool {
        case .hand: game.showBanner("Tippen zum Ansehen, wischen zum Streicheln", symbol: "hand.point.up.left.fill", duration: 2.5)
        case .buerste: game.showBanner("Sanft übers Fell wischen – Angoras und Löwenköpfe brauchen besonders viel Pflege", symbol: "comb.fill", duration: 3)
        case .maeher: game.showBanner("Über den Rasen wischen – gibt Heu", symbol: "scissors", duration: 2.5)
        case .giesskanne: game.showBanner("Nasser Rasen und Möhren wachsen doppelt so schnell", symbol: "drop.fill", duration: 2.5)
        case .futter: game.showBanner("Tippen legt Futter auf den Rasen", symbol: "carrot.fill", duration: 2.5)
        case .foto: game.showBanner("Tipp auf einen Schützling – Luftsprünge und Dämmerlicht geben die besten Fotos", symbol: "camera.fill", duration: 3)
        case .gestalten: game.showBanner("Gemütlichkeit \(game.cozy) – lockt seltenere Gäste", symbol: "sparkles", duration: 3)
        }
    }
}

// MARK: - Seltenheit

struct RarityBadge: View {
    let rarity: Rarity

    var body: some View {
        // Ruhiges Schild: Farbpunkt für die Stufe, Text in Tinte, nie umgebrochen
        HStack(spacing: 4) {
            Circle().fill(rarity.color).frame(width: 8, height: 8)
            Text(rarity.title)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(MTheme.ink)
        .lineLimit(1).fixedSize()
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(MTheme.linenRaised, in: .capsule)
        .overlay {
            if rarity == .legendaer { Capsule().stroke(rarity.color.opacity(0.7), lineWidth: 1) }
        }
    }
}

// MARK: - Karte eines Kaninchens

private struct RabbitCard: View {
    let rabbit: GardenRabbit
    let game: GardenGame
    var compact = false
    var onRename: () -> Void
    @State private var confirmKeep = false
    @State private var showsCare = false

    private var careHint: String {
        if rabbit.illnessFound == true, let ill = rabbit.illness { return ill.title }
        if rabbit.clawValue >= 60 { return "Krallen lang" }
        if rabbit.teethValue >= 60 { return "Zähne prüfen" }
        return "Check fällig"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if rabbit.isVisitor, let wish = rabbit.wish {
                let done = rabbit.wishFulfilled == true
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: done ? "checkmark.seal.fill" : wish.symbol)
                        .font(.title3).foregroundStyle(done ? MTheme.leaf : MTheme.carrot).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(done ? "Wunsch erfüllt" : "Wunsch: \(wish.text)").font(.subheadline.weight(.semibold))
                        Text(done ? "Jetzt noch etwas Vertrauen – dann zieht es ein." : wish.hint)
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((done ? MTheme.leaf : MTheme.carrot).opacity(0.12), in: .rect(cornerRadius: 14))
            }

            // Bedürfnisse auf einen Blick
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                if rabbit.isVisitor {
                    NeedTile(title: "Vertrauen", symbol: "heart.fill", value: rabbit.trust / 100, good: rabbit.trust >= 60)
                }
                NeedTile(title: "Satt", symbol: "fork.knife", value: rabbit.hunger / 100, good: rabbit.hunger >= 55)
                NeedTile(title: "Laune", symbol: "face.smiling", value: rabbit.mood / 100, good: rabbit.mood >= 60)
                if !rabbit.isVisitor {
                    NeedTile(title: "Energie", symbol: "bolt.fill", value: rabbit.energy / 100, good: rabbit.energy >= 25)
                }
                NeedTile(title: "Fell", symbol: "comb.fill", value: rabbit.coatValue / 100, good: rabbit.coatValue >= 50)
                NeedTile(title: "Krallen", symbol: "scissors", value: 1 - rabbit.clawValue / 100, good: rabbit.clawValue < 60)
                NeedTile(title: "Zähne", symbol: "mouth.fill", value: 1 - rabbit.teethValue / 100, good: rabbit.teethValue < 60)
            }

            // Wichtigstes Bedürfnis oder Status
            Group {
                // Der Wunsch steht schon oben im eigenen Kasten – hier nicht doppelt zeigen.
                if let need = game.needs(of: rabbit).first(where: { !(rabbit.hasOpenWish && $0.title.hasPrefix("Wunsch")) }) {
                    Label { Text("\(Text(need.title).fontWeight(.semibold)) – \(need.how)") } icon: {
                        Image(systemName: need.symbol).foregroundStyle(need.urgent ? MTheme.carrotDeep : MTheme.inkMuted)
                    }
                    .foregroundStyle(MTheme.ink)
                } else {
                    Label(rabbit.isReady ? "Vermittlungsbereit – zeig es auf Hoppelgram" : "Alles bestens",
                          systemImage: rabbit.isReady ? "house.and.flag.fill" : "checkmark.seal.fill")
                        .foregroundStyle(MTheme.leaf)
                }
            }
            .font(.footnote)
            .lineLimit(2)

            // Aktionen
            HStack(spacing: 8) {
                Menu {
                    ForEach(game.availableFoods) { kind in
                        Button { game.feed(rabbit.id, kind: kind) } label: {
                            Label("\(kind.title) (\(game.inventory[kind]))", systemImage: kind.symbol)
                        }
                        .disabled(game.inventory[kind] == 0)
                    }
                } label: {
                    ActionTile(title: "Füttern", symbol: "fork.knife", tint: MTheme.carrot)
                }
                .buttonStyle(.plain)
                Button { showsCare = true } label: {
                    ActionTile(title: "Pflegeraum", symbol: "cross.case.fill", tint: MTheme.leaf,
                               badge: rabbit.isHealthy && rabbit.illnessFound != true ? nil : careHint)
                }
                .buttonStyle(.plain)
                Button { game.takePhoto(of: rabbit.id) } label: {
                    ActionTile(title: "Foto", symbol: "camera.fill", tint: Color(hex: 0x3F8FE0))
                }
                .buttonStyle(.plain)
                if !rabbit.isVisitor {
                    Button { confirmKeep = true } label: {
                        ActionTile(title: rabbit.isKept ? "Freigeben" : "Behalten",
                                   symbol: rabbit.isKept ? "arrow.uturn.left" : "heart.fill", tint: Color(hex: 0xE84A6F))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .linen(in: .rect(cornerRadius: 26))
        .fullScreenCover(isPresented: $showsCare) { CareRoomView(game: game, rabbitID: rabbit.id) }
        .confirmationDialog(rabbit.isKept ? "\(rabbit.name) wieder zur Vermittlung freigeben?" : "\(rabbit.name) für immer behalten?",
                            isPresented: $confirmKeep, titleVisibility: .visible) {
            Button(rabbit.isKept ? "Zur Vermittlung freigeben" : "Für immer behalten") { game.setKept(rabbit.id, !rabbit.isKept) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(rabbit.isKept ? "Es zieht zurück in die Station und kann vermittelt werden."
                 : "Es zieht in dein eigenes Gehege (\(game.keptRabbits.count)/\(game.keepCapacity) belegt), wird nicht vermittelt, bringt doppelt Sterne und beruhigt Neuankömmlinge.")
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            RabbitPortrait(look: rabbit.look, size: 60)
                .background(Circle().fill(rabbit.rarity.color.opacity(rabbit.rarity == .gewoehnlich ? 0.16 : 0.3)))
                .overlay(Circle().strokeBorder(rabbit.rarity.color.opacity(0.7), lineWidth: rabbit.rarity >= .superSelten ? 2 : 0))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(rabbit.isVisitor ? "Neuankömmling" : rabbit.name).font(MTheme.title(21)).lineLimit(1)
                    if !rabbit.isVisitor {
                        Button(action: onRename) { Image(systemName: "pencil").font(.footnote.weight(.semibold)) }
                            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Umbenennen")
                    }
                }
                HStack(spacing: 6) {
                    RarityBadge(rarity: rabbit.rarity)
                    StatusTag(rabbit: rabbit)
                }
                Text(compact ? rabbit.look.description
                     : "\(rabbit.look.description) · \(rabbit.personality.title)\(rabbit.sportValue >= 1 ? " · Kaninhop \(Int(rabbit.sportValue)) %" : "")")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if !rabbit.isVisitor {
                    HStack(spacing: 2) {
                        ForEach(0..<5) { k in
                            Image(systemName: rabbit.friendship >= Double(k + 1) * 20 - 10 ? "heart.fill" : "heart")
                                .font(.caption2).foregroundStyle(Color(hex: 0xF27A9B))
                        }
                        if let partner = game.partnerName(of: rabbit) {
                            Text("· Partner: \(partner)").font(.caption2.weight(.semibold)).foregroundStyle(Color(hex: 0xE84A6F)).lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            Button { game.selectedID = nil } label: {
                Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Karte schließen")
        }
    }

    private var visitorHint: String {
        if rabbit.rarity == .legendaer { return "Legendär – nur mit viel Geduld und Möhren zu gewinnen. Es bleibt nicht lange." }
        if rabbit.rarity == .superSelten { return "Super selten – Möhren und Löwenzahn wirken am besten." }
        switch rabbit.personality {
        case .schuechtern: return "Schüchtern – leg Futter in die Nähe und warte ab."
        case .verfressen: return "Mit Futter gewinnst du es sofort."
        case .verschmust: return "Ganz sanft streicheln wirkt Wunder."
        default: return "Futter und vorsichtiges Streicheln schaffen Vertrauen. Möhren wirken am stärksten."
        }
    }

    private var status: String {
        if rabbit.hunger < 30 { return "hat Hunger" }
        if rabbit.coatValue < 30 { return "Fell ist verfilzt" }
        if rabbit.energy < 25 { return "ist müde" }
        if rabbit.mood < 30 { return "langweilt sich" }
        if rabbit.mood > 85 { return "ist überglücklich" }
        return "fühlt sich wohl"
    }
}

/// Kleine Kachel für ein Bedürfnis: Symbol, Name, Balken – grün wenn gut, orange wenn nicht.
private struct NeedTile: View {
    let title: String
    let symbol: String
    let value: Double
    let good: Bool

    var body: some View {
        let tint = good ? MTheme.leaf : Color(hex: 0xE0782E)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.caption2.weight(.semibold)).foregroundStyle(tint)
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 0)
                if !good { Image(systemName: "exclamationmark").font(.caption2.weight(.semibold)).foregroundStyle(tint) }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.black.opacity(0.08))
                    Capsule().fill(tint).frame(width: max(5, g.size.width * min(max(value, 0), 1)))
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, 8).padding(.vertical, 8)
        .background(.white.opacity(0.35), in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(good ? "gut" : "braucht Pflege")
    }
}

/// Aktionsknopf in der Karte.
private struct ActionTile: View {
    let title: String
    let symbol: String
    let tint: Color
    var badge: String? = nil

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.headline).foregroundStyle(tint)
            Text(title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .overlay(alignment: .topTrailing) {
            if badge != nil {
                Circle().fill(Color(hex: 0xE74C3C)).frame(width: 9, height: 9).offset(x: -6, y: 5)
            }
        }
        .contentShape(.rect)
        .linen(in: .rect(cornerRadius: 16))
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
    }
}

private struct StatBar: View {
    let title: String
    let symbol: String
    let value: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.black.opacity(0.1))
                    Capsule().fill(tint)
                        .frame(width: max(6, proxy.size.width * value / 100))
                }
            }
            .frame(height: 7)
            .animation(.smooth, value: Int(value))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int(value)) Prozent")
    }
}

// MARK: - Shop

/// Kleines Bild eines Snacks für den Shop.
struct SnackPortrait: View {
    let kind: GardenFoodKind
    var size: CGFloat = 52

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 52
            ctx.translateBy(x: sz.width / 2, y: sz.height * 0.66)
            ctx.scaleBy(x: s * 1.2, y: s * 1.2)
            GardenRenderer.foodShape(&ctx, kind: kind, seed: 7)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Kleines Bild einer Deko für Shop und Leiste.
struct DecorPortrait: View {
    let kind: DecorKind
    var size: CGFloat = 56

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / (kind.isTree ? 150 : (kind == .teich || kind == .feenring || kind == .tunnel ? 118 : 74))
            ctx.translateBy(x: sz.width / 2, y: sz.height * 0.86)
            ctx.scaleBy(x: s, y: s)
            GardenRenderer.decorShape(&ctx, kind: kind, time: 0, seed: 7)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Kleines Bild eines Zuhauses.
struct HomePortrait: View {
    let style: HomeStyle
    var size: CGFloat = 64

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.15), in: .rect(cornerRadius: 16))
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch style {
        case .holzstall: "house.fill"
        case .cottage: "house.lodge.fill"
        case .pilzhaus: "circle.hexagongrid.fill"
        case .landhaus: "sun.haze.fill"
        case .schloss: "building.columns.fill"
        }
    }

    private var tint: Color {
        switch style {
        case .holzstall: Color(hex: 0xB4503F)
        case .cottage: Color(hex: 0x4F86C6)
        case .pilzhaus: Color(hex: 0xE0392F)
        case .landhaus: Color(hex: 0x4E9A6E)
        case .schloss: Color(hex: 0x5B5FA8)
        }
    }
}

enum ShopMode { case alle, tierhandlung, baumarkt
    var title: String {
        switch self {
        case .alle: "Shop"
        case .tierhandlung: "Tierhandlung „Hoppel & Co.“"
        case .baumarkt: "Baumarkt „Hammer & Heu“"
        }
    }
}

struct GardenShop: View {
    let game: GardenGame
    var mode: ShopMode = .alle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        let stars = game.inventory.sterne
        NavigationStack {
            List {
                Section {
                    HStack {
                        Label("\(stars) Sterne", systemImage: "star.fill")
                            .font(.headline).foregroundStyle(MTheme.star)
                        Spacer()
                        Label("Gemütlichkeit \(game.cozy)", systemImage: "sparkles")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(MTheme.leaf)
                    }
                    OddsRow(odds: Rarity.odds(cozy: game.cozy, lucky: game.save.luckyClover))
                } footer: {
                    Text("Glückliche Kaninchen bringen regelmäßig Sterne – seltene mehr. Je gemütlicher die Wiese, desto seltener die Gäste.")
                }

                if mode != .baumarkt {
                Section {
                    ForEach(GardenFoodKind.allCases.filter { $0.shopBundle != nil && !$0.isSnack }) { kind in
                        let bundle = kind.shopBundle!
                        HStack(spacing: 12) {
                            Image(systemName: kind.symbol)
                                .font(.title2).foregroundStyle(kind.tint)
                                .frame(width: 52, height: 52)
                                .background(kind.tint.opacity(0.14), in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(bundle.amount)× \(kind.title)").font(.headline)
                                Text(kind.shopDetail)
                                    .font(.caption).foregroundStyle(.secondary)
                                Text("Vorrat: \(game.inventory[kind])").font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                            }
                            Spacer()
                            Button("\(bundle.price) ★") { game.buyFood(kind) }
                                .buttonStyle(.glassProminent)
                                .tint(MTheme.carrotDeep)
                                .disabled(stars < bundle.price)
                        }
                    }
                } header: {
                    Text("Futter")
                } footer: {
                    Text(game.season == .winter ? "Im Winter wächst kaum Gras – Heu und Zweige halten deine Kaninchen satt." : "")
                }

                ForEach([true, false], id: \.self) { herbs in
                Section {
                    ForEach(GardenFoodKind.allCases.filter { $0.isSnack && $0.isHerb == herbs }) { kind in
                        let bundle = kind.shopBundle!
                        HStack(spacing: 12) {
                            SnackPortrait(kind: kind, size: 52)
                                .background(kind.tint.opacity(0.14), in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(bundle.amount)× \(kind.title)").font(.headline)
                                Text(kind.shopDetail).font(.caption).foregroundStyle(.secondary)
                                Text("Vorrat: \(game.inventory[kind])").font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                            }
                            Spacer()
                            Button("\(bundle.price) ★") { game.buyFood(kind) }
                                .buttonStyle(.glassProminent)
                                .tint(MTheme.carrotDeep)
                                .disabled(stars < bundle.price)
                        }
                    }
                } header: {
                    Text(herbs ? "Kräuterregal" : "Snacks")
                } footer: {
                    Text(herbs ? "Brennnessel und Ringelblume pflegen das Fell, Kamille und Melisse beruhigen, Pfefferminze hilft bei Bauchweh, Spitzwegerich wärmt von innen."
                         : "Snacks und Kräuter findest du danach beim Füttern und im Pflegeraum als Leckerli. Fundtiere werden damit besonders schnell zutraulich.")
                }
                }

                }

                if mode != .tierhandlung {
                Section {
                    ForEach(StationUpgrade.allCases) { u in
                        let stage = game.stage(u)
                        let next = stage + 1
                        HStack(spacing: 12) {
                            Image(systemName: u.symbol)
                                .font(.title2).foregroundStyle(MTheme.leaf)
                                .frame(width: 52, height: 52)
                                .background(MTheme.leaf.opacity(0.12), in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(u.title).font(.headline)
                                    if u.maxLevel > 1 {
                                        HStack(spacing: 2) {
                                            ForEach(0..<u.maxLevel, id: \.self) { i in
                                                Capsule().fill(i < stage ? MTheme.leaf : Color.secondary.opacity(0.25))
                                                    .frame(width: 10, height: 5)
                                            }
                                        }
                                    }
                                }
                                Text(next <= u.maxLevel ? u.effect(for: next) : u.effect(for: stage))
                                    .font(.caption).foregroundStyle(.secondary)
                                if stage > 0 && next <= u.maxLevel {
                                    Text("Gebaut: Stufe \(stage)").font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                                }
                            }
                            Spacer()
                            if next > u.maxLevel {
                                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(MTheme.leaf)
                            } else if game.level < u.unlockLevel(for: next) {
                                Label("Lv \(u.unlockLevel(for: next))", systemImage: "lock.fill")
                                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            } else {
                                Button("\(u.price(for: next)) ★") { game.build(u) }
                                    .buttonStyle(.glassProminent).tint(MTheme.carrotDeep)
                                    .disabled(stars < u.price(for: next))
                            }
                        }
                    }
                } header: {
                    Text("Station ausbauen")
                } footer: {
                    Text("Ausbauten sieht man auf der Wiese und sie machen die Station gemütlicher.")
                }

                Section("Haus-Stil") {
                    ForEach(HomeStyle.allCases) { style in
                        let owned = game.save.ownedHomes.contains(style)
                        let current = game.save.home == style
                        HStack(spacing: 12) {
                            HomePortrait(style: style, size: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title).font(.headline)
                                Text("Platz für \(style.capacity) Kaninchen · Gemütlichkeit +\(style.cozy)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if current {
                                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(MTheme.leaf)
                            } else if !owned && game.level < style.unlockLevel {
                                Label("Lv \(style.unlockLevel)", systemImage: "lock.fill")
                                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            } else {
                                Button(owned ? "Wählen" : "\(style.price) ★") { game.chooseHome(style) }
                                    .buttonStyle(.glassProminent)
                                    .tint(owned ? MTheme.leaf : MTheme.star)
                                    .disabled(!owned && stars < style.price)
                            }
                        }
                    }
                }

                }

                if mode != .baumarkt {
                ForEach([true, false], id: \.self) { toys in
                Section {
                    ForEach(DecorKind.allCases.filter { $0.isToy == toys && $0.event == nil }) { kind in
                        let owned = game.save.owned(kind)
                        HStack(spacing: 12) {
                            DecorPortrait(kind: kind, size: 52)
                                .background(MTheme.leaf.opacity(0.12), in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(kind.title).font(.headline)
                                Text(kind.detail).font(.caption).foregroundStyle(.secondary)
                                Text("Gemütlichkeit +\(kind.cozy) · \(owned) von \(kind.limit)")
                                    .font(.caption2.weight(.semibold)).foregroundStyle(MTheme.leaf)
                            }
                            Spacer()
                            if game.level < kind.unlockLevel {
                                Label("Lv \(kind.unlockLevel)", systemImage: "lock.fill")
                                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            } else {
                                Button("\(kind.price) ★") {
                                    game.buy(kind)
                                    dismiss()
                                }
                                .buttonStyle(.glassProminent)
                                .tint(MTheme.carrotDeep)
                                .disabled(stars < kind.price || owned >= kind.limit)
                            }
                        }
                    }
                } header: {
                    Text(toys ? "Spielzeug" : "Deko")
                } footer: {
                    if toys { Text("Verspielte Kaninchen toben besonders gern mit Spielzeug – vor allem morgens und abends. Das macht glücklich.") }
                }
                }
                }
            }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }
}

private struct OddsRow: View {
    let odds: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Chance je Besuch").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(Rarity.allCases) { rarity in
                    VStack(spacing: 4) {
                        Image(systemName: rarity.symbol).foregroundStyle(rarity.color)
                        Text(odds[rarity.rawValue], format: .percent.precision(.fractionLength(rarity == .legendaer ? 1 : 0)))
                            .font(.caption.weight(.semibold)).monospacedDigit()
                        Text(rarity.title).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(rarity.color.opacity(0.12), in: .rect(cornerRadius: 10))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Album

private struct GardenAlbum: View {
    let game: GardenGame
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = game.hudTick
        let save = game.save
        let residents = game.residents.sorted { ($0.rarity, $0.joined) > ($1.rarity, $1.joined) }
        NavigationStack {
            List {
                Section {
                    if residents.isEmpty {
                        Text("Noch niemand eingezogen. Warte auf Besuch und gewinne sein Vertrauen.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(residents) { rabbit in
                        HStack(spacing: 12) {
                            RabbitPortrait(look: rabbit.look, size: 52)
                                .background(Circle().fill(rabbit.rarity.color.opacity(0.18)))
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(rabbit.name).font(.headline)
                                    if rabbit.isKept {
                                        Image(systemName: "heart.circle.fill").foregroundStyle(Color(hex: 0xE84A6F))
                                            .accessibilityLabel("für immer behalten")
                                    }
                                    RarityBadge(rarity: rabbit.rarity)
                                }
                                Text("\(rabbit.look.description) · \(rabbit.personality.title)")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text("Auf der Wiese seit \(rabbit.joined.formatted(.relative(presentation: .named)))")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(rabbit.friendship)) %").font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color(hex: 0xF27A9B))
                        }
                        .contentShape(.rect)
                        .onTapGesture {
                            game.tool = .hand
                            game.selectedID = rabbit.id
                            dismiss()
                        }
                    }
                } header: {
                    Text("Schützlinge \(game.stationResidents.count)/\(game.capacity) · eigene \(game.keptRabbits.count)/\(game.keepCapacity)")
                }

                Section {
                    LabeledContent("Kombinationen entdeckt", value: "\(game.combosFound)")
                    if let next = Progression.milestones.first(where: { $0 > game.combosFound }) {
                        let r = Progression.milestoneReward(next)
                        ProgressView(value: Double(game.combosFound), total: Double(next)) {
                            Text("Nächster Meilenstein: \(next) – Belohnung \(r.stars) ★").font(.caption)
                        }
                        .tint(MTheme.carrotDeep)
                    }
                } header: {
                    Text("Sammelbuch")
                } footer: {
                    Text("Jede neue Kombination aus Fellfarbe, Zeichnung und Rasse zählt – über 600 sind möglich.")
                }

                if !game.adoptions.isEmpty {
                    Section("Ehemalige Schützlinge · \(game.adoptions.count) vermittelt") {
                        ForEach(game.adoptions) { rec in
                            HStack(alignment: .top, spacing: 12) {
                                RabbitPortrait(look: rec.look, size: 48)
                                    .background(Circle().fill(rec.rarity.color.opacity(0.15)))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(rec.name) · bei \(rec.family)").font(.subheadline.weight(.semibold))
                                    if Date.now.timeIntervalSince(rec.date) > 3600 {
                                        Text("\(rec.postcard)").font(.footnote).italic()
                                    } else {
                                        Text("Postkarte ist unterwegs …").font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Text(rec.date.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Seltenheit") {
                    ForEach(Rarity.allCases) { rarity in
                        let met = save.metRarities.indices.contains(rarity.rawValue) ? save.metRarities[rarity.rawValue] : 0
                        let living = residents.filter { $0.rarity == rarity }.count
                        HStack {
                            RarityBadge(rarity: rarity)
                            Spacer()
                            Text("\(living) eingezogen · \(met) gesehen")
                                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }

                Section("Entdeckt") {
                    discovered("Fellfarben", all: GardenFur.allCases.map(\.title),
                               found: Set(save.discoveredFurs.map(\.title)))
                    discovered("Zeichnungen", all: GardenPattern.allCases.map(\.title),
                               found: Set(save.discoveredPatterns.map(\.title)))
                    discovered("Rassen", all: GardenBreed.allCases.map(\.title),
                               found: Set(save.discoveredBreeds.map(\.title)))
                    LabeledContent("Besuche bisher", value: "\(save.visitorsSeen)")
                    if save.luckyClover {
                        Label("Glücksklee aktiv – der nächste Besuch wird besonders", systemImage: "sparkles")
                            .foregroundStyle(.green)
                    }
                }

                Section("So geht's") {
                    tip("hare.fill", "Fundtiere kommen in deiner Station an. Futter und sanftes Streicheln gewinnen ihr Vertrauen – bei vollem Kreis ziehen sie ein.")
                    tip("camera.fill", "Päppel sie auf, mach schöne Fotos und poste sie auf Hoppelgram – so finden sich tolle Menschen, die ein Zuhause bieten.")
                    tip("crown.fill", "Es gibt vier Stufen: gewöhnlich, selten, super selten und legendär. Seltene sind scheuer, bringen aber mehr Sterne.")
                    tip("star.fill", "Glückliche Kaninchen sammeln Sterne. Im Shop gibt es dafür Deko und größere Zuhause.")
                    tip("paintbrush.fill", "Mit „Gestalten“ stellst du Deko auf und verschiebst sie. Mehr Gemütlichkeit lockt seltenere Gäste.")
                    tip("leaf.fill", "Langer Rasen ist Futter. Gemäht wird er zu Heu – eine Heuraufe verfüttert es automatisch.")
                    tip("drop.fill", "Gießen lässt Rasen und Möhren doppelt so schnell wachsen. Regen hilft auch.")
                    tip("sun.max.fill", "Löwenzahn pflücken, bevor du mähst. Ein leuchtender Glücksklee lockt besondere Gäste.")
                    tip("moon.stars.fill", "Nachts schlafen die Kaninchen am Zuhause – die Wiese folgt deiner echten Uhr.")
                }
            }
            .navigationTitle("Mümmel-Album")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func discovered(_ title: String, all: [String], found: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(title, value: "\(found.count) / \(all.count)")
            Text(all.map { found.contains($0) ? $0 : "?" }.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: symbol).foregroundStyle(MTheme.carrot)
        }
    }
}

#Preview {
    GardenView()
}


// MARK: - Spielstand als Datei

/// Spielstand für „In Dateien sichern“ (JSON).
struct SaveDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}


// MARK: - Startbildschirm

private struct SplashView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1F3D6B), Color(hex: 0x6A6FA0), Color(hex: 0xF29A6B), Color(hex: 0xFFD48A)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 150, height: 150)
                    .clipShape(.rect(cornerRadius: 34, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 18, y: 10)
                    .scaleEffect(appeared ? 1 : 0.85)
                Text("Mümmelwiese")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFE2A8), Color(hex: 0xFFB65E)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                Text("Deine Kaninchen-Auffangstation")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .opacity(appeared ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(duration: 0.7)) { appeared = true } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Mümmelwiese")
    }
}
