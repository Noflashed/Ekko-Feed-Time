import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

// What the ESP32 reports at /status.
struct FeederStatus: Decodable, Sendable {
  var home: Int
  var feeding: Bool
  var scoops: Int
  var max: Int
  var ip: String
  // Missing until the feeder has the update that works with this app.
  var daily: Int?
  var clock: Bool?
  var done: UInt32?
  var fed: Double?
  var fedDaily: Bool?
}

enum FeederError: LocalizedError {
  case offline
  case refused(String)
  case unconfirmed

  var errorDescription: String? {
    switch self {
    case .offline: return "The feeder can’t be reached. Check that it has power."
    case .refused(let reason): return "The feeder said no: \(reason)."
    case .unconfirmed:
      return "The feeder didn’t confirm that it finished. Check the bowl before feeding again."
    }
  }
}

protocol Feeder: Sendable {
  func status() async throws -> FeederStatus
  func send(_ command: String) async throws
}

extension Feeder {
  // The feeder ignores a feed number that it has already taken, so a lost reply is safe to
  // send again. Returns only once the feeder reports that this feed finished.
  func feed(id: UInt32, turns: Int) async throws {
    for attempt in 1...3 {
      do {
        try await send("f\(id)")
        break
      } catch let error as FeederError {
        throw error
      } catch {
        // After three tries, let the checks below find out whether it arrived.
        if attempt < 3 { try await Task.sleep(for: .milliseconds(400)) }
      }
    }
    // A turn takes about two seconds.
    let deadline = Date().addingTimeInterval(Double(turns) * 3 + 10)
    var idle = 0
    while true {
      if let now = try? await status() {
        if now.done == id { return }
        idle = now.feeding ? 0 : idle + 1
        // It stopped without finishing this feed, such as after a power cut.
        if idle >= 6 { throw FeederError.unconfirmed }
      }
      if Date() > deadline { throw FeederError.unconfirmed }
      try await Task.sleep(for: .milliseconds(400))
    }
  }

  // Sends the time and the next daylight saving change, so the daily feed keeps local time.
  func setClock(_ now: Date = Date(), zone: TimeZone = .current) async throws {
    let change = zone.nextDaylightSavingTimeTransition(after: now)
    let next = change.map { zone.secondsFromGMT(for: $0.addingTimeInterval(1)) } ?? 0
    try await send(
      "c\(Int(now.timeIntervalSince1970)),\(zone.secondsFromGMT(for: now)),"
        + "\(Int(change?.timeIntervalSince1970 ?? 0)),\(next)")
  }
}

struct WebFeeder: Feeder {
  let address: String

  // Without a cache or mobile data, because the feeder is only ever on local Wi-Fi.
  private static let session: URLSession = {
    let settings = URLSessionConfiguration.ephemeral
    settings.timeoutIntervalForRequest = 3
    settings.requestCachePolicy = .reloadIgnoringLocalCacheData
    settings.allowsCellularAccess = false
    return URLSession(configuration: settings)
  }()

  private func ask(_ path: String, body: String? = nil) async throws -> Data {
    guard let url = URL(string: "http://\(address)\(path)") else { throw FeederError.offline }
    var request = URLRequest(url: url)
    if let body {
      request.httpMethod = "POST"
      request.httpBody = Data(body.utf8)
      request.setValue("1", forHTTPHeaderField: "X-Servo")
    }
    let (data, response) = try await Self.session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw FeederError.refused(String(decoding: data.prefix(120), as: UTF8.self))
    }
    return data
  }

  func status() async throws -> FeederStatus {
    try JSONDecoder().decode(FeederStatus.self, from: await ask("/status"))
  }

  func send(_ command: String) async throws { _ = try await ask("/do", body: command) }

  // Tries every address at once and takes the first that answers like a feeder.
  static func find(at addresses: [String]) async -> (WebFeeder, FeederStatus)? {
    await withTaskGroup(of: (WebFeeder, FeederStatus)?.self) { group in
      for address in Set(addresses) where !address.isEmpty {
        group.addTask {
          let feeder = WebFeeder(address: address)
          return (try? await feeder.status()).map { (feeder, $0) }
        }
      }
      for await found in group {
        if let found {
          group.cancelAll()
          return found
        }
      }
      return nil
    }
  }
}

#if DEBUG
  // Stands in for the feeder in the UI test. Launch with -simulateFeeder YES.
  actor PretendFeeder: Feeder {
    private var now = FeederStatus(
      home: 0, feeding: false, scoops: UserDefaults.standard.object(forKey: "turns") as? Int ?? 1,
      max: 6, ip: "", daily: -1, clock: true, done: 0, fed: 0, fedDaily: false)

    func status() -> FeederStatus { now }

    func send(_ command: String) async throws {
      let number = Int(command.dropFirst()) ?? 0
      switch command.first {
      case "p": now.scoops = number
      case "d": now.daily = number
      case "f":
        now.feeding = true
        Task {
          try? await Task.sleep(for: .seconds(2 * now.scoops))
          now.feeding = false
          now.done = UInt32(number)
          now.fed = Date().timeIntervalSince1970
        }
      default: break
      }
    }
  }
#endif
