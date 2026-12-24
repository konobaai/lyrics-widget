import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("No song playing", systemImage: "music.note")
                .navigationTitle("Lyrics")
        }
    }
}
