import AVFoundation
import SwiftUI
import UserNotifications

let ink = Color(red: 0.19, green: 0.095, blue: 0.055)
let milk = Color(red: 1, green: 0.96, blue: 0.82)
let tomato = Color(red: 0.86, green: 0.19, blue: 0.10)
let sunny = Color(red: 1, green: 0.80, blue: 0.26)

@main struct EkkoApp: App {
  init() {
    let center = UNUserNotificationCenter.current()
    center.delegate = FeedAlerts.shared
    center.removePendingNotificationRequests(withIdentifiers: ["daily-meal"])
    center.removeDeliveredNotifications(withIdentifiers: ["daily-meal"])
  }
  var body: some Scene { WindowGroup { Home().preferredColorScheme(.light) } }
}

@MainActor final class Meals: ObservableObject {
  @AppStorage("minutes") var minutes = 480
  @AppStorage("turns") var turns = 1
  @AppStorage("notify") var notify = false
  @AppStorage("sound") var sound = true
  @Published var message: String?
  @Published var busy = false
  private var player: AVAudioPlayer?
  var time: Date {
    get {
      Calendar.current.date(
        bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }
    set {
      let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
      minutes = (c.hour ?? 8) * 60 + (c.minute ?? 0)
    }
  }
  var portion: String { "\(turns) rotation" + (turns == 1 ? "" : "s") }
  func play(_ name: String) {
    guard sound, let file = Bundle.main.url(forResource: name, withExtension: "wav") else { return }
    player = try? AVAudioPlayer(contentsOf: file)
    player?.play()
  }

  @Published var cycle: FeedCycle?
  @AppStorage("scheduledDay") var scheduledDay: Double = -1
  private var buttonAudio = Bundle.main.url(forResource: "click", withExtension: "wav").flatMap {
    try? AVAudioPlayer(contentsOf: $0)
  }
  func click() {
    guard sound else { return }
    buttonAudio?.currentTime = 0
    buttonAudio?.play()
  }
}

struct Pop: ButtonStyle {
  var fill: Color = milk
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background(fill, in: Capsule())
      .overlay(Capsule().strokeBorder(ink, lineWidth: 3))
      .background(Capsule().fill(ink).offset(y: configuration.isPressed ? 1 : 5))
      .offset(y: configuration.isPressed ? 4 : 0)
      .animation(.spring(duration: 0.18), value: configuration.isPressed)
  }
}

