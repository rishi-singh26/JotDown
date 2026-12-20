//
//  GeneralPane.swift
//  JotDown
//

import SwiftUI
import ServiceManagement


struct GeneralPane: View {
    let updater: UpdaterService

    @StateObject private var launchAtLogin = LaunchAtLoginManager()
    @State private var checksForUpdates = false
    @State private var lastCheck: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            startup
            updates
        }
        .onAppear {
            launchAtLogin.refresh()
            checksForUpdates = updater.automaticallyChecksForUpdates
            lastCheck = updater.lastCheckDate
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refresh()
            lastCheck = updater.lastCheckDate
        }
    }

    // MARK: - Startup
    private var startup: some View {
        SettingsGroup(title: "Startup") {
            SettingsRow(
                title: "Open at login",
                detail: launchAtLogin.requiresApproval ? "Allow \(AppConstants.appName) in Login Items to finish turning this on." : nil
            ) {
                HStack(spacing: 10) {
                    if launchAtLogin.requiresApproval {
                        Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                            .buttonStyle(PillButtonStyle())
                    }
                    Toggle("Open at login", isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { launchAtLogin.setEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }
        }
    }

    // MARK: - App updates
    private var updates: some View {
        SettingsGroup(title: "App updates") {
            SettingsRow(title: "Check for updates automatically", detail: updateDetail, showsDivider: false) {
                HStack(spacing: 10) {
                    Button("Check Now") { updater.checkForUpdates() }
                        .buttonStyle(PillButtonStyle())
                    Toggle("Check for updates automatically", isOn: $checksForUpdates)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .onChange(of: checksForUpdates) { _, newValue in
                            updater.automaticallyChecksForUpdates = newValue
                        }
                }
            }
        }
    }

    private var updateDetail: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard let lastCheck else { return "\(AppConstants.appName) \(version)" }
        return "\(AppConstants.appName) \(version) · Last checked \(lastCheck.formatted(date: .abbreviated, time: .shortened))"
    }
}
