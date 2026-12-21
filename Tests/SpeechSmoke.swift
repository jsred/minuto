#if SPEECH_SMOKE
  import AVFoundation

  @main enum SpeechSmoke {
    static func main() async throws {
      for (language, file, decision, owner) in [
        ("es_MX", "es", "martes", "Ana"), ("en_US", "en", "Tuesday", "Alex"),
      ] {
        let locale = try await SpeechInput.install(language)
        let mic = SpeechInput(locale, system: false)
        let output = SpeechInput(locale, system: true)
        try await mic.prepare()
        try await output.prepare()
        let url = URL(fileURLWithPath: CommandLine.arguments[1]).appending(path: file + ".aiff")
        let audio = try AVAudioFile(forReading: url)
        let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 1024)!
        while audio.framePosition < audio.length {
          try audio.read(into: buffer)
          mic.push(buffer.audioBufferList, format: buffer.format)
          output.push(buffer.audioBufferList, format: buffer.format)
        }
        mic.end()
        output.end()
        let lines = Collected()
        async let first: Void = mic.listen { await lines.append($0) }
        async let second: Void = output.listen { await lines.append($0) }
        _ = try await (first, second)
        for system in [true, false] {
          let transcript = await lines.text(system)
          print(locale.identifier, system ? "Mac" : "Mic", transcript)
          precondition(
            transcript.localizedStandardContains(decision)
              && transcript.localizedStandardContains(owner))
          let summary = Minutes.make(notes: "", transcript: transcript, spanish: file == "es")
          precondition(summary.contains(owner) && summary.contains(decision))
        }
      }
    }
    actor Collected {
      var lines = [Utterance]()
      func append(_ line: Utterance) { lines.append(line) }
      func text(_ system: Bool) -> String {
        lines.filter { $0.system == system }.map(\.text).joined(separator: " ")
      }
    }
  }
#endif
