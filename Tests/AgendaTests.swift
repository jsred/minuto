import Foundation

func agendaTests() {
  assert(Meeting.displayTitle(nil) == "Sin título")
  assert(Meeting.displayTitle("  A   B  ") == "A B")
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
  assert(Clock.when(event(9), now) == "En 9 min")
  assert(Clock.when(event(-2), now) == "En curso")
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
  assert(Clock.when(event(90), now) == "15:30")
  assert(Clock.when(event(1440), now).hasPrefix("Mañana"))
  assert(Clock.when(event(2880), now).hasSuffix("14:00"))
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
  assert(Calls.find(["https://zoom.us/"]) == nil)
  assert(Calls.provider(URL(string: "https://zoom.us:8800/j/123")!) == nil)
}
