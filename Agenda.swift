import Foundation

struct Meeting {
  static func displayTitle(_ original: String?, untitled: String) -> String {
    let text = (original ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return text.isEmpty ? untitled : text
  }

  let title: String
  let start, end: Date
  let allDay: Bool
  let calendar: String
  let call: URL?
  let invited: Bool

  func ongoing(_ now: Date) -> Bool { start <= now && now < end }
  var conference: Bool { !allDay && (call != nil || invited) }
  static func next(_ events: [Meeting], _ now: Date) -> Meeting? {
    let timed = events.filter { !$0.allDay && $0.end > now }.sorted { $0.start < $1.start }
    let meetings = timed.filter(\.conference)
    let choices = meetings.isEmpty ? timed : meetings
    // Keep the join action available as the meeting starts.
    return choices.first { $0.ongoing(now) && now.timeIntervalSince($0.start) < 300 }
      ?? choices.first { $0.start > now }
      ?? choices.last
  }

  static func agenda(_ events: [Meeting], day: Date, now: Date, cal: Calendar = .current)
    -> [Meeting]
  {
    let midnight = cal.startOfDay(for: day)
    let tomorrow = cal.date(byAdding: .day, value: 1, to: midnight)!
    return events.filter { $0.end > max(midnight, now) && $0.start < tomorrow }
      .sorted {
        if $0.allDay != $1.allDay { return $0.allDay }
        if $0.start != $1.start { return $0.start < $1.start }
        return $0.title < $1.title
      }
  }
}

enum Calls {
  static let detector = try! NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
  static func provider(_ url: URL) -> String? {
    guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(),
      url.user == nil, url.password == nil, url.port == nil || url.port == 443,
      !url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).isEmpty
    else { return nil }
    func domain(_ base: String) -> Bool { host == base || host.hasSuffix("." + base) }
    switch host {
    case "meet.google.com": return "Google Meet"
    case "teams.microsoft.com", "teams.live.com", "teams.cloud.microsoft": return "Teams"
    default:
      if domain("zoom.us") || domain("zoom.com") { return "Zoom" }
      if domain("webex.com") { return "Webex" }
      if domain("whereby.com") { return "Whereby" }
      if host == "meet.jit.si" { return "Jitsi" }
      return nil
    }
  }
  // Older versions of NSDataDetector infer HTTP for links without a scheme.
  static func meetingLink(_ result: NSTextCheckingResult, in text: String) -> URL? {
    if let url = result.url {
      if provider(url) != nil { return url }
      if url.scheme == "http", let raw = Range(result.range, in: text),
        !text[raw].lowercased().hasPrefix("http:"),
        let secure = URL(string: "https://" + text[raw]), provider(secure) != nil
      {
        return secure
      }
    }
    return nil
  }

  static func find(_ fields: [String?]) -> URL? {
    for field in fields {
      guard let text = field?.replacingOccurrences(of: "&amp;", with: "&") else { continue }
      for result in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
        if let link = meetingLink(result, in: text) { return link }
      }
    }
    return nil
  }
}

enum Clock {
  static func format(_ pattern: String) -> DateFormatter {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = pattern
    return f
  }
  static let hm = format("HH:mm")
  static let path = format("yyyy/M/d")
  static func dayURL(_ date: Date) -> URL {
    URL(string: "https://calendar.google.com/calendar/u/0/r/day/" + path.string(from: date))!
  }
}

extension Localization {
  func when(_ m: Meeting, _ now: Date) -> String {
    if m.ongoing(now) { return self["In progress"] }
    let minutes = Int(ceil(m.start.timeIntervalSince(now) / 60))
    if minutes <= 60 { return String(format: self["In %ld min"], max(1, minutes)) }
    let time = Clock.hm.string(from: m.start)
    if Calendar.current.isDate(m.start, inSameDayAs: now) { return time }
    if Calendar.current.isDate(
      m.start, inSameDayAs: Calendar.current.date(byAdding: .day, value: 1, to: now)!)
    {
      return String(format: self["Tomorrow %@"], time)
    }
    return shortDay.string(from: m.start) + " " + time
  }
}
