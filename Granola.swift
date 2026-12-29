import Foundation

enum GranolaError: String, Error {
  case credentials = "Granola credentials"
  case quota = "Granola quota"
  case duplicate = "Granola duplicate"
  case invalid = "Granola invalid"
  case timeout = "Granola timeout"
  case failed = "Granola failed"
  case tooLong = "Granola too long"
}

struct GranolaImport: Encodable {
  struct Source: Encodable {
    let app: String
    let meeting_id: String
  }
  let source: Source
  let title: String
  let meeting_started_at: String
  let transcript: String
}

struct Granola {
  var configuration = URLSessionConfiguration.ephemeral
  var interval: UInt64 = 5_000_000_000
  var polls = 60

  private struct Job: Decodable {
    let note_id: String?
    let status: String
  }
  private struct Note: Decodable {
    let summary_text: String
  }

  func summarize(_ meeting: GranolaImport, key: String) async throws -> String {
    guard !meeting.transcript.isEmpty else { throw GranolaError.invalid }
    guard meeting.transcript.utf16.count <= 200_000 else { throw GranolaError.tooLong }
    let session = URLSession(
      configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    func call<T: Decodable>(_ path: String, body: Data? = nil) async throws -> T {
      var request = URLRequest(
        url: URL(string: "https://public-api.granola.ai/v1/" + path)!,
        cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
      request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
      if let body {
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      }
      let (data, response) = try await session.data(for: request)
      switch (response as? HTTPURLResponse)?.statusCode {
      case 200, 201: return try JSONDecoder().decode(T.self, from: data)
      case 401, 403, 404: throw GranolaError.credentials
      case 400, 413: throw GranolaError.invalid
      case 429: throw GranolaError.quota
      default: throw GranolaError.failed
      }
    }
    var job: Job = try await call("transcript-imports", body: JSONEncoder().encode(meeting))
    if job.status == "skipped" { throw GranolaError.duplicate }
    guard let id = job.note_id,
      id.range(of: #"^[Nn][Oo][Tt]_[a-zA-Z0-9]{14}\z"#, options: .regularExpression) != nil
    else { throw GranolaError.failed }
    var remaining = polls
    while job.status != "completed" {
      guard ["queued", "importing", "retrying", "generating_summary"].contains(job.status)
      else { throw GranolaError.failed }
      guard remaining > 0 else { throw GranolaError.timeout }
      remaining -= 1
      try await Task.sleep(nanoseconds: interval)
      job = try await call("transcript-imports/" + id)
    }
    let note: Note = try await call("notes/" + id)
    let text = note.summary_text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw GranolaError.failed }
    return text
  }
}
