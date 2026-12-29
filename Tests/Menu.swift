import AppKit
import EventKit
import ServiceManagement

final class TestSource: EKSource {
  var label = "Google"
  override var sourceType: EKSourceType { .calDAV }
  override var title: String { label }
  override var sourceIdentifier: String { label }
}

final class FixtureStore: EKEventStore {
  static var access = EKAuthorizationStatus.notDetermined
  var available = [EKCalendar]()
  var records = [EKEvent]()
  var requests = 0
  var reads = 0
  override class func authorizationStatus(for entityType: EKEntityType) -> EKAuthorizationStatus {
    access
  }
  override func requestFullAccessToEvents(
    completion: @escaping EKEventStoreRequestAccessCompletionHandler
  ) {
    requests += 1
    completion(false, nil)
  }
  override func calendars(for entityType: EKEntityType) -> [EKCalendar] { available }
  override func predicateForEvents(
    withStart startDate: Date, end endDate: Date, calendars: [EKCalendar]?
  ) -> NSPredicate {
    precondition(calendars?.isEmpty == false)
    return NSPredicate(value: true)
  }
  override func events(matching predicate: NSPredicate) -> [EKEvent] {
    reads += 1
    return records
  }
  func calendar(_ name: String, _ account: String) -> EKCalendar {
    let source = TestSource()
    source.label = account
    let c = EKCalendar(for: .event, eventStore: self)
    c.source = source
    c.title = name
    available.append(c)
    return c
  }
  func event(_ name: String, _ start: Date, _ duration: Double = 1800) -> EKEvent {
    let e = EKEvent(eventStore: self)
    e.title = name
    e.startDate = start
    e.endDate = start.addingTimeInterval(duration)
    e.calendar = available[0]
    records.append(e)
    return e
  }
}
struct Attendee: Guest {
  var isCurrentUser: Bool
  var participantStatus: EKParticipantStatus
}

