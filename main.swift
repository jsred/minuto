import AppKit
import EventKit
import ServiceManagement
import Sparkle

@MainActor final class Minuto: NSObject, NSApplicationDelegate, NSMenuDelegate {
  var store = EKEventStore()
  var service: LoginService = SMAppService.mainApp
  var open: (URL) -> Bool = NSWorkspace.shared.open
  var pasteboard = NSPasteboard.general
  var alert: (Error) -> NSAlert = NSAlert.init(error:)
  var terminate = NSApplication.shared.terminate
  var now = Date.init as () -> Date
  lazy var updater: UpdateService = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let menu = NSMenu()
  var defaults = UserDefaults.standard
  private lazy var strings = Localization(defaults.string(forKey: "language"))
  var linear = Linear()
  var linearDialog: (NSAlert) -> NSApplication.ModalResponse = NSAlert.runModalResponse
  private(set) var checklistPanel: ChecklistPanel?
  private(set) var calendars = [EKCalendar]()
  private(set) var selected = Set<String>()
  private var meetings = [Meeting]()
  private var refreshPending: DispatchWorkItem?
  private var lastLoad = Date.distantPast
  var timer: Timer?
  var settings: Settings?
  lazy var notebook: Notebook = {
    let book = Notebook()
    book.defaults = defaults
    book.changed = { [weak self] in
      self?.updateTitle()
      self?.settings?.updateKeyAccess()
    }
    return book
  }()
  var permitted: Bool { type(of: store).authorizationStatus(for: .event) == .fullAccess }

