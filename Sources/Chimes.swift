import AVFoundation
import Foundation

enum ChimeCue: Int, CaseIterable {
    case touch, jump, eat, sleep, sparkle, toss, finish, greet
}

// One clip contains its complete score. No timers are needed to place the notes.
enum ChimeScore {
    static let rate = 48_000
    static let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 2)!
    struct Note {
        let actor: Friend
        let at, key, length, gain, bend: Double
    }

    static func gesture(_ actor: Friend, _ cue: ChimeCue) -> [Note] {
        let root: Double
        switch actor {
        case .peach: root = 74 // D5
        case .blue:  root = 69 // A4
        case .ink:   root = 62 // D4
        }
        func hit(_ at: Double, _ step: Double, _ length: Double, _ gain: Double, _ bend: Double = 0) -> Note {
            Note(actor: actor, at: at, key: root + step, length: length, gain: gain, bend: bend)
        }
        switch cue {
        case .touch:   return [hit(0, 0, 0.205, 0.80, 0.9), hit(0.052, 7, 0.17, 0.28)]
        case .jump:    return [hit(0, 0, 0.19, 0.69, -4.5), hit(0.078, 7, 0.25, 0.76, -2)]
        case .eat:     return [hit(0, 2, 0.10, 0.65, 3), hit(0.10, 0, 0.15, 0.61, 2.2)]
        case .sleep:   return [hit(0, -5, 0.46, 0.46), hit(0.19, -12, 0.68, 0.45)]
        case .sparkle: return [hit(0, 0, 0.27, 0.59), hit(0.061, 7, 0.29, 0.52), hit(0.115, 12, 0.39, 0.42)]
        case .toss:    return [hit(0, -5, 0.26, 0.63, -7), hit(0.065, 0, 0.15, 0.39, -4)]
        case .finish:  return [hit(0, -5, 0.29, 0.72), hit(0.109, 2, 0.28, 0.65),
                              hit(0.213, 7, 0.49, 0.73), hit(0.213, 0, 0.49, 0.42)]
        case .greet:   return [hit(0, 0, 0.21, 0.76, -0.8), hit(0.13, 4, 0.27, 0.71, -1.3)]
        }
    }

    // Three bars at 120 bpm. The solo passes left to right, then everyone lands on beat 12.
    static let trio: [Note] = {
        var notes = [Note]()
        func part(_ actor: Friend, _ line: [(Double, Double, Double, Double)]) {
            for (beat, key, beats, gain) in line {
                notes.append(Note(actor: actor, at: beat * 0.5, key: key,
                                  length: beats * 0.5, gain: gain, bend: 0))
            }
        }
        part(.peach, [
            (0,74,0.93,0.94), (0.75,78,0.6,0.76), (1.25,81,0.7,0.93),
            (2,83,0.95,0.88), (2.75,81,0.63,0.78), (3.25,78,0.90,0.71),
            (4.5,74,0.78,0.46), (5.5,78,0.61,0.40), (6.5,76,0.79,0.49),
            (7.5,73,0.72,0.41), (8.5,76,0.67,0.41), (9.5,81,0.61,0.46),
            (10.5,78,0.58,0.53), (11,81,1,0.70)
        ])
        part(.blue, [
            (0.5,69,0.8,0.47), (1.5,66,0.75,0.51), (2.5,67,0.78,0.48), (3.5,69,0.71,0.52),
            (4,71,0.9,0.90), (4.75,74,0.67,0.8), (5.25,78,0.85,0.86),
            (6,76,0.73,0.87), (6.5,73,0.76,0.82), (7.25,69,0.96,0.85),
            (8.25,67,0.8,0.46), (9.25,71,0.7,0.49), (10,73,0.86,0.49), (11,78,1,0.73)
        ])
        part(.ink, [
            (0,50,1.31,0.83), (1,57,0.9,0.61), (2,55,1.4,0.74), (3,50,0.95,0.51),
            (4,47,1.38,0.73), (5,54,0.96,0.57), (6,45,1.35,0.71), (7,52,0.83,0.55),
            (8,55,0.84,1), (8.5,59,0.78,0.94), (9,62,0.85,1), (9.75,64,0.74,0.91),
            (10.25,69,0.80,0.98), (11,50,1,0.9), (11,62,1,0.68)
        ])
        return notes
    }()

    static func render(_ notes: [Note]) -> AVAudioPCMBuffer? {
        let frames = notes.map { Int((($0.at + $0.length) * Double(rate)).rounded()) }.max() ?? 0
        guard frames > 0, let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channels = pcm.floatChannelData else { return nil }
        pcm.frameLength = pcm.frameCapacity
        let l = channels[0], r = channels[1]
        l.update(repeating: 0, count: frames)
        r.update(repeating: 0, count: frames)
        for note in notes {
            let start = Int((note.at * Double(rate)).rounded())
            let count = min(frames - start, Int((note.length * Double(rate)).rounded()))
            let pitch = 440 * exp2((note.key - 69) / 12)
            let step = 2 * Double.pi * pitch / Double(rate)
            let scoop = exp2(note.bend / 12) - 1
            let pan: Double
            let attack: Double
            switch note.actor {
            case .peach: (pan, attack) = (-0.19, 0.009)
            case .blue:  (pan, attack) = ( 0.00, 0.005)
            case .ink:   (pan, attack) = ( 0.18, 0.003)
            }
            let left = 0.114 * note.gain * sqrt(0.5 - pan)
            let right = 0.114 * note.gain * sqrt(0.5 + pan)
            let rise = 1 / (attack * Double(rate))
            let decay = exp(-4.4 / Double(count))
            let bendDecay = exp(-1 / (0.033 * Double(rate)))
            var phase = 0.0, env = 1.0, bend = 1.0
            for i in 0..<count {
                let x = min(1, Double(i) * rise, Double(count - 1 - i) / 720)
                let gain = env * x * x * (3 - 2 * x)
                let tone: Double
                switch note.actor {
                case .peach: // Rounded, breathy flute with two nearly unison reeds.
                    tone = 0.68 * sin(phase) + 0.30 * sin(phase * 1.003) + 0.12 * env * sin(phase * 2)
                case .blue: // Glassy, gently detuned modulation fades into a pure sine.
                    tone = sin(phase + 0.48 * env * sin(phase * 2.005)) + 0.16 * env * sin(phase * 4.013)
                case .ink: // Short wood attack, then a bronze fifth.
                    tone = sin(phase) + 0.35 * env * sin(phase * 2.002) + 0.21 * bend * sin(phase * 3.015)
                }
                l[start+i] += Float(left * tone * gain)
                r[start+i] += Float(right * tone * gain)
                phase += step * (1 + scoop * bend)
                env *= decay
                bend *= bendDecay
            }
        }
        // Short asymmetric room reflections. Each clip peaks below 0.17 per channel,
        // leaving headroom even with all three effect voices and the trio sounding.
        var peak: Float = 0
        for i in 0..<frames {
            let tail = min(1, Float(frames - 1 - i) / 960)
            if i >= 1417 { l[i] += 0.096 * r[i - 1417] * tail }
            if i >= 1981 { r[i] += 0.077 * l[i - 1981] * tail }
            peak = max(peak, abs(l[i]), abs(r[i]))
        }
        if peak > 0.17 {
            let k: Float = 0.17 / peak
            for i in 0..<frames { l[i] *= k; r[i] *= k }
        }
        return pcm
    }
}

