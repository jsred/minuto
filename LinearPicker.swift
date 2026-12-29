import AppKit

@MainActor
final class LinearPicker: NSObject, NSSearchFieldDelegate {
  private let alert = NSAlert()
  private let scroll = NSScrollView()
  private let rows = TaskRows()
  private let search = NSSearchField()
  private let addTitle: String
  private let empty: NSTextField
  private let issues: [Linear.Issue]
  private var choices = [NSButton]()
  private let width: CGFloat = 440

  init(issues: [Linear.Issue], existing: Set<String>, day: String, strings: Localization) {
    self.issues = issues
    addTitle = strings["Add"]
    empty = NSTextField(labelWithString: strings["No matching issues"])
    super.init()
    alert.messageText = strings["My Linear issues"]
    alert.informativeText = String(format: strings["Linear destination"], day)
    alert.addButton(withTitle: addTitle).isEnabled = false
    alert.addButton(withTitle: strings["Cancel"])

    search.placeholderString = strings["Search issues"]
    search.delegate = self
    search.widthAnchor.constraint(equalToConstant: width).isActive = true
    rows.orientation = .vertical
    rows.alignment = .leading
    rows.spacing = 10
    rows.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
    for issue in issues {
      let label = issue.reference.identifier + "  ·  " + issue.title
      let button = NSButton(checkboxWithTitle: label, target: self, action: #selector(update))
      button.toolTip = label + " — " + issue.status
      button.lineBreakMode = .byTruncatingTail
      button.widthAnchor.constraint(equalToConstant: width - 42).isActive = true
      if existing.contains(issue.reference.id) {
        button.isEnabled = false
        button.state = .on
        button.toolTip = strings["Already added"] + " — " + label
      }
      choices.append(button)
      rows.addArrangedSubview(button)
    }
    empty.textColor = .secondaryLabelColor
    rows.addArrangedSubview(empty)
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.borderType = .bezelBorder
    scroll.documentView = rows
    scroll.widthAnchor.constraint(equalToConstant: width).isActive = true
    scroll.heightAnchor.constraint(equalToConstant: 228).isActive = true
    let form = NSStackView(views: [search, scroll])
    form.orientation = .vertical
    form.setFrameSize(form.fittingSize)
    alert.accessoryView = form
    alert.window.initialFirstResponder = search
    filter()
  }

  func controlTextDidChange(_ notification: Notification) { filter() }

  private func filter() {
    let term = search.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    for button in choices {
      button.isHidden = !term.isEmpty && !button.title.localizedStandardContains(term)
    }
    empty.isHidden = choices.contains { !$0.isHidden }
    rows.setFrameSize(NSSize(width: width - 20, height: rows.fittingSize.height))
    scroll.contentView.scroll(to: .zero)
  }

  private var selected: [Linear.Issue] {
    zip(issues, choices).compactMap { issue, button in
      button.isEnabled && button.state == .on ? issue : nil
    }
  }

  @objc private func update() {
    let count = selected.count
    alert.buttons[0].title = count == 0 ? addTitle : "\(addTitle) (\(count))"
    alert.buttons[0].isEnabled = count > 0
  }

  func choose(_ dialog: (NSAlert) -> NSApplication.ModalResponse) -> [Linear.Issue] {
    dialog(alert) == .alertFirstButtonReturn ? selected : []
  }
}
