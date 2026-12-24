import AppKit

@MainActor extension Settings {
  func controls<T: NSControl>(_ type: T.Type) -> [T] {
    func find(_ view: NSView) -> [T] {
      if let control = view as? T { return [control] }
      return view.subviews.flatMap { find($0) }
    }
    return find(content)
  }
  func button(_ title: String) -> NSButton { controls(NSButton.self).first { $0.title == title }! }
  func select(_ section: Page) {
    navigation.selectRowIndexes([section.rawValue], byExtendingSelection: false)
    window.contentView!.layoutSubtreeIfNeeded()
    precondition(page == section && content.frame.minY >= 0)
  }
  func language(_ index: Int) {
    let popup = controls(NSPopUpButton.self)[0]
    popup.selectItem(at: index)
    precondition(popup.sendAction(popup.action, to: popup.target))
  }
  func flip(_ control: NSSwitch) {
    control.state = control.state == .on ? .off : .on
    precondition(control.sendAction(control.action, to: control.target))
  }
}

@MainActor func settingsTests(_ app: Minuto, _ store: FixtureStore) {
  let launch = NSAppleEventDescriptor(
    eventClass: kCoreEventClass, eventID: kAEOpenApplication, targetDescriptor: nil,
    returnID: AEReturnID(kAutoGenerateReturnID), transactionID: 0)
  for reason in [keyAELaunchedAsLogInItem, keyAELaunchedAsServiceItem] {
    launch.setParam(NSAppleEventDescriptor(enumCode: reason), forKeyword: keyAEPropData)
    app.openApplication(launch)
    precondition(app.settings == nil)
  }
  app.openApplication(
    NSAppleEventDescriptor(
      eventClass: kCoreEventClass, eventID: kAEOpenApplication, targetDescriptor: nil,
      returnID: AEReturnID(kAutoGenerateReturnID), transactionID: 0))
  let panel = app.settings!
  precondition(!app.applicationShouldHandleReopen(NSApp, hasVisibleWindows: true))
  precondition(app.settings === panel && panel.window.isVisible)
  panel.navigation.allowsEmptySelection = true
  panel.navigation.deselectAll(nil)
  panel.navigation.allowsEmptySelection = false
  panel.select(.general)
  let login = panel.controls(NSSwitch.self)[0]
  panel.flip(login)
  precondition(app.service.status == .enabled && login.state == .on)
  app.reload()
  panel.localize()
  panel.flip(login)
  precondition(app.service.status == .notRegistered && login.state == .off)
  loginSyncTests(app, panel, login)
  let updates = Updates()
  app.updater = updates
  panel.button("Buscar actualizaciones…").performClick(nil)
  precondition(updates.checks == 1)
  panel.select(.calendars)
  panel.button("Permitir lectura de eventos…").performClick(nil)
  precondition(store.requests == 2)
  var url: URL?
  app.open = {
    url = $0
    return true
  }
  FixtureStore.access = .denied
  app.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
  panel.button("Privacidad y seguridad → Calendarios").performClick(nil)
  precondition(url?.absoluteString.hasSuffix("Privacy_Calendars") == true)
  FixtureStore.access = .fullAccess
  app.reload()
  panel.button("Cuentas de internet…").performClick(nil)
  precondition(url?.absoluteString.contains("Internet-Accounts") == true)
  FixtureStore.access = .notDetermined
  panel.select(.speech)
  panel.language(2)
  panel.flip(panel.controls(NSSwitch.self)[0])
  precondition(
    app.defaults.bool(forKey: "microphoneOnly")
      && app.defaults.string(forKey: "speechLanguage") == "en")
  panel.window.close()
  precondition(app.settings == nil)
  app.showSettings()
  let reopened = app.settings!
  reopened.select(.speech)
  precondition(
    reopened.controls(NSPopUpButton.self)[0].indexOfSelectedItem == 2
      && reopened.controls(NSSwitch.self)[0].state == .off)
  reopened.language(0)
  reopened.flip(reopened.controls(NSSwitch.self)[0])
  app.notebook.keys = TestKeys.mock()
  reopened.select(.granola)
  precondition(!reopened.controls(NSSwitch.self)[0].isEnabled)
  app.notebook.dialog = { _ in .alertSecondButtonReturn }
  reopened.button("API de Granola…").performClick(nil)
  try! app.notebook.keys.save("grn_fixture")
  reopened.localize()
  let cloud = reopened.controls(NSSwitch.self)[0]
  precondition(cloud.isEnabled && cloud.state == .on)
  reopened.flip(cloud)
  precondition(!app.notebook.useGranola)
  app.notebook.speechLanguage = .english
  app.notebook.includeMac = false
  var checked = false
  app.notebook.dialog = { alert in
    let form = alert.accessoryView as! NSStackView
    precondition((form.views[1] as! NSPopUpButton).indexOfSelectedItem == 1)
    precondition((form.views[2] as! NSButton).state == .off)
    let send = form.views[3] as! NSButton
    precondition(send.isEnabled && send.state == .off)
    checked = true
    return .alertSecondButtonReturn
  }
  app.notebook.begin(NSMenuItem())
  precondition(checked)
  app.notebook.speechLanguage = .system
  app.notebook.includeMac = true
  reopened.flip(cloud)
  try! app.notebook.keys.clear()
  app.notebook.dialog = NSAlert.runModalResponse
  reopened.select(.general)
  print("Settings, launch, login, access, speech and Granola preferences passed")
}

@MainActor private func loginSyncTests(_ app: Minuto, _ panel: Settings, _ login: NSSwitch) {
  let service = app.service as! Login
  let originalAlert = app.alert
  let opened = Login.opened
  defer {
    service.failure = false
    Login.opened = opened
    app.alert = originalAlert
  }

  let active = Notification(name: NSApplication.didBecomeActiveNotification)
  service.status = .requiresApproval
  app.applicationDidBecomeActive(active)
  panel.flip(login)
  precondition(Login.opened == opened + 1 && login.state == .off)

  service.status = .enabled
  app.applicationDidBecomeActive(active)
  precondition(login.state == .on)

  var alerts = 0
  app.alert = { _ in
    alerts += 1
    return SilentAlert()
  }
  service.failure = true
  panel.flip(login)
  precondition(alerts == 1 && login.state == .on)

  service.status = .notRegistered
  app.applicationDidBecomeActive(active)
  precondition(login.state == .off)
  panel.flip(login)
  precondition(alerts == 2 && login.state == .off)
}