// The graph is created only on the first audible gesture and released after the tail.
// All graph operations and sample synthesis run on a private serial queue.
private final class ChimeOutput {
    let engine: AVAudioEngine
    let players = (0..<4).map { _ in AVAudioPlayerNode() }
    var busyUntil = [TimeInterval](repeating: 0, count: 4)
    var release: DispatchWorkItem?

    init(engine: AVAudioEngine = AVAudioEngine()) throws {
        self.engine = engine
        if !engine.isInManualRenderingMode {
            let route = engine.outputNode.outputFormat(forBus: 0)
            guard route.channelCount > 0, route.sampleRate > 0 else {
                throw CocoaError(.featureUnsupported)
            }
        }
        for player in players {
            engine.attach(player)
            #if compiler(>=6.4)
            if #available(macOS 27, *) {
                try engine.connectNode(player, to: engine.mainMixerNode, format: ChimeScore.format)
            } else {
                engine.connect(player, to: engine.mainMixerNode, format: ChimeScore.format)
            }
            #else
            engine.connect(player, to: engine.mainMixerNode, format: ChimeScore.format)
            #endif
        }
        engine.prepare()
        try engine.start()
    }

    func play(_ pcm: AVAudioPCMBuffer, slot: Int, now: TimeInterval) throws {
        let player = players[slot]
        player.scheduleBuffer(pcm)
        if !player.isPlaying {
            #if compiler(>=6.4)
            if #available(macOS 27, *) { try player.playAudio() } else { player.play() }
            #else
            player.play()
            #endif
        }
        busyUntil[slot] = now + Double(pcm.frameLength) / pcm.format.sampleRate + 0.025
    }

    deinit {
        release?.cancel()
        engine.stop()
    }
}

