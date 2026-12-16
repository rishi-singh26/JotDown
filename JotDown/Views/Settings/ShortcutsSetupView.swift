//
//  ShortcutsSetupView.swift
//  JotDown
//
//  Created by Rishi Singh on 22/06/25.
//

import SwiftUI

struct ShortcutsSetupView: View {
    @Environment(\.openURL) var openURL
    @ObservedObject var controller = AppController.shared
    @StateObject private var verifier = ShortcutVerifier()
    
    var body: some View {
        ScrollView {
            MacCustomSection {
                VStack(alignment: .leading) {
                    Text("To avoid opening Apple Notes each time you send a note, complete the Shortcuts setup.")
                        .padding(.bottom, 8)
                    Text("Monospaced font style will not be preserved when sending to Notes using the shortcut.")
                    Divider()
                }
            }
            .padding(.top)
            
            MacCustomSection {
                VStack(alignment: .leading) {
                    Text("Step 1. Add this shortcut to your Shortcuts app. Do not change the shortcut name.")
                    HStack {
                        Spacer()
                        Button {
                            if let url = URL(string: AppConstants.shortcutURL) {
                                openURL(url)
                            }
                        } label: {
                            Text("Add Shortcut")
                        }
                    }
                }
            }
            
            MacCustomSection(footer: controller.isShortcutVerified ? "The Shortcuts setup has been verified. You can now send your notes to Apple Notes in the background." : "") {
                VStack(alignment: .leading) {
                    Text("Step 2. Verify that JotDown can find and execute the shortcut.")
                    Text("This creates a test note in Apple Notes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(controller.isShortcutVerified ? "Verified" : "Verification Pending")
                            .foregroundStyle(controller.isShortcutVerified ? Color.green : Color.yellow)
                        
                        Spacer()
                        
                        if verifier.isVerifying {
                            ProgressView()
                                .controlSize(.small)
                        }
                        
                        Button {
                            Task { await verifier.verify() }
                        } label: {
                            Text(controller.isShortcutVerified ? "Verify again" : "Verify")
                        }
                        .disabled(verifier.isVerifying)
                    }
                }
            }
            
            if controller.isShortcutVerified {
                MacCustomSection(footer: "Monospaced font style will not be maintained when Sending to Notes with shortcut.") {
                    HStack(alignment: .center) {
                        Text("Use shortcut to send to Notes")
                            .frame(width: 200, alignment: .leading)
                        Spacer()
                        Toggle("Use shortcut to send to Notes", isOn: $controller.useShortcutToSave)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .help("Use shortcut to send to Notes")
                    }
                }
                .padding(.bottom)
            }
        }
        .alert("Could not verify shortcut!", isPresented: $verifier.showError) {
            Button("Ok", role: .cancel) { }
        } message: {
            Text("Please check that the shortcut name has not been changed.")
        }

    }
}

#Preview {
    ShortcutsSetupView()
}
