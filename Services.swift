import AppKit
import EventKit
import ServiceManagement
import Sparkle

protocol LoginService {
  static func openSystemSettingsLoginItems()
  var status: SMAppService.Status { get }
  func register() throws
  func unregister() throws
}
extension SMAppService: LoginService {}

protocol UpdateService {
  func startUpdater()
  func checkForUpdates(_ sender: Any?)
}
extension SPUStandardUpdaterController: UpdateService {}

protocol Guest {
  var isCurrentUser: Bool { get }
  var participantStatus: EKParticipantStatus { get }
}
extension EKParticipant: Guest {}

enum Attendance {
  case declined, solo, invited
  static func classify(_ people: [Guest]) -> Self {
    if people.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) {
      return .declined
    }
    return people.contains(where: { !$0.isCurrentUser }) ? .invited : .solo
  }
}
