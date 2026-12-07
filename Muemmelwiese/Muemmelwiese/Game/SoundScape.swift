import AVFoundation

/// Geräusche und Musik – komplett live erzeugt, ohne Audiodateien:
/// Vögel am Tag, Grillen in der Nacht, Regen, Mümmeln beim Fressen und im Zen-Modus gezupfte Gitarrentöne.
/// Läuft nur, wenn eingeschaltet, und hält sich an den Lautlos-Schalter (Kategorie „ambient“).
@MainActor
final class SoundScape {
    static let shared = SoundScape()

    static let soundKey = "muemmelwiese.sounds"
    static let musicKey = "muemmelwiese.music"
    static var soundsEnabled: Bool {
        get { UserDefaults.standard.object(forKey: soundKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: soundKey); shared.refreshRunning() }
    }
    static var musicEnabled: Bool {
        get { UserDefaults.standard.object(forKey: musicKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: musicKey); shared.state.musicOn = newValue && shared.zen }
    }

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    fileprivate let state = SynthState()
    private var running = false
    private var active = true
    private var zen = false

    /// Wird aus dem Spieltakt gefüttert: Tageslicht, Regen
    func update(daylight: Double, rain: Double) {
        state.day = Float(daylight)
        state.rain = Float(rain)
    }

    func setZen(_ on: Bool) {
        zen = on
        state.musicOn = on && Self.musicEnabled
    }

    /// Kurzes Mümmel-Geräusch (wenn ein Kaninchen anfängt zu fressen)
    func munch() { if running { state.munchTrigger = true } }

    func setActive(_ on: Bool) {
        active = on
        refreshRunning()
    }

    func refreshRunning() {
        let should = active && Self.soundsEnabled && !GardenDemo.isActive
        if should && !running { start() } else if !should && running { stop() }
    }

    private func start() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { return }
        if source == nil {
            let fmt = engine.outputNode.inputFormat(forBus: 0)
            let sampleRate = Float(fmt.sampleRate > 0 ? fmt.sampleRate : 44_100)
            state.sampleRate = sampleRate
            let node = Self.makeNode(state)
            let mono = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: mono)
            engine.mainMixerNode.outputVolume = 0.8
            source = node
        }
        do { try engine.start(); running = true } catch { running = false }
    }

    /// Außerhalb des Haupt-Akteurs gebaut: der Block läuft im Audio-Takt auf einem eigenen Faden.
    nonisolated private static func makeNode(_ st: SynthState) -> AVAudioSourceNode {
        AVAudioSourceNode { _, _, frameCount, bufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(bufferList)
            for frame in 0..<Int(frameCount) {
                let v = st.next()
                for buf in abl {
                    buf.mData?.assumingMemoryBound(to: Float.self)[frame] = v
                }
            }
            return noErr
        }
    }

    private func stop() {
        engine.pause()
        running = false
    }
}

/// Der eigentliche Klangerzeuger. Läuft im Audio-Takt: keine Speicher-Anforderungen, nur Rechnen.
final class SynthState: @unchecked Sendable {
    var sampleRate: Float = 44_100
    var day: Float = 1
    var rain: Float = 0
    var musicOn = false
    var munchTrigger = false

    private var seed: UInt32 = 12345
    private func rnd() -> Float { seed = seed &* 1_664_525 &+ 1_013_904_223; return Float(seed >> 8) / Float(1 << 24) }

    // Wind und Regen: gefiltertes Rauschen
    private var lp1: Float = 0, lp2: Float = 0
    // Vogelruf
    private var birdT: Float = -1, birdF0: Float = 3000, birdF1: Float = 4200, birdPhase: Float = 0, birdNotes = 0
    private var birdWait: Float = 2
    // Grillen
    private var cricketT: Float = 0, cricketPhase: Float = 0
    // Mümmeln
    private var munchT: Float = -1, munchLP: Float = 0
    // Gitarre (Karplus-Strong, drei Stimmen, Puffer fest vorbelegt)
    private var strings: [[Float]] = Array(repeating: [Float](repeating: 0, count: 1200), count: 3)
    private var len = [Int](repeating: 200, count: 3)
    private var pos = [Int](repeating: 0, count: 3)
    private var voice = 0
    private var noteWait: Float = 0.5
    private var dronePhase: Float = 0
    private let scale: [Float] = [220, 246.94, 277.18, 329.63, 369.99, 440, 493.88, 554.37, 659.25]

