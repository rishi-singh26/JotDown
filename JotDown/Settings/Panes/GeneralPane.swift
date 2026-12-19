//
//  GeneralPane.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts
import ServiceManagement

struct GeneralPane: View {
    @ObservedObject var settings: SettingsStore
    let updater: UpdaterService

    @StateObject private var launchAtLogin = LaunchAtLoginManager()
    @State private var checksForUpdates = false
    @State private var lastCheck: Date?

    /// The sizes the slider and the stepper choose from, a point at a time
    static let fontRange = 10.0...30.0
    static let fontStep = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            startup
            editor
            appearance
            hotkeys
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

    // MARK: - Editor
    private var editor: some View {
        SettingsGroup(title: "Editor") {
            SettingsRow(title: "Text size") {
                HStack(spacing: 10) {
                    Text("A").font(.system(size: 11))
                    Slider(value: $settings.fontSize, in: Self.fontRange, step: Self.fontStep)
                        .frame(width: 180)
                        .accessibilityLabel("Text size")
                    Text("A").font(.system(size: 16))
                    Text("\(Int(settings.fontSize))")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .frame(width: 22, alignment: .trailing)
                    Stepper("Text size", value: $settings.fontSize, in: Self.fontRange, step: Self.fontStep)
                        .labelsHidden()
                }
            }
            SettingsRow(title: "Font") {
                SegmentedPill(label: "Font", selection: $settings.monospaced, options: [("System", false), ("Monospaced", true)])
            }
            Text("\(Text("Preview").fontWeight(.semibold)) · Everything we hear is an opinion, not a fact.")
                .font(settings.monospaced ? .system(size: settings.fontSize, design: .monospaced) : .system(size: settings.fontSize))
                .lineSpacing(settings.fontSize * 0.2)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.controlFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .accessibilityLabel("Preview of the editor text")
        }
    }

    // MARK: - Appearance
    private var appearance: some View {
        SettingsGroup(title: "Appearance") {
            SettingsRow(title: "Popup background") {
                SegmentedPill(label: "Popup background", selection: $settings.isPopupTranslucent, options: [("Solid", false), ("Glass", true)])
            }
            SettingsRow(title: "Window background", showsDivider: false) {
                SegmentedPill(label: "Window background", selection: $settings.isWindowTranslucent, options: [("Solid", false), ("Glass", true)])
            }
        }
    }

    // MARK: - Hotkeys
    private var hotkeys: some View {
        SettingsGroup(title: "Hotkeys") {
            SettingsRow(title: "Show or hide the popup") {
                KeyboardShortcuts.Recorder("", name: .toggleMenuBarPopup)
            }
            SettingsRow(title: "Open the \(AppConstants.appName) window", showsDivider: false) {
                KeyboardShortcuts.Recorder("", name: .toggleJotDownWindow)
            }
        }
    }
}
