import PhotosUI
import SwiftUI

struct GenerationView: View {
    @Environment(CreditStore.self) private var creditStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var photo: PreparedPhoto?
    @State private var displayImage: UIImage?
    @State private var editPrompt = ""
    @State private var motionPrompt = ""
    @State private var isWorking = false
    @State private var didGenerate = false
    @State private var statusText = ""
    @State private var errorMessage: String?

    var body: some View {
        @Bindable var creditStore = creditStore

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero
                    photoPicker
                    prompts
                    generateButton
                    if didGenerate, !isWorking {
                        Button("Redo the motion (\(creditStore.redos) free)") {
                            Task { await generate(isRedo: true) }
                        }
                        .buttonStyle(.bordered)
                        .disabled(creditStore.redos == 0 && creditStore.credits == 0)
                    }
                    if !statusText.isEmpty {
                        Label(statusText, systemImage: didGenerate ? "checkmark.circle.fill" : "sparkles")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(didGenerate ? .green : .secondary)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Live Photo AI")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await creditStore.purchasePack() }
                    } label: {
                        Text("\(creditStore.credits) credits")
                    }
                    .disabled(creditStore.isPurchasing)
                }
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { errorMessage != nil || creditStore.errorMessage != nil },
                set: { if !$0 { errorMessage = nil; creditStore.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? creditStore.errorMessage ?? "Unknown error")
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 6) {
            Text("A little motion goes a long way.")
                .font(.title2.bold())
            Text("Pick a photo, optionally remix the scene, then save it straight to Photos.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }

    private var photoPicker: some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Group {
                if let displayImage {
                    Image(uiImage: displayImage)
                        .resizable()
                        .scaledToFit()
                } else {
                    ContentUnavailableView(
                        "Choose a photo",
                        systemImage: "photo.badge.plus",
                        description: Text("Portrait and landscape both work.")
                    )
                    .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 390)
            .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
            .clipShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .onChange(of: pickerItem) { _, item in
            Task { await load(item) }
        }
    }

    private var prompts: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Remix first (optional)")
                .font(.headline)
            TextField("Put this person on the moon…", text: $editPrompt, axis: .vertical)
                .textFieldStyle(.roundedBorder)

            DisclosureGroup("Direct the motion") {
                TextField("They blink; the flag moves gently…", text: $motionPrompt, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .padding(.top, 8)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var generateButton: some View {
        VStack(spacing: 9) {
            Button {
                Task { await generate(isRedo: false) }
            } label: {
                HStack {
                    if isWorking { ProgressView().tint(.white) }
                    Text(isWorking ? "Making magic…" : "Make Live Photo")
                        .fontWeight(.bold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(photo == nil || isWorking || creditStore.credits == 0)

            Button(creditStore.packLabel) {
                Task { await creditStore.purchasePack() }
            }
            .font(.footnote.weight(.semibold))
            .disabled(creditStore.isPurchasing)
        }
    }

    @MainActor
    private func load(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            let prepared = try PhotoPreparation.prepare(data)
            photo = prepared
            displayImage = prepared.image
            didGenerate = false
            statusText = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func generate(isRedo: Bool) async {
        guard let photo, let spent = creditStore.spend(isRedo: isRedo) else { return }
        isWorking = true
        didGenerate = false
        statusText = editPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Animating with Veo…"
            : "Remixing the image, then animating…"
        defer { isWorking = false }

        do {
            let output = try await GenerationAPI.shared.generate(
                photo: photo,
                editPrompt: editPrompt,
                motionPrompt: motionPrompt,
                signedTransaction: creditStore.signedTransaction
            )
            if let generatedImage = UIImage(data: output.stillData) {
                displayImage = generatedImage
            }
            statusText = "Packaging and saving…"
            try await LivePhotoMaker.makeAndSave(
                stillData: output.stillData,
                sourceVideoURL: output.videoURL
            )
            try? FileManager.default.removeItem(at: output.videoURL)
            didGenerate = true
            statusText = "Saved to Photos"
        } catch {
            creditStore.refund(spent)
            statusText = ""
            errorMessage = error.localizedDescription
        }
    }
}
