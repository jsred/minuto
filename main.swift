import AppKit
import EventKit
import ServiceManagement
import Sparkle

final class Minuto: NSObject, NSApplicationDelegate, NSMenuDelegate {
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
  private var calendars = [EKCalendar]()
  private var selected = Set<String>()
  private var meetings = [Meeting]()
  private var refreshPending: DispatchWorkItem?
  private var lastLoad = Date.distantPast
  var timer: Timer?
  private var permitted: Bool { type(of: store).authorizationStatus(for: .event) == .fullAccess }

  func applicationDidFinishLaunching(_ notification: Notification) {
    item.button?.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Minuto")
    item.button?.imagePosition = .imageLeading
    menu.delegate = self
    item.menu = menu
    let nc = NotificationCenter.default
    for name in [
      Notification.Name.EKEventStoreChanged, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged,
      NSNotification.Name.NSSystemClockDidChange,
    ] {
      nc.addObserver(self, selector: #selector(changed), name: name, object: nil)
    }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(changed), name: NSWorkspace.didWakeNotification, object: nil)
    schedule()
    reload()
    if type(of: store).authorizationStatus(for: .event) == .notDetermined { request() }
  }

  private func schedule() {
    let delay = 60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60) + 0.2
    timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
      self?.tick()
    }
    timer?.tolerance = 1
  }

  private func tick() {
    if !permitted || now().timeIntervalSince(lastLoad) > 900 { reload() } else { updateTitle() }
    schedule()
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
    defer { updateTitle() }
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
    let now = self.now()
    let next = Meeting.next(meetings, now)
    let text = permitted ? next.map { strings.when($0, now) } : "!"
    item.button?.title = text.map { " " + $0 } ?? ""
    item.button?.toolTip =
      next.map { $0.title + " · " + Clock.hm.string(from: $0.start) } ?? "Minuto"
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
  private func showAgenda() {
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
      menu.addItem(.separator())
    }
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
    let options = NSMenu()
    add(menu, strings["Calendars"], nil, "checklist").submenu = options
    var sourceID = ""
    for c in calendars {
      if sourceID != c.source.sourceIdentifier {
        sourceID = c.source.sourceIdentifier
        header(options, c.source.title)
      }
      let row = add(options, c.title, #selector(toggle), nil, c.calendarIdentifier)
      row.state = selected.contains(c.calendarIdentifier) ? .on : .off
    }
    if !calendars.isEmpty {
      options.addItem(.separator())
      add(options, strings["Restore Automatic Selection"], #selector(reset))
    }
    add(
      options, strings["Internet Accounts…"], #selector(openURL), "person.crop.circle.badge.plus",
      URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension"))
    let languages = NSMenu()
    add(menu, strings["Language"], nil, "globe").submenu = languages
    for language in Language.allCases {
      let row = add(
        languages, strings.name(of: language), #selector(changeLanguage), nil, language.rawValue)
      row.state = language == strings.language ? .on : .off
    }
    add(menu, strings["Refresh"], #selector(reload), "arrow.clockwise").keyEquivalent = "r"
    add(menu, strings["Check for Updates…"], #selector(checkUpdates), "arrow.down.circle")
    let auto = add(menu, strings["Open at Login"], #selector(startup))
    auto.state = service.status == .enabled ? .on : .off
    add(menu, strings["Quit Minuto"], #selector(quit)).keyEquivalent = "q"
  }

  @objc func changeLanguage(_ sender: NSMenuItem) {
    guard let code = sender.representedObject as? String else { return }
    strings = Localization(code)
    defaults.set(strings.language == .system ? nil : code, forKey: "language")
    reload()
  }
  @objc func toggle(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? String else { return }
    if !selected.insert(id).inserted { selected.remove(id) }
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
