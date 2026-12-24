import AVFoundation
import SwiftUI

enum Reaction {
  case idle, pet, boop, wink, feed, snack, nap, sneeze, bubble, butterfly
  var call: CatCall? {
    switch self {
    case .pet: return .soft
    case .wink: return .double
    case .boop: return .chirp
    default: return nil
    }
  }
  static let tricks: [Reaction] = [.snack, .nap, .sneeze, .bubble, .butterfly]
}

struct Portrait: View {
  let action: Reaction
  let start: Date
  let reduced: Bool
  let turns: Int
  let react: (Reaction) -> Void
  // Coordinates are in pixels of the original 899 × 1750 illustration.
  private func render(ctx: inout GraphicsContext, size: CGSize, date: Date) {
    let t = date.timeIntervalSinceReferenceDate
    let age = max(0, date.timeIntervalSince(start))
    let isTrick = Reaction.tricks.contains(action)
    let active = age < (action == .feed ? 3 : isTrick ? 3.8 : 1.65)
    let trick = active && !reduced && isTrick ? action : .idle
    let wave = sin(.pi * min(1, age / 3.8))
    let chew = max(0, sin((age - 0.53) * 2 * .pi))
    let nod: Double
    switch trick {
    case .nap: nod = 0.06 * wave
    case .snack: nod = wave * chew * 0.04
    case .sneeze:
      nod = -0.06 * exp(-pow((age - 1.2) * 3, 2)) + 0.12 * exp(-pow((age - 1.65) * 6, 2))
    default: nod = 0
    }
    let scale = size.width / 899
    ctx.scaleBy(x: scale, y: scale)
    let art = ctx.resolve(Image(uiImage: artwork))
    let frame = CGRect(x: 0, y: 0, width: 899, height: 1750)
    ctx.draw(art, in: frame)
    var cat = ctx
    let excitement = active && !isTrick ? sin(age * 12) * exp(-age * 2) : 0
    let tilt =
      reduced
      ? 0
      : 0.009 * sin(t * 1.7) + 0.06 * excitement
        + (trick == .butterfly ? 0.046 * sin(age * 3.3) * wave : 0)
        + (trick == .nap ? -0.045 * wave : 0)
    // Keep the table fixed while Ekko bobs above it.
    cat.clip(to: Path(CGRect(x: 0, y: 0, width: 899, height: 990)))
    cat.translateBy(x: 450, y: 990 + nod * 850)
    cat.rotate(by: .radians(tilt))
    cat.scaleBy(
      x: 1.01, y: reduced ? 1 : 1.014 + 0.01 * sin(t * 2.2) + abs(excitement) * 0.036)
    cat.translateBy(x: -450, y: -990)
    if nod > 0 {
      // Extend the yellow sky above the moving ears.
      cat.draw(art, in: CGRect(x: 0, y: -140, width: 899, height: 1750))
    }
    cat.draw(art, in: frame)
    let phase = t.truncatingRemainder(dividingBy: 4.2)
    let blink = reduced ? 0 : max(0, 1 - abs(phase - 2) / 0.13)
    let happy =
      (active && (action == .pet || action == .feed)) || trick == .nap
      || (trick == .sneeze && abs(age - 1.65) < 0.3) || (trick == .snack && chew > 0.65)
    for left in [true, false] {
      let closed = happy || (active && action == .wink && left)
      let amount = closed ? 1 : blink
      if amount > 0 {
        var lid = cat
        lid.translateBy(x: left ? 362 : 553, y: left ? 522 : 499)
        lid.rotate(by: .degrees(left ? 17 : -20))
        lid.opacity = amount
        lid.fill(
          Path(ellipseIn: CGRect(x: -49, y: -33, width: 98, height: 66)),
          with: .radialGradient(
            Gradient(colors: [Color(red: 0.32, green: 0.18, blue: 0.10), ink]), center: .zero,
            startRadius: 0, endRadius: 52))
        var line = Path()
        line.move(to: CGPoint(x: -47, y: 6))
        line.addQuadCurve(
          to: CGPoint(x: 47, y: 6), control: CGPoint(x: 0, y: happy ? -31 : 32))
        lid.stroke(
          line, with: .color(.black), style: StrokeStyle(lineWidth: 10, lineCap: .round))
      }
    }
    if active, let call = action.call {
      let amount = reduced ? 0.35 : call.opening(at: age)
      drawMeow(in: cat, amount: amount, boop: action == .boop)
    }
    if active && action == .feed {
      for i in 0..<min(32, 6 + turns * 3) {
        let p = min(1, max(0, (age - Double(i) * 0.022) / 0.48))
        let x = 450 + sin(Double(i) * 2.4) * (55 + Double(i % 5) * 20)
        let end = 1075 - Double(i % 4) * 17
        let y = reduced ? end : end - 240 * (1 - p * p)
        if p > 0 || reduced {
          let bit = Path(ellipseIn: CGRect(x: x - 17, y: y - 13, width: 34, height: 26))
          ctx.fill(bit, with: .color(Color(red: 0.74, green: 0.35, blue: 0.11)))
          ctx.stroke(bit, with: .color(ink), lineWidth: 4)
        }
      }
    }
    if trick != .idle {
      drawTrick(trick, age: age, wave: wave, ctx: ctx, cat: cat)
    }
    if active && !isTrick {
      for i in 0..<3 {
        let lift = reduced ? 0 : 55 * sin(age * 2.4 + Double(i))
        let symbol = action == .wink ? "sparkle" : "heart.fill"
        let mark = Image(systemName: symbol).renderingMode(.template)
        var heart = ctx.resolve(mark)
        heart.shading = .color(tomato)
        ctx.draw(
          heart, in: CGRect(x: 305 + Double(i) * 94, y: 160 + lift, width: 54, height: 51))
      }
    }
  }
  var body: some View {
    GeometryReader { proxy in
      TimelineView(.animation(minimumInterval: 1 / 30, paused: false)) { tick in
        Canvas { ctx, size in
          render(ctx: &ctx, size: size, date: tick.date)
        }
      }
      .contentShape(Rectangle())
      .onTapGesture { point in
        let x = point.x * 899 / proxy.size.width
        let y = point.y * 899 / proxy.size.width
        if y < 995 {
          react(y < 390 ? .pet : abs(x - 465) < 110 && abs(y - 630) < 110 ? .boop : .wink)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Ekko")
      .accessibilityAction(named: "Pet Ekko") { react(.pet) }
      .accessibilityAction(named: "Boop nose") { react(.boop) }
      .accessibilityAction(named: "Wink") { react(.wink) }
    }
  }
}
let artwork = UIImage(
  contentsOfFile: Bundle.main.path(forResource: "Breakfast-Club", ofType: "png")!)!

private func drawTrick(
  _ trick: Reaction, age: Double, wave: Double,
  ctx: GraphicsContext, cat: GraphicsContext
) {
  var layer = ctx
  switch trick {
  case .snack:
    // Each piece leaves the saucer, arcs to the open mouth, then disappears on the bite.
    for i in 0..<3 {
      let progress = min(1, max(0, (age - 0.25 - Double(i)) / 0.62))
      guard progress < 1 else { continue }
      let x0 = 374 + Double(i) * 70
      let x = x0 + (473 - x0) * progress + 95 * sin(progress * .pi)
      let y = 1054 - 366 * progress - 95 * sin(progress * .pi)
      if progress > 0.52 {
        let mouth = Path(ellipseIn: CGRect(x: 440, y: 644, width: 64, height: 48))
        cat.fill(mouth, with: .color(ink))
        cat.fill(
          Path(ellipseIn: CGRect(x: 451, y: 669, width: 43, height: 19)), with: .color(tomato))
      }
      let bite = Path(ellipseIn: CGRect(x: x - 20, y: y - 15, width: 40, height: 30))
      layer.fill(bite, with: .color(.brown))
      layer.stroke(bite, with: .color(ink), lineWidth: 5)
    }
  case .nap:
    for i in 0..<3 {
      let p = (age * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
      layer.opacity = sin(p * .pi) * min(1, wave * 4)
      layer.draw(
        Text("Z").font(.system(size: 44 + 38 * p, weight: .black, design: .rounded))
          .foregroundColor(ink),
        at: CGPoint(x: 365 + 135 * p, y: 300 - 210 * p))
    }
  case .sneeze:
    for i in 0..<7 {
      let p = min(1, max(0, (age - 1.55) / 0.75))
      layer.opacity = sin(p * .pi)
      let angle = Double(i) * 0.38 - 1.14
      let x = 473 + 345 * sin(angle) * p
      let y = 700 + 320 * cos(angle) * p
      var star = layer.resolve(Image(systemName: "sparkle"))
      star.shading = .color(milk)
      layer.draw(star, in: CGRect(x: x - 22, y: y - 22, width: 44, height: 44))
    }
  case .bubble:
    let p = min(1, age / 2.65)
    if p < 1 {
      let r = 128 * p
      let ball = Path(ellipseIn: CGRect(x: 474 - r, y: 655, width: 2 * r, height: 2 * r))
      layer.fill(ball, with: .color(.pink.opacity(0.88)))
      layer.stroke(ball, with: .color(ink), lineWidth: 5)
      layer.fill(
        Path(
          ellipseIn: CGRect(x: 474 - r * 0.68, y: 655 + r * 0.3, width: r * 0.38, height: r * 0.28)),
        with: .color(milk))
    } else {
      let u = (age - 2.65) / 1.15
      layer.opacity = 1 - u
      for i in 0..<12 {
        let a = Double(i) * .pi / 6
        let radius = 130 + 180 * u
        layer.fill(
          Path(
            ellipseIn: CGRect(
              x: 465 + cos(a) * radius, y: 775 + sin(a) * radius, width: 24, height: 24)),
          with: .color(.pink))
      }
    }
  case .butterfly:
    layer.opacity = min(1, wave * 4)
    layer.translateBy(x: 450 + 285 * sin(3.3 * age), y: 260 + 105 * cos(5 * age))
    layer.rotate(by: .radians(0.45 * sin(6 * age)))
    for direction in [-1.0, 1.0] {
      var wing = layer
      wing.scaleBy(x: direction * (0.64 + 0.36 * sin(age * 23)), y: 1)
      for rect in [
        CGRect(x: 0, y: -45, width: 52, height: 55), CGRect(x: 0, y: 1, width: 39, height: 37),
      ] {
        wing.fill(Path(ellipseIn: rect), with: .color(.cyan))
        wing.stroke(Path(ellipseIn: rect), with: .color(ink), lineWidth: 6)
      }
    }
    layer.fill(
      Path(roundedRect: CGRect(x: -7, y: -23, width: 14, height: 48), cornerRadius: 7),
      with: .color(ink))
  default: break
  }
}

// Sample the same recording as the player, so the gesture stays in sync even when muted.
struct CatCall {
  static let soft = CatCall("EkkoSoft")
  static let double = CatCall("EkkoDouble")
  static let chirp = CatCall("EkkoChirp")
  let file: String
  private let contour: [Double]
  private static let rate = 30

  private init(_ name: String) {
    file = name
    guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
      let audio = try? AVAudioFile(forReading: url),
      let buffer = AVAudioPCMBuffer(
        pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length)),
      (try? audio.read(into: buffer)) != nil, let samples = buffer.floatChannelData?[0]
    else {
      contour = []
      return
    }
    let count = Int(buffer.frameLength)
    let block = max(1, Int(audio.processingFormat.sampleRate) / Self.rate)
    var levels = [0.0]
    for offset in stride(from: 0, to: count, by: block) {
      let end = min(count, offset + block)
      var power = 0.0
      for i in offset..<end { power += Double(samples[i] * samples[i]) }
      let rms = sqrt(power / Double(end - offset))
      levels.append(min(1, max(0, (sqrt(rms) - 0.055) * 2.7)))
    }
    contour = levels + [0]
  }

  func opening(at seconds: Double) -> Double {
    let frame = seconds * Double(Self.rate)
    guard frame >= 0, frame < Double(contour.count - 1) else { return 0 }
    let index = Int(frame)
    return contour[index] + (frame - Double(index)) * (contour[index + 1] - contour[index])
  }
}

private func drawMeow(in cat: GraphicsContext, amount: Double, boop: Bool) {
  guard amount > 0.02 else { return }
  var mouth = cat
  mouth.translateBy(x: 474, y: 650)
  mouth.rotate(by: .degrees(-6))
  let width = 32 + 46 * amount
  let height = 20 + 58 * amount
  let lip = Path(ellipseIn: CGRect(x: -width / 2, y: 0, width: width, height: height))
  mouth.fill(lip, with: .color(Color(red: 0.13, green: 0.045, blue: 0.035)))
  mouth.stroke(lip, with: .color(ink), lineWidth: 6)
  let tongueWidth = width * 0.70
  let tongueHeight = height * (boop ? 0.7 : 0.43)
  let tongue = Path(
    roundedRect: CGRect(
      x: -tongueWidth / 2, y: height * 0.52, width: tongueWidth, height: tongueHeight),
    cornerRadius: 20)
  mouth.fill(tongue, with: .color(Color(red: 1, green: 0.5, blue: 0.42)))
  mouth.stroke(tongue, with: .color(ink), lineWidth: 4)
  for side in [-1.0, 1.0] {
    var cheek = cat
    cheek.translateBy(x: side < 0 ? 278 : 638, y: side < 0 ? 591 : 553)
    cheek.rotate(by: .degrees(-8))
    cheek.opacity = 0.66 * amount
    cheek.fill(
      Path(ellipseIn: CGRect(x: -45, y: -18, width: 90, height: 36)),
      with: .radialGradient(
        Gradient(colors: [.pink, .pink.opacity(0)]), center: .zero, startRadius: 5, endRadius: 45))
    for i in -1...1 {
      var tick = Path()
      tick.move(to: CGPoint(x: i * 19 - 4, y: 9))
      tick.addLine(to: CGPoint(x: i * 19 + 4, y: -9))
      cheek.stroke(tick, with: .color(milk), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }
  }
}
