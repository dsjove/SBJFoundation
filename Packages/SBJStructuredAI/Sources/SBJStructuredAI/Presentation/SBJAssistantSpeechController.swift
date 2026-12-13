import Foundation
import Observation
import SBJLocalization

#if canImport(Speech) && canImport(AVFoundation) && !os(watchOS) && !os(tvOS)
import Speech
import AVFoundation

/// Session-local bridge for the Speech framework's non-Sendable request.
/// Configure the request before installing the tap. All application calls to
/// append and endAudio are serialized here; late tap callbacks are ignored.
/// Speech itself consumes the request through its documented recognition API.
/// The unchecked conformance is restricted to this adapter, not the SDK type.
private final class SBJSpeechAudioInput: @unchecked Sendable {
	private let lock = NSLock()
	private let request: SFSpeechAudioBufferRecognitionRequest
	private var ended = false

	init(request: SFSpeechAudioBufferRecognitionRequest) {
		self.request = request
	}

	func append(_ buffer: AVAudioPCMBuffer) {
		lock.withLock {
			guard !ended else { return }
			request.append(buffer)
		}
	}

	func endAudio() {
		lock.withLock {
			guard !ended else { return }
			ended = true
			request.endAudio()
		}
	}
}

/// Speech is an input/output adapter only. A recognized transcript becomes editable
/// draft text; it never invokes semantic tools or approves a proposal automatically.
@MainActor
@Observable
final class SBJAssistantSpeechController {
	private(set) var isListening = false
	private(set) var isStarting = false
	private(set) var transcript = ""
	private(set) var errorMessage: String?
	var speaksResponses = false {
		didSet { if !speaksResponses { synthesizer.stopSpeaking(at: .immediate) } }
	}

	init() {}

	private let synthesizer = AVSpeechSynthesizer()
	private var engine: AVAudioEngine?
	private var audioInput: SBJSpeechAudioInput?
	private var recognitionTask: SFSpeechRecognitionTask?
	private var recognizer: SFSpeechRecognizer?
	private var hasInstalledTap = false
	private var generation = 0

	func start(vocabulary: SBJAssistantVocabulary) async {
		guard !isListening, !isStarting else { return }
		isStarting = true
		errorMessage = nil
		generation += 1
		let currentGeneration = generation
		defer {
			if generation == currentGeneration { isStarting = false }
		}
		let permission = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
			SFSpeechRecognizer.requestAuthorization { @Sendable status in
				continuation.resume(returning: status)
			}
		}
		guard currentGeneration == generation else { return }
		guard permission == .authorized else {
			errorMessage = "\(vocabulary.speechPermissionDenied.title) (\(permission))"
			return
		}
		let audioPermission = await AVAudioApplication.requestRecordPermission()
		guard currentGeneration == generation else { return }
		guard audioPermission else {
			errorMessage = "\(vocabulary.microphonePermissionDenied.title) (\(AVAudioApplication.shared.recordPermission))"
			return
		}
		guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else {
			errorMessage = vocabulary.speechUnavailable.title
			return
		}
		transcript = ""
		synthesizer.stopSpeaking(at: .immediate)
		let engine = AVAudioEngine()
		let request = SFSpeechAudioBufferRecognitionRequest()
		request.shouldReportPartialResults = true
		self.engine = engine
		let audioInput = SBJSpeechAudioInput(request: request)
		self.audioInput = audioInput
		self.recognizer = recognizer
		var stage = "Configure audio session"
		do {
			#if os(iOS) || os(visionOS)
			let session = AVAudioSession.sharedInstance()
			try session.setCategory(.playAndRecord, mode: .default)
			try session.setActive(true)
			print("Audio input available:", session.isInputAvailable)
			print("Audio route:", session.currentRoute)
			print("Audio sample rate:", session.sampleRate)
			#endif
			stage = "Audio input format"
			let input = engine.inputNode
			let hardwareFormat = input.inputFormat(forBus: 0)
			let format = input.outputFormat(forBus: 0)
			// AVAudioEngine may assert, rather than throw, when no input route exists.
			guard hardwareFormat.sampleRate.isFinite, hardwareFormat.sampleRate > 0,
				  hardwareFormat.channelCount > 0,
				  format.sampleRate.isFinite, format.sampleRate > 0,
				  format.channelCount > 0 else {
				errorMessage = "\(vocabulary.audioInputUnavailable.title) (input: \(hardwareFormat.sampleRate) Hz / \(hardwareFormat.channelCount) channels; output: \(format.sampleRate) Hz / \(format.channelCount) channels)"
				stop()
				return
			}
			stage = "Install audio tap"
			input.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
				audioInput.append(buffer)
			}
			hasInstalledTap = true
			stage = "Start audio engine"
			engine.prepare()
			try engine.start()
			stage = "Start speech recognition"
			isListening = true
			recognitionTask = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
				let text = result?.bestTranscription.formattedString
				let isFinal = result?.isFinal == true
				let failure = error.map { error in
					let details = error as NSError
					return "\(details.localizedDescription) (\(details.domain), \(details.code))"
				}
				Task { @MainActor [weak self] in
					guard let self, self.generation == currentGeneration else { return }
					if let text { self.transcript = text }
					if let failure {
						self.errorMessage = failure
						self.stop()
					} else if isFinal {
						self.stop()
					}
				}
			}
		} catch {
			let details = error as NSError
			errorMessage = "\(stage): \(details.localizedDescription) (\(details.domain), \(details.code))"
			stop()
		}
	}

	func stop() {
		generation += 1
		engine?.stop()
		if hasInstalledTap { engine?.inputNode.removeTap(onBus: 0) }
		hasInstalledTap = false
		audioInput?.endAudio()
		recognitionTask?.cancel()
		recognitionTask = nil
		audioInput = nil
		engine = nil
		recognizer = nil
		isListening = false
		isStarting = false
	}

	func clearError() { errorMessage = nil }

	func reset() {
		stop()
		synthesizer.stopSpeaking(at: .immediate)
		transcript = ""
		errorMessage = nil
	}

	func speak(_ text: String) {
		guard speaksResponses, !text.isEmpty, !isListening, !isStarting else { return }
		synthesizer.stopSpeaking(at: .immediate)
		synthesizer.speak(AVSpeechUtterance(string: text))
	}
}

#else

@MainActor
@Observable
final class SBJAssistantSpeechController {
	let isListening = false
	let isStarting = false
	let transcript = ""
	let errorMessage: String? = nil
	var speaksResponses = false

	init() {}
	func start(vocabulary: SBJAssistantVocabulary) async {}
	func clearError() {}
	func reset() {}
	func stop() {}
	func speak(_: String) {}
}

#endif
