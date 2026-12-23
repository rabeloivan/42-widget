import PaceCore
import SwiftUI

extension Color {
    static let pace = Color(red: 0.33, green: 0.73, blue: 0.75)
    static let paceBackground = Color(red: 0.08, green: 0.11, blue: 0.17)
}

extension MilestoneStatus {
    var tint: Color {
        switch daysRemaining {
        case ..<0: .red
        case 0...3: .orange
        default: .pace
        }
    }

    var countText: String { daysRemaining == 0 ? String(localized: "Today") : "\(abs(daysRemaining))" }

    /// `nil` on the deadline day, when `countText` says it all.
    var caption: String? {
        switch daysRemaining {
        case ..<(-1): String(localized: "days overdue")
        case -1: String(localized: "day overdue")
        case 0: nil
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
                Circle().stroke(status.tint.opacity(0.2), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: status.progress ?? 0)
                    .stroke(status.tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // Sized from the ring, so the text never touches it.
                VStack(spacing: -diameter * 0.03) {
                    Text(status.countText)
                        .font(.system(size: diameter * 0.36, weight: .bold, design: .rounded))
                        .foregroundStyle(status.tint)
                        .minimumScaleFactor(0.5)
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
        .accessibilityLabel(status.caption.map { "\(status.countText) \($0)" } ?? String(localized: "The deadline is today"))
    }
}
