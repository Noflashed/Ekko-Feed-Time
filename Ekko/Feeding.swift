import SwiftUI
import UserNotifications

struct FeedCycle {
  // The feeder uses this number to ignore repeats. Zero means no number.
  let id = UInt32.random(in: 1...UInt32.max)
  let rotations: Int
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
    content.title = "Ekko’s been fed"
    content.body =
      "The feeder finished \(cycle.rotations) rotation\(cycle.rotations == 1 ? "" : "s")."
    content.sound = UNNotificationSound(named: UNNotificationSoundName("FeedTime.wav"))
    try await UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: "feed-\(cycle.id)", content: content, trigger: nil))
  }
}

extension Meals {
  func begin() {
    guard cycle == nil else { return }
    guard link == .ready, let feeder else {
      message = link.help
      return
    }
    let meal = FeedCycle(rotations: turns)
    cycle = meal
    play("FeedTime")
    Task {
      defer { cycle = nil }
      do {
        // The feeder must have the portion shown on screen before it starts.
        if unsent, await !sendSettings() { throw FeederError.offline }
        try await feeder.feed(id: meal.id, turns: meal.rotations)
      } catch {
        message = error.localizedDescription
        return
      }
      lastFed = Date()
      lastFedDaily = false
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
