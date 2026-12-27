import SwiftUI
import UIKit

/// A small hidden moment: holding the "Not Now" title lights the fuse from the
/// app icon. Letting go early puts it out; waiting until it has burnt down sets
/// off the burst. It reads and changes nothing in the purchase log.
enum FuseMoment {
    enum Phase {
        case idle
        case burning
        case burst
    }

    static let holdDuration: TimeInterval = 3
    /// Keeps ordinary taps and scrolls that start on the title from lighting it.
    static let lightingDelay: TimeInterval = 0.35
    static let burstDuration: TimeInterval = 2.6

    static func message(on date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> String {
        let day = calendar.dateComponents([.month, .day], from: date)
        let isNewYear = (day.month == 12 && day.day == 31) || (day.month == 1 && day.day == 1)
        return isNewYear ? "You waited. Happy New Year." : "You waited. That's the whole trick."
    }
}

extension View {
    func lightsFuseWhenHeld(_ phase: Binding<FuseMoment.Phase>) -> some View {
        contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: FuseMoment.holdDuration, maximumDistance: 30) {
                phase.wrappedValue = .burst
            } onPressingChanged: { isPressing in
                if isPressing {
                    phase.wrappedValue = .burning
                } else if phase.wrappedValue == .burning {
                    phase.wrappedValue = .idle
                }
            }
    }
}

struct FuseOverlay: View {
    @Binding var phase: FuseMoment.Phase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    /// The buttons underneath are hidden, so no tap may reach them until they show again.
    @State private var blocksTouches = false
    @State private var hasBurst = false
    @State private var burnt: CGFloat = 0
    @State private var message = ""

    var body: some View {
        ZStack {
            if isVisible {
                Color(red: 0.03, green: 0.04, blue: 0.08)
                    .ignoresSafeArea()

                VStack(spacing: AppSpacing.lg) {
                    FuseMark(burnt: burnt, hasBurst: hasBurst, animatesBurst: !reduceMotion)
                        .frame(width: 280, height: 280)

                    Text(message)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .opacity(hasBurst ? 1 : 0)
                }
                .padding(AppSpacing.lg)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if phase == .burst {
                phase = .idle
            }
        }
        .allowsHitTesting(blocksTouches)
        .accessibilityHidden(true)
        .task(id: phase) {
            await run(phase)
        }
        .onDisappear {
            phase = .idle
            isVisible = false
            blocksTouches = false
        }
    }

    /// `task(id:)` cancels the previous step whenever the phase changes.
    private func run(_ phase: FuseMoment.Phase) async {
        switch phase {
        case .idle:
            withAnimation(.easeOut(duration: 0.25)) {
                isVisible = false
            }
            guard await wait(0.35) else { return }
            blocksTouches = false

        case .burning:
            guard await wait(FuseMoment.lightingDelay) else { return }
            burnt = 0
            hasBurst = false
            blocksTouches = true
            message = FuseMoment.message(on: Date())
            withAnimation(.easeIn(duration: 0.25)) {
                isVisible = true
            }
            guard !reduceMotion else { return }
            // Let the mark appear first, so the burn animates from a full fuse.
            guard await wait(0.05) else { return }
            withAnimation(.linear(duration: FuseMoment.holdDuration - FuseMoment.lightingDelay - 0.05)) {
                burnt = 1
            }

        case .burst:
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.5, dampingFraction: 0.6)) {
                hasBurst = true
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            UIAccessibility.post(notification: .announcement, argument: message)
            guard await wait(FuseMoment.burstDuration) else { return }
            self.phase = .idle
        }
    }

    private func wait(_ seconds: TimeInterval) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds))) != nil
    }
}

/// The app icon's mark, drawn on its 1024-point grid (design/app-icon).
private struct FuseMark: View {
    let burnt: CGFloat
    let hasBurst: Bool
    let animatesBurst: Bool

