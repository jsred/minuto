import Foundation
import SQLite3

struct Entry {
  var id: String
  var title: String
  var date: String
  var notes: String
  var summary: String
}

// All access is serialized by the menu controller. Commit individual finalized
// utterances so an interrupted session remains readable, even without a summary.
final class History {
  private var database: OpaquePointer?
  static let directory = URL.applicationSupportDirectory.appending(path: "Minuto")

  init(directory: URL = History.directory) throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    guard sqlite3_open(directory.appending(path: "meetings.sqlite").path, &database) == SQLITE_OK
    else { throw CocoaError(.fileWriteUnknown) }
    try query(
      """
      CREATE TABLE IF NOT EXISTS meetings(
        id TEXT PRIMARY KEY, title TEXT, started TEXT, notes TEXT DEFAULT '', summary TEXT DEFAULT '')
      """)
    try query(
      """
      CREATE TABLE IF NOT EXISTS lines(
        meeting TEXT, seconds REAL, source TEXT, body TEXT)
      """)
    try query("CREATE INDEX IF NOT EXISTS byTime ON lines(meeting,seconds)")
    try query("PRAGMA secure_delete = ON")
    try query(
      """
      CREATE TRIGGER IF NOT EXISTS removeLines AFTER DELETE ON meetings
      BEGIN DELETE FROM lines WHERE meeting = old.id; END
      """)
    // Search inside SQLite to avoid loading every older transcript into the UI.
    sqlite3_create_function(
      database, "containsText", 2, SQLITE_UTF8, nil,
      { context, _, args in
        let value = String(cString: sqlite3_value_text(args![0]))
        let term = String(cString: sqlite3_value_text(args![1]))
        sqlite3_result_int(context, value.localizedStandardContains(term) ? 1 : 0)
      }, nil, nil)
  }

  func delete(_ id: String) throws {
    try query("DELETE FROM meetings WHERE id=?", [id])
  }

  deinit { sqlite3_close(database) }

  @discardableResult
  private func query(_ sql: String, _ values: [String] = []) throws -> [[String]] {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
      throw CocoaError(.fileReadCorruptFile)
    }
    for (i, value) in values.enumerated() {
      sqlite3_bind_text(
        statement, Int32(i + 1), value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }
    var rows = [[String]]()
    var code = sqlite3_step(statement)
    while code == SQLITE_ROW {
      rows.append(
        (0..<sqlite3_column_count(statement)).map {
          String(cString: sqlite3_column_text(statement, $0))
        })
      code = sqlite3_step(statement)
    }
    guard code == SQLITE_DONE else { throw CocoaError(.fileWriteUnknown) }
    return rows
  }

  func create(_ title: String, id: String) throws {
    try query(
      "INSERT INTO meetings(id,title,started) VALUES(?,?,?)", [id, title, Date().ISO8601Format()])
  }

  func save(_ id: String, notes: String) throws {
    try query("UPDATE meetings SET notes=? WHERE id=?", [notes, id])
  }

  func finish(_ id: String, summary: String) throws {
    try query("UPDATE meetings SET summary=? WHERE id=?", [summary, id])
  }

  func append(_ id: String, seconds: Double, source: String, text: String) throws {
    try query("INSERT INTO lines VALUES(?,?,?,?)", [id, String(seconds), source, text])
  }

  func transcript(_ id: String, labels: Bool = true) throws -> String {
    try query("SELECT source,body FROM lines WHERE meeting=? ORDER BY seconds,rowid", [id])
      .map { labels ? $0[0] + "  ·  " + $0[1] : $0[1] }.joined(separator: "\n")
  }

  func granolaImport(_ id: String) throws -> GranolaImport {
    guard let row = try query("SELECT title,started FROM meetings WHERE id=?", [id]).first
    else { throw GranolaError.invalid }
    let lines = try query(
      """
      SELECT printf('%02d:%02d:%02d', seconds / 3600, seconds / 60 % 60, seconds % 60), source, body
      FROM lines WHERE meeting=? ORDER BY seconds,rowid
      """,
      [id])
    let text = lines.map { line in
      let stamp = line[0]
      let speaker = line[1].hasSuffix("Mac") ? "Mac" : "Mic"
      let body = line[2].components(separatedBy: .newlines).joined(separator: " ")
      return "\(speaker) [\(stamp)]: \(body)"
    }.joined(separator: "\n")
    return GranolaImport(
      source: .init(app: "minuto", meeting_id: id), title: String(row[0].prefix(1000)),
      meeting_started_at: row[1], transcript: text)
  }

  func search(_ term: String) throws -> [Entry] {
    // SQLite NOCASE does not handle accented letters.
    let all = try query(
      """
      SELECT id,title,started,notes,summary FROM meetings
      WHERE ?1='' OR containsText(title || char(10) || notes || char(10) || summary,?1)
        OR EXISTS (SELECT 1 FROM lines WHERE meeting=meetings.id AND containsText(body,?1))
      ORDER BY started DESC,rowid DESC
      """, [term])
    return try all.map { row in
      return Entry(
        id: row[0], title: row[1],
        date: try Date(row[2], strategy: .iso8601).formatted(date: .abbreviated, time: .shortened),
        notes: row[3], summary: row[4])
    }
  }
}
