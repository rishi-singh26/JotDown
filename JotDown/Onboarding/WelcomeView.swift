//
//  WelcomeView.swift
//  JotDown
//

import SwiftUI

/// The first thing a new user sees: a few pages which introduce the app and set it up
struct WelcomeView: View {
    static let size = CGSize(width: 520, height: 624)

    @ObservedObject var model: WelcomeModel
    let getStarted: () -> Void

    @AccessibilityFocusState private var focus: WelcomeFocus?

    var body: some View {
        VStack(spacing: 0) {
            // VoiceOver stays inside a scroll area until told to leave it, which would cut the page off from
            // the buttons below. So there is one only when a page does not fit
            ViewThatFits(in: .vertical) {
                page
                ScrollView { page }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .id(model.step) // each page starts at its top
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .task { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.appBecameActive() }
        }
        .onAppear { model.requestFocus(.title) }
        .onChange(of: model.focusRequest) { _, request in
            guard let request else { return }
            // The place may only just have appeared, and the same one has to be left to be read again
            focus = nil
            DispatchQueue.main.async { focus = request.focus }
        }
    }

    private var page: some View {
        WelcomePage(model: model, focus: $focus)
            .padding(.horizontal, 28)
            .padding(.top, 8)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        ZStack {
            Text(AccessibilityText.Welcome.position(step: model.step.number, of: WelcomeStep.allCases.count))
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
            HStack {
                if !model.isFirstStep {
                    Button("Back", action: model.back)
                        .buttonStyle(PillButtonStyle())
                }
                Spacer()
                GetStartedButton(title: model.isLastStep ? "Get Started" : "Continue") {
                    if model.isLastStep { getStarted() } else { model.next() }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 20)
    }
}

/// The yellow button which moves the welcome on, and ends it
struct GetStartedButton: View {
    var title = "Get Started"
    let action: () -> Void

    static let height: CGFloat = 34

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Theme.onYellow)
                .padding(.horizontal, 6)
                .frame(maxHeight: .infinity)
        }
        .tint(Theme.yellow)
        .buttonBorderShape(.capsule)
        .prominentGlassButtonStyle()
        .frame(height: Self.height)
        .keyboardShortcut(.defaultAction)
    }
}