    private static let fuseSweep: Double = 305
    private static let blue = Color(red: 0.09, green: 0.47, blue: 1)
    private static let green = Color(red: 0.21, green: 0.84, blue: 0.63)
    private static let lime = Color(red: 0.81, green: 0.88, blue: 0.48)
    private static let gold = Color(red: 1, green: 0.82, blue: 0.42)
    private static let orange = Color(red: 1, green: 0.63, blue: 0.31)
    private static let coral = Color(red: 1, green: 0.42, blue: 0.29)
    private static let cream = Color(red: 1, green: 0.95, blue: 0.86)
    private static let rayColors = [gold, orange, coral, coral, orange, gold, lime, green, green, blue, blue, cream]

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / 1024

            ZStack {
                fuse(unit: unit)
                    .opacity(hasBurst ? 0 : 1)

                ForEach(0..<24, id: \.self) { index in
                    BurstRay(isLong: index.isMultiple(of: 2), isMidnight: index == 0)
                        .fill(Self.rayColors[index / 2])
                        .rotationEffect(.degrees(Double(index) * 15))
                }
                .scaleEffect(hasBurst || !animatesBurst ? 1 : 0.4)
                .opacity(hasBurst ? 1 : 0)

                HStack(spacing: 62 * unit) {
                    bar([Self.blue, Self.green], unit: unit)
                    bar([Self.blue, Self.blue, Self.coral], unit: unit)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func bar(_ colors: [Color], unit: CGFloat) -> some View {
        Capsule()
            .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .frame(width: 124 * unit, height: 364 * unit)
    }

    /// Burns from the coral end, clockwise round to the blue one.
    private func fuse(unit: CGFloat) -> some View {
        ZStack {
            Circle()
                .trim(from: burnt * Self.fuseSweep / 360, to: Self.fuseSweep / 360)
                .stroke(
                    AngularGradient(
                        stops: [
                            .init(color: Self.coral, location: 0),
                            .init(color: Self.orange, location: 0.18),
                            .init(color: Self.lime, location: 0.28),
                            .init(color: Self.green, location: 0.42),
                            .init(color: Self.blue, location: 0.8),
                            .init(color: Self.blue, location: 0.92),
                            .init(color: Self.coral, location: 0.96)
                        ],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 76 * unit, lineCap: .round)
                )
                .rotationEffect(.degrees(7))
                .frame(width: 660 * unit, height: 660 * unit)

            spark(unit: unit)
                .offset(y: -330 * unit)
                .rotationEffect(.degrees(79 + burnt * Self.fuseSweep))
        }
    }

    private func spark(unit: CGFloat) -> some View {
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                Capsule()
                    .fill(index.isMultiple(of: 2) ? Self.gold : Self.orange)
                    .frame(width: 24 * unit, height: 90 * unit)
                    .offset(y: -(index.isMultiple(of: 2) ? 80 : 60) * unit)
                    .rotationEffect(.degrees(Double(index) * 45))
            }

            Circle()
                .fill(Self.cream)
                .frame(width: 96 * unit, height: 96 * unit)
        }
    }
}

/// One tapered ray of the burst, pointing at twelve o'clock.
private struct BurstRay: Shape {
    let isLong: Bool
    let isMidnight: Bool

    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 1024
        let halfWidth: CGFloat = (isLong ? 28 : 20) * unit
        let inner: CGFloat = 268 * unit
        let outer: CGFloat = (isMidnight ? 446 : isLong ? 408 : 344) * unit
        let center = CGPoint(x: rect.midX, y: rect.midY)

        var path = Path()
        path.move(to: CGPoint(x: center.x - halfWidth * 0.36, y: center.y - inner))
        path.addLine(to: CGPoint(x: center.x - halfWidth, y: center.y - outer))
        path.addArc(
            center: CGPoint(x: center.x, y: center.y - outer),
            radius: halfWidth,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: center.x + halfWidth * 0.36, y: center.y - inner))
        path.closeSubpath()
        return path
    }
}
