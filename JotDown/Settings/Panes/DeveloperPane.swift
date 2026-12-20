//
//  DeveloperPane.swift
//  JotDown
//

#if DEBUG
import SwiftUI

/// Resets what the app remembers, to try the first run and the checks again. Debug builds only
struct DeveloperPane: View {
    let reset: DeveloperReset
    let showWelcome: () -> Void

    @State private var summaries: [DeveloperReset.Flag: String] = [:]
    @State private var confirmsEverything = false

    init(reset: DeveloperReset = DeveloperReset(), showWelcome: @escaping () -> Void) {
        self.reset = reset
        self.showWelcome = showWelcome
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsGroup(title: "Flags") {
                let flags = DeveloperReset.Flag.allCases
                ForEach(Array(flags.enumerated()), id: \.element) { index, flag in
                    SettingsRow(title: flag.title, detail: summaries[flag] ?? reset.summary(of: flag), showsDivider: index < flags.count - 1) {
                        HStack(spacing: 8) {
                            if flag == .welcome {
                                Button("Show Now", action: showWelcome)
                            }
                            Button("Reset") {
                                reset.reset(flag)
                                refresh()
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                    }
                }
            }

            SettingsGroup(title: "Reset") {
                SettingsRow(title: "Reset all flags", detail: "The four flags above. Preferences and the draft stay.") {
                    Button("Reset All Flags") {
                        reset.resetAllFlags()
                        refresh()
                    }
                    .buttonStyle(PillButtonStyle())
                }
                SettingsRow(
                    title: "Reset everything",
                    detail: "The flags, the font and look preferences, the saved draft and the window's size and place.",
                    showsDivider: false
                ) {
                    Button("Reset Everything…") { confirmsEverything = true }
                        .buttonStyle(PillButtonStyle())
                }
            }

            Label("Only in debug builds. Permissions in System Settings are not changed.", systemImage: "hammer")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondaryText)
                .padding(.leading, 14)
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in refresh() }
        .confirmationDialog("Reset everything?", isPresented: $confirmsEverything, titleVisibility: .visible) {
            Button("Reset Everything", role: .destructive) {
                reset.resetEverything()
                refresh()
            }
        } message: {
            Text("This clears the saved draft and every preference, as on a fresh install.")
        }
    }

    private func refresh() {
        summaries = Dictionary(uniqueKeysWithValues: DeveloperReset.Flag.allCases.map { ($0, reset.summary(of: $0)) })
    }
}
#endif
