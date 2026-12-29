import Foundation

struct Linear {
  var configuration = URLSessionConfiguration.ephemeral
  var keys = APIKey(.linear)

  struct Issue: Decodable {
    struct Reference: Codable {
      let id: String
      let identifier: String
      let url: URL
    }
    let reference: Reference
    let title: String
    let status: String

    private enum CodingKeys: CodingKey { case title, state }
    private struct State: Decodable { let name: String }
    init(from decoder: Decoder) throws {
      reference = try Reference(from: decoder)
      let fields = try decoder.container(keyedBy: CodingKeys.self)
      title = try fields.decode(String.self, forKey: .title)
      status = try fields.decode(State.self, forKey: .state).name
    }
  }

  enum Failure: String, Error {
    case credentials = "Linear credentials"
    case quota = "Linear quota"
    case failed = "Linear failed"
  }

  private struct Response: Decodable {
    struct Data: Decodable {
      struct Viewer: Decodable { let assignedIssues: Page }
      let viewer: Viewer
    }
    struct Problem: Decodable {
      struct Extensions: Decodable { let code: String? }
      let extensions: Extensions?
    }
    let data: Data?
    let errors: [Problem]?
  }

  private struct Page: Decodable {
    struct Info: Decodable {
      let hasNextPage: Bool
      let endCursor: String?
    }
    let pageInfo: Info
    let nodes: [Issue]
  }

  private static let query = """
    query MyIssues($after: String) {
      viewer {
        assignedIssues(first: 50, after: $after, orderBy: updatedAt,
          filter: {state: {type: {nin: ["completed", "canceled", "duplicate"]}}}) {
          nodes { id identifier title url state { name } }
          pageInfo { hasNextPage endCursor }
        }
      }
    }
    """

  func assignedIssues(key: String) async throws -> [Issue] {
    let session = URLSession(
      configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    var request = URLRequest(
      url: URL(string: "https://api.linear.app/graphql")!, timeoutInterval: 30)
    request.httpMethod = "POST"
    request.setValue(key, forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    var issues = [Issue]()
    var seen = Set<String>()
    var cursors = Set<String>()
    var variables = [String: String]()
    while !Task.isCancelled {
      request.httpBody = try JSONSerialization.data(withJSONObject: [
        "query": Self.query, "variables": variables,
      ])
      let (data, response) = try await session.data(for: request)
      let result = try? JSONDecoder().decode(Response.self, from: data)
      let codes = result?.errors?.compactMap { $0.extensions?.code } ?? []
      let status = (response as? HTTPURLResponse)?.statusCode
      if status == 401 || status == 403 || codes.contains("AUTHENTICATION_ERROR") {
        throw Failure.credentials
      }
      if status == 429 || codes.contains("RATELIMITED") { throw Failure.quota }
      guard status == 200, result?.errors?.isEmpty != false,
        let page = result?.data?.viewer.assignedIssues
      else { throw Failure.failed }
      for issue in page.nodes where seen.insert(issue.reference.id).inserted {
        issues.append(issue)
      }
      if !page.pageInfo.hasNextPage { break }
      guard let cursor = page.pageInfo.endCursor, cursors.insert(cursor).inserted
      else { throw Failure.failed }
      variables["after"] = cursor
    }
    try Task.checkCancellation()
    return issues
  }
}
