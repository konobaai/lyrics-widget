import SwiftUI

struct ThemePicker: View {
    @Binding var selection: Theme
    let albumColor: Int?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Theme.allCases) { theme in
                    Button { selection = theme } label: { swatch(theme) }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(theme.name)
                        .accessibilityAddTraits(theme == selection ? .isSelected : [])
                }
            }
            .padding(4)
        }
        .scrollIndicators(.hidden)
    }

    /// A tiny Live Activity: the current line above a dimmer next one.
    private func swatch(_ theme: Theme) -> some View {
        let palette = theme.palette(album: albumColor)
        let shape = RoundedRectangle(cornerRadius: 16)
        return VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Capsule().frame(width: 44, height: 6)
                Capsule().frame(width: 32, height: 6).opacity(0.5)
            }
            .foregroundStyle(palette == nil ? Color.primary : .white)
            .frame(width: 80, height: 60)
            .background {
                if let palette { shape.fill(palette.gradient) } else { shape.fill(.quaternary) }
            }
            .overlay { shape.inset(by: -3).stroke(.tint, lineWidth: theme == selection ? 2 : 0) }
            Text(theme.name).font(.caption).foregroundStyle(theme == selection ? .primary : .secondary)
        }
        .frame(width: 88)
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
