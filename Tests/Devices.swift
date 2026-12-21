import AVFoundation
import Speech

@available(macOS 26, *)
enum SimulatedRecognition {
  static var installed = true
  static var onPrepare: (@MainActor () -> Void)?
  static var onInstall: (@MainActor () -> Void)?
  struct Inventory {
    static func assetInstallationRequest(supporting: [Transcriber]) async throws -> Inventory? {
      await onInstall?()
      return Inventory()
    }
    func downloadAndInstall() async throws {}
  }
  class Transcriber {
    static var isAvailable = true
    static func supportedLocale(equivalentTo locale: Locale) async -> Locale? { locale }
    struct Result {
      let text: AttributedString
      let range = CMTimeRange.zero
    }
    let (results, sink) = AsyncThrowingStream<Result, Error>.makeStream()
    init(locale: Locale, preset: SpeechTranscriber.Preset) {}
  }
  class Analyzer {
    let module: Transcriber
    init(modules: [Transcriber], options: SpeechAnalyzer.Options) { module = modules[0] }
    static func bestAvailableAudioFormat(compatibleWith: [Transcriber]) async -> AVAudioFormat? {
      installed
        ? AVAudioFormat(
          commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: false) : nil
    }
    func prepareToAnalyze(in format: AVAudioFormat) async throws { await onPrepare?() }
    func analyzeSequence<S: AsyncSequence>(_ seq: S) async throws where S.Element == AnalyzerInput {
      for try await _ in seq {
        module.sink.yield(.init(text: " "))
        module.sink.yield(.init(text: "Decidimos publicar. Ana va a probar."))
      }
    }
    func finalizeAndFinishThroughEndOfInput() async throws { module.sink.finish() }
    func cancelAndFinishNow() async { module.sink.finish() }
  }
}

enum SimulatedDriver {
  static var authorized = true
  static var onPermission: (@MainActor () -> Void)?
  static var error: OSStatus = 0
  static var startFailure = false
  static var invalidFormat = false
  static var missingMic = false
  static var overflow = false
  static var active = 0
  static let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
  static func sample(_ count: UInt32 = 2048) -> AVAudioPCMBuffer {
    let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
    pcm.frameLength = count
    return pcm
  }
  static func permission(_ type: AVMediaType) async -> Bool {
    await onPermission?()
    return authorized
  }
  class Engine {
    var inputNode: Engine { self }
    func outputFormat(forBus: Int) -> AVAudioFormat { missingMic ? AVAudioFormat() : format }
    func installTap(
      onBus: Int, bufferSize: Int, format: AVAudioFormat?,
      block: (AVAudioPCMBuffer, AVAudioTime?) -> Void
    ) {
      block(sample(1), nil)
      for _ in 0..<(overflow ? 513 : 1) { block(sample(), nil) }
    }
    func start() throws {
      active += 1
      if startFailure { throw CocoaError(.fileReadUnknown) }
    }
    func stop() { active -= 1 }
    func removeTap(onBus: Int) {}
  }
  static func createTap(_ description: CATapDescription, _ id: inout AudioObjectID) -> OSStatus {
    id = 42
    return error
  }
  static func createDevice(_ config: CFDictionary, _ id: inout AudioDeviceID) -> OSStatus {
    id = 43
    return 0
  }
  static func property(
    _ id: AudioObjectID, _ address: inout AudioObjectPropertyAddress, _ count: Int,
    _ data: UnsafeRawPointer?, _ size: inout UInt32, _ stream: inout AudioStreamBasicDescription
  ) -> OSStatus {
    if !invalidFormat { stream = format.streamDescription.pointee }
    return 0
  }
  static func register(
    _ proc: inout AudioDeviceIOProcID?, _ id: AudioDeviceID, _ queue: DispatchQueue?,
    _ block: (Int, UnsafePointer<AudioBufferList>, Int, Int, Int) -> Void
  ) -> OSStatus {
    proc = { _, _, _, _, _, _, _ in 0 }
    let pcm = sample()
    withExtendedLifetime(pcm) { block(0, pcm.audioBufferList, 0, 0, 0) }
    return 0
  }
  static func start(_ id: AudioDeviceID, _ proc: AudioDeviceIOProcID?) -> OSStatus {
    active += 1
    return 0
  }
  static func stop(_ id: AudioDeviceID, _ proc: AudioDeviceIOProcID) -> OSStatus {
    active -= 1
    return 0
  }
  static func unregister(_ id: AudioDeviceID, _ proc: AudioDeviceIOProcID) -> OSStatus { 0 }
  static func destroyDevice(_ id: AudioDeviceID) -> OSStatus { 0 }
  static func destroyTap(_ id: AudioObjectID) -> OSStatus { 0 }
}
