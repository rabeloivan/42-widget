import PaceCore
import SwiftUI

extension Color {
    static let pace = Color(red: 0.33, green: 0.73, blue: 0.75)
    /// The unlit part of a ring or a bar.
    static let paceTrack = Color.gray.opacity(0.28)
}

/// A color with a light and a dark value, chosen by the view's appearance.
struct PaceTone: ShapeStyle {
    let light: Color
    let dark: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        environment.colorScheme == .dark ? dark : light
    }
}

extension ShapeStyle where Self == PaceTone {
    static var paceBackground: PaceTone {
        .init(light: Color(red: 0.941, green: 0.941, blue: 0.953), dark: Color(red: 0.078, green: 0.078, blue: 0.086))
    }
    /// A card over the background, and its edge.
    static var pacePanel: PaceTone { .init(light: .white, dark: Color(red: 0.118, green: 0.118, blue: 0.129).opacity(0.85)) }
    static var paceHairline: PaceTone { .init(light: .black.opacity(0.08), dark: .white.opacity(0.08)) }
}

extension View {
    func card(fillsHeight: Bool = false) -> some View {
        padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .leading)
            .background(.pacePanel, in: .rect(cornerRadius: 14, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.paceHairline) }
    }
}

/// The deadline's state is the only color: it lights one corner.
struct StateLight: View {
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            RadialGradient(
                colors: [tint.opacity(0.34), .clear], center: .topLeading,
                startRadius: 0, endRadius: max(geometry.size.height, 150) * 0.95)
        }
    }
}

extension MilestoneStatus {
    var tint: Color {
        switch daysRemaining {
        case ...3: .red
        case 4...7: .orange
        default: .pace
        }
    }

    /// Only the last pace can be overdue, and then the days no longer matter.
    var countText: String {
        if isOverdue { return "Blackhole" }
        return daysRemaining == 0 ? String(localized: "Today") : "\(daysRemaining)"
    }

    /// `nil` when `countText` says it all.
    var caption: String? {
        switch daysRemaining {
        case ...0: nil
        case 1: String(localized: "day left")
        default: String(localized: "days left")
        }
    }

    /// Fraction of time elapsed, if we know when the milestone started.
    var progress: Double? {
        guard let elapsedDays, let totalDays, totalDays > 0 else { return nil }
        return min(max(Double(elapsedDays) / Double(totalDays), 0), 1)
    }
}

/// Days left, with a progress ring when there is a start date.
struct DaysRing: View {
    let status: MilestoneStatus

    var body: some View {
        GeometryReader { geometry in
            let diameter = min(geometry.size.width, geometry.size.height)
            ZStack {
                Circle().stroke(Color.paceTrack, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: status.progress ?? 0)
                    .stroke(status.tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // Sized from the ring, so the text never touches it.
                VStack(spacing: -diameter * 0.03) {
                    Text(status.countText)
                        .font(.system(size: diameter * 0.36, weight: .semibold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.3)
                    if let caption = status.caption {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .minimumScaleFactor(0.4)
                    }
                }
                .lineLimit(1)
                .frame(width: diameter * 0.66)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .padding(3.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            status.caption.map { "\(status.countText) \($0)" }
                ?? (status.isOverdue ? status.countText : String(localized: "The deadline is today")))
    }
}
