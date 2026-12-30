import Observation
import SwiftUI

@MainActor
@Observable
final class OverlayModel {
    var guidance: Guidance?

    /// Shown in the card's place while there is no card: what the hotkey is
    /// doing, or why it produced nothing.
    var status: String?
}

/// The card is a note in the margin: who it is from and where it applies, what
/// is wrong, then the steps in order.
struct OverlayView: View {
    let model: OverlayModel

    /// A flat background instead of the material. `ImageRenderer` cannot draw
    /// materials, so the screenshot tool turns this on.
    var solidBackground = false

    @Environment(\.colorScheme) private var colorScheme

    private let cornerRadius: CGFloat = 18

    private var accent: Color {
        colorScheme == .dark
            ? Color(red: 0.95, green: 0.55, blue: 0.72)
            : Color(red: 0.76, green: 0.20, blue: 0.42)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let guidance = model.guidance {
                masthead(source: guidance.source)
                Text(guidance.title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(guidance.steps.enumerated()), id: \.element.id) { index, step in
                        row(for: step, number: index + 1)
                    }
                }
                Text("⌥⌘K hides this note")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            } else {
                masthead(source: nil)
                Text(model.status ?? "Watching. ⌥⌘J reads the screen now.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
        .background(background)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.primary.opacity(0.1))
        )
    }

    @ViewBuilder
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if solidBackground {
            shape.fill(colorScheme == .dark ? Color(red: 0.14, green: 0.11, blue: 0.15) : .white)
        } else {
            shape.fill(.regularMaterial)
        }
    }

    private func masthead(source: String?) -> some View {
        HStack(spacing: 7) {
            Text("N")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(colorScheme == .dark ? .black : .white)
                .frame(width: 18, height: 18)
                .background(accent, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text("Nota")
                .font(.system(size: 11, weight: .semibold))
            Spacer(minLength: 8)
            if let source {
                Text(source)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func row(for step: GuidanceStep, number: Int) -> some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                Circle().fill(accent.opacity(step.isDone ? 1 : 0.14))
                if step.isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                } else {
                    Text("\(number)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }
            }
            .frame(width: 17, height: 17)
            Text(step.text)
                .font(.system(size: 12.5))
                .foregroundStyle(step.isDone ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