    func next() -> Float {
        let dt = 1 / sampleRate
        var out: Float = 0

        // Wind (leise, immer) und Regen
        let noise = rnd() * 2 - 1
        lp1 += (noise - lp1) * 0.02
        lp2 += (noise - lp2) * 0.18
        out += lp1 * 0.05 + lp2 * rain * 0.12

        // Vögel am Tag: kleine Rufgruppen aus aufsteigenden Pfiffen
        if day > 0.4 && rain < 0.5 {
            birdWait -= dt
            if birdWait <= 0 && birdT < 0 {
                birdT = 0; birdNotes = 2 + Int(rnd() * 4)
                birdF0 = 2400 + rnd() * 1400; birdF1 = birdF0 + 600 + rnd() * 1200
                birdWait = 1.5 + rnd() * 5 / max(day, 0.4)
            }
        }
        if birdT >= 0 {
            let noteLen: Float = 0.11
            let local = birdT.truncatingRemainder(dividingBy: noteLen + 0.05)
            if local < noteLen {
                let u = local / noteLen
                let f = birdF0 + (birdF1 - birdF0) * u
                birdPhase += 2 * .pi * f * dt
                if birdPhase > 2 * .pi { birdPhase -= 2 * .pi }
                out += sin(birdPhase) * sin(u * .pi) * 0.05 * min(1, day * 1.5)
            }
            birdT += dt
            if birdT > Float(birdNotes) * 0.16 { birdT = -1 }
        }

        // Grillen in der Nacht: drei kurze Zirpser, dann Pause
        if day < 0.35 {
            cricketT += dt
            let cycle = cricketT.truncatingRemainder(dividingBy: 0.7)
            if cycle < 0.18 && cycle.truncatingRemainder(dividingBy: 0.06) < 0.03 {
                cricketPhase += 2 * .pi * 4600 * dt
                if cricketPhase > 2 * .pi { cricketPhase -= 2 * .pi }
                out += sin(cricketPhase) * 0.025 * (0.35 - day) * 3
            }
        }

        // Mümmeln: vier kleine, dumpfe Knusper-Geräusche
        if munchTrigger { munchTrigger = false; munchT = 0 }
        if munchT >= 0 {
            let local = munchT.truncatingRemainder(dividingBy: 0.11)
            if local < 0.035 {
                munchLP += (noise - munchLP) * 0.3
                out += munchLP * 0.25 * (1 - local / 0.035)
            }
            munchT += dt
            if munchT > 0.44 { munchT = -1 }
        }

        // Zen-Musik: gezupfte Töne einer ruhigen Tonleiter, dazu ein ganz leiser Grundton
        if musicOn {
            noteWait -= dt
            if noteWait <= 0 {
                let f = scale[Int(rnd() * Float(scale.count)) % scale.count]
                let v = voice; voice = (voice + 1) % 3
                len[v] = min(1199, max(20, Int(sampleRate / f)))
                for i in 0..<len[v] { strings[v][i] = rnd() * 2 - 1 }
                pos[v] = 0
                noteWait = 0.7 + rnd() * 1.1
            }
            dronePhase += 2 * .pi * 110 * dt
            if dronePhase > 2 * .pi { dronePhase -= 2 * .pi }
            out += sin(dronePhase) * 0.012
        }
        for v in 0..<3 {
            let l = len[v], p = pos[v]
            let a = strings[v][p], b = strings[v][(p + 1) % l]
            let s = (a + b) * 0.4985
            strings[v][p] = s
            pos[v] = (p + 1) % l
            out += a * 0.09
        }
        return max(-1, min(1, out))
    }
}
