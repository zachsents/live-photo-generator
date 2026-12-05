import AVFoundation
import CoreMedia
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

final class GeneratedLivePhoto: @unchecked Sendable {
    let livePhoto: PHLivePhoto
    private let resourcesDirectory: URL

    init(livePhoto: PHLivePhoto, resourcesDirectory: URL) {
        self.livePhoto = livePhoto
        self.resourcesDirectory = resourcesDirectory
    }

    deinit {
        try? FileManager.default.removeItem(at: resourcesDirectory)
    }
}

enum LivePhotoMaker {
    static func makeAndSave(stillData: Data, sourceVideoURL: URL) async throws -> GeneratedLivePhoto {
        guard let image = UIImage(data: stillData) else {
            throw LivePhotoError.invalidStill
        }

        let directory = FileManager.default.temporaryDirectory
            .appending(path: "live-photo-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let identifier = UUID().uuidString
            let croppedURL = directory.appending(path: "cropped.mov")
            let photoURL = directory.appending(path: "photo.jpg")
            let pairedVideoURL = directory.appending(path: "paired.mov")

            try writeStill(stillData, identifier: identifier, to: photoURL)
            try await cropVideo(
                sourceVideoURL,
                to: croppedURL,
                aspect: image.size.width / image.size.height
            )
            try await writeVideo(croppedURL, identifier: identifier, to: pairedVideoURL)
            let livePhoto = try await makePreview(
                photoURL: photoURL,
                videoURL: pairedVideoURL,
                placeholder: image
            )
            try await saveToPhotos(photoURL: photoURL, videoURL: pairedVideoURL)
            return GeneratedLivePhoto(livePhoto: livePhoto, resourcesDirectory: directory)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    private static func makePreview(
        photoURL: URL,
        videoURL: URL,
        placeholder: UIImage
    ) async throws -> PHLivePhoto {
        try await withCheckedThrowingContinuation { continuation in
            PHLivePhoto.request(
                withResourceFileURLs: [photoURL, videoURL],
                placeholderImage: placeholder,
                targetSize: .zero,
                contentMode: .aspectFit
            ) { livePhoto, info in
                if (info[PHLivePhotoInfoIsDegradedKey] as? Bool) == true { return }
                if let error = info[PHLivePhotoInfoErrorKey] as? Error {
                    continuation.resume(throwing: error)
                } else if let livePhoto {
                    continuation.resume(returning: livePhoto)
                } else {
                    continuation.resume(throwing: LivePhotoError.couldNotBuildPreview)
                }
            }
        }
    }

    private static func writeStill(_ data: Data, identifier: String, to url: URL) throws {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let destination = CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.jpeg.identifier as CFString,
                1,
                nil
              ) else {
            throw LivePhotoError.invalidStill
        }

        var properties = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        var makerApple = (properties[kCGImagePropertyMakerAppleDictionary] as? [String: Any]) ?? [:]
        makerApple["17"] = identifier
        properties[kCGImagePropertyMakerAppleDictionary] = makerApple
        CGImageDestinationAddImageFromSource(destination, source, 0, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw LivePhotoError.couldNotWriteStill
        }
    }

    private static func cropVideo(_ inputURL: URL, to outputURL: URL, aspect: CGFloat) async throws {
        let asset = AVURLAsset(url: inputURL)
        guard let sourceTrack = try await asset.loadTracks(withMediaType: .video).first else {
            throw LivePhotoError.missingVideo
        }
        let duration = min(try await asset.load(.duration), CMTime(seconds: 3, preferredTimescale: 600))
        let naturalSize = try await sourceTrack.load(.naturalSize)
        let preferredTransform = try await sourceTrack.load(.preferredTransform)
        let orientedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let orientedSize = CGSize(width: abs(orientedRect.width), height: abs(orientedRect.height))
        let renderSize = fittedEvenSize(inside: orientedSize, aspect: aspect)

        let composition = AVMutableComposition()
        guard let compositionTrack = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw LivePhotoError.couldNotBuildVideo }
        try compositionTrack.insertTimeRange(
            CMTimeRange(start: .zero, duration: duration),
            of: sourceTrack,
            at: .zero
        )

        if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first,
           let compositionAudio = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compositionAudio.insertTimeRange(
                CMTimeRange(start: .zero, duration: duration),
                of: sourceAudio,
                at: .zero
            )
        }

