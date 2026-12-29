import Foundation
import Security

final class TestGranolaHTTP: URLProtocol {
  static var status = 200
  static var replies = [String]()
  static var requests = [URLRequest]()
  static let note = "not_1d3tmYTlCICgjy"
  static func job(_ state: String) -> String {
    "{\"note_id\":\"\(note)\",\"status\":\"\(state)\"}"
  }
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    Self.requests.append(request)
    precondition(request.url?.host == "public-api.granola.ai" && request.url?.scheme == "https")
    precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer grn_fixture")
    let body = Self.replies.removeFirst()
    if body == "offline" {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    let response = HTTPURLResponse(
      url: request.url!, statusCode: request.httpMethod == "POST" ? Self.status : 200,
      httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(body.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
}

enum TestKeys {
  static var saved: Data?
  static var error = false
  static func mock(_ service: APIKey.Service = .granola) -> APIKey {
    var result = APIKey(service)
    result.find = { _, output in
      output?.pointee = saved as CFData?
      return saved == nil ? errSecItemNotFound : errSecSuccess
    }
    result.insert = { attrs, _ in
      if error { return errSecAuthFailed }
      if saved != nil { return errSecDuplicateItem }
      saved = (attrs as NSDictionary)[kSecValueData] as? Data
      return errSecSuccess
    }
    result.update = { _, attrs in
      saved = (attrs as NSDictionary)[kSecValueData] as? Data
      return errSecSuccess
    }
    result.remove = { _ in
      if error { return errSecAuthFailed }
      saved = nil
      return errSecSuccess
    }
    return result
  }
}

func granolaTests(_ db: History, api: Granola) async throws {
  typealias Mock = TestGranolaHTTP
  let key = TestKeys.mock()
  try key.save("grn_first")
  try key.save(" grn_fixture\n")
  precondition(key.read() == "grn_fixture")
  precondition((try? key.save("grn_bad key")) == nil)
  TestKeys.error = true
  precondition((try? key.save("grn_test")) == nil && (try? key.clear()) == nil)
  TestKeys.error = false
  try key.clear()
  let id = UUID().uuidString
  try db.create("Demo", id: id)
  try db.save(id, notes: "Never send private notes")
  let empty = try db.granolaImport(id)
  try db.append(id, seconds: 3601.95, source: "60:01  Mac", text: "Hola\nmundo")
  try db.append(id, seconds: 8, source: "00:08  Mic.", text: "Decidimos probar.")
  let request = try db.granolaImport(id)
  let encoded = try JSONEncoder().encode(request)
  let fields = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
  precondition(Set(fields.keys) == ["source", "title", "meeting_started_at", "transcript"])
  precondition(fields["source"] as? [String: String] == ["app": "minuto", "meeting_id": id])
  precondition(
    request.transcript == "Mic [00:00:08]: Decidimos probar.\nMac [01:00:01]: Hola mundo")
  precondition(!String(decoding: encoded, as: UTF8.self).contains("Never send"))
  try db.delete(id)
  precondition((try? db.granolaImport(id)) == nil)
  Mock.replies = [
    Mock.job("queued"), Mock.job("generating_summary"), Mock.job("completed"),
    #"{"summary_text":"OK"}"#,
  ]
  let response = try await api.summarize(request, key: "grn_fixture")
  precondition(response == "OK" && Mock.requests.count == 4)
  precondition(
    Mock.requests[0].httpMethod == "POST" && Mock.requests[0].url?.path == "/v1/transcript-imports")
  precondition(Mock.requests[1].url?.path == "/v1/transcript-imports/" + Mock.note)
  precondition(Mock.requests.last?.url?.path == "/v1/notes/" + Mock.note)
  // Exercise a synthetic two-hour meeting through persistence, import and retrieval.
  let longID = UUID().uuidString
  try db.create("Demo extensa", id: longID)
  try db.save(longID, notes: "Nota privada")
  for i in 0..<720 {
    try db.append(
      longID, seconds: Double(i * 10), source: i.isMultiple(of: 2) ? "Mic." : "Mac",
      text: "Punto de la reunión de prueba número \(i). Revisamos el avance del proyecto.")
  }
  try db.append(
    longID, seconds: 7200, source: "Mac",
    text: "Decidimos publicar el martes. Ana va a preparar el informe.")
  let longPayload = try db.granolaImport(longID)
  precondition(
    longPayload.transcript.contains("Mac [02:00:00]: Decidimos publicar el martes.")
      && !longPayload.transcript.contains("Nota privada"))
  let local = Minutes.make(
    notes: "", transcript: try db.transcript(longID, labels: false), spanish: true)
  precondition(
    local.contains("• Decidimos publicar el martes")
      && local.contains("• Ana va a preparar el informe"))
  try db.finish(longID, summary: local)
  Mock.status = 201
  Mock.replies = [Mock.job("importing"), Mock.job("completed"), #"{"summary_text":"Demo final"}"#]
  let longSummary = try await api.summarize(longPayload, key: "grn_fixture")
  try db.finish(longID, summary: longSummary)
  let found = try db.search("Demo final")
  precondition(found.count == 1 && found[0].notes == "Nota privada")
  try db.delete(longID)
  Mock.status = 200
  func fails(
    _ expected: GranolaError, _ reply: String, status: Int = 200, payload: GranolaImport? = nil
  ) async {
    Mock.status = status
    Mock.replies = [reply]
    var client = api
    client.polls = 0
    do {
      _ = try await client.summarize(payload ?? request, key: "grn_fixture")
      preconditionFailure()
    } catch { precondition((error as? GranolaError) == expected) }
  }
  let previousRequests = Mock.requests.count
  await fails(.invalid, "", payload: empty)
  await fails(
    .tooLong, "",
    payload: GranolaImport(
      source: request.source, title: "Demo", meeting_started_at: request.meeting_started_at,
      transcript: String(repeating: "x", count: 200001)))
  precondition(Mock.requests.count == previousRequests)
  await fails(.credentials, "", status: 401)
  await fails(.invalid, "", status: 400)
  await fails(.quota, "", status: 429)
  await fails(.failed, "", status: 500)
  await fails(.duplicate, Mock.job("skipped"))
  await fails(.failed, Mock.job("failed"))
  await fails(.failed, #"{"note_id":"../../","status":"completed"}"#)
  await fails(.timeout, Mock.job("retrying"))
  Mock.replies = [Mock.job("completed"), #"{"summary_text":" "}"#]
  let blank = try? await api.summarize(request, key: "grn_fixture")
  precondition(blank == nil)
  let url = URL(string: "https://example.org/")!
  let session = URLSession.shared
  NoRedirects().urlSession(
    session, task: session.dataTask(with: url),
    willPerformHTTPRedirection: HTTPURLResponse(
      url: url, statusCode: 307, httpVersion: nil, headerFields: nil)!,
    newRequest: URLRequest(url: url)
  ) { precondition($0 == nil) }
  print("Granola import, privacy, status polling, failure handling and Keychain passed")
}
