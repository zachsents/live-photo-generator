import UIKit

struct PreparedPhoto {
    let data: Data
    let image: UIImage

    var orientation: String {
        image.size.height > image.size.width ? "portrait" : "landscape"
    }
}

enum PhotoPreparation {
    static func prepare(_ originalData: Data) throws -> PreparedPhoto {
        guard let source = UIImage(data: originalData) else {
            throw PreparationError.invalidImage
        }

        let maxDimension: CGFloat = 2_048
        let scale = min(1, maxDimension / max(source.size.width, source.size.height))
        let size = CGSize(
            width: max(1, (source.size.width * scale).rounded()),
            height: max(1, (source.size.height * scale).rounded())
        )
        let renderer = UIGraphicsImageRenderer(size: size)
        let normalized = renderer.image { _ in
            source.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpeg = normalized.jpegData(compressionQuality: 0.84) else {
            throw PreparationError.couldNotEncode
        }
        return PreparedPhoto(data: jpeg, image: normalized)
    }

    private enum PreparationError: LocalizedError {
        case couldNotEncode
        case invalidImage

        var errorDescription: String? {
            switch self {
            case .couldNotEncode: "The photo could not be prepared."
            case .invalidImage: "That file is not a readable photo."
            }
        }
    }
}
