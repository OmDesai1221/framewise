import SwiftUI

/// Photos taken in Framewise. Editing and photo reports are later milestones.
struct StudioScreen: View {
    let openCamera: () -> Void

    @Environment(PhotoGallery.self) private var gallery
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        NavigationStack {
            Group {
                if gallery.photos.isEmpty {
                    ContentUnavailableView {
                        Label("No photos yet", systemImage: "photo.on.rectangle")
                    } description: {
                        Text("Photos you take in Framewise appear here.")
                    } actions: {
                        Button("Open camera", action: openCamera)
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(gallery.photos) { photo in
                                NavigationLink(value: photo) {
                                    PhotoThumbnail(url: gallery.url(for: photo))
                                        .aspectRatio(1, contentMode: .fit)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Photo, \(photo.capturedAt.formatted(date: .abbreviated, time: .shortened))")
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Studio")
            .navigationDestination(for: PhotoRecord.self) { PhotoDetailScreen(photo: $0) }
        }
        .alert("Studio problem", isPresented: Binding(
            get: { gallery.errorMessage != nil },
            set: { if !$0 { gallery.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(gallery.errorMessage ?? "")
        }
    }
}

struct PhotoDetailScreen: View {
    let photo: PhotoRecord

    @Environment(PhotoGallery.self) private var gallery
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var isUnreadable = false
    @State private var isConfirmingDelete = false
    @State private var isSavedToPhotos = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .accessibilityLabel("Photo")
                } else if isUnreadable {
                    Text("This photo couldn't be opened.").foregroundStyle(Theme.secondaryText)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 4) {
                Text(photo.capturedAt.formatted(date: .long, time: .shortened)).font(.headline)
                Text(details).font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: gallery.url(for: photo))
                Button {
                    Task { await saveToPhotos() }
                } label: {
                    Label(isSavedToPhotos ? "Saved to Photos" : "Save to Photos",
                          systemImage: isSavedToPhotos ? "checkmark" : "square.and.arrow.down")
                }
                .disabled(isSavedToPhotos)
                Button(role: .destructive) { isConfirmingDelete = true } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .confirmationDialog("Delete this photo from Framewise?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete photo", role: .destructive) {
                Task {
                    await gallery.delete(photo)
                    if gallery.errorMessage == nil { dismiss() }
                }
            }
        } message: {
            Text("This can't be undone. A copy already saved to Photos stays there.")
        }
        .task {
            image = await ImageLoader.image(at: gallery.url(for: photo), maxPixels: 2400)
            isUnreadable = image == nil
        }
    }

    private var details: String {
        let camera = photo.usedFrontCamera ? "Front camera" : photo.lens.map { "\($0) lens" }
        let note = photo.coachNote.map { "Coach at capture: \($0)" }
        return [camera, note].compactMap { $0 }.joined(separator: "\n")
    }

    private func saveToPhotos() async {
        do {
            try await PhotoLibraryExporter.add(gallery.url(for: photo))
            isSavedToPhotos = true
        } catch {
            gallery.errorMessage = error.localizedDescription
        }
    }
}
