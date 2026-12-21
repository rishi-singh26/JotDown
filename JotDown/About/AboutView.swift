//
//  AboutView.swift
//  JotDown
//
//  Created by Rishi Singh on 22/06/25.
//

import SwiftUI

struct AboutView: View {
    @Environment(\.openURL) var openURL

    let info: AboutInfo

    init(info: AboutInfo = .current) {
        self.info = info
    }
    
    @State private var linkToOpen = ""
    @State private var showLinkOpenConfirmation = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 15) {
                Image("AppIconImage")
                    .resizable()
                    .frame(width: 70, height: 70)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppConstants.appName)
                        .font(.system(size: 22, weight: .bold))
                    Text(info.versionText)
                        .font(.callout)
                        .foregroundStyle(Theme.secondaryText)
                    Text("Developed by Rishi Singh")
                        .font(.callout)
                        .foregroundStyle(Theme.secondaryText)
                    if let copyright = info.copyright {
                        Text(copyright)
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .accessibilityElement(children: .combine)
                Spacer()
            }
            .padding(14)
            .background(Theme.groupFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            
            SettingsGroup {
                linkRow("Website", systemImage: "network", url: "https://jotdown.rishisingh.in")
                linkRow("Contact Us", systemImage: "text.bubble", url: "mailto:email@rishisingh.in")
                linkRow("Privacy Policy", systemImage: "bolt.shield.fill", url: "https://jotdown.rishisingh.in/privacy-policy.html", showsDivider: false)
            }
        }
        .confirmationDialog("Open Link?", isPresented: $showLinkOpenConfirmation, actions: {
            Button("Cancel", role: .cancel) {}
            Button(AccessibilityText.openLinkButton) {
                if let url = URL(string: linkToOpen) {
                    openURL(url)
                }
            }
        }, message: {
            Text(linkToOpen)
        })
    }
    
    private func linkRow(_ title: String, systemImage: String, url: String, showsDivider: Bool = true) -> some View {
        VStack(spacing: 0) {
            Button {
                showLinkConfirmation(url: url)
            } label: {
                HStack(spacing: 10) {
                    Label(title, systemImage: systemImage).font(.system(size: 13))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityHint(AccessibilityText.opensInBrowser)
            .accessibilityAddTraits(.isLink)
            if showsDivider {
                Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 14)
            }
        }
    }
    
    func showLinkConfirmation(url: String) {
        linkToOpen = url
        showLinkOpenConfirmation.toggle()
    }
}

#Preview {
    AboutView()
}
