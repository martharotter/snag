import AVFoundation
import Foundation

/// Manages audio recording for Listen items: start, pause, resume, auto-stop at 10 minutes.
@Observable
@MainActor
final class ListenRecorder: NSObject {
    enum RecordingState {
        case idle
        case requestingPermission
        case recording
        case paused
        case stopped
    }

    static let maxDuration: TimeInterval = 600 // 10 minutes

    private(set) var state: RecordingState = .idle
    private(set) var elapsedTime: TimeInterval = 0
    private(set) var audioFileName: String? = nil
    var permissionDenied = false
    var recordingError: String? = nil

    var remainingTime: TimeInterval { max(0, Self.maxDuration - elapsedTime) }

    private var recorder: AVAudioRecorder?
    private var timer: Timer?

    // MARK: - Public interface

    func requestPermissionAndStart() async {
        state = .requestingPermission
        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else {
            permissionDenied = true
            state = .idle
            return
        }
        startRecording()
    }

    func pause() {
        guard state == .recording else { return }
        recorder?.pause()
        state = .paused
        stopTimer()
    }

    func resume() {
        guard state == .paused else { return }
        recorder?.record()
        state = .recording
        startTimer()
    }

    /// Stops recording and returns the recorded duration.
    @discardableResult
    func stop() -> TimeInterval {
        let duration = recorder?.currentTime ?? elapsedTime
        recorder?.stop()
        stopTimer()
        elapsedTime = duration
        state = .stopped
        deactivateSession()
        return duration
    }

    // MARK: - Private

    private func startRecording() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            recordingError = "Could not set up audio session."
            state = .idle
            return
        }

        let fileName = "\(UUID().uuidString).m4a"
        let url = ListenItem.audioDirectory.appendingPathComponent(fileName)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder?.delegate = self
            recorder?.record()
            audioFileName = fileName
            state = .recording
            startTimer()
        } catch {
            recordingError = "Could not start recording."
            state = .idle
        }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                guard let recorder = self.recorder, self.state == .recording else { return }
                self.elapsedTime = recorder.currentTime
                if recorder.currentTime >= Self.maxDuration {
                    self.stop()
                }
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

extension ListenRecorder: AVAudioRecorderDelegate {
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            // Our own stop() already sets state to .stopped — only handle external/unexpected stops.
            guard self.state != .stopped else { return }
            self.stopTimer()
            self.elapsedTime = recorder.currentTime
            if !flag {
                self.recordingError = "Recording ended unexpectedly."
            }
            self.state = .stopped
            self.deactivateSession()
        }
    }
}