        let scale = max(renderSize.width / orientedSize.width, renderSize.height / orientedSize.height)
        var transform = preferredTransform
        transform = transform.concatenating(
            CGAffineTransform(translationX: -orientedRect.minX, y: -orientedRect.minY)
        )
        transform = transform.concatenating(CGAffineTransform(scaleX: scale, y: scale))
        let scaledSize = CGSize(width: orientedSize.width * scale, height: orientedSize.height * scale)
        transform = transform.concatenating(
            CGAffineTransform(
                translationX: (renderSize.width - scaledSize.width) / 2,
                y: (renderSize.height - scaledSize.height) / 2
            )
        )

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: compositionTrack)
        layer.setTransform(transform, at: .zero)
        instruction.layerInstructions = [layer]
        let videoComposition = AVMutableVideoComposition()
        videoComposition.instructions = [instruction]
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.renderSize = renderSize

        guard let exporter = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else { throw LivePhotoError.couldNotBuildVideo }
        exporter.shouldOptimizeForNetworkUse = true
        exporter.videoComposition = videoComposition
        try await exporter.export(to: outputURL, as: .mov)
    }

    private static func fittedEvenSize(inside source: CGSize, aspect: CGFloat) -> CGSize {
        let width: CGFloat
        let height: CGFloat
        if source.width / source.height > aspect {
            height = source.height
            width = height * aspect
        } else {
            width = source.width
            height = width / aspect
        }
        return CGSize(
            width: max(2, (width / 2).rounded(.down) * 2),
            height: max(2, (height / 2).rounded(.down) * 2)
        )
    }

    private static func writeVideo(_ inputURL: URL, identifier: String, to outputURL: URL) async throws {
        let asset = AVURLAsset(url: inputURL)
        let reader = try AVAssetReader(asset: asset)
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mov)

        let contentIdentifier = AVMutableMetadataItem()
        contentIdentifier.identifier = .quickTimeMetadataContentIdentifier
        contentIdentifier.value = identifier as NSString
        contentIdentifier.dataType = kCMMetadataBaseDataType_UTF8 as String
        writer.metadata = [contentIdentifier]

        let videoPair = try await copyPair(for: .video, asset: asset, reader: reader, writer: writer)
        let audioPair = try await optionalCopyPair(
            for: .audio,
            asset: asset,
            reader: reader,
            writer: writer
        )
        let metadata = try metadataAdaptor(writer: writer)

        guard writer.startWriting(), reader.startReading() else {
            throw writer.error ?? reader.error ?? LivePhotoError.couldNotBuildVideo
        }
        writer.startSession(atSourceTime: .zero)

        let stillTime = CMTime(seconds: 1.5, preferredTimescale: 600)
        let item = AVMutableMetadataItem()
        item.key = "com.apple.quicktime.still-image-time" as NSString
        item.keySpace = .quickTimeMetadata
        item.value = 0 as NSNumber
        item.dataType = kCMMetadataBaseDataType_SInt8 as String
        metadata.adaptor.append(
            AVTimedMetadataGroup(
                items: [item],
                timeRange: CMTimeRange(
                    start: stillTime,
                    duration: CMTime(value: 1, timescale: 30)
                )
            )
        )
        metadata.input.markAsFinished()

        async let videoCopy: Void = copySamples(videoPair)
        async let audioCopy: Void = copyOptionalSamples(audioPair)
        _ = try await (videoCopy, audioCopy)
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? LivePhotoError.couldNotBuildVideo
        }
    }

    private struct CopyPair: @unchecked Sendable {
        let input: AVAssetWriterInput
        let output: AVAssetReaderOutput
    }

    private struct MetadataPair {
        let adaptor: AVAssetWriterInputMetadataAdaptor
        let input: AVAssetWriterInput
    }

    private static func copyPair(
        for mediaType: AVMediaType,
        asset: AVAsset,
        reader: AVAssetReader,
        writer: AVAssetWriter
    ) async throws -> CopyPair {
        guard let track = try await asset.loadTracks(withMediaType: mediaType).first else {
            throw LivePhotoError.missingVideo
        }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        let format = try await track.load(.formatDescriptions).first
        let input = AVAssetWriterInput(
            mediaType: mediaType,
            outputSettings: nil,
            sourceFormatHint: format
        )
        guard reader.canAdd(output), writer.canAdd(input) else {
            throw LivePhotoError.couldNotBuildVideo
        }
        reader.add(output)
        writer.add(input)
        return CopyPair(input: input, output: output)
    }

    private static func optionalCopyPair(
        for mediaType: AVMediaType,
        asset: AVAsset,
        reader: AVAssetReader,
        writer: AVAssetWriter
    ) async throws -> CopyPair? {
        guard !(try await asset.loadTracks(withMediaType: mediaType)).isEmpty else { return nil }
        return try await copyPair(for: mediaType, asset: asset, reader: reader, writer: writer)
    }

    private static func metadataAdaptor(writer: AVAssetWriter) throws -> MetadataPair {
        let specification: [NSString: Any] = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier:
                "mdta/com.apple.quicktime.still-image-time",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType:
                kCMMetadataBaseDataType_SInt8,
        ]
        var description: CMMetadataFormatDescription?
        let status = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
            allocator: kCFAllocatorDefault,
            metadataType: kCMMetadataFormatType_Boxed,
            metadataSpecifications: [specification] as CFArray,
            formatDescriptionOut: &description
        )
        guard status == noErr, let description else {
            throw LivePhotoError.couldNotBuildVideo
        }
        let input = AVAssetWriterInput(
            mediaType: .metadata,
            outputSettings: nil,
            sourceFormatHint: description
        )
        guard writer.canAdd(input) else { throw LivePhotoError.couldNotBuildVideo }
        writer.add(input)
        return MetadataPair(
            adaptor: AVAssetWriterInputMetadataAdaptor(assetWriterInput: input),
            input: input
        )
    }

    private static func copySamples(_ pair: CopyPair) async throws {
        try await withCheckedThrowingContinuation { continuation in
            let queue = DispatchQueue(label: "LivePhotoAI.copy.\(UUID().uuidString)")
            pair.input.requestMediaDataWhenReady(on: queue) {
                while pair.input.isReadyForMoreMediaData {
                    guard let sample = pair.output.copyNextSampleBuffer() else {
                        pair.input.markAsFinished()
                        continuation.resume()
                        return
                    }
                    if !pair.input.append(sample) {
                        continuation.resume(throwing: LivePhotoError.couldNotBuildVideo)
                        return
                    }
                }
            }
        }
    }

    private static func copyOptionalSamples(_ pair: CopyPair?) async throws {
        guard let pair else { return }
        try await copySamples(pair)
    }

    private static func saveToPhotos(photoURL: URL, videoURL: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw LivePhotoError.photoAccessDenied
        }
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, fileURL: photoURL, options: nil)
            request.addResource(with: .pairedVideo, fileURL: videoURL, options: nil)
        }
    }

    private enum LivePhotoError: LocalizedError {
        case couldNotBuildPreview
        case couldNotBuildVideo
        case couldNotWriteStill
        case invalidStill
        case missingVideo
        case photoAccessDenied

        var errorDescription: String? {
            switch self {
            case .couldNotBuildPreview: "The Live Photo preview could not be created."
            case .couldNotBuildVideo: "The generated motion could not be packaged."
            case .couldNotWriteStill: "The still image could not be packaged."
            case .invalidStill: "The generated still image is invalid."
            case .missingVideo: "The generated video has no picture track."
            case .photoAccessDenied: "Allow Photos access to save your Live Photo."
            }
        }
    }
}
