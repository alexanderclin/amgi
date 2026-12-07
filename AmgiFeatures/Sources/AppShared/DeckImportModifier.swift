//
//  DeckImportModifier.swift
//  AppShared
//
//  Created by Vladimir Gusev on 13.06.2026.
//

public import SwiftUI
import Theme
import UIKit
import UniformTypeIdentifiers

private struct DeckImportModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onRefresh: () -> Void

    @State private var selectedPackage: URL?
    @State private var status: ImportStatusBanner.Status?
    @State private var failure: String?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: importSelectedPackage) {
                DeckDocumentPicker(
                    onPick: { url in
                        selectedPackage = url
                        isPresented = false
                    },
                    onCancel: { isPresented = false }
                )
            }
            .overlay(alignment: .top) { ImportStatusBanner(status: status) }
            .animation(AmgiMotion.momentum, value: status)
            .alert(
                "Couldn't import deck",
                isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } }),
                presenting: failure
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }
}

private extension DeckImportModifier {
    func importSelectedPackage() {
        guard let url = selectedPackage else { return }
        selectedPackage = nil

        let fileExtension = url.pathExtension.lowercased()
        guard fileExtension == "apkg" || fileExtension == "colpkg" else {
            failure = "Unsupported file type. Please select an .apkg or .colpkg file."
            return
        }

        Task {
            status = .importing(fileName: url.lastPathComponent)
            do {
                let summary = try await ImportHelper.importPackage(from: url)
                onRefresh()
                status = .finished(summary: summary)
                try? await Task.sleep(for: .seconds(3))
                status = nil
            } catch {
                status = nil
                failure = error.localizedDescription
            }
        }
    }
}

private struct DeckDocumentPicker: UIViewControllerRepresentable {
    let onPick: @MainActor (URL) -> Void
    let onCancel: @MainActor () -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
        picker.delegate = context.coordinator
        picker.shouldShowFileExtensions = true
        return picker
    }

    func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onCancel: onCancel)
    }

    @MainActor
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: @MainActor (URL) -> Void
        private let onCancel: @MainActor () -> Void

        init(onPick: @escaping @MainActor (URL) -> Void, onCancel: @escaping @MainActor () -> Void) {
            self.onPick = onPick
            self.onCancel = onCancel
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else {
                onCancel()
                return
            }
            onPick(url)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel()
        }
    }
}

extension View {
    public func deckImport(isPresented: Binding<Bool>, onRefresh: @escaping () -> Void) -> some View {
        modifier(DeckImportModifier(isPresented: isPresented, onRefresh: onRefresh))
    }
}
