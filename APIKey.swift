import AppKit
import Security

struct APIKey {
  enum Service: String { case granola, linear }
  enum Failure: Error { case credentials, keychain }

  private let service: Service
  private let prefix: String
  private let query: [String: Any]

  init(_ service: Service) {
    self.service = service
    prefix = service == .granola ? "grn_" : "lin_api_"
    query = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "local.julian.minuto." + service.rawValue,
      kSecAttrAccount as String: "Personal API key",
    ]
  }

  var find = SecItemCopyMatching
  var insert = SecItemAdd
  var update = SecItemUpdate
  var remove = SecItemDelete

  func read() -> String? {
    var options = query
    options[kSecReturnData as String] = true
    var result: CFTypeRef?
    guard find(options as CFDictionary, &result) == errSecSuccess, let data = result as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }

  func save(_ input: String) throws(Failure) {
    let key = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard key.hasPrefix(prefix), key.count > prefix.count, !key.contains(where: { $0.isWhitespace })
    else {
      throw Failure.credentials
    }
    let data = Data(key.utf8)
    let value = [kSecValueData as String: data]
    var item = query
    item[kSecValueData as String] = data
    var code = insert(item as CFDictionary, nil)
    if code == errSecDuplicateItem { code = update(query as CFDictionary, value as CFDictionary) }
    guard code == errSecSuccess else { throw Failure.keychain }
  }

  func clear() throws(Failure) {
    let code = remove(query as CFDictionary)
    guard code == errSecSuccess || code == errSecItemNotFound else { throw Failure.keychain }
  }

  @MainActor func configure(
    _ strings: Localization, create: NSButton,
    dialog: (NSAlert) -> NSApplication.ModalResponse
  ) {
    let name = service.rawValue.capitalized
    let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 25))
    field.placeholderString = prefix + "…"
    let configured = read() != nil
    let alert = NSAlert()
    alert.messageText = strings[configured ? "Replace \(name) key" : "Connect \(name)"]
    alert.informativeText = strings["\(name) key instructions"]
    alert.addButton(withTitle: strings["Save"])
    alert.addButton(withTitle: strings["Cancel"])
    if configured { alert.addButton(withTitle: strings["Disconnect"]) }
    // An accessory button keeps the dialog and any text in the secure field intact.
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
    do throws(Failure) {
      switch dialog(alert) {
      case .alertFirstButtonReturn: try save(field.stringValue)
      case .alertThirdButtonReturn: try clear()
      default: return
      }
    } catch {
      let warning = NSAlert()
      warning.messageText = name
      warning.informativeText =
        strings[error == .keychain ? "Keychain error" : "\(name) credentials"]
      _ = dialog(warning)
    }
  }
}

// Never follow redirects with private data or API credentials.
final class NoRedirects: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}
