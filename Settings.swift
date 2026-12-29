import AppKit
import EventKit
import ServiceManagement

private final class AgendaList: NSStackView {
  override var isFlipped: Bool { true }
}

@MainActor
final class Settings: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
  enum Page: Int, CaseIterable {
    case general, calendars, speech, granola, linear
    var title: String { ["General", "Calendars", "Transcription", "Granola", "Linear"][rawValue] }
    var symbol: String {
      ["gearshape", "calendar", "waveform", "text.bubble", "checklist"][rawValue]
    }
  }

  private unowned let app: Minuto
  private var strings: Localization { app.notebook.strings }
  private(set) var page = Page.general
  let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 744, height: 454),
    styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
    defer: true)
  let navigation = NSTableView()
  let content = NSStackView()
  private let login = NSSwitch()
  private let keyButton = NSButton()
  private let list = NSScrollView()
  private let width: CGFloat = 480

  init(_ app: Minuto) {
    self.app = app
    super.init()
    window.isReleasedWhenClosed = false
    window.isRestorable = false
    window.delegate = self
    list.widthAnchor.constraint(equalToConstant: width).isActive = true
    list.heightAnchor.constraint(equalToConstant: 235).isActive = true
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.isMovableByWindowBackground = true
    let root = window.contentView!
    let side = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 202, height: 454))
    side.material = .sidebar
    root.addSubview(side)
    let icon = NSImageView(frame: NSRect(x: 16, y: 352, width: 52, height: 52))
    icon.image = NSApp.applicationIconImage
    side.addSubview(icon)
    let name = NSTextField(labelWithString: "Minuto")
    name.font = .systemFont(ofSize: 18, weight: .semibold)
    name.frame = NSRect(x: 75, y: 377, width: 116, height: 23)
    side.addSubview(name)
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    let detail = NSTextField(labelWithString: version ?? "")
    detail.textColor = .secondaryLabelColor
    detail.font = .systemFont(ofSize: 12)
    detail.frame = NSRect(x: 75, y: 358, width: 116, height: 17)
    side.addSubview(detail)
    let scroll = NSScrollView(frame: NSRect(x: 0, y: 102, width: 202, height: 230))
    scroll.drawsBackground = false
    scroll.automaticallyAdjustsContentInsets = false
    navigation.headerView = nil
    navigation.style = .sourceList
    navigation.rowHeight = 34
    navigation.backgroundColor = .clear
    navigation.allowsEmptySelection = false
    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("sections"))
    column.resizingMask = .autoresizingMask
    navigation.addTableColumn(column)
    navigation.dataSource = self
    navigation.delegate = self
    scroll.documentView = navigation
    side.addSubview(scroll)
    content.orientation = .vertical
    content.alignment = .leading
    content.spacing = 16
    content.translatesAutoresizingMaskIntoConstraints = false
    root.addSubview(content)
    NSLayoutConstraint.activate([
      content.topAnchor.constraint(equalTo: root.topAnchor, constant: 44),
      content.leadingAnchor.constraint(equalTo: side.trailingAnchor, constant: 31),
      content.widthAnchor.constraint(equalToConstant: width),
    ])
    navigation.selectRowIndexes([0], byExtendingSelection: false)
    window.center()
  }

  func show() {
    localize()
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func windowWillClose(_ notification: Notification) {
    app.settings = nil
  }

  func localize() {
    window.title = strings["Settings"]
    navigation.reloadData(
      forRowIndexes: IndexSet(integersIn: Page.allCases.indices), columnIndexes: [0])
    render()
  }

  func numberOfRows(in tableView: NSTableView) -> Int { Page.allCases.count }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView?
  {
    let section = Page.allCases[row]
    let cell = NSTableCellView()
    let icon = NSImageView(frame: NSRect(x: 4, y: 7, width: 20, height: 20))
    icon.image = NSImage(systemSymbolName: section.symbol, accessibilityDescription: nil)
    icon.contentTintColor = .controlAccentColor
    cell.addSubview(icon)
    cell.imageView = icon
    let label = NSTextField(labelWithString: strings[section.title])
    label.frame = NSRect(x: 31, y: 8, width: 136, height: 18)
    cell.addSubview(label)
    cell.textField = label
    return cell
  }

  func tableViewSelectionDidChange(_ notification: Notification) {
    guard let section = Page(rawValue: navigation.selectedRow) else { return }
    page = section
    render()
  }

  private func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular)
    -> NSTextField
  {
    let view = NSTextField(labelWithString: strings[text])
    view.font = .systemFont(ofSize: size, weight: weight)
    return view
  }

  private func hint(_ key: String) {
    let view = NSTextField(wrappingLabelWithString: strings[key])
    view.font = .systemFont(ofSize: 12)
    view.textColor = .secondaryLabelColor
    view.preferredMaxLayoutWidth = width
    view.widthAnchor.constraint(equalToConstant: width).isActive = true
    content.addArrangedSubview(view)
  }

  private func row(_ key: String, _ control: NSControl, action: Selector, target: AnyObject? = nil)
    -> NSStackView
  {
    let title = label(key)
    control.setAccessibilityLabel(title.stringValue)
    control.target = target ?? self
    control.action = action
    let view = NSStackView(views: [title, NSView(), control])
    view.alignment = .centerY
    view.widthAnchor.constraint(equalToConstant: width - 32).isActive = true
    view.heightAnchor.constraint(equalToConstant: 48).isActive = true
    return view
  }

  private func group(_ rows: NSView...) {
    let box = NSBox()
    box.boxType = .custom
    box.titlePosition = .noTitle
    box.cornerRadius = 11
    box.fillColor = .controlBackgroundColor
    box.borderColor = .separatorColor
    box.contentViewMargins = .zero
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.spacing = 0
    for (i, row) in rows.enumerated() {
      if i > 0 {
        let line = NSBox()
        line.boxType = .separator
        line.widthAnchor.constraint(equalToConstant: width - 32).isActive = true
        stack.addArrangedSubview(line)
      }
      stack.addArrangedSubview(row)
    }
    box.contentView = stack
    box.widthAnchor.constraint(equalToConstant: width).isActive = true
    box.heightAnchor.constraint(equalToConstant: stack.fittingSize.height + 6).isActive = true
    content.addArrangedSubview(box)
  }

  private func render() {
    content.arrangedSubviews.forEach { $0.removeFromSuperview() }
    content.addArrangedSubview(label(page.title, size: 24, weight: .bold))
    switch page {
    case .general:
      let language = NSPopUpButton()
      language.addItems(withTitles: Language.allCases.map(strings.name))
      language.selectItem(at: Language.allCases.firstIndex(of: strings.language)!)
      login.state = app.service.status == .enabled ? .on : .off
      group(
        row("Language", language, action: #selector(Minuto.changeLanguage), target: app),
        row("Open at Login", login, action: #selector(toggleLogin)))
      hint("Background hint")
      let updates = NSButton(title: strings["Check for Updates…"], target: nil, action: nil)
      group(row("Updates", updates, action: #selector(Minuto.checkUpdates), target: app))
      hint("Update hint")
    case .calendars:
      calendars()
    case .speech:
      let language = NSPopUpButton()
      language.addItems(withTitles: [strings["Match app language"], "Español", "English"])
      language.selectItem(at: Language.allCases.firstIndex(of: app.notebook.speechLanguage)!)
      let audio = NSSwitch()
      audio.state = app.notebook.includeMac ? .on : .off
      group(
        row("Meeting language", language, action: #selector(setLanguage)),
        row("Include all Mac audio", audio, action: #selector(setAudio)))
      hint("Speech defaults")
      content.addArrangedSubview(label("Privacy", size: 15, weight: .semibold))
      hint("Recording hint")
    case .granola:
      let configured = app.notebook.keys.read() != nil
      keyButton.title = strings["Granola API…"]
      updateKeyAccess()
      let cloud = NSSwitch()
      cloud.isEnabled = configured
      cloud.state = configured && app.notebook.useGranola ? .on : .off
      group(
        row(configured ? "Saved key" : "Missing key", keyButton, action: #selector(configureKey)),
        row("Use Granola", cloud, action: #selector(setGranola)))
      hint(configured ? "Granola defaults" : "Key setup")
      content.addArrangedSubview(label("Privacy", size: 15, weight: .semibold))
      hint("Cloud disclosure")
    case .linear:
      let configured = app.linear.keys.read() != nil
      let button = NSButton(title: strings["Linear API…"], target: nil, action: nil)
      group(
        row(configured ? "Saved key" : "Missing key", button, action: #selector(configureLinear)))
      hint(configured ? "Linear import hint" : "Linear setup")
      content.addArrangedSubview(label("Privacy", size: 15, weight: .semibold))
      hint("Linear privacy")
    }
  }

  func refreshAgenda() {
    login.state = app.service.status == .enabled ? .on : .off
    if page == .calendars { render() }
  }

  private func calendars() {
    if !app.permitted {
      hint("Enable Full Access for Minuto")
      if type(of: app.store).authorizationStatus(for: .event) == .notDetermined {
        content.addArrangedSubview(
          NSButton(
            title: strings["Allow Minuto to Read Events…"], target: app,
            action: #selector(Minuto.request)))
      } else {
        content.addArrangedSubview(
          NSButton(
            title: strings["Privacy & Security → Calendars"], target: self,
            action: #selector(permissions)))
      }
      return
    }
    let accounts = NSButton(
      title: strings["Internet Accounts…"], target: self, action: #selector(internetAccounts))
    if app.calendars.isEmpty {
      hint("Select a calendar or enable Google in Internet Accounts.")
      content.addArrangedSubview(accounts)
      return
    }
    hint("Agenda hint")
    let position = list.contentView.bounds.origin
    let stack = AgendaList()
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 8
    stack.edgeInsets = NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)
    var source = ""
    for calendar in app.calendars {
      if source != calendar.source.sourceIdentifier {
        source = calendar.source.sourceIdentifier
        let account = NSTextField(labelWithString: calendar.source.title)
        account.font = .systemFont(ofSize: 12, weight: .semibold)
        account.textColor = .secondaryLabelColor
        account.lineBreakMode = .byTruncatingTail
        account.widthAnchor.constraint(equalToConstant: width - 50).isActive = true
        stack.addArrangedSubview(account)
      }
      let check = NSButton(
        checkboxWithTitle: calendar.title, target: app, action: #selector(Minuto.toggle))
      check.identifier = NSUserInterfaceItemIdentifier(calendar.calendarIdentifier)
      check.state = app.selected.contains(calendar.calendarIdentifier) ? .on : .off
      check.toolTip = calendar.title
      check.lineBreakMode = .byTruncatingTail
      check.widthAnchor.constraint(equalToConstant: width - 50).isActive = true
      stack.addArrangedSubview(check)
    }
    list.hasVerticalScroller = true
    list.borderType = .bezelBorder
    stack.setFrameSize(NSSize(width: width - 18, height: stack.fittingSize.height))
    list.documentView = stack
    list.contentView.scroll(to: position)
    content.addArrangedSubview(list)
    let reset = NSButton(
      title: strings["Restore Automatic Selection"], target: app, action: #selector(Minuto.reset))
    let actions = NSStackView(views: [reset, NSView(), accounts])
    actions.widthAnchor.constraint(equalToConstant: width).isActive = true
    content.addArrangedSubview(actions)
  }

  @objc private func permissions() {
    _ = app.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
  }
  @objc private func internetAccounts() {
    _ = app.open(
      URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!)
  }
  @objc private func toggleLogin() {
    app.startup()
    login.state = app.service.status == .enabled ? .on : .off
  }
  @objc private func setLanguage(_ sender: NSPopUpButton) {
    app.notebook.speechLanguage = Language.allCases[sender.indexOfSelectedItem]
  }
  @objc private func setAudio(_ sender: NSSwitch) { app.notebook.includeMac = sender.state == .on }
  @objc private func setGranola(_ sender: NSSwitch) {
    app.notebook.useGranola = sender.state == .on
  }
  @objc private func configureKey() {
    app.notebook.configure()
    render()
  }
  @objc private func configureLinear() {
    let create = NSButton(
      title: strings["Create Linear key"], target: self, action: #selector(openLinearKeys))
    app.checklistPanel?.cancelImport()
    app.linear.keys.configure(strings, create: create, dialog: app.linearDialog)
    render()
  }
  @objc private func openLinearKeys() {
    _ = app.open(URL(string: "https://linear.app/settings/account/security")!)
  }
  func updateKeyAccess() { keyButton.isEnabled = app.notebook.state == .idle }
}