final class Chimes {
    private let queue = DispatchQueue(label: "studio.three.chimes", qos: .userInitiated)
    private var output: ChimeOutput?
    private let gate = NSLock()
    private var audible = false
    private var generation: UInt64 = 0
    private var next = [TimeInterval](repeating: 0, count: 4)

    var enabled: Bool {
        get { gate.withLock { audible } }
        set {
            gate.withLock {
                guard audible != newValue else { return }
                audible = newValue
                if !audible { invalidateLocked() }
            }
        }
    }

    func play(_ actor: Friend, _ cue: ChimeCue) { submit(actor.rawValue, cue) }
    func ensemble() { submit(3, nil) }
    func stop() { gate.withLock { invalidateLocked() } }

    private func invalidateLocked() {
        generation &+= 1
        next = [TimeInterval](repeating: 0, count: 4)
        queue.async { [weak self] in self?.output = nil }
    }

    private func submit(_ index: Int, _ cue: ChimeCue?) {
        gate.withLock {
            let now = ProcessInfo.processInfo.systemUptime
            guard audible, now >= next[index] else { return }
            next[index] = now + (cue == nil ? 0.4 : 0.068)
            let ticket = generation
            queue.async { [weak self] in
                guard let self, self.current(ticket) else { return }
                self.consume(index, cue, ticket)
            }
        }
    }

    private func current(_ ticket: UInt64) -> Bool {
        gate.withLock { audible && ticket == generation }
    }

    private func consume(_ index: Int, _ cue: ChimeCue?, _ ticket: UInt64) {
        if output?.engine.isRunning == false { output = nil }
        let now = ProcessInfo.processInfo.systemUptime
        let choices = cue == nil ? 3..<4 : 0..<3
        guard let slot = choices.first(where: { (output?.busyUntil[$0] ?? 0) <= now }) else { return }
        let notes: [ChimeScore.Note]
        if let cue, let actor = Friend(rawValue: index) { notes = ChimeScore.gesture(actor, cue) }
        else { notes = ChimeScore.trio }
        guard let pcm = ChimeScore.render(notes), current(ticket) else { return }
        if output == nil { output = try? ChimeOutput() }
        guard let graph = output, graph.engine.isRunning, current(ticket) else { return }
        do { try graph.play(pcm, slot: slot, now: ProcessInfo.processInfo.systemUptime) }
        catch { output = nil; return }
        graph.release?.cancel()
        let release = DispatchWorkItem { [weak self, weak graph] in
            if self?.output === graph { self?.output = nil }
        }
        graph.release = release
        let tail = (graph.busyUntil.max() ?? now) - ProcessInfo.processInfo.systemUptime
        queue.asyncAfter(deadline: .now() + max(0, tail) + 0.8, execute: release)
    }
}
