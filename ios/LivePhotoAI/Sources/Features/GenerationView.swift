import Foundation
import Photos
import PhotosUI
import SwiftUI

struct GenerationView: View {
    private static let expectedGenerationSeconds = 56

    private enum PromptField {
        case edit
        case motion
    }

    @Binding var hasAcceptedAIUse: Bool
    @Environment(CreditStore.self) private var creditStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var photo: PreparedPhoto?
    @State private var displayImage: UIImage?
    @State private var generatedLivePhoto: GeneratedLivePhoto?
    @State private var editPrompt = ""
    @State private var motionPrompt = ""
    @State private var isWorking = false
    @State private var didGenerate = false
    @State private var statusText = ""
    @State private var generationSecondsRemaining = Self.expectedGenerationSeconds
    @State private var errorMessage: String?
    @State private var isShowingPrivacy = false
    @FocusState private var focusedField: PromptField?

    var body: some View {
        @Bindable var creditStore = creditStore

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let generatedLivePhoto {
                        resultPreview(generatedLivePhoto.livePhoto)
                    } else {
                        photoPicker
                    }
                    if photo != nil, generatedLivePhoto == nil {
                        prompts
                        generateButton
                    }
                    if generatedLivePhoto != nil {
                        if isWorking {
                            generateButton
                        } else {
                            resultActions
                        }
                    }
                    if !statusText.isEmpty, !isWorking {
                        Label(statusText, systemImage: didGenerate ? "checkmark.circle.fill" : "sparkles")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(didGenerate ? .green : .secondary)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Live Photo AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Privacy & AI", systemImage: "lock.shield") {
                        isShowingPrivacy = true
                    }
                    Button {
                        Task { await creditStore.purchasePack() }
                    } label: {
                        Text("\(creditStore.credits) credits")
                    }
                    .disabled(creditStore.isPurchasing)
                }
            }
            .sheet(isPresented: $isShowingPrivacy) {
                PrivacySettingsView(hasAcceptedAIUse: $hasAcceptedAIUse)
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

    private var photoPicker: some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Group {
                if let displayImage {
                    Image(uiImage: displayImage)
                        .resizable()
                        .scaledToFit()
                } else {
                    ContentUnavailableView("Choose a photo", systemImage: "photo.badge.plus")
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
            TextField("Put this person on the moon…", text: $editPrompt)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .edit)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }

            Text("Direct the motion (optional)")
                .font(.headline)
            TextField("They blink; the flag moves gently…", text: $motionPrompt)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .motion)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private func resultPreview(_ livePhoto: PHLivePhoto) -> some View {
        LivePhotoPreview(livePhoto: livePhoto)
            .aspectRatio(livePhotoAspectRatio(livePhoto), contentMode: .fit)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: 520)
            .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(alignment: .bottomLeading) {
                Label("Press and hold to play", systemImage: "livephoto")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.6), in: Capsule())
                    .padding(12)
            }
    }

    private func livePhotoAspectRatio(_ livePhoto: PHLivePhoto) -> CGFloat {
        guard livePhoto.size.height > 0 else { return 1 }
        return livePhoto.size.width / livePhoto.size.height
    }

    private var resultActions: some View {
        VStack(spacing: 10) {
            Button("Start a new generation", systemImage: "plus") {
                resetForNewGeneration()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(maxWidth: .infinity)

            Button("Redo the motion (\(creditStore.redos) free)") {
                Task { await generate(isRedo: true) }
            }
            .buttonStyle(.bordered)
            .disabled(creditStore.redos == 0 && creditStore.credits == 0)
        }
    }

    private var generateButton: some View {
        Button {
            Task {
                if creditStore.credits == 0 {
                    await creditStore.purchasePack()
                } else {
                    await generate(isRedo: false)
                }
            }
        } label: {
            HStack {
                if isWorking || creditStore.isPurchasing { ProgressView().tint(.white) }
                Text(primaryButtonLabel)
                    .fontWeight(.bold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isWorking || creditStore.isPurchasing)
    }

    private var primaryButtonLabel: String {
        if isWorking {
            guard generationSecondsRemaining > 0 else { return "Just a little longer…" }
            let minutes = generationSecondsRemaining / 60
            let seconds = generationSecondsRemaining % 60
            return "Making magic… \(minutes):\(String(format: "%02d", seconds))"
        }
        if creditStore.isPurchasing { return "Opening App Store…" }
        let price = creditStore.product?.displayPrice ?? "$6.99"
        return creditStore.credits == 0 ? "Buy 3 Generations + 1 Redo · \(price)" : "Make Live Photo"
    }

    @MainActor
    private func load(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            let prepared = try PhotoPreparation.prepare(data)
            photo = prepared
            displayImage = prepared.image
            generatedLivePhoto = nil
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
        generationSecondsRemaining = Self.expectedGenerationSeconds
        let countdown = Task { @MainActor in
            while generationSecondsRemaining > 0 {
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                generationSecondsRemaining -= 1
            }
        }
        didGenerate = false
        statusText = editPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Adding motion…"
            : "Remixing the image, then animating…"
        defer {
            countdown.cancel()
            isWorking = false
        }

        do {
            let output = try await GenerationAPI.shared.generate(
                photo: photo,
                editPrompt: editPrompt,
                motionPrompt: motionPrompt,
                accountToken: creditStore.accountToken,
                generationID: UUID(),
                spendKind: spent
            )
            if let generatedImage = UIImage(data: output.stillData) {
                displayImage = generatedImage
            }
            statusText = "Packaging and saving…"
            generatedLivePhoto = try await LivePhotoMaker.makeAndSave(
                stillData: output.stillData,
                sourceVideoURL: output.videoURL
            )
            try? FileManager.default.removeItem(at: output.videoURL)
            didGenerate = true
            statusText = "Saved automatically to Photos"
        } catch {
            creditStore.refund(spent)
            try? await creditStore.refreshBalance()
            statusText = ""
            errorMessage = error.localizedDescription
        }
    }

    private func resetForNewGeneration() {
        pickerItem = nil
        photo = nil
        displayImage = nil
        generatedLivePhoto = nil
        editPrompt = ""
        motionPrompt = ""
        didGenerate = false
        statusText = ""
    }
}
