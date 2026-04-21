import Speech
import SwiftData

/// Post-recording transcription using SFSpeechRecognizer with a file-based request.
/// Transcription runs after the audio file is fully saved.
@MainActor
enum ListenTranscriber {

    /// Transcribes the audio for a ListenItem and updates the item in place.
    /// This function is safe to call as a fire-and-forget Task from any @MainActor context.
    static func transcribe(item: ListenItem, in context: ModelContext) async {
        // Transition to processing
        item.transcriptStatus = .processing
        item.updatedAt = Date()
        try? context.save()

        guard let url = item.audioURL else {
            fail(item, context)
            return
        }

        // Ensure speech recognition is authorized
        guard await ensureAuthorized() else {
            fail(item, context)
            return
        }

        let recognizer = SFSpeechRecognizer()
        guard let recognizer, recognizer.isAvailable else {
            fail(item, context)
            return
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = false
        request.taskHint = .dictation
        if #available(iOS 16, *) {
            request.addsPunctuation = true
        }

        let result = await runRecognitionTask(recognizer: recognizer, request: request)

        switch result {
        case .success(let text):
            item.transcript = text
            item.transcriptStatus = .completed
        case .failure:
            item.transcriptStatus = .failed
        }

        item.updatedAt = Date()
        try? context.save()
    }

    // MARK: - Private helpers

    private static func fail(_ item: ListenItem, _ context: ModelContext) {
        item.transcriptStatus = .failed
        item.updatedAt = Date()
        try? context.save()
    }

    private static func ensureAuthorized() async -> Bool {
        let status = SFSpeechRecognizer.authorizationStatus()
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { newStatus in
                    continuation.resume(returning: newStatus == .authorized)
                }
            }
        default:
            return false
        }
    }

    private static func runRecognitionTask(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechURLRecognitionRequest
    ) async -> Result<String, Error> {
        await withCheckedContinuation { continuation in
            var resumed = false
            recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    guard !resumed else { return }
                    resumed = true
                    let text = result.bestTranscription.formattedString
                    continuation.resume(returning: .success(text))
                } else if let error {
                    guard !resumed else { return }
                    resumed = true
                    continuation.resume(returning: .failure(error))
                }
            }
        }
    }
}
