import AVFoundation
import CoreAudio
import Speech

// Bind hardware and system services at build time. CI never requests access
// to real microphones, system audio or language downloads.
#if TESTING
  private typealias Driver = SimulatedDriver
  @available(macOS 26, *) private typealias Recognition = SimulatedRecognition
#else
  @available(macOS 26, *)
  private enum Driver {
    typealias Engine = AVAudioEngine
    static let permission = AVCaptureDevice.requestAccess(for:)
    static let createTap = AudioHardwareCreateProcessTap
    static let createDevice = AudioHardwareCreateAggregateDevice
    static let property = AudioObjectGetPropertyData
    static let register = AudioDeviceCreateIOProcIDWithBlock
    static let start = AudioDeviceStart
    static let stop = AudioDeviceStop
    static let unregister = AudioDeviceDestroyIOProcID
    static let destroyDevice = AudioHardwareDestroyAggregateDevice
    static let destroyTap = AudioHardwareDestroyProcessTap
  }
  @available(macOS 26, *)
  private enum Recognition {
    typealias Analyzer = SpeechAnalyzer
    typealias Transcriber = SpeechTranscriber
    typealias Inventory = AssetInventory
  }
#endif

enum RecordingError: String, Error {
  case microphone = "Microphone error"
  case system = "Output error"
  case speech = "Speech error"
  case overload = "Input overflow"
}

struct Utterance {
  let seconds: Double
  let system: Bool
  let text: String
}

@MainActor protocol Capture: AnyObject {
  func run(
    _ language: String, system: Bool, ready: @escaping () -> Void,
    receive: @escaping (Utterance) -> Void) async throws
  func stop()
}

// Core Audio owns the samples only until the I/O callback returns.
enum Samples {
  static func copy(_ list: UnsafePointer<AudioBufferList>, format: AVAudioFormat)
    -> AVAudioPCMBuffer?
  {
    guard list.pointee.mNumberBuffers > 0 else { return nil }
    let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
    let frames = buffers[0].mDataByteSize / max(1, format.streamDescription.pointee.mBytesPerFrame)
    guard frames > 0 else { return nil }
    let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
    pcm.frameLength = frames
    let output = UnsafeMutableAudioBufferListPointer(pcm.mutableAudioBufferList)
    guard output.count == buffers.count else { return nil }
    for (src, dst) in zip(buffers, output) {
      guard let data = src.mData, src.mDataByteSize == dst.mDataByteSize else { return nil }
      memcpy(dst.mData!, data, Int(dst.mDataByteSize))
    }
    return pcm
  }

  static func require(_ converter: AVAudioConverter?) throws -> AVAudioConverter {
    guard let converter else { throw RecordingError.speech }
    return converter
  }

  static func validate(_ status: AVAudioConverterOutputStatus) throws {
    if status == .error { throw RecordingError.speech }
  }

  static func convert(_ pcm: AVAudioPCMBuffer, with converter: AVAudioConverter) throws
    -> AVAudioPCMBuffer
  {
    guard pcm.format == converter.inputFormat else { throw RecordingError.speech }
    let format = converter.outputFormat
    let capacity = ceil(Double(pcm.frameLength) * format.sampleRate / pcm.format.sampleRate) + 64
    let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(capacity))!
    var provided = false
    let status = converter.convert(to: output, error: nil) { _, status in
      if provided {
        status.pointee = .noDataNow
        return nil
      }
      provided = true
      status.pointee = .haveData
      return pcm
    }
    try validate(status)
    return output
  }
}

@available(macOS 26, *)
@MainActor final class LocalCapture: Capture {
  private var stopped = false
  private var inputs = [SpeechInput]()
  private var devices = AudioDevices()

  func stop() {
    stopped = true
    devices.stop()
    for input in inputs { input.end() }
  }

  func run(
    _ language: String, system: Bool, ready: @escaping () -> Void,
    receive: @escaping (Utterance) -> Void
  ) async throws {
    defer {
      stop()
      inputs.removeAll()
    }
    if stopped { return }
    guard await devices.permission() else { throw RecordingError.microphone }
    if stopped { return }
    let locale = try await SpeechInput.install(language)
    if stopped { return }
    let mic = SpeechInput(locale, system: false)
    inputs = [mic]
    let call = system ? SpeechInput(locale, system: true) : nil
    if let call { inputs.append(call) }
    for input in inputs {
      try await input.prepare()
      if stopped { return }
    }
    try devices.start(mic: mic, call: call)
    ready()
    try await withThrowingTaskGroup(of: Void.self) { group in
      for input in inputs {
        group.addTask {
          try await input.listen { line in await MainActor.run { receive(line) } }
        }
      }
      do { while try await group.next() != nil {} } catch {
        stop()
        throw error
      }
    }
  }
}

@available(macOS 26, *)
final class SpeechInput: @unchecked Sendable {
  private let transcriber: Recognition.Transcriber
  private let analyzer: Recognition.Analyzer
  private let system: Bool
  private let (stream, sink) = AsyncThrowingStream<AVAudioPCMBuffer, Error>.makeStream(
    bufferingPolicy: .bufferingOldest(512))
  private var format: AVAudioFormat!

