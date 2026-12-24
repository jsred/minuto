import AppKit

extension NSAlert {
  static func runModalResponse(_ alert: NSAlert) -> NSApplication.ModalResponse { alert.runModal() }
}

private final class ConsentButton: NSButton {
  @objc func resetConsent() { state = .off }
}

@MainActor
final class Notebook: NSObject, NSTextViewDelegate, NSSearchFieldDelegate, NSWindowDelegate {
  enum State: String {
    case idle
    case preparing = "Preparing speech…"
    case live = "Transcribing"
    case draining = "Pausing…"
    case paused = "Paused"
    case finishing = "Finishing…"
  }
  var strings = Localization(nil)
  var defaults = UserDefaults.standard
  var speechLanguage: Language {
    get { Language(rawValue: defaults.string(forKey: "speechLanguage") ?? "") ?? .system }
    set { defaults.set(newValue.rawValue, forKey: "speechLanguage") }
  }
  var includeMac: Bool {
    get { !defaults.bool(forKey: "microphoneOnly") }
    set { defaults.set(!newValue, forKey: "microphoneOnly") }
  }
  var useGranola: Bool {
    get { !defaults.bool(forKey: "localSummaryOnly") }
    set { defaults.set(!newValue, forKey: "localSummaryOnly") }
  }
  var directory = History.directory
  var keys = GranolaKey()
  var open: (URL) -> Bool = NSWorkspace.shared.open
  var granola = Granola()
  private var sendWhenFinished = false
  private(set) var pending = Set<String>()
  lazy var send = NSButton()
  var supportsSpeech = true
  func makeCapture() -> Capture? {
    if #available(macOS 26, *), supportsSpeech { return LocalCapture() }
    return nil
  }
  var dialog: (NSAlert) -> NSApplication.ModalResponse = NSAlert.runModalResponse
  var pasteboard = NSPasteboard.general
  var changed: () -> Void = {}
  private(set) var state = State.idle {
    didSet {
      updateControls()
      changed()
    }
  }
  private var history: History?
  private var capture: Capture?
  private var id = ""
  private var language = ""
  private var system = true
  private var start = Date()
  private var problem = ""
  private var unsaved = [(Double, String, String)]()
  private var entries = [Entry]()

  lazy var status = NSTextField(labelWithString: "")
  lazy var notes = NSTextView.scrollableTextView()
  lazy var liveText = NSTextView.scrollableTextView()
  lazy var pause = NSButton()
  lazy var finish = NSButton()
  lazy var search = NSSearchField()
  lazy var results = NSPopUpButton()
  lazy var remove = NSButton()
  lazy var reading = NSTextView.scrollableTextView()
  private var editor: NSTextView { notes.documentView as! NSTextView }
  private var live: NSTextView { liveText.documentView as! NSTextView }
  private var reader: NSTextView { reading.documentView as! NSTextView }

