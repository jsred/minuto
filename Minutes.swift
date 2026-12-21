import Foundation

enum Minutes {
  static func make(notes: String, transcript: String, spanish: Bool) -> String {
    let content = (notes + "\n" + transcript).trimmingCharacters(in: .whitespacesAndNewlines)
    if content.isEmpty { return spanish ? "Sin contenido." : "No content." }
    var seen = Set<String>()
    let sentences = content.components(separatedBy: .init(charactersIn: ".!?\n"))
      .map { $0.trimmingCharacters(in: .whitespaces) }.filter {
        !$0.isEmpty && seen.insert($0.lowercased()).inserted
      }
    func matches(_ pattern: String) -> [String] {
      let regex = try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
      return sentences.filter {
        regex.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil
      }
    }
    let decisions = matches(
      #"\b(decidi(mos|do|eron|ó)|acordamos|se acordó|aprobamos|queda aprobado|decisi[oó]n|decided|agreed|approved|decision)\b"#
    )
    let tasks = matches(
      #"\b(tareas?|pendientes?|responsable|se encarga(rá)?|[a-záéíóúñ]+[aei]rá(n)?|voy a|va(n)? a|tiene(n)? que|hay que|debe(n)?|me ocupo|action items?|tasks?|to[ -]?do|will|shall|needs? to|assigned to|owner|follow up)\b|'ll\b"#
    )
    func section(_ title: String, _ lines: [String]) -> String {
      title + "\n" + (lines.isEmpty ? "—" : lines.map { "• " + $0 }.joined(separator: "\n"))
    }
    // Prefer manual notes and substantive phrases. Include later topics in long meetings.
    let topics = sentences.filter { $0.count >= 24 }
    let pool = topics.isEmpty ? sentences : topics
    let excerpts =
      pool.count <= 4
      ? pool : [pool[0], pool[pool.count / 3], pool[2 * pool.count / 3], pool[pool.count - 1]]
    return [
      section(spanish ? "Resumen · extractos" : "Summary · excerpts", excerpts),
      section(spanish ? "Posibles decisiones" : "Possible decisions", decisions),
      section(spanish ? "Tareas y responsables mencionados" : "Tasks and owners mentioned", tasks),
    ].joined(separator: "\n\n")
  }

}