  static func install(_ language: String) async throws -> Locale {
    guard Recognition.Transcriber.isAvailable,
      let locale = await Recognition.Transcriber.supportedLocale(
        equivalentTo: Locale(identifier: language))
    else { throw RecordingError.speech }
    let modules = [Recognition.Transcriber(locale: locale, preset: .transcription)]
    try await Recognition.Inventory.assetInstallationRequest(supporting: modules)?
      .downloadAndInstall()
    return locale
  }

  init(_ locale: Locale, system: Bool) {
    self.system = system
    transcriber = Recognition.Transcriber(locale: locale, preset: .transcription)
    analyzer = Recognition.Analyzer(
      modules: [transcriber],
      options: .init(priority: .userInitiated, modelRetention: .whileInUse))
  }

  func prepare() async throws {
    guard
      let best = await Recognition.Analyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
    else {
      throw RecordingError.speech
    }
    format = best
    try await analyzer.prepareToAnalyze(in: best)
  }

  func push(_ list: UnsafePointer<AudioBufferList>, format: AVAudioFormat) {
    guard let pcm = Samples.copy(list, format: format) else {
      sink.finish(throwing: RecordingError.speech)
      return
    }
    if case .dropped = sink.yield(pcm) { sink.finish(throwing: RecordingError.overload) }
  }

  func end() { sink.finish() }

  func listen(_ emit: @escaping (Utterance) async -> Void) async throws {
    let reader = Task {
      for try await result in transcriber.results {
        let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
          await emit(Utterance(seconds: result.range.start.seconds, system: system, text: text))
        }
      }
    }
    do {
      var converter: AVAudioConverter?
      let converted = stream.compactMap { [self] buffer -> AnalyzerInput? in
        if converter == nil { converter = AVAudioConverter(from: buffer.format, to: format) }
        let pcm = try Samples.convert(buffer, with: Samples.require(converter))
        return pcm.frameLength > 0 ? AnalyzerInput(buffer: pcm) : nil
      }
      _ = try await analyzer.analyzeSequence(converted)
      try await analyzer.finalizeAndFinishThroughEndOfInput()
      try await reader.value
    } catch {
      await analyzer.cancelAndFinishNow()
      reader.cancel()
      _ = await reader.result
      throw error
    }
  }
}

@available(macOS 26, *)
final class AudioDevices {
  private var engine: Driver.Engine?
  private var device: AudioDeviceID = 0
  private var tap: AudioObjectID = 0
  private var proc: AudioDeviceIOProcID?

  func permission() async -> Bool {
    await Driver.permission(.audio)
  }

  func start(mic: SpeechInput, call: SpeechInput?) throws {
    if let call { try startOutput(call) }
    let engine = Driver.Engine()
    let node = engine.inputNode
    let format = node.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else { throw RecordingError.microphone }
    self.engine = engine
    node.installTap(onBus: 0, bufferSize: 2048, format: nil) { buffer, _ in
      mic.push(buffer.audioBufferList, format: buffer.format)
    }
    try engine.start()
  }

  private func startOutput(_ call: SpeechInput) throws {
    let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
    description.name = "Minuto"
    description.isPrivate = true
    try check(Driver.createTap(description, &tap))
    let config: [String: Any] = [
      kAudioAggregateDeviceUIDKey: UUID().uuidString,
      kAudioAggregateDeviceNameKey: "Minuto",
      kAudioAggregateDeviceIsPrivateKey: true,
      kAudioAggregateDeviceTapAutoStartKey: true,
      kAudioAggregateDeviceTapListKey: [
        [
          kAudioSubTapUIDKey: description.uuid.uuidString,
          kAudioSubTapDriftCompensationKey: true,
        ]
      ],
    ]
    try check(Driver.createDevice(config as CFDictionary, &device))
    var address = AudioObjectPropertyAddress(
      mSelector: kAudioDevicePropertyStreamFormat,
      mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    var stream = AudioStreamBasicDescription()
    var size = UInt32(MemoryLayout.size(ofValue: stream))
    try check(Driver.property(device, &address, 0, nil, &size, &stream))
    guard stream.mFormatID == kAudioFormatLinearPCM,
      let format = AVAudioFormat(streamDescription: &stream)
    else { throw RecordingError.system }
    try check(
      Driver.register(&proc, device, nil) { _, data, _, _, _ in
        call.push(data, format: format)
      })
    try check(Driver.start(device, proc))
  }

  private func check(_ code: OSStatus) throws {
    if code != noErr { throw RecordingError.system }
  }

  func stop() {
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    engine = nil
    if let proc {
      _ = Driver.stop(device, proc)
      _ = Driver.unregister(device, proc)
      self.proc = nil
    }
    if device != 0 {
      _ = Driver.destroyDevice(device)
      device = 0
    }
    if tap != 0 {
      _ = Driver.destroyTap(tap)
      tap = 0
    }
  }
}