  func applicationDidFinishLaunching(_ notification: Notification) {
    item.button?.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Minuto")
    item.button?.imagePosition = .imageLeading
    menu.delegate = self
    item.menu = menu
    let main = NSMenu()
    let edit = NSMenu()
    main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
    for (key, action) in [
      ("z", "undo:"), ("Z", "redo:"), ("x", "cut:"), ("c", "copy:"),
      ("v", "paste:"), ("a", "selectAll:"), ("w", "performClose:"),
    ] {
      edit.addItem(withTitle: action, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    edit.addItem(
      withTitle: strings["Settings…"], action: #selector(showSettings), keyEquivalent: ","
    ).target = self
    NSApp.mainMenu = main
    let nc = NotificationCenter.default
    for name in [
      Notification.Name.EKEventStoreChanged, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged,
      NSNotification.Name.NSSystemClockDidChange,
    ] {
      nc.addObserver(self, selector: #selector(changed), name: name, object: nil)
    }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(changed), name: NSWorkspace.didWakeNotification, object: nil)
    reload()
    if type(of: store).authorizationStatus(for: .event) == .notDetermined { request() }
    openApplication(NSAppleEventManager.shared().currentAppleEvent)
  }

  func openApplication(_ event: NSAppleEventDescriptor?) {
    guard let event, event.eventID == kAEOpenApplication else { return }
    let reason = event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
    if reason != keyAELaunchedAsLogInItem && reason != keyAELaunchedAsServiceItem { showSettings() }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    showSettings()
    return false
  }

  @objc func showSettings() {
    notebook.strings = strings
    if settings == nil { settings = Settings(self) }
    settings?.show()
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    if settings != nil { reload() }
  }

  func applicationWillTerminate(_ notification: Notification) {
    checklistPanel?.window.makeFirstResponder(nil)
  }

  private func schedule(_ next: Meeting?, at now: Date) {
    timer?.invalidate()
    // Outside the countdown, wait for the next calendar refresh or the one-hour mark.
    var delay = max(0, 900 - now.timeIntervalSince(lastLoad))
    if let next {
      let countdown = next.start.timeIntervalSince(now) - 3600
      let minute = 60 - now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
      delay = min(delay, countdown > 0 ? countdown : minute)
    }
    timer = Timer.scheduledTimer(withTimeInterval: delay + 0.2, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    timer?.tolerance = 1
  }

  private func tick() {
    if !permitted || now().timeIntervalSince(lastLoad) >= 900 { reload() } else { updateTitle() }
  }

  @objc func request() {
    store.requestFullAccessToEvents { [weak self] _, _ in
      DispatchQueue.main.async { self?.reload() }
    }
  }

  @objc func changed() {
    refreshPending?.cancel()
    let work = DispatchWorkItem { [weak self] in self?.reload() }
    refreshPending = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
  }

  private func likelyGoogle(_ c: EKCalendar) -> Bool {
    let name = c.source.title.lowercased()
    return c.source.sourceType == .calDAV
      && (name.contains("google") || name.contains("gmail")
        || c.title.lowercased().contains("@gmail."))
  }

  @objc func reload() {
    lastLoad = now()
    meetings = []
    calendars = []
    selected = []
    defer {
      updateCounts()
      updateTitle()
      settings?.refreshAgenda()
    }
    guard permitted else { return }
    calendars = store.calendars(for: .event).sorted {
      ($0.source.title, $0.title) < ($1.source.title, $1.title)
    }
    let google = calendars.filter(likelyGoogle)
    let automatic =
      google.isEmpty
      ? calendars.filter {
        $0.source.sourceType == .calDAV && !$0.source.title.lowercased().contains("icloud")
      } : google
    selected = Set(defaults.stringArray(forKey: "selected") ?? automatic.map(\.calendarIdentifier))
    let enabled = calendars.filter { selected.contains($0.calendarIdentifier) }
    guard !enabled.isEmpty else { return }
    let cal = Calendar.current
    let end = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: lastLoad))!
    let predicate = store.predicateForEvents(withStart: lastLoad, end: end, calendars: enabled)
    for event in store.events(matching: predicate) {
      guard event.status != .canceled, let start = event.startDate, let finish = event.endDate,
        finish > lastLoad, start < end
      else { continue }
      let attendance = Attendance.classify(event.attendees ?? [])
      if attendance != .declined {
        let link = Calls.find([event.url?.absoluteString, event.location, event.notes, event.title])
        meetings.append(
          Meeting(
            title: Meeting.displayTitle(event.title, untitled: strings["Untitled"]), start: start,
            end: finish,
            allDay: event.isAllDay, calendar: event.calendar.title, call: link,
            invited: attendance == .invited))
      }
    }
  }

  private func updateTitle() {
    checklistPanel?.refresh(strings)
    let now = self.now()
    let next = Meeting.next(meetings, now)
    schedule(next, at: now)
    let text = permitted ? next.map { strings.when($0, now) } : "!"
    let indicator = [
      Notebook.State.live: "● ", .paused: "Ⅱ ", .preparing: "… ", .draining: "… ", .finishing: "… ",
    ]
    item.button?.title = (indicator[notebook.state] ?? "") + (text.map { " " + $0 } ?? "")
    item.button?.toolTip =
      next.map { $0.title + " · " + Clock.hm.string(from: $0.start) } ?? "Minuto"
  }

  private func updateCounts() {
    // Operational checks only. Never persist event text, URLs or account names.
    let stats = [
      "access": permitted ? 1 : 0, "calendars": calendars.count,
      "googleHints": calendars.filter(likelyGoogle).count,
      "enabled": calendars.filter { selected.contains($0.calendarIdentifier) }.count,
      "events": meetings.count, "links": meetings.filter { $0.call != nil }.count,
    ]
    if defaults.dictionary(forKey: "counts") as? [String: Int] != stats {
      defaults.set(stats, forKey: "counts")
    }
  }

  @discardableResult private func add(
    _ parent: NSMenu, _ title: String, _ action: Selector? = nil,
    _ symbol: String? = nil, _ data: Any? = nil
  ) -> NSMenuItem {
    let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
    row.target = self
    row.representedObject = data
    if let symbol { row.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
    parent.addItem(row)
    return row
  }
  private func header(_ parent: NSMenu, _ text: String) {
    parent.addItem(NSMenuItem.sectionHeader(title: text))
  }
  private func clip(_ name: String) -> String {
    name.count > 47 ? String(name.prefix(46)) + "…" : name
  }
  private func span(_ m: Meeting) -> String {
    m.allDay
      ? strings["All Day"] : Clock.hm.string(from: m.start) + " – " + Clock.hm.string(from: m.end)
  }
  private func callActions(_ parent: NSMenu, _ m: Meeting, copy: Bool) {
    guard let url = m.call, let service = Calls.provider(url) else { return }
    add(parent, String(format: strings["Join %@"], service), #selector(openURL), "video.fill", url)
    if copy { add(parent, strings["Copy Link"], #selector(copyLink), "doc.on.doc", url) }
  }
  private func showNextMeeting() {
    let now = self.now()
    if let m = Meeting.next(meetings, now) {
      let label =
        m.ongoing(now)
        ? strings["In progress"] : (m.conference ? strings["Next meeting"] : strings["Next event"])
      let time = m.ongoing(now) ? span(m) : strings.when(m, now)
      header(menu, label + "  ·  " + time)
      let row = add(
        menu, clip(m.title), #selector(openURL), m.call == nil ? "calendar" : "video",
        m.call ?? Clock.dayURL(m.start))
      row.toolTip = m.title + "\n" + span(m) + " · " + m.calendar
      callActions(menu, m, copy: false)
      notebook.addActions(menu, event: m.title)
      menu.addItem(.separator())
    }
  }
  private func showAgenda() {
    let now = self.now()
    let cal = Calendar.current
    for offset in 0..<7 {
      let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now))!
      let events = Meeting.agenda(meetings, day: day, now: now)
      let date = strings.day.string(from: day)
      let parent: NSMenu
      if offset == 0 {
        header(menu, strings["Today"] + "  ·  " + date)
        parent = menu
      } else {
        if offset == 1 { menu.addItem(.separator()) }
        let label =
          offset == 1 ? strings["Tomorrow"] : date.prefix(1).uppercased() + date.dropFirst()
        let row = add(menu, label + "   ·   \(events.count)")
        parent = NSMenu()
        row.submenu = parent
      }
      if events.isEmpty {
        add(parent, offset == 0 ? strings["No more events today"] : strings["No events"])
      }
      for m in events {
        let time =
          m.allDay
          ? strings["All Day"]
          : m.start < day ? strings["In progress"] : Clock.hm.string(from: m.start)
        let row = add(parent, time + "    " + clip(m.title), nil, m.call != nil ? "video" : "clock")
        row.toolTip = m.title
        let details = NSMenu()
        row.submenu = details
        header(details, span(m) + "  ·  " + clip(m.calendar))
        callActions(details, m, copy: true)
        notebook.addActions(details, event: m.title)
        add(
          details, strings["View Day in Google Calendar"], #selector(openURL), "arrow.up.right",
          Clock.dayURL(day))
      }
      if offset > 0 {
        add(
          parent, strings["Open Day in Google Calendar"], #selector(openURL), "calendar",
          Clock.dayURL(day))
      }
    }
  }
  func menuWillOpen(_ menu: NSMenu) {
    if !permitted || calendars.isEmpty || now().timeIntervalSince(lastLoad) > 60 { reload() }
    menu.removeAllItems()
    notebook.strings = strings
    showNextMeeting()
    let tasks = Checklist(day: now(), defaults: defaults)
    let progress = tasks.items.isEmpty ? "" : "  ·  " + tasks.progress
    add(menu, strings["Today's Tasks"] + progress, #selector(showTasks), "checklist")
      .keyEquivalent = "t"
    notebook.addActions(menu)
    menu.addItem(.separator())
    if !permitted {
      header(menu, strings["Minuto · Calendar Access"])
      if type(of: store).authorizationStatus(for: .event) == .notDetermined {
        add(menu, strings["Allow Minuto to Read Events…"], #selector(request), "lock.open")
      } else {
        add(menu, strings["Enable Full Access for Minuto"])
        add(
          menu, strings["Privacy & Security → Calendars"], #selector(openURL), "lock",
          URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"))
      }
    } else if calendars.contains(where: { selected.contains($0.calendarIdentifier) }) {
      showAgenda()
    } else {
      header(menu, strings["Minuto · Setup"])
      add(menu, strings["Select a calendar or enable Google in Internet Accounts."])
    }
    menu.addItem(.separator())
    add(
      menu, strings["Open Google Calendar"], #selector(openURL), "calendar",
      URL(string: "https://calendar.google.com/calendar/"))
    add(menu, strings["Refresh"], #selector(reload), "arrow.clockwise").keyEquivalent = "r"
    menu.addItem(.separator())
    add(menu, strings["Settings…"], #selector(showSettings), "gearshape").keyEquivalent = ","
    add(menu, strings["Quit Minuto"], #selector(quit)).keyEquivalent = "q"
  }

  @objc func showTasks() {
    if checklistPanel == nil {
      checklistPanel = ChecklistPanel(app: self, strings: strings)
    }
    checklistPanel?.show()
  }

  @objc func changeLanguage(_ sender: NSPopUpButton) {
    let language = Language.allCases[sender.indexOfSelectedItem]
    strings = Localization(language.rawValue)
    defaults.set(language == .system ? nil : language.rawValue, forKey: "language")
    notebook.strings = strings
    reload()
    settings?.localize()
  }
  @objc func toggle(_ sender: NSButton) {
    let id = sender.identifier!.rawValue
    if sender.state == .on { selected.insert(id) } else { selected.remove(id) }
    defaults.set(Array(selected), forKey: "selected")
    reload()
  }
  @objc func reset() {
    defaults.removeObject(forKey: "selected")
    reload()
  }
  @objc func openURL(_ sender: NSMenuItem) {
    if let url = sender.representedObject as? URL { _ = open(url) }
  }
  @objc func copyLink(_ sender: NSMenuItem) {
    guard let url = sender.representedObject as? URL else { return }
    pasteboard.clearContents()
    pasteboard.setString(url.absoluteString, forType: .string)
  }
  @objc func startup() {
    do {

      if service.status == .enabled {
        try service.unregister()
      } else if service.status == .requiresApproval {
        type(of: service).openSystemSettingsLoginItems()
      } else {
        try service.register()
        if service.status == .requiresApproval { type(of: service).openSystemSettingsLoginItems() }
      }
    } catch { alert(error).runModal() }
  }
  @objc func checkUpdates() {
    updater.startUpdater()
    updater.checkForUpdates(nil)
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if notebook.state != .idle {
      notebook.showNotes()
      return .terminateCancel
    }
    return .terminateNow
  }
  @objc func quit() { terminate(nil) }
}

#if !TESTING
  @main
#endif
enum MinutoApp {
  static var run = NSApplication.shared.run
  @MainActor static func main() {
    let app = NSApplication.shared
    let delegate = Minuto()
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    withExtendedLifetime(delegate) { run() }
  }
}
