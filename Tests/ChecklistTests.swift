import AppKit

@MainActor func checklistTests() {
  let name = "ChecklistTests." + UUID().uuidString
  let app = Minuto()
  app.defaults = UserDefaults(suiteName: name)!
  app.defaults.set("es", forKey: "language")
  app.store = FixtureStore()
  let start = Clock.format("yyyy-MM-dd HH:mm").date(from: "2026-12-31 23:59")!
  var now = start
  app.now = { now }
  defer {
    app.checklistPanel?.window.close()
    app.defaults.removePersistentDomain(forName: name)
  }

  func menu() -> NSMenu {
    app.menuWillOpen(app.menu)
    return app.menu
  }
  let tasks = menu().item(withTitle: "Tareas de hoy")!
  precondition(tasks.action == #selector(Minuto.showTasks) && tasks.keyEquivalent == "t")
  app.showTasks()
  let panel = app.checklistPanel!
  let content = panel.window.contentView as! NSStackView
  let navigation = content.arrangedSubviews[0] as! NSStackView
  let today = navigation.arrangedSubviews[1] as! NSButton
  let previous = navigation.arrangedSubviews[2] as! NSButton
  let next = navigation.arrangedSubviews[3] as! NSButton
  func row(_ index: Int) -> [NSView] {
    (panel.rows.arrangedSubviews[index] as! NSStackView).arrangedSubviews
  }
  func insert(_ title: String) {
    panel.input.stringValue = title
    precondition(panel.input.sendAction(panel.input.action, to: panel.input.target))
  }
  func saved() -> [Checklist.Item] { Checklist(day: start, defaults: app.defaults).items }

  precondition(!today.isEnabled && panel.input.placeholderString == "Nueva tarea")
  insert("   \n ")
  precondition(saved().isEmpty)
  func key(_ chars: String, code: UInt16, modifiers: NSEvent.ModifierFlags = []) {
    let event = NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
      windowNumber: panel.window.windowNumber, context: nil, characters: chars,
      charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)!
    if modifiers == .command {
      precondition(panel.window.performKeyEquivalent(with: event))
    } else {
      _ = panel.window.performKeyEquivalent(with: event)
      panel.window.sendEvent(event)
    }
  }
  panel.input.stringValue = "  Llamar  a\n Ana "
  key("a", code: 0, modifiers: .command)
  precondition(panel.input.currentEditor()!.selectedRange.length > 0)
  key("\r", code: 36)
  precondition(saved().count == 1 && panel.input.currentEditor() != nil)
  precondition(panel.rows.arrangedSubviews[0].frame.minY == 0)

  insert("Llamar a Ana")
  precondition(saved().map(\.title) == ["Llamar a Ana", "Llamar a Ana"])
  precondition(panel.input.stringValue.isEmpty)
  (row(1)[0] as! NSButton).performClick(nil)
  precondition(menu().item(withTitle: "Tareas de hoy  ·  1/2") != nil)
  precondition(!saved()[0].done && saved()[1].done)
  let edited = row(1)[1] as! NSTextField
  panel.window.makeFirstResponder(edited)
  edited.currentEditor()!.string = "Confirmar horario"
  key("w", code: 13, modifiers: .command)
  precondition(saved()[1].title == "Confirmar horario")
  precondition(!panel.window.isVisible)
  app.showTasks()
  precondition((row(1)[0] as! NSButton).state == .on)
  (row(1)[0] as! NSButton).performClick(nil)
  precondition(!saved()[1].done)
  let field = row(0)[1] as! NSTextField
  precondition(panel.window.makeFirstResponder(field))
  field.currentEditor()!.string = " Revisar  gastos "
  panel.window.makeFirstResponder(panel.input)
  precondition(saved()[0].title == "Revisar gastos")
  field.stringValue = " "
  precondition(field.sendAction(field.action, to: field.target))
  precondition(field.stringValue == "Revisar gastos" && saved()[0].title == field.stringValue)
  (row(1)[2] as! NSButton).performClick(nil)
  precondition(saved().count == 1 && saved()[0].title == "Revisar gastos")
  next.performClick(nil)
  precondition(today.isEnabled && panel.window.title == "Tareas  ·  0/0")
  let entry = content.arrangedSubviews[1] as! NSStackView
  let add = entry.arrangedSubviews[1] as! NSButton
  precondition(add.title == "Agregar")
  panel.input.stringValue = "Planificar enero"
  add.performClick(nil)
  previous.performClick(nil)
  precondition((row(0)[1] as! NSTextField).stringValue == "Revisar gastos")
  now = start.addingTimeInterval(120)
  app.reload()
  precondition((row(0)[1] as! NSTextField).stringValue == "Planificar enero")
  previous.performClick(nil)
  let english = NSPopUpButton()
  english.addItems(withTitles: Language.allCases.map(\.rawValue))
  english.selectItem(withTitle: "en")
  app.changeLanguage(english)
  precondition(menu().item(withTitle: "Today’s Tasks  ·  0/1") != nil)
  precondition(panel.input.placeholderString == "New task")
  precondition((row(0)[1] as! NSTextField).stringValue == "Revisar gastos")
  today.performClick(nil)
  precondition((row(0)[1] as! NSTextField).stringValue == "Planificar enero")
  (row(0)[2] as! NSButton).performClick(nil)
  precondition(app.defaults.data(forKey: Checklist.key(for: now)) == nil)
  for i in 1...16 { insert("Task \(i) " + String(repeating: "a", count: 100)) }
  content.layoutSubtreeIfNeeded()
  let scroll = panel.rows.enclosingScrollView!
  precondition(panel.rows.frame.height > scroll.contentSize.height)
  precondition(panel.rows.visibleRect.contains(panel.rows.arrangedSubviews.last!.frame))
  app.showTasks()
  precondition(panel.rows.visibleRect.contains(panel.rows.arrangedSubviews[0].frame))
  let lastEdit = row(0)[1] as! NSTextField
  panel.window.makeFirstResponder(lastEdit)
  lastEdit.currentEditor()!.string = "Último cambio"
  app.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
  precondition(Checklist(day: now, defaults: app.defaults).items[0].title == "Último cambio")
  print("Daily checklist, dates, menu progress and persistence passed")
}
