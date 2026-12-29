import AppKit
import Security

private final class LinearHTTP: URLProtocol {
  static var replies = [(Int, String)]()
  static var cursors = [String]()
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    precondition(request.url?.absoluteString == "https://api.linear.app/graphql")
    precondition(request.httpMethod == "POST")
    precondition(request.value(forHTTPHeaderField: "Authorization") == "lin_api_fixture")
    let stream = request.httpBodyStream ?? InputStream(data: request.httpBody!)
    stream.open()
    defer { stream.close() }
    let body = try! JSONSerialization.jsonObject(with: stream) as! [String: Any]
    let query = body["query"] as! String
    precondition(query.contains("viewer") && query.contains("assignedIssues"))
    precondition(
      query.contains(#"nin: ["completed", "canceled", "duplicate"]"#) && !query.contains("mutation")
    )
    let variables = body["variables"] as! [String: String]
    Self.cursors.append(variables["after"] ?? "")
    let (status, reply) = Self.replies.removeFirst()
    if status == 0 {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    let response = HTTPURLResponse(
      url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(reply.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
}

@MainActor func linearTests() {
  let suite = "LinearTests." + UUID().uuidString
  let app = Minuto()
  app.store = FixtureStore()
  app.defaults = UserDefaults(suiteName: suite)!
  app.defaults.set("es", forKey: "language")
  let date = Date()
  app.now = { date }
  app.linear.keys = TestKeys.mock(.linear)
  app.linear.keys.find = { attrs, output in
    precondition(
      (attrs as NSDictionary)[kSecAttrService] as? String == "local.julian.minuto.linear")
    output?.pointee = TestKeys.saved as CFData?
    return TestKeys.saved == nil ? errSecItemNotFound : errSecSuccess
  }
  app.linear.configuration.protocolClasses = [LinearHTTP.self]
  app.defaults.set(
    try! PropertyListEncoder().encode([Checklist.Item(title: "Local")]),
    forKey: Checklist.key(for: date))
  app.showTasks()
  let panel = app.checklistPanel!
  defer {
    panel.window.close()
    app.settings?.window.close()
    app.defaults.removePersistentDomain(forName: suite)
    app.timer?.invalidate()
  }
  let content = panel.window.contentView as! NSStackView
  let entry = content.views[1] as! NSStackView
  let linear = entry.views[2] as! NSButton
  let strings = Localization("es")
  func saved() -> [Checklist.Item] { Checklist(day: date, defaults: app.defaults).items }
  var opened: URL?
  app.open = {
    opened = $0
    return true
  }
  linear.performClick(nil)
  let settings = app.settings!
  precondition(settings.page == .linear && LinearHTTP.cursors.isEmpty)
  settings.select(.linear)
  func configure(_ value: String, _ response: NSApplication.ModalResponse, warning: String? = nil) {
    var message: String?
    app.linearDialog = { alert in
      guard let form = alert.accessoryView as? NSStackView else {
        message = alert.informativeText
        return .alertFirstButtonReturn
      }
      let field = form.views[1] as! NSSecureTextField
      precondition(field.stringValue.isEmpty && field.placeholderString == "lin_api_…")
      let create = form.views[0] as! NSButton
      create.performClick(nil)
      precondition(opened?.absoluteString == "https://linear.app/settings/account/security")
      field.stringValue = value
      return response
    }
    settings.button("API de Linear…").performClick(nil)
    precondition(message == warning)
  }
  configure("grn_fixture", .alertFirstButtonReturn, warning: strings["Linear credentials"])
  TestKeys.error = true
  configure("lin_api_fixture", .alertFirstButtonReturn, warning: strings["Keychain error"])
  TestKeys.error = false
  configure(" lin_api_fixture\n", .alertFirstButtonReturn)
  precondition(app.linear.keys.read() == "lin_api_fixture")
  settings.window.close()
  func issue(_ n: Int, _ title: String, host: String = "linear.app") -> String {
    """
    {"id":"id-\(n)","identifier":"DEV-\(n)","title":"\(title)","url":"https://\(host)/org/issue/DEV-\(n)","state":{"name":"Started"}}
    """
  }
  func page(_ nodes: [String], more: Bool = false) -> (Int, String) {
    (
      200,
      """
      {"data":{"viewer":{"assignedIssues":{"nodes":[\(nodes.joined(separator: ","))],"pageInfo":{"hasNextPage":\(more),"endCursor":"next"}}}}}
      """
    )
  }
  func load(
    _ replies: [(Int, String)], _ dialog: @escaping (NSAlert) -> NSApplication.ModalResponse
  ) {
    var shown = false
    app.linearDialog = { alert in
      shown = true
      return dialog(alert)
    }
    LinearHTTP.replies = replies
    linear.performClick(nil)
    let limit = Date().addingTimeInterval(5)
    while !shown && Date() < limit {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    precondition(shown && linear.isEnabled && LinearHTTP.replies.isEmpty)
  }
  let first = issue(1, "Revisar")
  let second = issue(2, "Probar", host: "linear.app.example.com")
  let others = (3...24).map { issue($0, "Pendiente") }
  load([page([first], more: true), page([first, second] + others)]) { alert in
    alert.layout()
    precondition(alert.messageText == "Mis issues de Linear" && !alert.buttons[0].isEnabled)
    let form = alert.accessoryView as! NSStackView
    let search = form.views[0] as! NSSearchField
    let scroll = form.views[1] as! NSScrollView
    let rows = scroll.documentView as! NSStackView
    let checks = rows.views.compactMap { $0 as? NSButton }
    precondition(checks.count == 24 && rows.frame.height > scroll.frame.height)
    @MainActor func searchFor(_ term: String) {
      search.stringValue = term
      search.delegate!.controlTextDidChange!(
        Notification(name: NSControl.textDidChangeNotification, object: search))
      rows.layoutSubtreeIfNeeded()
    }
    searchFor("dev-1")
    precondition(!checks[0].isHidden && checks[1].isHidden)
    checks[0].performClick(nil)
    precondition(alert.buttons[0].isEnabled)
    checks[0].performClick(nil)
    precondition(!alert.buttons[0].isEnabled && alert.buttons[0].title == "Agregar")
    checks[0].performClick(nil)
    searchFor("sin resultado")
    precondition(!rows.views.last!.isHidden)
    searchFor("probar")
    precondition(checks[0].isHidden && !checks[1].isHidden)
    precondition(rows.visibleRect.contains(checks[1].frame))
    checks[1].performClick(nil)
    precondition(alert.buttons[0].title == "Agregar (2)")
    return .alertFirstButtonReturn
  }
  precondition(LinearHTTP.cursors == ["", "next"])
  precondition(saved().map(\.title) == ["Local", "Revisar", "Probar"])
  app.showTasks()
  let row = panel.rows.views[1] as! NSStackView
  (row.views[0] as! NSButton).performClick(nil)
  (row.views[1] as! NSButton).performClick(nil)
  precondition(opened?.absoluteString == "https://linear.app/org/issue/DEV-1")
  let edited = row.views[2] as! NSTextField
  edited.stringValue = "Revisar mañana"
  precondition(edited.sendAction(edited.action, to: edited.target))
  precondition(saved()[1].done && saved()[1].title == edited.stringValue)
  precondition(LinearHTTP.cursors.count == 2)
  app.linearDialog = { alert in
    precondition(alert.informativeText == strings["Cannot open Linear"])
    return .alertFirstButtonReturn
  }
  let badRow = panel.rows.views[2] as! NSStackView
  (badRow.views[1] as! NSButton).performClick(nil)
  precondition(opened?.host == "linear.app")
  (badRow.views.last as! NSButton).performClick(nil)
  load([page([first, second])]) { alert in
    let form = alert.accessoryView as! NSStackView
    let rows = (form.views[1] as! NSScrollView).documentView as! NSStackView
    let checks = rows.views.compactMap { $0 as? NSButton }
    precondition(!checks[0].isEnabled && checks[0].state == .on && checks[1].isEnabled)
    checks[1].performClick(nil)
    return .alertSecondButtonReturn
  }
  precondition(saved().count == 2)
  func warning(_ replies: [(Int, String)], _ key: String) {
    load(replies) { alert in
      precondition(alert.informativeText == strings[key])
      return .alertFirstButtonReturn
    }
  }
  warning([page([])], "No Linear issues")
  warning([(401, "")], "Linear credentials")
  warning([(400, #"{"errors":[{"extensions":{"code":"RATELIMITED"}}]}"#)], "Linear quota")
  warning(
    [
      (
        200,
        #"{"errors":[{"message":"partial"}],"data":{"viewer":{"assignedIssues":{"nodes":[],"pageInfo":{"hasNextPage":false}}}}}"#
      )
    ], "Linear failed")
  warning([page([first], more: true), page([], more: true)], "Linear failed")
  warning([(0, "")], "Linear failed")
  app.linearDialog = { _ in preconditionFailure() }
  precondition(linear.sendAction(linear.action, to: linear.target))
  precondition(!linear.isEnabled)
  let next = (content.views[0] as! NSStackView).views[3] as! NSButton
  precondition(next.sendAction(next.action, to: next.target))
  RunLoop.main.run(until: Date().addingTimeInterval(0.1))
  precondition(linear.isEnabled && panel.window.title.hasSuffix("0/0"))
  app.showSettings()
  app.settings!.select(.linear)
  app.linearDialog = { _ in .alertThirdButtonReturn }
  app.settings!.button("API de Linear…").performClick(nil)
  precondition(app.linear.keys.read() == nil && saved().count == 2)
  print("Linear setup, pagination, search, selection, local changes and failures passed")
}
