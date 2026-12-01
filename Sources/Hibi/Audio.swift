import Foundation
import AVFoundation
import Observation

/// Records a voice note to a day's page. Keeps recording if you switch pages.
@MainActor
@Observable
final class Recorder: NSObject {
    enum State { case idle, recording, paused }

    private(set) var state: State = .idle
    private(set) var elapsed: TimeInterval = 0
    private(set) var levels: [Float] = []
    private(set) var dayKey: String?
    private(set) var startedAt: Date?
    var lastError: String?

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var tempURL: URL?
    @ObservationIgnored private var tick = 0

    var isActive: Bool { state != .idle }

    static func requestPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    func start(dayKey: String) async {
        guard state == .idle else { return }
        guard await Self.requestPermission() else {
            lastError = "Hibi needs the microphone to record. You can allow it in System Settings › Privacy & Security › Microphone."
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("hibi-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        do {
            let r = try AVAudioRecorder(url: url, settings: settings)
            r.isMeteringEnabled = true
            guard r.record() else { lastError = "Couldn’t start recording."; return }
            recorder = r
            tempURL = url
            self.dayKey = dayKey
            startedAt = Date()
            levels = []
            elapsed = 0
            state = .recording
            startTimer()
        } catch {
            lastError = "Couldn’t start recording: \(error.localizedDescription)"
        }
    }

    func pause() {
        guard state == .recording else { return }
        recorder?.pause(); state = .paused
        timer?.invalidate(); timer = nil // nothing to meter while paused
    }

    func resume() {
        guard state == .paused else { return }
        recorder?.record(); state = .recording
        startTimer()
    }

    func togglePause() { state == .paused ? resume() : pause() }

    func discard() {
        recorder?.stop()
        if let u = tempURL { try? FileManager.default.removeItem(at: u) }
        reset()
    }

    /// Stops and returns the recorded file with its stats; the caller files it into the journal.
    func finish() -> (url: URL, duration: TimeInterval, levels: [Float], day: String, started: Date)? {
        guard let r = recorder, let url = tempURL, let day = dayKey, let started = startedAt else { reset(); return nil }
        let duration = r.currentTime > 0 ? r.currentTime : elapsed
        r.stop()
        let result = (url, max(duration, elapsed), levels, day, started)
        reset()
        return result
    }

    private func reset() {
        timer?.invalidate(); timer = nil
        recorder = nil; tempURL = nil
        state = .idle; dayKey = nil; startedAt = nil
        elapsed = 0
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func sample() {
        guard let r = recorder, state == .recording else { return }
        r.updateMeters()
        elapsed = r.currentTime
        tick += 1
        if tick % 2 == 0 {
            let db = r.averagePower(forChannel: 0)
            let level = max(0, min(1, (db + 50) / 50))
            levels.append(level)
        }
    }
}

/// Plays voice notes; one at a time.
@MainActor
@Observable
final class Player: NSObject, AVAudioPlayerDelegate {
    private(set) var playingID: UUID?
    private(set) var progress: Double = 0
    private(set) var isPlaying = false

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?

    func toggle(_ id: UUID, url: URL) {
        if playingID == id, let p = player {
            if p.isPlaying {
                p.pause(); isPlaying = false
                timer?.invalidate(); timer = nil // a paused note shouldn't keep waking the app
            } else {
                p.play(); isPlaying = true
                startProgressTimer()
            }
            return
        }
        stop()
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.delegate = self
        p.play()
        player = p
        playingID = id
        isPlaying = true
        startProgressTimer()
    }

    private func startProgressTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let p = self.player, p.duration > 0 else { return }
                self.progress = p.currentTime / p.duration
            }
        }
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func seek(_ id: UUID, fraction: Double) {
        guard playingID == id, let p = player else { return }
        p.currentTime = p.duration * fraction
        progress = fraction
    }

    func stop() {
        player?.stop(); player = nil
        timer?.invalidate(); timer = nil
        playingID = nil; progress = 0; isPlaying = false
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.stop() }
    }
}

extension Array where Element == Float {
    /// Resamples loudness levels to `count` bars.
    func bars(_ count: Int) -> [Float] {
        guard !isEmpty else { return Swift.Array(repeating: 0.15, count: count) }
        var out: [Float] = []
        for i in 0..<count {
            let a = Int(Double(i) / Double(count) * Double(self.count))
            let b = Swift.max(a + 1, Int(Double(i + 1) / Double(count) * Double(self.count)))
            let slice = self[a..<Swift.min(b, self.count)]
            out.append(slice.isEmpty ? 0 : slice.max() ?? 0)
        }
        return out
    }
}
