import Photos
import PhotosUI
import SwiftUI

struct LivePhotoPreview: UIViewRepresentable {
    let livePhoto: PHLivePhoto

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.clipsToBounds = true
        view.contentMode = .scaleAspectFit
        view.livePhoto = livePhoto
        context.coordinator.livePhotoView = view

        let press = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePress(_:))
        )
        press.minimumPressDuration = 0.15
        press.delegate = context.coordinator
        view.addGestureRecognizer(press)

        DispatchQueue.main.async {
            view.startPlayback(with: .full)
        }
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        guard view.livePhoto !== livePhoto else { return }
        view.livePhoto = livePhoto
        DispatchQueue.main.async {
            view.startPlayback(with: .full)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var livePhotoView: PHLivePhotoView?

        @objc func handlePress(_ gesture: UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began:
                livePhotoView?.startPlayback(with: .full)
            case .ended, .cancelled, .failed:
                livePhotoView?.stopPlayback()
            default:
                break
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