struct Home: View {
  @StateObject private var meals = Meals()
  @State private var settings = false
  @State private var action = Reaction.idle
  @State private var start = Date.distantPast
  private var feeding: Bool { meals.cycle != nil }
  @State private var nextTrick = 0
  @State private var moonTaps = 0
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) var reduced

  func react(_ kind: Reaction) {
    guard !feeding else { return }
    action = kind
    start = Date()
    meals.play(kind == .pet ? "purr" : "meow")
  }

  func trick() {
    guard !feeding, !settings, !reduced else { return }
    action = Reaction.tricks[nextTrick]
    nextTrick = (nextTrick + 1) % Reaction.tricks.count
    start = Date()
  }

  var body: some View {
    GeometryReader { outer in
      GeometryReader { g in
        let w = g.size.width
        let h = g.size.height
        let s = min(w / 899, (h - 210) / 1140)
        let y = max(outer.safeAreaInsets.top - 16, (h - 1140 * s) * 0.26)
        let bottom = y + 1140 * s
        ZStack(alignment: .top) {
          Image(uiImage: artwork).resizable()
            .frame(width: w, height: h + outer.safeAreaInsets.bottom)
            .mask(alignment: .bottom) {
              Rectangle().frame(height: max(0, h + outer.safeAreaInsets.bottom - bottom + 5))
            }
          VStack(spacing: 0) {
            Image(uiImage: artwork).resizable().frame(width: w, height: max(w * 1.95, y * 12))
              .frame(width: w, height: y, alignment: .top).clipped()
            Portrait(
              action: action, start: start, reduced: reduced,
              turns: meals.cycle?.rotations ?? meals.turns, react: react
            )
            .frame(width: 899 * s, height: 1150 * s)
          }
          HStack(alignment: .top) {
            Button {
              meals.click()
              moonTaps += 1
              trick()
            } label: {
              Moon(taps: moonTaps, size: min(82, w * 0.21), reduced: reduced)
            }.buttonStyle(.plain).accessibilityLabel("Zippy")
            Spacer()
            Button {
              meals.click()
              settings = true
            } label: {
              Image(systemName: "gearshape.fill").font(.system(size: 26, weight: .bold))
                .frame(width: 52, height: 52)
            }.buttonStyle(Pop()).accessibilityLabel("Settings")
          }.padding(.horizontal, 20).padding(.top, outer.safeAreaInsets.top + 6)
          VStack(spacing: 0) {
            Spacer()
            Button {
              meals.click()
              meals.begin(.manual)
            } label: {
              HStack(spacing: 12) {
                Image(systemName: feeding ? "heart.fill" : "pawprint.fill").rotationEffect(
                  .degrees(-14))
                Text(feeding ? "Yum!" : "Feed Time")
              }
              .transaction { $0.animation = nil }
              .font(.system(size: min(w * 0.088, 38), weight: .black, design: .rounded))
              .foregroundStyle(milk).shadow(color: ink.opacity(0.5), radius: 0, y: 2)
              .frame(width: w * 0.78, height: min(h * 0.103, 88))
            }.buttonStyle(Pop(fill: tomato)).disabled(feeding)
              .accessibilityHint("Simulates feeding. No feeder connected.")
            Spacer().frame(height: h * 0.035)
            HStack(spacing: 12) {
              Label(
                meals.time.formatted(date: .omitted, time: .shortened), systemImage: "clock.fill")
              Circle().frame(width: 5, height: 5)
              Label(meals.portion, systemImage: "arrow.triangle.2.circlepath")
            }.font(.system(size: 17, weight: .heavy, design: .rounded))
            Spacer()
          }.padding(.bottom, max(16, outer.safeAreaInsets.bottom)).frame(
            width: w, height: h - bottom
          ).offset(y: bottom)
        }.foregroundStyle(ink).frame(width: w, height: h, alignment: .top).clipped()
      }
      .background(sunny).ignoresSafeArea()
    }
    .sensoryFeedback(.impact(weight: .light), trigger: moonTaps)
    .sensoryFeedback(.impact(weight: .light), trigger: start) { _, _ in
      !Reaction.tricks.contains(action)
    }
    .sheet(isPresented: $settings) { Preferences(meals: meals) }
    .onChange(of: meals.cycle?.id) {
      if feeding {
        action = .feed
        start = Date()
      }
    }
    .task(id: phase) {
      guard phase == .active else { return }
      if meals.notify { await meals.notifications(true) }
      while !Task.isCancelled {
        meals.checkSchedule(at: Date())
        try? await Task.sleep(for: .seconds(1))
      }
    }
    .task(id: phase) {
      guard phase == .active else { return }
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(Int.random(in: 10...18))) } catch { return }
        if Date().timeIntervalSince(start) > 4 { trick() }
      }
    }
    .alert(
      "Ekko Feed Time",
      isPresented: Binding(
        get: { !settings && meals.message != nil }, set: { if !$0 { meals.message = nil } })
    ) {
      Button("OK") { meals.click() }
    } message: {
      Text(meals.message ?? "")
    }
  }
}

private struct Moon: View {
  let taps: Int
  let size: CGFloat
  let reduced: Bool
  var body: some View {
    Image("Zippy").resizable().scaledToFill().scaleEffect(1.04)
      .frame(width: size, height: size)
      .clipShape(Circle()).overlay(Circle().strokeBorder(ink, lineWidth: 2.6))
      .shadow(color: milk, radius: 7)
      .keyframeAnimator(initialValue: 0.0, trigger: taps) { face, p in
        let pulse = sin(p * .pi)
        let wobble = reduced ? 0 : sin(p * 4 * .pi) * pulse
        face.scaleEffect(reduced ? 1 : 1 + 0.18 * pulse - 0.11 * wobble)
          .rotationEffect(.degrees(18 * wobble))
          .offset(y: reduced ? 0 : -10 * pulse)
          .overlay {
            ZStack {
              ForEach(0..<8) { index in
                let angle = Double(index) * .pi / 4 + (reduced ? 0 : p * 0.58)
                let radius = size * (reduced ? 0.62 : 0.44 + 0.37 * p)
                Image(systemName: index.isMultiple(of: 2) ? "sparkle" : "star.fill")
                  .font(.system(size: index.isMultiple(of: 2) ? 19 : 12, weight: .black))
                  .foregroundStyle(index.isMultiple(of: 2) ? milk : tomato)
                  .shadow(color: ink.opacity(0.55), radius: 1, y: 1)
                  .offset(x: cos(angle) * radius, y: sin(angle) * radius)
              }
            }.opacity(pulse).allowsHitTesting(false)
          }
      } keyframes: { _ in
        MoveKeyframe(0.0)
        LinearKeyframe(1.0, duration: 0.86)
        MoveKeyframe(0.0)
      }
  }
}
