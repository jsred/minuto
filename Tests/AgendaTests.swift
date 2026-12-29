import Foundation

func agendaTests() {
  let es = Localization("es")
  let en = Localization("en")
  assert(Localization("invalid").language == .system)
  assert(Meeting.displayTitle(nil, untitled: es["Untitled"]) == "Sin título")
  assert(Meeting.displayTitle("  A   B  ", untitled: en["Untitled"]) == "A B")
  let now = Clock.format("yyyy-MM-dd HH:mm").date(from: "2026-12-18 14:00")!
  func event(_ offset: Int, _ allDay: Bool = false, _ invited: Bool = true) -> Meeting {
    let t = now.addingTimeInterval(Double(offset * 60))
    return Meeting(
      title: "Prueba", start: t, end: t.addingTimeInterval(1800), allDay: allDay, calendar: "Test",
      call: nil, invited: invited)
  }
  assert(Meeting.next([event(-30), event(0, true)], now) == nil)
  assert(Meeting.next([event(5, false, false), event(20)], now)?.start == event(20).start)
  assert(Meeting.next([event(-1), event(5)], now)?.start == event(-1).start)
  assert(Meeting.next([event(-6), event(5)], now)?.start == event(5).start)
  assert(Meeting.next([event(15, false, false)], now) != nil)
  assert(
    Meeting.agenda([event(-40), event(-10), event(600), event(5, true)], day: now, now: now).count
      == 2)
  assert(es.when(event(9), now) == "En 9 min")
  assert(es.when(event(-2), now) == "En curso")
  assert(en.when(event(9), now) == "In 9 min")
  assert(en.when(event(-2), now) == "In progress")
  assert(en.when(event(1440), now) == "Tomorrow 14:00")
  assert(en.when(event(2880), now) == "Sun 20 14:00")
  assert(Localization(nil, systemLanguage: nil).day.string(from: now) == es.day.string(from: now))
  assert(es.day.string(from: now).contains("18 de diciembre"))
  assert(en.day.string(from: now) == "Friday, December 18")
  assert(Clock.dayURL(now).path.hasSuffix("/2026/12/18"))
  assert(
    Calls.find([
      "https://meet.google.com.evil.org/abc-defg-hij", "https://evilzoom.us/j/123",
      "http://zoom.us/j/123",
    ]) == nil)
  assert(
    Calls.find(["https://example.com", "Videollamada: https://meet.google.com/abc-defg-hij."])?
      .lastPathComponent == "abc-defg-hij")
  assert(
    Calls.find(["https://us02web.zoom.us/j/1234?pwd=abc&amp;from=join"])?.query
      == "pwd=abc&from=join")
  assert(Calls.find([nil, "https://teams.microsoft.com/l/meetup-join/123/0?context=abc"]) != nil)
  print("Agenda, horarios y enlaces verificados")
  assert(es.when(event(90), now) == "15:30")
  assert(es.when(event(1440), now).hasPrefix("Mañana"))
  assert(es.when(event(2880), now).hasSuffix("14:00"))
  assert(Meeting.next([event(-12)], now)?.ongoing(now) == true)
  assert(
    Meeting.agenda([event(8), event(1), event(1)], day: now, now: now).last?.start == event(8).start
  )
  for (link, name) in [
    ("https://abc.webex.com/meet/a", "Webex"), ("https://whereby.com/room", "Whereby"),
    ("https://meet.jit.si/room", "Jitsi"), ("https://zoom.com:443/j/123", "Zoom"),
    ("https://teams.live.com/meet/123", "Teams"), ("https://teams.cloud.microsoft/j/123", "Teams"),
  ] {
    assert(Calls.provider(URL(string: link)!) == name)
  }
  assert(Calls.find(["meet.google.com/abc-defg-hij"])?.scheme == "https")
  let bare = "meet.google.com/abc-defg-hij"
  let legacy = NSTextCheckingResult.linkCheckingResult(
    range: NSRange(bare.startIndex..., in: bare), url: URL(string: "http://" + bare)!)
  assert(Calls.meetingLink(legacy, in: bare)?.absoluteString == "https://" + bare)
  assert(Calls.find(["https://zoom.us/"]) == nil)
  assert(Calls.provider(URL(string: "https://zoom.us:8800/j/123")!) == nil)
}
