import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct MarkdownImagePickers: ViewModifier {
    @Binding var isPickingPhoto: Bool
    @Binding var isPickingFile: Bool
    @Binding var pastedImage: MarkdownPastedImage?
    let attacher: MarkdownImageAttacher?
    let onAttach: (String) -> Void
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var errorMessage: String?

    private struct PickedImage {
        let data: Data
        let type: UTType?
        let name: String?
    }

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $isPickingPhoto, selection: $pickedPhoto, matching: .images)
            .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    Task { await attachFile(at: url) }
                }
            }
            .onChange(of: pickedPhoto) { _, item in
                guard let item else { return }
                pickedPhoto = nil
                Task { await attachPhoto(item) }
            }
            .onChange(of: pastedImage) { _, image in
                guard let image else { return }
                pastedImage = nil
                Task {
                    await attach { PickedImage(data: image.data, type: image.type, name: image.name) }
                }
            }
            .alert(
                String(localized: "Image.AttachFailed", table: "Markdown"),
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button(String(localized: "Action.OK", table: "Markdown")) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func attachPhoto(_ item: PhotosPickerItem) async {
        await attach {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw CocoaError(.fileReadUnknown)
            }
            return PickedImage(data: data, type: item.supportedContentTypes.first, name: nil)
        }
    }

    private func attachFile(at url: URL) async {
        await attach {
            let data = try await Self.readFileData(at: url)
            let type = UTType(filenameExtension: url.pathExtension)
            return PickedImage(data: data, type: type, name: url.lastPathComponent)
        }
    }

    @concurrent
    private nonisolated static func readFileData(at url: URL) async throws -> Data {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try Data(contentsOf: url)
    }

    private func attach(_ load: () async throws -> PickedImage) async {
        guard let attacher else { return }
        do {
            let image = try await load()
            onAttach(try await attacher.markdown(for: image.data, type: image.type, named: image.name))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
