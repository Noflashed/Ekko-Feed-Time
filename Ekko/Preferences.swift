import SwiftUI

struct Preferences: View {
  @ObservedObject var meals: Meals
  @Environment(\.dismiss) var dismiss
  @State private var password = Hotspot.password
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack {
          Text("Settings").font(.system(size: 34, weight: .black, design: .rounded))
          Spacer()
          Button {
            meals.click()
            dismiss()
          } label: {
            Image(systemName: "xmark").frame(width: 46, height: 46)
          }.buttonStyle(Pop()).accessibilityLabel("Close settings")
        }
        VStack(spacing: 22) {
          Toggle(
            isOn: Binding(
              get: { meals.automatic },
              set: { enabled in
                meals.click()
                meals.automatic = enabled
                meals.edited()
              })
          ) { Label("Daily feed", systemImage: "calendar") }
          Divider()
          HStack {
            Label("Dispense time", systemImage: "clock.fill")
            Spacer()
            DatePicker("Dispense time", selection: $meals.time, displayedComponents: .hourAndMinute)
              .labelsHidden()
          }.disabled(!meals.automatic).opacity(meals.automatic ? 1 : 0.4)
          Divider()
          HStack {
            Label("Rotations", systemImage: "arrow.triangle.2.circlepath")
            Spacer()
            Button {
              meals.click()
              meals.changeTurns(by: -1)
            } label: {
              Image(systemName: "minus").frame(width: 44, height: 44)
            }.buttonStyle(Pop(fill: sunny)).disabled(meals.turns <= 1).accessibilityLabel(
              "Fewer rotations")
            Text("\(meals.turns)").frame(minWidth: 26)
            Button {
              meals.click()
              meals.changeTurns(by: 1)
            } label: {
              Image(systemName: "plus").frame(width: 44, height: 44)
            }.buttonStyle(Pop(fill: sunny)).disabled(meals.turns >= meals.maxTurns).accessibilityLabel(
              "More rotations")
          }
        }.panel()
        VStack(spacing: 20) {
          Toggle(
            isOn: Binding(
              get: { meals.notify },
              set: { enabled in
                meals.click()
                Task { await meals.notifications(enabled, request: true) }
              })
          ) { Label("Notifications", systemImage: "bell.fill") }
          Divider()
          Toggle(isOn: $meals.sound) { Label("Sound effects", systemImage: "speaker.wave.2.fill") }
        }.panel()
        feederPanel
      }.padding(20).padding(.vertical, 18)
    }
    .background(sunny.ignoresSafeArea()).foregroundStyle(ink).tint(tomato)
    .font(.system(.body, design: .rounded, weight: .heavy))
    .disabled(meals.busy).interactiveDismissDisabled(meals.busy)
    .onChange(of: meals.sound) { meals.click() }
    .onDisappear {
      guard password != Hotspot.password else { return }
      Hotspot.password = password
      meals.triedHotspot = false
    }
    .alert(
      "Ekko Feed Time",
      isPresented: Binding(get: { meals.message != nil }, set: { _ in meals.message = nil })
    ) {
      Button("OK") {
        meals.click()
        meals.message = nil
      }
    } message: {
      Text(meals.message ?? "")
    }
  }

  private var feederPanel: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack {
        Label("Feeder", systemImage: "wifi")
        Spacer()
        Text(meals.link.label ?? (meals.unsent ? "Saving…" : "Connected"))
      }
      if let fed = meals.lastFed {
        Divider()
        HStack {
          Label("Last fed", systemImage: "fork.knife")
          Spacer()
          Text(fed, format: .dateTime.weekday().hour().minute())
          if meals.lastFedDaily {
            Image(systemName: "calendar").accessibilityLabel("Daily feed")
          }
        }
      }
      Divider()
      SecureField("“\(Hotspot.name)” Wi-Fi password", text: $password)
        .submitLabel(.done)
      Text(
        "Only used when the feeder isn’t on your Wi-Fi. The app then joins the feeder’s own Wi-Fi."
      ).font(.system(.footnote, design: .rounded, weight: .semibold))
    }.panel()
  }
}

extension View {
  func panel() -> some View {
    let shape = RoundedRectangle(cornerRadius: 26)
    return padding(18).background(milk, in: shape)
      .overlay(shape.stroke(ink, lineWidth: 3))
      .background(shape.fill(ink).offset(y: 5))
  }
}
