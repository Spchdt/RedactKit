//
//  ContentView.swift
//  RedactKit
//
//  Created by Supachod Trakansirorut on 29/8/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @EnvironmentObject var vm: ViewModel
    @EnvironmentObject var textProcessor : TextProcessor
    @Namespace var ns
    @Query(sort: \Content.timestamp, order: .reverse) private var contents: [Content]
    @State private var openHistoryView: Bool = false
    @State private var showInfoSheet: Bool = false
    @StateObject private var piiService = PIIDetectionService()
    
    
    var body: some View {
        ZStack {
            PrismaticMeshBackground()
            
            VStack {
                HStack {
                    if !vm.startAnalysing {
                        Button {
                            showInfoSheet = true
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.title2)
                                .foregroundStyle(.black.opacity(0.65))
                                .padding(12)
                                .background(.white.opacity(0.75), in: Circle())
                                .shadow(color: Color.cyan.opacity(0.2), radius: 8, x: 0, y: 4)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("App information")
                        .padding(.leading, 18)
                        .padding(.top, 8)
                    }

                    Spacer()

                    if vm.showHistory {
                        Button {
                            withAnimation {
                                openHistoryView.toggle()
                            }
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .foregroundStyle(.white)
                                    .frame(width: 25, height: 30)
                                    .shadow(color: Color.cyan.opacity(0.3), radius: 8, x: 0, y: 4)
                                    .rotationEffect(.degrees(10))
                                    .offset(x: 17, y:-3)
                                
                                RoundedRectangle(cornerRadius: 6)
                                    .foregroundStyle(.white)
                                    .frame(width: 25, height: 30)
                                    .shadow(color: Color.cyan.opacity(0.3), radius: 8, x: 0, y: 4)
                                    .rotationEffect(.degrees(-10))
                                    .matchedGeometryEffect(id: "injectedDoc", in: ns)
                            }
                            .padding(.horizontal, 50)
                            .padding(.top)}
                    }
                }
                Spacer()
            }
            
            if !vm.finishedAnalysing {
                
                VStack {
                    Image("redactKitLogo")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(.black.opacity(0.8))
                        .frame(width: 200)
                        .matchedGeometryEffect(id: "logo", in: ns)
                    Spacer()
                    
                    if openHistoryView {
                        HistoryView(contents: contents)
                            .padding(.top, 10)
                            .transition(.move(edge: .trailing))
                    }
                }
                .padding(.top, openHistoryView ? 40 : 150)
                .padding(.horizontal)
            }
            
            if !openHistoryView {
                VStack {
                    if vm.finishedAnalysing {
                        Image("redactKitLogo")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .foregroundStyle(.black.opacity(0.8))
                            .frame(width: 200)
                            .matchedGeometryEffect(id: "logo", in: ns)
                            .padding(.top, 40)
                    }
                    if vm.startAnalysing {
                        OriginalTextView()
                            .foregroundStyle(.white)
                            .transition(.move(edge: .bottom))
                    }
                    if vm.finishedAnalysing {
                        if vm.noPIIFound {
                            Text("No sensitive data found")
                                .font(.headline)
                                .foregroundStyle(.black.opacity(0.7))
                                .padding(.bottom, 4)
                        }

                        if let message = vm.analysisErrorMessage {
                            Text(message)
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.black.opacity(0.65))
                                .padding(.horizontal)
                                .padding(.bottom, 8)
                        }

                        GlossyButton(icon: "document.on.document.fill", text: vm.finishedCopied ? "Copied!" : "Copy to Clipboard", font: .headline, width: vm.finishedCopied ? 180 : 250) {
                            let stringData = String(textProcessor.originalText.characters)
                            UIPasteboard.general.string = stringData

                            withAnimation() {
                                vm.finishedCopied = true
                            }
                        }

                        .matchedGeometryEffect(id: "button", in: ns)
                        Spacer()
                    }
                }
                
                VStack {
                    Spacer()
                    if vm.finishedCopied && !vm.finishedCopiedInjected {
                        InjectedTextView(ns: ns)
                    }
                }
                
                VStack {
                    Spacer()
                    if !vm.finishedAnalysing {
                        if let message = vm.analysisErrorMessage {
                            Text(message)
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.black.opacity(0.7))
                                .padding(.horizontal)
                                .padding(.bottom, 8)
                        }

                        GlossyButton(icon: vm.startAnalysing ? "progress.indicator" : "sparkles.2", text: vm.startAnalysing ? "Analysing..." : "Paste to Start", font: vm.startAnalysing ? .title3 : .title, width: vm.startAnalysing ? 180 : 320) {
                            startAnalysisFromClipboard()
                        }
                        .matchedGeometryEffect(id: "button", in: ns)
                        .disabled(vm.isDetectingPII)
                    }
                    
                    Spacer()
                        .frame(height: vm.startAnalysing ? 10 : 60)
                }
                .padding(.horizontal)
            }
        }
        .sheet(isPresented: $showInfoSheet) {
            InfoSheetView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func startAnalysisFromClipboard() {
        guard !vm.isDetectingPII else { return }

        let clipboardText = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !clipboardText.isEmpty else {
            withAnimation {
                vm.analysisErrorMessage = "Clipboard is empty. Copy some text first, then try again."
            }
            return
        }

        textProcessor.originalText = AttributedString(clipboardText)
        textProcessor.injectedText = ""
        textProcessor.currentReplacements = []

        withAnimation(.spring(.bouncy)) {
            vm.startAnalysing = true
            vm.isDetectingPII = true
            vm.finishedAnalysing = false
            vm.finishedCopied = false
            vm.finishedPasting = false
            vm.finishedInjecting = false
            vm.finishedCopiedInjected = false
            vm.noPIIFound = false
            vm.analysisErrorMessage = nil
            vm.showHistory = false
            openHistoryView = false
        }

        Task {
            let replacements = await piiService.getPIIMapping(from: clipboardText)

            await MainActor.run {
                textProcessor.currentReplacements = replacements
                vm.isDetectingPII = false

                if replacements.isEmpty {
                    vm.noPIIFound = true
                    vm.finishedAnalysing = true

                    if let loadErrorMessage = piiService.loadErrorMessage {
                        vm.analysisErrorMessage = loadErrorMessage
                    }
                }
            }
        }
    }
}

private struct InfoSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("RedactKit")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.black.opacity(0.85))

                        Text("A SwiftUI project for detecting and redacting sensitive information from pasted text.")
                            .font(.body)
                            .foregroundStyle(.black.opacity(0.65))
                    }

                    VStack(alignment: .leading, spacing: 16) {
                        InfoRow(icon: "iphone", title: "On-device processing", message: "Pasted text is processed for PII redaction on this device.")
                        InfoRow(icon: "hand.raised", title: "No tracking", message: "RedactKit does not require an account, analytics, ads, or tracking.")
                        InfoRow(icon: "internaldrive", title: "Local history", message: "Saved history stays in the app's local SwiftData storage.")
                        InfoRow(icon: "trash", title: "User control", message: "You can delete saved history entries from the history screen.")
                    }

                    Button {
                        if let url = URL(string: "https://devpost.com/software/redactkit") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("Learn More", systemImage: "arrow.up.right.square")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                }
                .padding(24)
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
    }
}

private struct InfoRow: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.cyan)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.black.opacity(0.8))

                Text(message)
                    .font(.body)
                    .foregroundStyle(.black.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(ViewModel())
}
