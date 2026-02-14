//
//  ImageGeometry.swift
//  MenuReader
//

import UIKit
import CoreGraphics

/// Координаты и обрезка изображения для превью и Vision.
enum ImageGeometry {

    /// Переводит нормализованный rect Vision (0–1, origin снизу слева) в координаты внутри imageView при contentMode .scaleAspectFit.
    static func visionRectToViewRect(
        _ boundingBox: CGRect,
        imageViewSize: CGSize,
        imageSize: CGSize
    ) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let scale = min(imageViewSize.width / imageSize.width, imageViewSize.height / imageSize.height)
        let contentW = imageSize.width * scale
        let contentH = imageSize.height * scale
        let contentX = (imageViewSize.width - contentW) / 2
        let contentY = (imageViewSize.height - contentH) / 2
        let x = contentX + boundingBox.minX * contentW
        let y = contentY + (1 - boundingBox.maxY) * contentH
        let w = boundingBox.width * contentW
        let h = boundingBox.height * contentH
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Обрезает фото по области рамки в превью (рамка = видимая зона съёмки).
    static func cropImage(
        _ image: UIImage,
        toFrame frameRect: CGRect,
        inContainerSize containerSize: CGSize
    ) -> UIImage {
        guard containerSize.width > 0, containerSize.height > 0,
              frameRect.width > 0, frameRect.height > 0 else { return image }
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return image }
        let scale = max(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        let cropRect = CGRect(
            x: imageSize.width / 2 - containerSize.width / (2 * scale) + frameRect.minX / scale,
            y: imageSize.height / 2 - containerSize.height / (2 * scale) + frameRect.minY / scale,
            width: frameRect.width / scale,
            height: frameRect.height / scale
        )
        let clampedRect = CGRect(
            x: max(0, min(imageSize.width - 1, cropRect.minX)),
            y: max(0, min(imageSize.height - 1, cropRect.minY)),
            width: min(cropRect.width, imageSize.width - max(0, cropRect.minX)),
            height: min(cropRect.height, imageSize.height - max(0, cropRect.minY))
        )
        guard clampedRect.width > 0, clampedRect.height > 0 else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: clampedRect.size, format: format)
        return renderer.image { _ in
            image.draw(at: CGPoint(x: -clampedRect.origin.x, y: -clampedRect.origin.y))
        }
    }
}
