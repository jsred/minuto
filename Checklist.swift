import AppKit

struct Checklist {
  struct Item: Codable {
    var title: String
    var done = false
  }

  let key: String
  private let defaults: UserDefaults
  var items: [Item] {
    didSet {
      if items.isEmpty {
        defaults.removeObject(forKey: key)
      } else if let data = try? PropertyListEncoder().encode(items) {
        defaults.set(data, forKey: key)
      }
    }
  }

  init(day: Date, defaults: UserDefaults) {
    // A civil date keeps each list on the same day across time zone changes.
    key = Self.key(for: day)
    self.defaults = defaults
    items =
      defaults.data(forKey: key).flatMap {
        try? PropertyListDecoder().decode([Item].self, from: $0)
      } ?? []
  }

  static func key(for day: Date) -> String {
    let date = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
    return "tasks.\(date.year!)-\(date.month!)-\(date.day!)"
  }

  var progress: String { "\(items.filter(\.done).count)/\(items.count)" }
}

// Menu bar apps have no Edit menu to dispatch keyboard shortcuts.
private final class TaskWindow: NSPanel {
  private let actions = [
    "a": #selector(NSText.selectAll(_:)), "x": #selector(NSText.cut(_:)),
    "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
    "w": #selector(NSWindow.performClose(_:)),
  ]

  override func close() {
    makeFirstResponder(nil)
    super.close()
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
      let key = event.charactersIgnoringModifiers, let action = actions[key]
    {
      return tryToPerform(action, with: nil)
        || firstResponder?.tryToPerform(action, with: nil) == true
    }
    return super.performKeyEquivalent(with: event)
  }
}

private final class TaskRows: NSStackView {
  override var isFlipped: Bool { true }
}

final class ChecklistPanel: NSObject {
  let window: NSPanel = TaskWindow(
    contentRect: NSRect(x: 0, y: 0, width: 400, height: 356),
    styleMask: [.titled, .closable], backing: .buffered, defer: false)
  let input = NSTextField()
  let rows: NSStackView = TaskRows()
  private var controls = [(check: NSButton, title: NSTextField)]()
  private let date = NSTextField(labelWithString: "")
  private let today = NSButton()
  private let add = NSButton()
  private let previous = NSButton()
  private let next = NSButton()
  private let defaults: UserDefaults
  private let now: () -> Date
  private var strings: Localization
  private var day: Date
  private var list: Checklist
  private var followsToday = true

