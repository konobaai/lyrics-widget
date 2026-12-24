import SwiftUI
import WidgetKit

/// The current line above the ones after it, each in an equal share of the space.
/// When the song moves on, the lines slide up one place and the new current line brightens.
struct RollingLines: View {
    nonisolated struct Line: Identifiable, Equatable {
        /// Position in the song. Keeping it the same as a line moves up is what makes the line slide.
        let id: Int
        let text: String
    }

    /// The current line first.
    let lines: [Line]
    var slots = 2
    var font = Font.title2
    var rows = 2
    var language: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines) { line in
                let isCurrent = line.id == lines.first?.id
                // Live Activities can't animate a font or size change, they cross-fade two copies.
                // Equal shares keep every line laid out the same, and keep long lyrics from moving the title.
                Text(line.text)
                    .font(font.bold())
                    .lineLimit(rows)
                    .minimumScaleFactor(0.7)
                    .opacity(isCurrent ? 1 : 0.6)
                    .widgetAccentable(isCurrent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    // With Reduce Motion, a new identity makes the line fade in place instead of sliding.
                    .id(reduceMotion ? "\(line.id) \(isCurrent)" : "\(line.id)")
                    .transition(.asymmetric(insertion: .opacity,
                                            removal: reduceMotion ? .opacity : .offset(y: -8).combined(with: .opacity)))
            }
            // Hold the place of missing lines, so the rest stay where they are.
            ForEach(lines.count..<max(slots, lines.count), id: \.self) { _ in Color.clear }
        }
        .typesettingLanguage(.init(identifier: language ?? "en"), isEnabled: language != nil)
        // Slower than ordinary UI motion on purpose, to match the pace of singing. No bounce.
        .animation(.smooth(duration: 0.5), value: lines.first?.id)
    }
}
