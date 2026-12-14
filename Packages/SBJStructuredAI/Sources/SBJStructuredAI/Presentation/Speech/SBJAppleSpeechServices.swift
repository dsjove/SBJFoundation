#if canImport(Speech) && canImport(AVFoundation) && (os(macOS) || os(iOS) || os(visionOS))
import Foundation
import Speech
import AVFoundation

/// Only the audio callback crosses isolation. Access to the request is serialized.
private final class SBJRecognitionAudio: @unchecked Sendable {
    private let request: SFSpeechAudioBufferRecognitionRequest
    private let lock = NSLock()
    private var ended = false
    init(_ request: SFSpeechAudioBufferRecognitionRequest) { self.request = request }
    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock { if !ended { request.append(buffer) } }
    }
    func finish() {
        lock.withLock { if !ended { ended = true; request.endAudio() } }
    }
}

private enum SBJNativeSpeechError: LocalizedError {
    case permission, unavailable, noAudio, missingUsageDescription, failed(String)
    var errorDescription: String? {
        switch self {
        case .permission: "Speech or microphone permission was denied."
        case .unavailable: "Speech recognition is unavailable."
        case .noAudio: "No usable microphone input is available."
        case .missingUsageDescription: "The host must configure microphone and speech recognition usage descriptions."
        case .failed(let text): text
        }
    }
}

/// Native capture. Recognition returns editable text only and never submits it.
@MainActor
public final class SBJAppleSpeechInput: SBJSpeechInput {
    private var generation: UUID?
    private var engine: AVAudioEngine?
    private var audio: SBJRecognitionAudio?
    private var recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    private var waiter: CheckedContinuation<String, Error>?
    private var installed = false
    private var transcript = ""
    private var finishing = false
    #if os(iOS) || os(visionOS)
    private var sessionActive = false
    #endif
    private var finishTimeout: Task<Void, Never>?
    public init() {}

    public func recognize() async throws -> String {
        try Task.checkCancellation()
        guard generation == nil else { throw SBJAIError.operationInProgress }
        guard Bundle.main.object(forInfoDictionaryKey: "NSSpeechRecognitionUsageDescription") != nil,
              Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else { throw SBJNativeSpeechError.missingUsageDescription }
        let id = UUID()
        generation = id
        transcript = ""
        finishing = false
        defer { if generation == id { cleanup() } }
        let permission = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { @Sendable status in continuation.resume(returning: status) }
        }
        try check(id)
        guard permission == .authorized else { throw SBJNativeSpeechError.permission }
        let recording = await AVAudioApplication.requestRecordPermission()
        try check(id)
        guard recording else { throw SBJNativeSpeechError.permission }
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else { throw SBJNativeSpeechError.unavailable }
        self.recognizer = recognizer
        #if os(iOS) || os(visionOS)
        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default)
        try AVAudioSession.sharedInstance().setActive(true)
        sessionActive = true
        #endif
        let engine = AVAudioEngine()
        self.engine = engine
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        let audio = SBJRecognitionAudio(request)
        self.audio = audio
        let input = engine.inputNode
        let hardware = input.inputFormat(forBus: 0)
        let format = input.outputFormat(forBus: 0)
        guard hardware.sampleRate.isFinite, hardware.sampleRate > 0, hardware.channelCount > 0,
              format.sampleRate.isFinite, format.sampleRate > 0, format.channelCount > 0 else { throw SBJNativeSpeechError.noAudio }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in audio.append(buffer) }
        installed = true
        engine.prepare()
        try engine.start()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                waiter = continuation
                task = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let final = result?.isFinal == true
                    let failure = error?.localizedDescription
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == id else { return }
                        if let text { self.transcript = text }
                        if final { self.complete(.success(self.transcript)) }
                        else if let failure { self.complete(.failure(SBJNativeSpeechError.failed(failure))) }
                    }
                }
            }
        } onCancel: { [weak self] in
            Task { @MainActor in if self?.generation == id { self?.cancel() } }
        }
    }

    public func finish() {
        guard let id = generation, !finishing else { return }
        guard waiter != nil else { cancel(); return }
        finishing = true
        stopCapture()
        audio?.finish()
        finishTimeout = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            guard let self, self.generation == id else { return }
            self.complete(.failure(SBJNativeSpeechError.failed("Speech recognition did not finish.")))
        }
    }
    public func cancel() { if generation != nil { complete(.failure(CancellationError())) } }
    private func check(_ id: UUID) throws {
        try Task.checkCancellation()
        guard generation == id else { throw CancellationError() }
    }
    private func complete(_ result: Result<String, Error>) {
        let continuation = waiter
        waiter = nil
        cleanup()
        continuation?.resume(with: result)
    }
    private func stopCapture() {
        engine?.stop()
        if installed { engine?.inputNode.removeTap(onBus: 0) }
        installed = false
    }
    private func cleanup() {
        generation = nil
        finishTimeout?.cancel(); finishTimeout = nil
        stopCapture(); audio?.finish(); task?.cancel()
        task = nil; audio = nil; engine = nil; recognizer = nil
        finishing = false
        #if os(iOS) || os(visionOS)
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionActive = false
        }
        #endif
    }
}
#endif

#if canImport(AVFoundation) && (os(macOS) || os(iOS) || os(visionOS))
import AVFoundation
import Foundation

/// Reads completed natural-language responses, not audit or tool payloads.
@MainActor
public final class SBJAppleSpeechOutput: SBJSpeechOutput {
    private let synthesizer = AVSpeechSynthesizer()
    private var generation: UUID?
    public init() {}
    public func speak(_ text: String) async throws {
        cancel()
        try Task.checkCancellation()
        let id = UUID()
        generation = id
        synthesizer.speak(AVSpeechUtterance(string: text))
        do {
            while generation == id && synthesizer.isSpeaking {
                try await Task.sleep(for: .milliseconds(100))
            }
            try Task.checkCancellation()
        } catch {
            if generation == id { cancel() }
            throw error
        }
        if generation == id { generation = nil }
    }
    public func cancel() {
        generation = nil
        synthesizer.stopSpeaking(at: .immediate)
    }
}
#endif
