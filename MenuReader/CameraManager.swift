//
//  CameraManager.swift
//  MenuReader
//
//  Настройка камеры, превью, съёмка и фокус/экспозиция по тапу.
//

import UIKit
import AVFoundation
import os

private let logger = Logger(subsystem: "com.oh.1.MenuReader", category: "CameraManager")

final class CameraManager: NSObject {

    private let sessionQueue = DispatchQueue(label: "camera.session")
    private var captureSession: AVCaptureSession?
    private var captureDevice: AVCaptureDevice?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var photoOutput: AVCapturePhotoOutput?
    private var photoCaptureCompletion: ((Result<UIImage, Error>) -> Void)?

    /// Настраивает камеру и превью. Вызывать с главного потока. По завершении вызывает onReady, onAuthDenied или onCameraUnavailable на main.
    func configure(
        previewContainer: UIView,
        onAuthDenied: @escaping () -> Void,
        onCameraUnavailable: @escaping () -> Void,
        onReady: @escaping () -> Void
    ) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupSession(previewContainer: previewContainer, onAuthDenied: onAuthDenied, onCameraUnavailable: onCameraUnavailable, onReady: onReady)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.setupSession(previewContainer: previewContainer, onAuthDenied: onAuthDenied, onCameraUnavailable: onCameraUnavailable, onReady: onReady)
                    } else {
                        onAuthDenied()
                    }
                }
            }
        default:
            onAuthDenied()
        }
    }

    private func setupSession(
        previewContainer: UIView,
        onAuthDenied: @escaping () -> Void,
        onCameraUnavailable: @escaping () -> Void,
        onReady: @escaping () -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let session = AVCaptureSession()
            session.sessionPreset = .photo
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else {
                DispatchQueue.main.async { onCameraUnavailable() }
                return
            }
            session.addInput(input)
            self.captureDevice = device
            self.configureDeviceForSharpPreview(device: device)
            let photoOut = AVCapturePhotoOutput()
            photoOut.isHighResolutionCaptureEnabled = true
            if #available(iOS 13.0, *) {
                photoOut.maxPhotoQualityPrioritization = .quality
            }
            guard session.canAddOutput(photoOut) else {
                DispatchQueue.main.async { onCameraUnavailable() }
                return
            }
            session.addOutput(photoOut)
            self.photoOutput = photoOut
            if let conn = photoOut.connection(with: .video), conn.isVideoRotationAngleSupported(90) {
                conn.videoRotationAngle = 90
            }
            session.startRunning()
            self.captureSession = session
            DispatchQueue.main.async {
                let layer = AVCaptureVideoPreviewLayer(session: session)
                layer.videoGravity = .resizeAspectFill
                layer.frame = previewContainer.bounds
                previewContainer.layer.insertSublayer(layer, at: 0)
                self.previewLayer = layer
                onReady()
            }
        }
    }

    /// Включает непрерывный автофокус и автоэкспозицию для чёткого превью при наведении.
    private func configureDeviceForSharpPreview(device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
            device.unlockForConfiguration()
        } catch {}
    }

    /// Есть ли настроенный вывод для съёмки.
    var isCaptureAvailable: Bool { photoOutput != nil }

    /// Обновить frame превью-слоя (вызывать из layoutSubviews).
    func updatePreviewFrame(_ frame: CGRect) {
        previewLayer?.frame = frame
    }

    /// Обновить ориентацию видео по ориентации интерфейса.
    func setVideoOrientation(interfaceOrientation: UIInterfaceOrientation?) {
        let angle: Int32
        switch interfaceOrientation {
        case .portrait: angle = 90
        case .portraitUpsideDown: angle = 270
        case .landscapeLeft: angle = 180
        case .landscapeRight: angle = 0
        default: angle = 90
        }
        let cgAngle = CGFloat(angle)
        if let conn = previewLayer?.connection, conn.isVideoRotationAngleSupported(cgAngle) {
            conn.videoRotationAngle = cgAngle
        }
        if let session = captureSession,
           let output = session.outputs.compactMap({ $0 as? AVCapturePhotoOutput }).first,
           let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(cgAngle) {
            conn.videoRotationAngle = cgAngle
        }
    }

    /// Сделать фото. completion вызывается на main.
    func capturePhoto(completion: @escaping (Result<UIImage, Error>) -> Void) {
        guard let photoOut = photoOutput else {
            completion(.failure(CameraError.notConfigured))
            return
        }
        photoCaptureCompletion = completion
        let settings = AVCapturePhotoSettings()
        photoOut.capturePhoto(with: settings, delegate: self)
    }

    /// Нормализованная точка (0–1). Фокус и экспозиция по точке, затем через короткую задержку — блокировка, чтобы кадр не «плыл».
    func setFocusAndExposure(normalizedPoint: CGPoint) {
        let clamped = CGPoint(
            x: max(0, min(1, normalizedPoint.x)),
            y: max(0, min(1, normalizedPoint.y))
        )
        guard let device = captureDevice else { return }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
                    device.focusPointOfInterest = clamped
                    device.focusMode = .autoFocus
                }
                if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.autoExpose) {
                    device.exposurePointOfInterest = clamped
                    device.exposureMode = .autoExpose
                }
                device.unlockForConfiguration()
                self.scheduleFocusAndExposureLock(device: device)
            } catch {}
        }
    }

    /// Блокирует фокус и экспозицию через задержку после наведения, чтобы кадр оставался стабильным.
    private func scheduleFocusAndExposureLock(device: AVCaptureDevice) {
        let delay: DispatchTimeInterval = .milliseconds(600)
        sessionQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard self?.captureDevice === device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.locked) {
                    device.focusMode = .locked
                }
                if device.isExposureModeSupported(.locked) {
                    device.exposureMode = .locked
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    /// Преобразует точку в previewContainer в нормализованные координаты камеры (0–1). Возвращает nil, если слой недоступен.
    func normalizedDevicePoint(for pointInPreview: CGPoint, in previewContainer: UIView, interfaceOrientation: UIInterfaceOrientation?) -> CGPoint? {
        guard let layer = previewLayer else { return nil }
        let pointInLayer = previewContainer.layer.convert(pointInPreview, to: layer)
        var normalized = layer.captureDevicePointConverted(fromLayerPoint: pointInLayer)
        if normalized.x < 0 || normalized.x > 1 || normalized.y < 0 || normalized.y > 1 {
            let b = previewContainer.bounds
            guard b.width > 0, b.height > 0 else { return nil }
            switch interfaceOrientation {
            case .portrait:
                normalized = CGPoint(x: pointInPreview.y / b.height, y: 1 - pointInPreview.x / b.width)
            case .portraitUpsideDown:
                normalized = CGPoint(x: 1 - pointInPreview.y / b.height, y: pointInPreview.x / b.width)
            case .landscapeLeft:
                normalized = CGPoint(x: 1 - pointInPreview.x / b.width, y: 1 - pointInPreview.y / b.height)
            case .landscapeRight:
                normalized = CGPoint(x: pointInPreview.x / b.width, y: pointInPreview.y / b.height)
            default:
                normalized = CGPoint(x: pointInPreview.x / b.width, y: pointInPreview.y / b.height)
            }
        }
        return CGPoint(x: max(0, min(1, normalized.x)), y: max(0, min(1, normalized.y)))
    }
}

enum CameraError: Error {
    case notConfigured
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let completion = photoCaptureCompletion
        photoCaptureCompletion = nil
        DispatchQueue.main.async {
            if let error = error {
                logger.error("Ошибка съёмки: \(String(describing: error))")
                completion?(.failure(error))
                return
            }
            guard let data = photo.fileDataRepresentation(),
                  let image = UIImage(data: data) else {
                completion?(.failure(CameraError.notConfigured))
                return
            }
            completion?(.success(image))
        }
    }
}
