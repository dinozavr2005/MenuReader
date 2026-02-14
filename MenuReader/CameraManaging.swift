//
//  CameraManaging.swift
//  MenuReader
//
//  Протокол настройки камеры, превью и съёмки. Позволяет подменять реализацию в тестах.
//

import UIKit

protocol CameraManaging: AnyObject {

    /// Настраивает камеру и превью. Вызывать с главного потока.
    func configure(
        previewContainer: UIView,
        onAuthDenied: @escaping () -> Void,
        onCameraUnavailable: @escaping () -> Void,
        onReady: @escaping () -> Void
    )

    var isCaptureAvailable: Bool { get }

    func updatePreviewFrame(_ frame: CGRect)
    func setVideoOrientation(interfaceOrientation: UIInterfaceOrientation?)

    func capturePhoto(completion: @escaping (Result<UIImage, Error>) -> Void)
    func setFocusAndExposure(normalizedPoint: CGPoint)
    func normalizedDevicePoint(for pointInPreview: CGPoint, in previewContainer: UIView, interfaceOrientation: UIInterfaceOrientation?) -> CGPoint?
}
