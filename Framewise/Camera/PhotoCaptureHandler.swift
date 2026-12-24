import AVFoundation

/// Receives the callbacks for a single photo and reports exactly one result.
final class PhotoCaptureHandler: NSObject, AVCapturePhotoCaptureDelegate {
    private let willCapture: @Sendable () -> Void
    private let completion: (Result<Data, Error>) -> Void
    private var result: Result<Data, Error>?

    init(willCapture: @escaping @Sendable () -> Void, completion: @escaping (Result<Data, Error>) -> Void) {
        self.willCapture = willCapture
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        DispatchQueue.main.async(execute: willCapture)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            result = .failure(error)
        } else if let data = photo.fileDataRepresentation() {
            result = .success(data)
        } else {
            result = .failure(CameraError.noImageData)
        }
    }

    /// Always the last callback for a capture, whether or not it succeeded.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if let result {
            completion(result)
        } else {
            completion(.failure(error ?? CameraError.noImageData))
        }
    }
}
