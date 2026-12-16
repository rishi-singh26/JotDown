//
//  SettingsView.swift
//  JotDown
//
//  Created by Rishi Singh on 20/06/25.
//

import SwiftUI
import KeyboardShortcuts
import ServiceManagement
import Sparkle

struct SettingsView: View {
    @ObservedObject var controller = AppController.shared
    @StateObject private var launchAtLogin = LaunchAtLoginManager()
    @State private var checksForUpdates = false
    
    let minFontSize = 10
    let maxFontSize = 30

    var body: some View {
        ScrollView {
            MacCustomSection {
                HStack(alignment: .center) {
                    Text("Launch at Login")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    Toggle("Launch at Login", isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { launchAtLogin.setEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .help("Launch at Login")
                }
                
                if launchAtLogin.requiresApproval {
                    HStack {
                        Text("Allow JotDown in Login Items to finish turning this on.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Login Items") {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                    }
                }
            }
            .padding(.top)
            
            MacCustomSection(header: "Editor Settings") {
                HStack(alignment: .center) {
                    Text("Text Size")
                        .frame(width: 100, alignment: .leading)
                    Spacer()
                    
                    Stepper(value: $controller.fontSize, in: Double(minFontSize)...Double(maxFontSize), step: 1) {
                        HStack {
                            HStack(spacing: 0) {
                                Text("A")
                                    .font(.custom("small", size: 11))
                                Slider(value: $controller.fontSize, in: Double(minFontSize)...Double(maxFontSize), step: 1)
                                    .frame(width: 200, alignment: .trailing)
                                Text("A")
                                    .font(.custom("medium", size: 15))
                                    .padding(.leading, 6)
                            }
                            Text(String(format: "%.0f", controller.fontSize))
                                .frame(width: 30, alignment: .trailing)
                        }
                    }
                }
                
                Divider()
                
                HStack(alignment: .center) {
                    Text("Monospaced")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    Toggle("Monospaced", isOn: $controller.monospaced)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .help("Monospaced font style")
                }
            }
            
            MacCustomSection(header: "\(AppConstants.appName) MenuBar Popup Settings") {
                HStack {
                    Text("Toggle Menubar Popup")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    KeyboardShortcuts.Recorder("", name: .toggleMenuBarPopup)
                        .help("Toggle Menubar Popup")
                }
                
                Divider()
                
                HStack(alignment: .center) {
                    Text("Translucent Background")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    Toggle("Translucent popup background", isOn: $controller.isPopupTranslucent)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .help("Translucent Background for the popup")
                }
            }
            MacCustomSection(header: "\(AppConstants.appName) Window Settings") {
                HStack {
                    Text("Toggle Window")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    KeyboardShortcuts.Recorder("", name: .toggleJotDownWindow)
                        .help("Toggle Window")
                }
                
                Divider()
                
                HStack(alignment: .center) {
                    Text("Translucent Background")
                        .frame(width: 150, alignment: .leading)
                    Spacer()
                    Toggle("Translucent window background", isOn: $controller.isWindowTranslucent)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .help("Translucent Background for the window")
                }
            }
            
            MacCustomSection(header: "Updates Management") {
                HStack {
                    Text("Check for updates automatically")
                    Spacer()
                    Toggle("Check for updates automatically", isOn: $checksForUpdates)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .help("Check for updates automatically")
                        .onChange(of: checksForUpdates) { _, newValue in
                            updater?.automaticallyChecksForUpdates = newValue
                        }
                }
                
                Divider()
                
                HStack {
                    Text("Check for updates")
                    Spacer()
                    
                    Button("Check now") {
                        appDelegate?.checkForUpdates(self)
                    }
                }
            }
            .padding(.bottom)
        }
        .onAppear {
            launchAtLogin.refresh()
            checksForUpdates = updater?.automaticallyChecksForUpdates ?? false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refresh()
        }
    }
    
    private var appDelegate: AppDelegate? {
        NSApplication.shared.delegate as? AppDelegate
    }
    
    private var updater: SPUUpdater? {
        appDelegate?.updaterController?.updater
    }
}

#Preview {
    SettingsView()
}