final class Login: LoginService {
  static var opened = 0
  static func openSystemSettingsLoginItems() { opened += 1 }
  var status = SMAppService.Status.notRegistered
  var afterRegister = SMAppService.Status.enabled
  var failure = false
  func register() throws {
    if failure { throw URLError(.unknown) }
    status = afterRegister
  }
  func unregister() throws {
    if failure { throw URLError(.unknown) }
    status = .notRegistered
  }
}
final class SilentAlert: NSAlert {
  override func runModal() -> NSApplication.ModalResponse { .alertFirstButtonReturn }
}
final class Updates: UpdateService {
  var started = false
  var checks = 0
  func startUpdater() { started = true }
  func checkForUpdates(_ sender: Any?) {
    precondition(started)
    checks += 1
  }
}
@main enum TestMain {
  @MainActor static func main() {
    agendaTests()
    checklistTests()
    linearTests()
    let guest = Attendee(isCurrentUser: false, participantStatus: .accepted)
    precondition(Attendance.classify([guest]) == .invited)
    precondition(
      Attendance.classify([guest, Attendee(isCurrentUser: true, participantStatus: .declined)])
        == .declined)
    var ran = false
    MinutoApp.run = { ran = true }
    MinutoApp.main()
    precondition(ran)
    let name = "MinutoTests." + UUID().uuidString
    let app = Minuto()
    precondition(abs(app.now().timeIntervalSinceNow) < 1)
    _ = app.updater
    let store = FixtureStore()
    let service = Login()
    let menu = app.menu
    let now = Clock.format("yyyy-MM-dd HH:mm").date(from: "2026-12-18 14:00")!
    app.store = store
    app.service = service
    app.now = { now }
    app.defaults = UserDefaults(suiteName: name)!
    app.defaults.set("es", forKey: "language")
    app.pasteboard = NSPasteboard.withUniqueName()
    defer {
      app.pasteboard.releaseGlobally()
      app.defaults.removePersistentDomain(forName: name)
      app.timer?.invalidate()
    }
    app.applicationDidFinishLaunching(
      Notification(name: NSApplication.didFinishLaunchingNotification))
    precondition(store.requests == 1)
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Permitir lectura de eventos…") != nil)
    let preferences = menu.item(withTitle: "Configuración…")!
    precondition(
      preferences.action == #selector(Minuto.showSettings) && preferences.keyEquivalent == ",")
    settingsTests(app, store)
    var settings = app.settings!
    func selectLanguage(_ language: String) {
      let choice = settings.controls(NSPopUpButton.self)[0]
      settings.language(choice.indexOfItem(withTitle: language))
      app.menuWillOpen(menu)
    }
    selectLanguage("English")
    precondition(menu.item(withTitle: "Allow Minuto to Read Events…") != nil)
    precondition(settings.window.title == "Settings")
    selectLanguage("System Default")
    precondition(app.defaults.string(forKey: "language") == nil)
    let system = Localization(nil)
    precondition(system["Language"] == NSLocalizedString("Language", comment: ""))
    precondition(settings.controls(NSPopUpButton.self)[0].title == system["System Default"])
    selectLanguage("Español")
    FixtureStore.access = .denied
    app.timer?.fire()
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Privacidad y seguridad → Calendarios") != nil)
    FixtureStore.access = .fullAccess
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Minuto · Configuración") != nil)
    let primary = store.calendar("Principal", "Google")
    _ = store.calendar("Otro", "Gmail")
    _ = store.calendar("A", "Google")
    _ = store.calendar("B", "Google")
    _ = store.calendar("test@gmail.com", "Cuenta")
    _ = store.calendar("Familia", "iCloud")
    let link = URL(string: "https://meet.google.com/abc-defg-hij")!
    let meeting = store.event("Reunión\nde prueba", now.addingTimeInterval(-10))
    meeting.url = link
    _ = store.event("Otro día", now.addingTimeInterval(86400))
    _ = store.event("Viejo", now.addingTimeInterval(-2400))
    store.event("   ", now.addingTimeInterval(30)).title = nil
    _ = store.event(String(repeating: "A", count: 60), now.addingTimeInterval(-86400), 90000)
    store.event("Fiesta", Calendar.current.startOfDay(for: now), 86400).isAllDay = true
    app.reload()
    app.timer?.fire()
    app.menuWillOpen(menu)
    let join = menu.item(withTitle: "Entrar a Google Meet")!
    var opened: URL?
    app.open = {
      opened = $0
      return true
    }
    app.openURL(join)
    precondition(opened == link && join.target === app && join.action == #selector(Minuto.openURL))
    app.openURL(NSMenuItem())
    let today = menu.items.first { $0.title.hasSuffix("Reunión de prueba") && $0.hasSubmenu }!
      .submenu!
    try! notebookTests(app, event: today.item(withTitle: "Transcribir evento…")!)
    settings = app.settings!
    app.copyLink(today.item(withTitle: "Copiar enlace")!)
    precondition(app.pasteboard.string(forType: .string) == link.absoluteString)
    app.copyLink(NSMenuItem())
    precondition(menu.items.contains { $0.title.hasSuffix("Sin título") })
    precondition(!menu.items.contains { $0.title.hasSuffix("Viejo") })
    let tomorrow = menu.items.first { $0.title.hasPrefix("Mañana") }!.submenu!
    precondition(tomorrow.items.contains { $0.title.hasSuffix("Otro día") })
    selectLanguage("English")
    precondition(app.defaults.string(forKey: "language") == "en")
    precondition(menu.item(withTitle: "Join Google Meet")?.representedObject as? URL == link)
    precondition(menu.items.contains { $0.title.hasPrefix("In progress  ·  ") })
    precondition(menu.items.contains { $0.title.hasSuffix("Untitled") })
    precondition(menu.items.contains { $0.title == "All Day    Fiesta" })
    precondition(menu.items.contains { $0.title.hasPrefix("Tomorrow") })
    let details = menu.items.first { $0.title.hasSuffix("Reunión de prueba") && $0.hasSubmenu }!
      .submenu!
    precondition(details.item(withTitle: "Copy Link") != nil)
    selectLanguage("Español")
    settings.select(.calendars)
    let row = settings.button("Principal")
    precondition(row.state == .on)
    row.performClick(nil)
    precondition(
      !app.defaults.stringArray(forKey: "selected")!.contains(primary.calendarIdentifier))
    settings.button("Principal").performClick(nil)
    precondition(app.defaults.stringArray(forKey: "selected")!.contains(primary.calendarIdentifier))
    settings.button("Restablecer selección automática").performClick(nil)
    settings.window.close()
    precondition(app.defaults.object(forKey: "selected") == nil)
    store.available = [store.calendar("Work", "Office")]
    store.records = []
    app.reload()
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Sin más eventos hoy") != nil)
    let idle = app.timer!
    precondition(idle.fireDate.timeIntervalSinceNow > 890)
    let solo = store.event("Solo", now.addingTimeInterval(3900))
    app.reload()
    precondition(!idle.isValid && (299...301).contains(app.timer!.fireDate.timeIntervalSinceNow))
    let readsBeforeRefresh = store.reads
    app.now = { now.addingTimeInterval(900) }
    app.timer?.fire()
    precondition(store.reads == readsBeforeRefresh + 1)
    precondition((59...61).contains(app.timer!.fireDate.timeIntervalSinceNow))
    app.now = { now }
    solo.startDate = now.addingTimeInterval(300)
    solo.endDate = now.addingTimeInterval(2100)
    app.reload()
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Solo")?.representedObject as? URL == Clock.dayURL(now))
    store.records[0].url = link
    app.reload()
    app.menuWillOpen(menu)
    precondition(menu.item(withTitle: "Entrar a Google Meet") != nil)
    let reads = store.reads
    app.changed()
    RunLoop.main.run(until: Date().addingTimeInterval(0.85))
    precondition(store.reads > reads)
    app.startup()
    precondition(service.status == .enabled)
    app.menuWillOpen(menu)
    app.startup()
    service.afterRegister = .requiresApproval
    app.startup()
    app.startup()
    precondition(Login.opened == 2)
    service.status = .notRegistered
    service.failure = true
    var failed = false
    app.alert = { _ in
      failed = true
      return SilentAlert()
    }
    app.startup()
    precondition(failed)
    let updates = Updates()
    app.updater = updates
    app.checkUpdates()
    precondition(updates.checks == 1)
    var exited = false
    app.terminate = { _ in exited = true }
    app.quit()
    precondition(exited)
    print("Calendar access, agenda, menu, calls, preferences and updates passed")
  }
}
