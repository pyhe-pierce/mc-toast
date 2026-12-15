import AppKit
import Foundation

final class ChimePlayer {
    static let shared = ChimePlayer()
    private var activeSounds: [NSSound] = []

    func play(kind: String) {
        let notes: [(freq: Double, start: Double, dur: Double, triangle: Bool)]
        switch kind {
        case "challenge":
            notes = [
                (523.25, 0.00, 0.24, true),
                (659.25, 0.08, 0.24, true),
                (783.99, 0.16, 0.26, true),
                (1046.50, 0.24, 0.30, true),
                (1318.51, 0.32, 0.38, true)
            ]
        case "error":
            notes = [
                (329.63, 0.00, 0.16, false),
                (246.94, 0.12, 0.28, false)
            ]
        case "goal":
            notes = [
                (523.25, 0.00, 0.22, false),
                (659.25, 0.08, 0.22, false),
                (987.77, 0.16, 0.32, false)
            ]
        default:
            notes = [
                (587.33, 0.00, 0.20, false),
                (880.00, 0.08, 0.28, false)
            ]
        }

        let wav = synthesizeWAV(notes: notes)
        DispatchQueue.main.async {
            guard let sound = NSSound(data: wav) else { return }
            self.activeSounds.removeAll { !$0.isPlaying }
            self.activeSounds.append(sound)
            sound.play()
        }
    }

    private func synthesizeWAV(notes: [(freq: Double, start: Double, dur: Double, triangle: Bool)]) -> Data {
        let sampleRate = 44100.0
        let totalDur = (notes.map { $0.start + $0.dur }.max() ?? 0.4) + 0.05
        let numSamples = Int(totalDur * sampleRate)
        var mix = [Double](repeating: 0.0, count: numSamples)

        for note in notes {
            let startIdx = Int(note.start * sampleRate)
            let len = Int(note.dur * sampleRate)
            for i in 0..<len {
                let idx = startIdx + i
                if idx >= numSamples { break }
                let t = Double(i) / sampleRate
                let env = exp(-t * 9.5) * min(1.0, t / 0.006)
                let phase = (t * note.freq).truncatingRemainder(dividingBy: 1.0)
                let wave: Double
                if note.triangle {
                    wave = 4.0 * abs(phase - 0.5) - 1.0
                } else {
                    wave = phase < 0.5 ? 0.65 : -0.65
                }
                mix[idx] += wave * env * 0.22
            }
        }

        // Pack 16-bit PCM mono WAV header + samples
        let dataSize = UInt32(numSamples * 2)
        var wav = Data(capacity: 44 + Int(dataSize))
        func appendLE<T: FixedWidthInteger>(_ v: T) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) }
        }

        wav.append(contentsOf: "RIFF".utf8)
        appendLE(UInt32(36) + dataSize)
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        appendLE(UInt32(16))
        appendLE(UInt16(1))       // PCM
        appendLE(UInt16(1))       // Mono
        appendLE(UInt32(44100))   // SampleRate
        appendLE(UInt32(88200))   // ByteRate
        appendLE(UInt16(2))       // BlockAlign
        appendLE(UInt16(16))      // BitsPerSample
        wav.append(contentsOf: "data".utf8)
        appendLE(dataSize)

        for s in mix {
            let clamped = max(-1.0, min(1.0, s))
            let sample = Int16(clamped * 32767.0)
            appendLE(sample)
        }
        return wav
    }
}
