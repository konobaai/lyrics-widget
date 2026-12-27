import SwiftUI

/// Apps can't add automations for people, so this lists the few taps it takes.
struct MusicAutomationGuide: View {
    private var steps: [LocalizedStringKey] {
        if #available(iOS 27, *) {
            ["Open Shortcuts and tap **+**. If it asks you to describe a shortcut, tap **Editor**.",
             "Tap **Automation**, then **App**.",
             "Tap the empty **App** field and choose **Music**. Leave it on **Opened**.",
             "Search for **Start Lyrics** and add it, then go back to save."]
        } else {
            ["Open Shortcuts, go to **Automation** and tap **+**.",
             "Choose **App**, then choose **Music**.",
             "Pick **Is Opened** and **Run Immediately**, then tap **Next**.",
             "Search for **Start Lyrics** and add it."]
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(Array(steps.enumerated()), id: \.offset) { number, step in
                    Label {
                        Text(step)
                    } icon: {
                        Image(systemName: "\(number + 1).circle.fill").foregroundStyle(.tint)
                    }
                }
            } footer: {
                Text("You only do this once. Lyrics then start each time you open Music, and stop after 10 minutes without music.")
            }
            Section {
                Link("Open Shortcuts", destination: URL(string: "shortcuts://")!)
            }
        }
        .navigationTitle("Start when Music opens")
        .navigationBarTitleDisplayMode(.inline)
    }
}
