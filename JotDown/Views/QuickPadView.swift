//
//  QuickPadView.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import SwiftUI

struct QuickPadView: View {
    @ObservedObject var controller = AppController.shared
    @ObservedObject var model = NoteEditorModel.shared
    
    @FocusState private var isTextFieldFocused: Bool
    
    let onQuit: () -> Void
    let openSettings: () -> Void
    var togglePin: () -> Void = {}
    var isWindow: Bool = false
    
    var textFont: Font {
        let fontSize = controller.fontSize
        let useMonospaced = controller.monospaced
        
        if useMonospaced {
            return .system(size: fontSize, design: .monospaced)
        }
        
        return .system(size: fontSize)
    }
    
    var background: Color {
        if isWindow {
            return controller.isWindowTranslucent ? .clear : Color(NSColor.textBackgroundColor)
        } else {
            return controller.isPopupTranslucent ? .clear : Color(NSColor.textBackgroundColor)
        }
    }
    
    private var isNoteEmpty: Bool {
        controller.noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
//            if !isWindow {
//                HStack {
//                    Spacer()
//                    Text(AppConstants.appName)
//                        .font(.headline)
//                        .fontWeight(.semibold)
//                    
//                    Spacer()
//                }
//                .padding(.top, 10)
//            }
            
            // Text Editor
            VStack(alignment: .leading, spacing: 8) {
                ScrollViewReader { proxy in
                    ScrollView {
                        TextEditor(text: $controller.noteText)
                            .focused($isTextFieldFocused)
                            .font(textFont)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 180)
                            .id("TextEditorBottom") // Anchor for scrolling
                            .onAppear {
                                isTextFieldFocused = true
                            }
                            .onChange(of: controller.noteText) { oldValue, newValue in
                                model.textDidChange(to: newValue)
                                
                                if NoteEditorModel.shouldScrollToEnd(from: oldValue, to: newValue) {
                                    DispatchQueue.main.async {
                                        proxy.scrollTo("TextEditorBottom", anchor: .bottom)
                                    }
                                }
                            }
                    }
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            proxy.scrollTo("TextEditorBottom", anchor: .bottom)
                        }
                    }
                }
                .background(background, in: .rect(cornerRadius: 6))
//                .overlay(
//                    RoundedRectangle(cornerRadius: 6)
//                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
//                )
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .padding(.top, isWindow ? 4 : 20)
            
            // Status and Actions
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Text(model.status.rawValue)
                        .font(.caption)
                        .foregroundColor(model.status.color)
                    
                    Spacer()
                    
                    Text("\(NoteEditorModel.wordCount(of: controller.noteText)) words")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Divider()
                        .frame(height: 15)
                    
                    Menu {
                        if isWindow {
                            Button("Pin/Unpin  ⌘P", action: togglePin)
                        }
                        Button("Preferences  ⌘,", action: openSettings)
                        Button("Quit  ⌘Q", action: onQuit)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .padding(6)
                            .background(.gray.opacity(0.5), in: .rect(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    
                    Button("Send to Notes  ⌘ S") {
                        Task { await model.save() }
                    }
                    .keyboardShortcut("s", modifiers: [.command])
                    .buttonStyle(.borderless)
                    .foregroundStyle(.white)
                    .padding(.vertical, 5)
                    .padding(.horizontal, 14)
                    .background(.accent, in: .rect(cornerRadius: 8))
                    .disabled(isNoteEmpty || model.isSaving)
                    .overlay(
                        Group {
                            if model.isSaving {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .frame(minWidth: CGFloat(AppConstants.minWidth), minHeight: CGFloat(AppConstants.minHeight))
    }
}
