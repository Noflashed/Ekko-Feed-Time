import NetworkExtension
import Security
import SwiftUI

enum FeederLink {
  case searching, offline, outdated, needsHome, ready

  // Shown at the top of the home screen. Nothing shows when all is well.
  var label: String? {
    switch self {
    case .searching: return "Finding feeder…"
    case .offline: return "Feeder offline"
    case .outdated: return "Feeder needs update"
    case .needsHome: return "Set home point"
    case .ready: return nil
    }
  }

  var help: String {
    switch self {
    case .searching: return "Still looking for the feeder. Try again in a moment."
    case .offline:
      return "Can’t find the feeder. Check that it has power, and that this iPhone is on the same "
        + "Wi-Fi with Local Network turned on for Ekko in iPhone Settings."
    case .outdated: return "The feeder needs the new cat_feeder code before this app can control it."
    case .needsHome: return "Open http://servo.local in Safari and save a home point first."
    case .ready: return ""
    }
  }
}

// The feeder's own Wi-Fi, for when it isn't on the same network as the phone.
enum Hotspot {
  static let name = "Servo"
  static let address = "192.168.4.1"

  // Asks iOS to join. iOS checks with the user, and leaves again when the app closes.
  static func join() async {
    let password = Self.password
    guard password.count >= 8 else { return }
    let network = NEHotspotConfiguration(ssid: name, passphrase: password, isWEP: false)
    network.joinOnce = true
    try? await NEHotspotConfigurationManager.shared.apply(network)
  }

  // Kept in the Keychain, never in the code.
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "feeder-wifi",
    kSecAttrAccount as String: name,
  ]

  static var password: String {
    get {
      var query = item
      query[kSecReturnData as String] = true
      var found: CFTypeRef?
      guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
        let data = found as? Data
      else { return "" }
      return String(decoding: data, as: UTF8.self)
    }
    set {
      SecItemDelete(item as CFDictionary)
      guard !newValue.isEmpty else { return }
      var entry = item
      entry[kSecValueData as String] = Data(newValue.utf8)
      SecItemAdd(entry as CFDictionary, nil)
    }
  }
}

extension Meals {
  // Runs for as long as the app is open.
  func stayConnected() async {
    while !Task.isCancelled {
      if cycle == nil { await refresh() }
      try? await Task.sleep(for: .seconds(link == .ready && !unsent ? 3 : 1))
    }
  }

  // iOS prompts briefly make the app inactive, so only a real close allows another join.
  func closed() {
    triedHotspot = false
    feeder = nil
    link = .searching
  }

  private func refresh() async {
    guard !refreshing else { return }
    refreshing = true
    defer { refreshing = false }

    if let current = feeder {
      if let status = try? await current.status() {
        misses = 0
        await use(current, status)
        return
      }
      misses += 1
      if misses < 3 { return }
      feeder = nil
    }

    if let (found, status) = await locate() {
      misses = 0
      feeder = found
      clockSent = false
      await use(found, status)
      return
    }
    misses += 1
    // Give the usual Wi-Fi a few tries before switching the phone to the feeder's own.
    guard misses >= 3 else { return }
    link = .offline
    if !triedHotspot {
      triedHotspot = true
      await Hotspot.join()
    }
  }

  private func locate() async -> (any Feeder, FeederStatus)? {
    #if DEBUG
      if UserDefaults.standard.bool(forKey: "simulateFeeder") {
        let pretend = PretendFeeder()
        return (pretend, await pretend.status())
      }
    #endif
    guard
      let (web, status) = await WebFeeder.find(at: ["servo.local", homeAddress, Hotspot.address])
    else { return nil }
    if !status.ip.isEmpty { homeAddress = status.ip }
    return (web, status)
  }

  private func use(_ feeder: any Feeder, _ status: FeederStatus) async {
    // A feed may have started while the status was on its way.
    guard cycle == nil else { return }
    guard let daily = status.daily else {
      link = .outdated
      return
    }
    maxTurns = status.max
    if let fed = status.fed, fed > 0 {
      lastFed = Date(timeIntervalSince1970: fed)
      lastFedDaily = status.fedDaily ?? false
    }
    if !unsent {
      // The feeder is in charge, as another phone or the web page may have changed it.
      turns = min(max(status.scoops, 1), maxTurns)
      automatic = daily >= 0
      if daily >= 0 { minutes = daily }
    }
    link = status.home < 0 ? .needsHome : .ready
    guard !status.feeding else { return }

    // The clock goes first, because the feeder uses it to place the daily time.
    if !clockSent || status.clock == false {
      do {
        try await feeder.setClock()
        clockSent = true
      } catch { return }
    }
    // Wait for the time wheel to settle.
    if unsent, cycle == nil, Date().timeIntervalSince(editedAt) > 1 { _ = await sendSettings() }
  }

  func sendSettings() async -> Bool {
    guard let feeder else { return false }
    let (sentTurns, sentDaily) = (turns, automatic ? minutes : -1)
    do {
      try await feeder.send("p\(sentTurns)")
      try await feeder.send("d\(sentDaily)")
    } catch { return false }
    if turns == sentTurns && (automatic ? minutes : -1) == sentDaily { unsent = false }
    return true
  }
}
