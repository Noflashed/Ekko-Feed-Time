import SwiftUI
import UserNotifications

enum FeedSource: String {
  case manual = "Manual"
  case automatic = "Scheduled"
}

struct FeedCycle {
  let id = UUID()
  let source: FeedSource
  let rotations: Int
}

struct Feeder {
  // Replace this local cycle with a command that awaits the feeder's acknowledgement.
  // Throw on rejection, timeout or partial dispense. Never infer delivery from the clock.
  func run(_ cycle: FeedCycle) async throws {
    try await Task.sleep(for: .seconds(3))
  }
}

final class FeedAlerts: NSObject, UNUserNotificationCenterDelegate {
  static let shared = FeedAlerts()
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func completed(_ cycle: FeedCycle) async throws {
    let content = UNMutableNotificationContent()
    content.title = "Ekko’s feed cycle complete"
    content.body =
      "\(cycle.source.rawValue) in-app cycle · \(cycle.rotations) rotation\(cycle.rotations == 1 ? "" : "s")"
    content.sound = UNNotificationSound(named: UNNotificationSoundName("FeedTime.wav"))
    try await UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: cycle.id.uuidString, content: content, trigger: nil))
  }
}

extension Meals {
  func checkSchedule(at now: Date) {
    let calendar = Calendar.current
    let parts = calendar.dateComponents([.hour, .minute], from: now)
    guard let hour = parts.hour, let minute = parts.minute,
      minutes == hour * 60 + minute
    else { return }
    let day = calendar.startOfDay(for: now).timeIntervalSince1970
    guard scheduledDay != day else { return }
    scheduledDay = day
    // An overlapping manual feed takes precedence.
    begin(.automatic)
  }

  func begin(_ source: FeedSource) {
    guard cycle == nil else { return }
    let meal = FeedCycle(source: source, rotations: turns)
    cycle = meal
    play(source == .manual ? "FeedTime" : "kibble")
    Task {
      defer { cycle = nil }
      do {
        try await Feeder().run(meal)
      } catch {
        message = "Feed cycle failed. Check the feeder before retrying."
        return
      }
      if notify {
        do { try await FeedAlerts.shared.completed(meal) } catch {
          message = "Unable to display the feed notification."
        }
      }
    }
  }

  func notifications(_ enabled: Bool, request: Bool = false) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    let center = UNUserNotificationCenter.current()
    guard enabled else {
      notify = false
      return
    }
    do {
      if request { _ = try await center.requestAuthorization(options: [.alert, .sound]) }
      let status = await center.notificationSettings().authorizationStatus
      notify = [.authorized, .provisional, .ephemeral].contains(status)
      if !notify { message = "Allow notifications for Ekko Feed Time in iPhone Settings." }
    } catch {
      notify = false
      message = error.localizedDescription
    }
  }
}
