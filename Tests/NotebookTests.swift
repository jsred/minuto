import AVFoundation
import AppKit
import SQLite3

@MainActor func notebookTests(_ app: Minuto, event: NSMenuItem) throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let book = app.notebook
  book.pasteboard = app.pasteboard
  book.directory = folder
  book.keys = TestKeys.mock()
  book.granola.configuration.protocolClasses = [TestGranolaHTTP.self]
  book.granola.interval = 0
  func wait(_ condition: () -> Bool, line: UInt = #line) {
    let limit = Date().addingTimeInterval(8)
    while !condition() && limit.timeIntervalSinceNow > 0 {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    precondition(condition(), "timeout at \(line) in \(book.state)")
  }
  func menu(_ title: String) -> NSMenuItem {
    app.menuWillOpen(app.menu)
    return app.menu.item(withTitle: title)!
  }
  func sql(_ statement: String) {
    var database: OpaquePointer?
    precondition(
      sqlite3_open(folder.appending(path: "meetings.sqlite").path, &database) == SQLITE_OK)
    precondition(sqlite3_exec(database, statement, nil, nil, nil) == SQLITE_OK)
    sqlite3_close(database)
  }
  let db = try History(directory: folder)
  let bad = folder.appending(path: "bad")
  try FileManager.default.createDirectory(
    at: bad.appending(path: "meetings.sqlite"), withIntermediateDirectories: true)
  precondition((try? History(directory: bad)) == nil)
  book.directory = bad
  _ = book.dialog(SilentAlert())
  var warnings = 0
  var choices = [NSApplication.ModalResponse]()
  var micOnly = false
  var keyInput = ""
  var declineUpload = false
  var opened = [URL]()
  book.open = { url in
    opened.append(url)
    return opened.count > 1
  }
  book.dialog = { alert in
    if let form = alert.accessoryView as? NSStackView,
      let field = form.views.last as? NSSecureTextField
    {
      alert.layout()
      let create = form.views.first as! NSButton
      precondition(create.title == book.strings["Create Granola key"])
      precondition(field.frame.width >= 320 && !field.frame.intersects(create.frame))
      field.stringValue = keyInput
      let count = opened.count
      create.performClick(nil)
      precondition(opened.count == count + 1 && field.stringValue == keyInput)
      precondition(
        opened.last?.absoluteString == "granola://open?path=%2Fsettings%2Fintegrations%2Fapi-keys")
      return choices.removeFirst()
    }
    if alert.buttons.count == 2 { return choices.removeFirst() }
    guard let form = alert.accessoryView as? NSStackView else {
      warnings += 1
      return .alertFirstButtonReturn
    }
    if declineUpload {
      let consent = form.views.last as! NSButton
      consent.state = .on
      let cloud = form.views[3] as! NSButton
      cloud.performClick(nil)
      precondition(cloud.state == .off && consent.state == .off)
    }
    if !choices.isEmpty { return choices.removeFirst() }
    (form.views.last as! NSButton).state = .on
    if micOnly {
      (form.views[2] as! NSButton).state = .off
      (form.views[1] as! NSPopUpButton).selectItem(at: 1)
    }
    return .alertFirstButtonReturn
  }
  book.begin(event)
  precondition(warnings == 1 && book.state == .idle)
  book.directory = folder
  choices = [.alertThirdButtonReturn, .alertFirstButtonReturn, .alertSecondButtonReturn]
  book.begin(event)
  precondition(book.state == .idle && book.pasteboard.string(forType: .string)!.contains("Mac"))
  book.browse()
  precondition(book.results.numberOfItems == 0)
  book.begin(event)
  book.begin(event)
  book.toggle()
  wait { book.state == .live }
  book.browse()
  book.deleteMeeting()
  precondition(!book.remove.isEnabled)
  precondition(book.session.title == "Reunión de prueba" && SimulatedDriver.active == 2)
  app.showSettings()
  let settings = app.settings!
  settings.select(.granola)
  precondition(!settings.button("API de Granola…").isEnabled)
  settings.window.close()
  precondition(app.settings == nil && book.state == .live && SimulatedDriver.active == 2)
  app.showSettings()
  precondition(app.applicationShouldTerminate(NSApp) == .terminateCancel)
  precondition(menu("Pausar").target === book)
  let editor = book.notes.documentView as! NSTextView
  editor.string = "El próximo envío. Luis va a revisar el código."
  book.textDidChange(Notification(name: NSText.didChangeNotification))
  book.toggle()
  wait { book.state == .paused }
  precondition(SimulatedDriver.active == 0)
  precondition(menu("Reanudar").action == #selector(Notebook.toggle))
  book.toggle()
  wait { book.state == .live }
  book.end()
  book.end()
  _ = menu("Finalizando…")
  wait { book.state == .idle }
  precondition(app.applicationShouldTerminate(NSApp) == .terminateNow)
  let first = try db.search("ENVIO").first!
  let transcript = try db.transcript(first.id)
  precondition(transcript.components(separatedBy: "\n").count == 4)
  precondition(transcript.contains("Mic.") && transcript.contains("Mac"))
  precondition(first.summary.contains("Luis") && first.summary.contains("Decidimos"))
  try db.append(first.id, seconds: 100, source: "Mac", text: "Único ' % _")
  let reopened = try History(directory: folder)
  let matches = try reopened.search("unico ' % _")
  precondition(matches.count == 1)
  book.search.stringValue = "zzz"
  book.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
  precondition(book.results.numberOfItems == 0)
  micOnly = true
  let adhoc = menu("Nueva transcripción…")
  book.begin(adhoc)
  wait { book.state == .live }
  precondition(SimulatedDriver.active == 1)
  book.toggle()
  wait { book.state == .paused }
  book.end()
  wait { book.state == .idle }
  precondition(book.results.numberOfItems == 2)
  book.begin(adhoc)
  book.end()
  wait { book.state == .idle }
  micOnly = false
  SimulatedDriver.authorized = false
  book.begin(event)
  wait { book.state == .paused }
  SimulatedDriver.authorized = true
  SimulatedDriver.startFailure = true
  book.toggle()
  wait { book.state == .paused }
  SimulatedDriver.startFailure = false
  SimulatedDriver.error = -1
  book.toggle()
  wait { book.state == .paused }
  SimulatedDriver.error = 0
  SimulatedDriver.invalidFormat = true
  book.toggle()
  wait { book.state == .paused }
  SimulatedDriver.invalidFormat = false
  SimulatedDriver.missingMic = true
  book.toggle()
  wait { book.state == .paused }
  SimulatedDriver.missingMic = false
  SimulatedDriver.overflow = true
  book.toggle()
  wait { book.state == .paused }
  SimulatedDriver.overflow = false
  if #available(macOS 26, *) {
    SimulatedRecognition.installed = false
    book.toggle()
    wait { book.state == .paused }
    SimulatedRecognition.installed = true
    SimulatedRecognition.Transcriber.isAvailable = false
    book.toggle()
    wait { book.state == .paused }
    SimulatedRecognition.Transcriber.isAvailable = true
  }
  sql(
    "CREATE TRIGGER fail BEFORE UPDATE OF notes ON meetings BEGIN SELECT RAISE(ABORT,'fail'); END")
  book.end()
  precondition(book.state == .paused)
  sql("DROP TRIGGER fail")
  sql(
    "CREATE TRIGGER fail BEFORE UPDATE OF summary ON meetings BEGIN SELECT RAISE(ABORT,'fail'); END"
  )
  book.end()
  wait { book.state == .paused }
  sql("DROP TRIGGER fail")
  book.end()
  wait { book.state == .idle }
  sql("CREATE TRIGGER fail BEFORE INSERT ON lines BEGIN SELECT RAISE(ABORT,'fail'); END")
  book.begin(event)
  wait { book.state == .paused }
  sql("DROP TRIGGER fail")
  book.end()
  wait { book.state == .idle }
  if #available(macOS 26, *) {
    SimulatedDriver.onPermission = { book.end() }
    book.begin(event)
    wait { book.state == .idle }
    SimulatedDriver.authorized = false
    book.begin(event)
    wait { book.state == .idle }
    SimulatedDriver.onPermission = nil
    SimulatedDriver.authorized = true
    SimulatedRecognition.onInstall = { book.end() }
    book.begin(event)
    wait { book.state == .idle }
    SimulatedRecognition.onInstall = nil
    SimulatedRecognition.onPrepare = { book.end() }
    book.begin(event)
    wait { book.state == .idle }
    SimulatedRecognition.onPrepare = nil
    precondition((try? Samples.require(nil)) == nil)
    var list = AudioBufferList()
    precondition(Samples.copy(&list, format: SimulatedDriver.format) == nil)
    let sample = SimulatedDriver.sample()
    precondition(
      Samples.copy(
        sample.audioBufferList,
        format: AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!) == nil)
    let output = UnsafeMutableAudioBufferListPointer(sample.mutableAudioBufferList)
    output[1].mDataByteSize -= 4
    precondition(Samples.copy(output.unsafePointer, format: sample.format) == nil)
    sample.frameLength = 0
    let input = SpeechInput(Locale(identifier: "en_US"), system: false)
    input.push(sample.audioBufferList, format: sample.format)
    precondition((try? Samples.validate(.error)) == nil)
    let other = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
    let converter = AVAudioConverter(from: other, to: sample.format)!
    precondition((try? Samples.convert(sample, with: converter)) == nil)
  }
  book.search.stringValue = "unico ' % _"
  book.refresh()
  choices = [.alertFirstButtonReturn, .alertSecondButtonReturn]
  book.deleteMeeting()
  precondition(book.results.numberOfItems == 1)
  book.deleteMeeting()
  let deleted = try db.transcript(first.id)
  precondition(deleted.isEmpty && book.results.numberOfItems == 0)
  book.archive.close()
  var checked = false
  let api = book.granola
  Task {
    try! await granolaTests(db, api: api)
    checked = true
  }
  wait { checked }
  typealias Mock = TestGranolaHTTP
  choices = [.alertSecondButtonReturn, .alertFirstButtonReturn, .alertFirstButtonReturn]
  let warningsBeforeOpening = warnings
  book.configure()
  precondition(warnings == warningsBeforeOpening + 1)
  book.configure()
  keyInput = "grn_fixture"
  book.configure()
  choices = [.alertThirdButtonReturn, .alertSecondButtonReturn]
  book.begin(event)
  precondition(book.pasteboard.string(forType: .string)!.contains("Granola"))
  let previousRequests = Mock.requests.count
  declineUpload = true
  book.begin(event)
  wait { book.state == .live }
  book.end()
  wait { book.state == .idle }
  precondition(book.pending.isEmpty && Mock.requests.count == previousRequests)
  declineUpload = false
  book.begin(event)
  wait { book.state == .live }
  Mock.replies = ["offline"]
  book.end()
  wait { book.state == .idle && book.pending.isEmpty }
  precondition(book.send.isEnabled)
  choices = [.alertFirstButtonReturn, .alertSecondButtonReturn]
  book.sendSelected()
  Mock.replies = [Mock.job("queued"), Mock.job("completed"), #"{"summary_text":"Online demo"}"#]
  book.sendSelected()
  book.sendSelected()
  wait { book.pending.isEmpty }
  let stored = try db.search("Online demo")
  precondition(stored.count == 1 && stored[0].summary.contains("Granola") && !book.send.isEnabled)
  choices = [.alertThirdButtonReturn]
  book.configure()
  book.results.selectItem(at: 1)
  book.read()
  choices = [.alertSecondButtonReturn]
  book.sendSelected()
  book.archive.close()
  book.strings = Localization("en")
  choices = [.alertSecondButtonReturn]
  book.begin(event)
  book.supportsSpeech = false
  book.begin(event)
  precondition(book.state == .idle && warnings >= 8)
  sql("DROP TABLE meetings")
  book.refresh()
  book.refresh()
  book.archive.orderOut(nil)
  let topics = Minutes.make(
    notes: "", transcript: String(repeating: "Test. ", count: 3) + "A. B. C. D. E.",
    spanish: false)
  precondition(topics.components(separatedBy: "• ").count == 5)
  let brief = Minutes.make(notes: "Hello", transcript: "", spanish: false)
  precondition(brief.contains("—"))
  let empty = Minutes.make(notes: "", transcript: "", spanish: false)
  precondition(empty == "No content.")
  let briefES = Minutes.make(notes: "", transcript: "", spanish: true)
  precondition(briefES == "Sin contenido.")
  let english = Minutes.make(notes: "We agreed. Sam will send.", transcript: "", spanish: false)
  precondition(
    english.contains("Possible decisions\n• We agreed") && english.contains("Sam will send"))
  print("Consent, dual input, pause, resume, errors, SQLite and summaries passed")
}
