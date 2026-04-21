import Speech
import AVFoundation

@Observable
class iOSSpeechRecognizer {
    var transcript = ""
    var isRecording = false
    var permissionDenied = false

    private var audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer()

    func requestPermissionsAndStart() async {
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speechStatus == .authorized else { permissionDenied = true; return }

        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else { permissionDenied = true; return }

        do { try start() } catch { permissionDenied = true }
    }

    private func start() throws {
        transcript = ""

        // Must activate the audio session before reading inputNode format.
        // Without this, the simulator returns a 0 Hz / 0-channel format which crashes AVAudioEngine.
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        request = SFSpeechAudioBufferRecognitionRequest()
        guard let request else { return }
        request.requiresOnDeviceRecognition = false

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
        isRecording = true

        task = recognizer?.recognitionTask(with: request) { [weak self] result, _ in
            if let result {
                self?.transcript = result.bestTranscription.formattedString
            }
        }
    }

    func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