  init(defaults: UserDefaults, strings: Localization, now: @escaping () -> Date) {
    self.defaults = defaults
    self.strings = strings
    self.now = now
    day = now()
    list = Checklist(day: day, defaults: defaults)
    super.init()
    window.isReleasedWhenClosed = false
    window.center()
    window.setFrameAutosaveName("Checklist")
    date.font = .systemFont(ofSize: 14, weight: .semibold)
    date.setContentHuggingPriority(.defaultLow, for: .horizontal)
    for (button, symbol, offset) in [(previous, "chevron.left", -1), (next, "chevron.right", 1)] {
      button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      button.imagePosition = .imageOnly
      button.bezelStyle = .roundRect
      button.tag = offset
      button.target = self
      button.action = #selector(changeDay)
    }
    today.bezelStyle = .roundRect
    today.tag = 0
    today.target = self
    today.action = #selector(changeDay)
    let navigation = NSStackView(views: [date, today, previous, next])
    input.bezelStyle = .roundedBezel
    input.usesSingleLineMode = true
    input.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    input.target = self
    input.action = #selector(addTask)
    add.bezelStyle = .rounded
    add.target = self
    add.action = #selector(addTask)
    let entry = NSStackView(views: [input, add])

    rows.orientation = .vertical
    rows.alignment = .leading
    rows.spacing = 10
    let scroll = NSScrollView()
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.drawsBackground = false
    scroll.documentView = rows
    rows.translatesAutoresizingMaskIntoConstraints = false
    let content = NSStackView(views: [navigation, entry, scroll])
    content.orientation = .vertical
    content.alignment = .width
    content.spacing = 14
    content.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 16, right: 16)
    window.contentView = content
    NSLayoutConstraint.activate([
      rows.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
      rows.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
      rows.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
    ])
  }

  func show() {
    select(now())
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(input)
  }

  func refresh(_ localization: Localization) {
    let isToday = list.key == Checklist.key(for: now())
    if strings.language != localization.language || followsToday != isToday {
      strings = localization
      select(followsToday ? now() : day)
    }
  }

  @objc private func changeDay(_ sender: NSButton) {
    let offset = sender.tag
    select(offset == 0 ? now() : Calendar.current.date(byAdding: .day, value: offset, to: day)!)
    window.makeFirstResponder(input)
  }

  private func select(_ day: Date) {
    window.makeFirstResponder(nil)
    self.day = day
    list = Checklist(day: day, defaults: defaults)
    followsToday = list.key == Checklist.key(for: now())
    let label = strings.day.string(from: day)
    date.stringValue = label.prefix(1).uppercased() + label.dropFirst()
    today.title = strings["Today"]
    today.isEnabled = !followsToday
    previous.toolTip = strings["Previous day"]
    previous.setAccessibilityLabel(previous.toolTip)
    next.toolTip = strings["Next day"]
    next.setAccessibilityLabel(next.toolTip)
    input.placeholderString = strings["New task"]
    add.title = strings["Add"]
    render()
    window.contentView?.layoutSubtreeIfNeeded()
    rows.scroll(.zero)
  }

  private func updateProgress() {
    window.title = strings["Tasks"] + "  ·  " + list.progress
  }

  private func render() {
    updateProgress()
    controls.removeAll()
    for row in rows.arrangedSubviews { row.removeFromSuperview() }
    if list.items.isEmpty {
      let empty = NSTextField(labelWithString: strings["No tasks for this day"])
      empty.textColor = .secondaryLabelColor
      rows.addArrangedSubview(empty)
    }
    for (index, item) in list.items.enumerated() {
      let check = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggle))
      check.tag = index
      check.state = item.done ? .on : .off
      check.setAccessibilityLabel(item.title)
      let title = NSTextField(labelWithString: item.title)
      title.isEditable = true
      title.usesSingleLineMode = true
      title.lineBreakMode = .byTruncatingTail
      title.textColor = item.done ? .secondaryLabelColor : .labelColor
      title.toolTip = item.title
      title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
      title.setContentHuggingPriority(.defaultLow, for: .horizontal)
      title.tag = index
      title.target = self
      title.action = #selector(rename)
      title.cell?.sendsActionOnEndEditing = true
      let remove = NSButton(
        image: NSImage(
          systemSymbolName: "trash", accessibilityDescription: strings["Delete task"])!,
        target: self, action: #selector(deleteTask))
      remove.isBordered = false
      remove.toolTip = strings["Delete task"]
      remove.tag = index
      controls.append((check, title))
      let row = NSStackView(views: [check, title, remove])
      rows.addArrangedSubview(row)
      row.widthAnchor.constraint(equalTo: rows.widthAnchor, constant: -6).isActive = true
    }
  }

  private func clean(_ field: NSTextField) -> String {
    field.stringValue.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  @objc private func addTask() {
    let title = clean(input)
    guard !title.isEmpty else { return }
    window.makeFirstResponder(input)
    list.items.append(.init(title: title))
    input.stringValue = ""
    render()
    window.contentView?.layoutSubtreeIfNeeded()
    let last = rows.arrangedSubviews.last!
    last.scrollToVisible(last.bounds)
  }

  @objc private func rename(_ sender: NSTextField) {
    let title = clean(sender)
    if !title.isEmpty && title != list.items[sender.tag].title {
      list.items[sender.tag].title = title
    }
    sender.stringValue = list.items[sender.tag].title
    sender.toolTip = sender.stringValue
    controls[sender.tag].check.setAccessibilityLabel(sender.stringValue)
  }

  @objc private func toggle(_ sender: NSButton) {
    window.makeFirstResponder(nil)
    let done = sender.state == .on
    list.items[sender.tag].done = done
    controls[sender.tag].title.textColor = done ? .secondaryLabelColor : .labelColor
    updateProgress()
  }

  @objc private func deleteTask(_ sender: NSButton) {
    window.makeFirstResponder(nil)
    list.items.remove(at: sender.tag)
    render()
  }
}