  private func window(_ views: [NSView]) -> NSWindow {
    let panel = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 580, height: 520),
      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: true)
    panel.isReleasedWhenClosed = false
    panel.isRestorable = false
    panel.minSize = NSSize(width: 440, height: 390)
    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.spacing = 10
    stack.alignment = .leading
    stack.edgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
    panel.contentView = stack
    for view in views {
      view.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36).isActive = true
      if let scroll = view as? NSScrollView {
        scroll.borderType = .bezelBorder
        let text = scroll.documentView as! NSTextView
        text.isRichText = false
        text.isEditable = text === editor
        text.font = .systemFont(ofSize: 14)
        text.textContainerInset = NSSize(width: 10, height: 10)
        text.isAutomaticTextCompletionEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isContinuousSpellCheckingEnabled = false
      }
    }
    panel.center()
    return panel
  }

  private lazy var notesLabel = NSTextField(labelWithString: "")
  private lazy var transcriptLabel = NSTextField(labelWithString: "")
  lazy var session: NSWindow = {
    editor.delegate = self
    editor.allowsUndo = true
    pause.target = self
    pause.action = #selector(toggle)
    finish.target = self
    finish.action = #selector(end)
    let controls = NSStackView(views: [status, NSView(), pause, finish])
    status.font = .boldSystemFont(ofSize: 13)
    let panel = window([controls, notesLabel, notes, transcriptLabel, liveText])
    notes.heightAnchor.constraint(equalTo: liveText.heightAnchor).isActive = true
    return panel
  }()

  lazy var archive: NSWindow = {
    search.delegate = self
    results.target = self
    results.action = #selector(read)
    send.target = self
    send.action = #selector(sendSelected)
    remove.target = self
    remove.action = #selector(deleteMeeting)
    results.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let panel = window([search, NSStackView(views: [results, send, remove]), reading])
    panel.delegate = self
    return panel
  }()

  func windowWillClose(_ notification: Notification) {
    entries.removeAll()
    results.removeAllItems()
    reader.string = ""
    search.stringValue = ""
  }

  private func show(_ panel: NSWindow) {
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  private func updateControls() {
    status.stringValue =
      strings[state.rawValue] + " · " + (system ? strings["Mic + Mac"] : strings["Mic"])
    pause.title = strings[state == .paused ? "Resume" : "Pause"]
    pause.isEnabled = state == .live || state == .paused
    finish.title = strings["Finish"]
    finish.isEnabled = state != .finishing
    editor.isEditable = state != .finishing
  }

  func addActions(_ menu: NSMenu, event: String? = nil) {
    func add(_ key: String, _ symbol: String, _ action: Selector) {
      let item = menu.addItem(withTitle: strings[key], action: action, keyEquivalent: "")
      item.target = self
      item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      item.representedObject = event
    }
    if state == .idle {
      add(event == nil ? "New Transcription…" : "Transcribe Event…", "waveform", #selector(begin))
    } else if event == nil {
      add(state.rawValue, "note.text", #selector(showNotes))
      if state == .live { add("Pause", "pause.fill", #selector(toggle)) }
      if state == .paused { add("Resume", "play.fill", #selector(toggle)) }
      if state != .finishing { add("Finish", "stop.fill", #selector(end)) }
    }
    if event == nil {
      add("Meeting History…", "clock.arrow.circlepath", #selector(browse))
    }
  }

  @objc private func openGranolaKeys() {
    let url = URL(string: "granola://open?path=%2Fsettings%2Fintegrations%2Fapi-keys")!
    if !open(url) { warn(strings["Cannot open Granola"]) }
  }

  @objc func configure() {
    let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 25))
    field.placeholderString = "grn_…"
    let configured = keys.read() != nil
    let alert = NSAlert()
    alert.messageText = strings[configured ? "Replace key" : "Connect Granola"]
    alert.informativeText = strings["Key instructions"]
    alert.addButton(withTitle: strings["Save"])
    alert.addButton(withTitle: strings["Cancel"])
    if configured { alert.addButton(withTitle: strings["Disconnect"]) }
    // An accessory button keeps the dialog and any text in the secure field intact.
    let create = NSButton(
      title: strings["Create Granola key"], target: self, action: #selector(openGranolaKeys))
    create.image = NSImage(systemSymbolName: "arrow.up.right", accessibilityDescription: nil)
    create.imagePosition = .imageTrailing
    let form = NSStackView(views: [create, field])
    form.orientation = .vertical
    form.alignment = .leading
    form.spacing = 10
    field.widthAnchor.constraint(equalToConstant: 320).isActive = true
    form.setFrameSize(form.fittingSize)
    alert.accessoryView = form
    alert.window.initialFirstResponder = field
    do throws(GranolaError) {
      switch dialog(alert) {
      case .alertFirstButtonReturn: try keys.save(field.stringValue)
      case .alertThirdButtonReturn: try keys.clear()
      default: return
      }
    } catch { warn(strings[error.rawValue]) }
  }

  @objc func begin(_ sender: NSMenuItem) {
    guard state == .idle else { return }
    guard let source = makeCapture() else {
      warn(strings["Requires macOS 26 or later."])
      return
    }
    let title = NSTextField(string: sender.representedObject as? String ?? "")
    title.placeholderString = strings["Untitled"]
    let locales = NSPopUpButton()
    locales.addItems(withTitles: ["Español", "English"])
    let english =
      speechLanguage == .system
      ? strings.day.locale.language.languageCode == "en" : speechLanguage == .english
    locales.selectItem(at: english ? 1 : 0)
    let audio = NSButton(
      checkboxWithTitle: strings["Include all Mac audio"], target: nil, action: nil)
    audio.state = includeMac ? .on : .off
    let cloud = NSButton(checkboxWithTitle: strings["Use Granola"], target: nil, action: nil)
    cloud.isEnabled = keys.read() != nil
    cloud.state = cloud.isEnabled && useGranola ? .on : .off
    let consent = ConsentButton(
      checkboxWithTitle: strings["Everyone has agreed"], target: nil, action: nil)
    cloud.target = consent
    cloud.action = #selector(ConsentButton.resetConsent)
    let alert = NSAlert()
    alert.messageText = strings["New Transcription…"]
    alert.informativeText =
      strings["Privacy notice"] + "\n\n" + strings[cloud.isEnabled ? "Cloud disclosure" : "No key"]
    alert.addButton(withTitle: strings["Start"])
    alert.addButton(withTitle: strings["Cancel"])
    alert.addButton(withTitle: strings["Copy notice"])
    let form = NSStackView(views: [title, locales, audio, cloud, consent])
    form.orientation = .vertical
    form.alignment = .leading
    form.frame = NSRect(x: 0, y: 0, width: 340, height: 154)
    title.widthAnchor.constraint(equalToConstant: 335).isActive = true
    alert.accessoryView = form
    alert.layout()
    alert.window.initialFirstResponder = title
    while true {
      let choice = dialog(alert)
      if choice == .alertThirdButtonReturn {
        pasteboard.clearContents()
        pasteboard.setString(
          strings[cloud.state == .on ? "Cloud notice" : "Participant notice"], forType: .string)
        continue
      }
      guard choice == .alertFirstButtonReturn else { return }
      if consent.state == .on { break }
      alert.messageText = strings["Confirm consent first."]
    }
    let name = Meeting.displayTitle(title.stringValue, untitled: strings["Untitled"])
    id = UUID().uuidString
    guard write({ try $0.create(name, id: id) }) else { return }
    language = locales.indexOfSelectedItem == 0 ? "es_MX" : "en_US"
    system = audio.state == .on
    sendWhenFinished = cloud.state == .on
    session.title = name
    editor.string = ""
    editor.undoManager?.removeAllActions()
    live.string = ""
    notesLabel.stringValue = strings["Notes"]
    transcriptLabel.stringValue = strings["Transcript"]
    start = Date()
    launch(source)
    showNotes()
  }

  @objc func showNotes() {
    show(session)
    session.makeFirstResponder(editor)
  }

  private func launch(_ source: Capture) {
    problem = ""
    capture = source
    state = .preparing
    transcriptLabel.stringValue = system ? strings["Waiting for Mac"] : strings["Transcript"]
    Task {
      var offset = 0.0
      do {
        try await source.run(language, system: system) {
          offset = Date().timeIntervalSince(self.start)
          self.state = .live
        } receive: { line in
          if line.system { self.transcriptLabel.stringValue = self.strings["Transcript"] }
          let time = max(0, Int(offset + line.seconds))
          let label =
            String(format: "%02d:%02d", time / 60, time % 60) + "  "
            + self.strings[line.system ? "Mac" : "Mic"]
          self.live.textStorage?.append(
            NSAttributedString(
              string: label + "  ·  " + line.text + "\n",
              attributes: [
                .font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.textColor,
              ]))
          self.live.scrollToEndOfDocument(nil)
          self.unsaved.append((offset + line.seconds, label, line.text))
          if self.unsaved.count == 1 {
            do { try self.flush() } catch {
              self.problem = self.strings["Storage failed"]
              source.stop()
            }
          }
        }
      } catch {
        if let reason = error as? RecordingError {
          problem = strings[reason.rawValue]
        } else {
          problem = strings["Capture failed"] + "\n" + error.localizedDescription
        }
      }
      capture = nil
      if state == .finishing {
        complete()
      } else {
        state = .paused
        if !problem.isEmpty {
          warn(problem)
          problem = ""
        }
      }
    }
  }

  private func flush() throws {
    while let (seconds, label, text) = unsaved.first {
      try history!.append(id, seconds: seconds, source: label, text: text)
      unsaved.removeFirst()
    }
  }

  @objc func toggle() {
    if state == .live {
      state = .draining
      capture?.stop()
    } else if state == .paused, let source = makeCapture(), write({ _ in try flush() }) {
      launch(source)
    }
  }

  @objc func end() {
    guard state != .idle, state != .finishing else { return }
    state = .finishing
    if let capture { capture.stop() } else { complete() }
  }

  private func complete() {
    var transcript = ""
    let notes = editor.string
    guard
      write({ db in
        try flush()
        try db.save(id, notes: notes)
        transcript = try db.transcript(id, labels: false)
      })
    else {
      state = .paused
      return
    }
    let spanish = language == "es_MX"
    Task {
      let summary = await Task.detached {
        Minutes.make(notes: notes, transcript: transcript, spanish: spanish)
      }.value
      guard write({ try $0.finish(id, summary: summary) }) else {
        state = .paused
        return
      }
      session.orderOut(nil)
      live.string = ""
      editor.string = ""
      editor.undoManager?.removeAllActions()
      state = .idle
      search.stringValue = ""
      if sendWhenFinished && !transcript.isEmpty { upload(id) }
      browse()
      if !problem.isEmpty { warn(problem) }
    }
  }

  @objc func sendSelected() {
    let index = results.indexOfSelectedItem
    guard entries.indices.contains(index), send.isEnabled else { return }
    let entry = entries[index]
    let alert = NSAlert()
    alert.messageText = entry.title
    alert.informativeText = strings["Cloud disclosure"] + "\n\n" + strings["Send confirmation"]
    alert.addButton(withTitle: strings["Cancel"])
    alert.addButton(withTitle: strings["Send to Granola"])
    if dialog(alert) == .alertSecondButtonReturn {
      upload(entry.id)
      read()
    }
  }

  private func upload(_ meetingID: String) {
    guard let key = keys.read() else {
      warn(strings["No key"])
      return
    }
    write { db in
      let payload = try db.granolaImport(meetingID)
      pending.insert(meetingID)
      Task {
        var failure: GranolaError?
        do {
          let text = try await granola.summarize(payload, key: key)
          write { try $0.finish(meetingID, summary: "Granola\n\n" + text) }
        } catch {
          failure = error as? GranolaError ?? .failed
        }
        pending.remove(meetingID)
        if archive.isVisible { refresh(keepingSelection: true) }
        if let failure {
          warn(
            payload.title + "\n\n" + strings[failure.rawValue] + "\n\n" + strings["Saved locally"])
        }
      }
    }
  }

  func textDidChange(_ notification: Notification) {
    write { try $0.save(id, notes: editor.string) }
  }

  @objc func browse() {
    archive.title = strings["Meeting History…"].replacingOccurrences(of: "…", with: "")
    remove.title = strings["Delete…"]
    send.title = strings["Send to Granola"]
    search.placeholderString = strings["Search meetings, notes and transcripts"]
    refresh()
    show(archive)
    archive.makeFirstResponder(search)
  }

  func controlTextDidChange(_ obj: Notification) { refresh() }

  func refresh(keepingSelection: Bool = false) {
    let selected = results.indexOfSelectedItem
    let previous =
      keepingSelection && entries.indices.contains(selected) ? entries[selected].id : nil
    write { db in
      entries = try db.search(search.stringValue)
      results.removeAllItems()
      for row in entries {
        results.menu?.addItem(
          withTitle: row.date + "  ·  " + row.title, action: nil, keyEquivalent: "")
      }
      results.selectItem(at: entries.firstIndex { $0.id == previous } ?? 0)
      read()
    }
  }

  @objc func read() {
    send.isEnabled = false
    remove.isEnabled = false
    let index = results.indexOfSelectedItem
    guard entries.indices.contains(index) else {
      reader.string = strings["No meetings found"]
      return
    }
    let entry = entries[index]
    let busy = pending.contains(entry.id)
    remove.isEnabled = !busy && (state == .idle || entry.id != id)
    send.isEnabled = remove.isEnabled && !entry.summary.hasPrefix("Granola\n\n")
    write { db in
      reader.string = try [
        (busy ? strings["Granola pending"] + "\n\n" : "") + entry.summary, strings["Notes"],
        entry.notes, strings["Transcript"],
        db.transcript(entry.id),
      ].joined(separator: "\n\n")
      reader.scrollToBeginningOfDocument(nil)
    }
  }

  @objc func deleteMeeting() {
    let index = results.indexOfSelectedItem
    guard entries.indices.contains(index), remove.isEnabled else { return }
    let entry = entries[index]
    let alert = NSAlert()
    alert.messageText = entry.title
    alert.informativeText = strings["Confirm deletion"]
    alert.addButton(withTitle: strings["Cancel"])
    alert.addButton(withTitle: strings["Delete"])
    guard dialog(alert) == .alertSecondButtonReturn else { return }
    write { try $0.delete(entry.id) }
    refresh()
  }

  @discardableResult private func write(_ action: (History) throws -> Void) -> Bool {
    do {
      if history == nil { history = try History(directory: directory) }
      try action(history!)
      return true
    } catch {
      warn(strings["Storage failed"] + "\n" + error.localizedDescription)
      return false
    }
  }

  private func warn(_ message: String) {
    let alert = NSAlert()
    alert.messageText = "Minuto"
    alert.informativeText = message
    _ = dialog(alert)
  }
}
