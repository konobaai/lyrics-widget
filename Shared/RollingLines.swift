import SwiftUI

/// The current line above the next one, each in its own half of the space.
/// When the song moves on, the next line slides up a half and brightens. Everything else only fades.
struct RollingLines: View {
    struct Line: Identifiable {
        /// Position in the song. Keeping it the same as a line moves up is what makes the line slide.
        let id: Int
        let text: String
    }

    let current: Line
    let next: Line?
    var language: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach([current, next].compactMap(\.self)) { line in
                // Live Activities can't animate a font or size change, they cross-fade two copies.
                // Equal halves keep both lines laid out the same, and keep long lyrics from moving the title.
                Text(line.text)
                    .font(.title2.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .opacity(line.id == current.id ? 1 : 0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    // With Reduce Motion, a new identity makes the line fade in place instead of sliding.
                    .id(reduceMotion ? "\(line.id) \(line.id == current.id)" : "\(line.id)")
                    .transition(.asymmetric(insertion: .opacity,
                                            removal: reduceMotion ? .opacity : .offset(y: -8).combined(with: .opacity)))
            }
            if next == nil { Color.clear }
        }
        .typesettingLanguage(.init(identifier: language ?? "en"), isEnabled: language != nil)
        // Slower than ordinary UI motion on purpose, to match the pace of singing. No bounce.
        .animation(.smooth(duration: 0.5), value: current.id)
    }
}
