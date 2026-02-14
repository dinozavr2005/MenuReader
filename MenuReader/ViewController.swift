//
//  ViewController.swift
//  MenuReader
//
//  Оркестрация UI: превью/результат, кнопки, вызов CameraManager и MenuTextRecognizer.
//

import UIKit
import os
import Translation

/// Режим экрана: камера (превью + кнопка «Снять») или результат (фото + подписи + «Переснять»).
private enum ScreenMode {
    case camera
    case result(loading: Bool)
}

/// Режим отображения подписей: только курс (цена в рублях) или текст + цена.
private enum DisplayMode: Int {
    case pricesOnly = 0   // только цены (курс)
    case textAndPrice = 1 // текст и цена
}

class ViewController: UIViewController {

    private let cameraManager = CameraManager()
    private let textRecognizer = MenuTextRecognizer()

    /// Превью камеры (видно до съёмки).
    private let previewContainer = UIView()
    /// Рамка зоны съёмки (внутри неё будет строго содержимое фото).
    private let captureFrameView: UIView = {
        let v = UIView()
        v.backgroundColor = .clear
        v.isUserInteractionEnabled = false
        v.layer.borderWidth = 2
        v.layer.borderColor = UIColor.white.cgColor
        return v
    }()
    /// Результат: фото + подписи цен (показывается после съёмки).
    private let resultContainer: UIView = {
        let v = UIView()
        v.isHidden = true
        v.backgroundColor = .black
        return v
    }()
    private let resultImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        iv.clipsToBounds = true
        return iv
    }()
    private let resultOverlayContainer = UIView()
    private var resultPriceLabels: [UILabel] = []

    /// ViewModel и сервис перевода инжектируются из SceneDelegate.
    var viewModel: PriceViewModelProtocol!
    var translationService: TranslationServiceProtocol!

    private let hintLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = "Наведите на меню и нажмите «Снять»"
        l.font = .systemFont(ofSize: 16, weight: .medium)
        l.textColor = .white
        l.textAlignment = .center
        l.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        l.layer.cornerRadius = 8
        l.clipsToBounds = true
        return l
    }()

    private let captureButton: UIButton = {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle("Снять", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        b.backgroundColor = .white
        b.setTitleColor(.black, for: .normal)
        b.layer.cornerRadius = 32
        b.clipsToBounds = true
        return b
    }()

    private let retakeButton: UIButton = {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle("Переснять", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        b.backgroundColor = .white
        b.setTitleColor(.black, for: .normal)
        b.layer.cornerRadius = 12
        b.isHidden = true
        return b
    }()

    private let activityIndicator: UIActivityIndicatorView = {
        let a = UIActivityIndicatorView(style: .large)
        a.color = .white
        a.hidesWhenStopped = true
        return a
    }()

    /// Индикатор загрузки моделей перевода EN↔RU в правом верхнем углу.
    private let translationStatusLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.font = .systemFont(ofSize: 12, weight: .medium)
        l.textColor = .white
        l.textAlignment = .right
        l.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        l.layer.cornerRadius = 6
        l.clipsToBounds = true
        l.numberOfLines = 1
        return l
    }()

    private var translationStatusPollingTask: Task<Void, Never>?

    /// Режим отображения: только цены или текст + цена. Сохраняется между съёмками.
    private var displayMode: DisplayMode = .textAndPrice {
        didSet { displayModeSegment.selectedSegmentIndex = displayMode.rawValue }
    }

    /// Переключатель режимов: «Цены» / «Текст» — слева от кнопки «Снять».
    private let displayModeSegment: UISegmentedControl = {
        let s = UISegmentedControl(items: ["Цены", "Текст"])
        s.translatesAutoresizingMaskIntoConstraints = false
        s.selectedSegmentIndex = 1
        s.backgroundColor = UIColor.white.withAlphaComponent(0.2)
        s.selectedSegmentTintColor = .white
        s.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
        s.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
        return s
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        previewContainer.translatesAutoresizingMaskIntoConstraints = false
        resultContainer.translatesAutoresizingMaskIntoConstraints = false
        resultImageView.translatesAutoresizingMaskIntoConstraints = false
        resultOverlayContainer.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(previewContainer)
        previewContainer.addSubview(captureFrameView)
        view.addSubview(resultContainer)
        resultContainer.addSubview(resultImageView)
        resultContainer.addSubview(resultOverlayContainer)
        resultContainer.addSubview(retakeButton)
        resultContainer.addSubview(activityIndicator)
        view.addSubview(hintLabel)
        view.addSubview(displayModeSegment)
        view.addSubview(captureButton)
        view.addSubview(translationStatusLabel)

        NSLayoutConstraint.activate([
            previewContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewContainer.topAnchor.constraint(equalTo: view.topAnchor),
            previewContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            resultContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            resultContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            resultContainer.topAnchor.constraint(equalTo: view.topAnchor),
            resultContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            resultImageView.leadingAnchor.constraint(equalTo: resultContainer.leadingAnchor),
            resultImageView.trailingAnchor.constraint(equalTo: resultContainer.trailingAnchor),
            resultImageView.topAnchor.constraint(equalTo: resultContainer.safeAreaLayoutGuide.topAnchor),
            resultImageView.bottomAnchor.constraint(equalTo: resultContainer.safeAreaLayoutGuide.bottomAnchor),
            resultOverlayContainer.leadingAnchor.constraint(equalTo: resultImageView.leadingAnchor),
            resultOverlayContainer.trailingAnchor.constraint(equalTo: resultImageView.trailingAnchor),
            resultOverlayContainer.topAnchor.constraint(equalTo: resultImageView.topAnchor),
            resultOverlayContainer.bottomAnchor.constraint(equalTo: resultImageView.bottomAnchor),
            retakeButton.centerXAnchor.constraint(equalTo: resultContainer.centerXAnchor),
            retakeButton.bottomAnchor.constraint(equalTo: resultContainer.safeAreaLayoutGuide.bottomAnchor, constant: -AppConstants.UI.bottomPadding),
            retakeButton.widthAnchor.constraint(greaterThanOrEqualToConstant: AppConstants.UI.retakeButtonMinWidth),
            retakeButton.heightAnchor.constraint(equalToConstant: AppConstants.UI.retakeButtonHeight),
            activityIndicator.centerXAnchor.constraint(equalTo: resultContainer.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: resultContainer.centerYAnchor),
            hintLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            hintLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            hintLabel.bottomAnchor.constraint(equalTo: captureButton.topAnchor, constant: -AppConstants.UI.hintToButtonSpacing),
            displayModeSegment.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            displayModeSegment.trailingAnchor.constraint(equalTo: captureButton.leadingAnchor, constant: -12),
            displayModeSegment.centerYAnchor.constraint(equalTo: captureButton.centerYAnchor),
            displayModeSegment.widthAnchor.constraint(greaterThanOrEqualToConstant: 100),
            displayModeSegment.heightAnchor.constraint(equalToConstant: 32),
            captureButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            captureButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -AppConstants.UI.bottomPadding),
            captureButton.widthAnchor.constraint(equalToConstant: AppConstants.UI.captureButtonSize.width),
            captureButton.heightAnchor.constraint(equalToConstant: AppConstants.UI.captureButtonSize.height),
            translationStatusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            translationStatusLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            translationStatusLabel.heightAnchor.constraint(equalToConstant: 28),
            translationStatusLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 90),
        ])

        for _ in 0..<AppConstants.Capture.maxPriceLabels {
            let l = makePriceLabel()
            resultOverlayContainer.addSubview(l)
            resultPriceLabels.append(l)
        }

        translationStatusLabel.text = "Перевод: 0%"
        translationStatusLabel.isHidden = false

        displayModeSegment.addTarget(self, action: #selector(displayModeChanged), for: .valueChanged)
        captureButton.addTarget(self, action: #selector(captureTapped), for: .touchUpInside)
        retakeButton.addTarget(self, action: #selector(retakeTapped), for: .touchUpInside)
        let tap = UITapGestureRecognizer(target: self, action: #selector(previewTapped(_:)))
        previewContainer.addGestureRecognizer(tap)
        previewContainer.isUserInteractionEnabled = true
        cameraManager.configure(
            previewContainer: previewContainer,
            onAuthDenied: { [weak self] in self?.showCameraDenied() },
            onCameraUnavailable: { [weak self] in self?.showCameraUnavailable() },
            onReady: {}
        )
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startTranslationStatusPolling()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        translationStatusPollingTask?.cancel()
        translationStatusPollingTask = nil
    }

    /// Опрашивает LanguageAvailability и обновляет индикатор в углу. Реального % у API нет — симулируем 0…95%, при .installed показываем 100%.
    private func startTranslationStatusPolling() {
        translationStatusPollingTask?.cancel()
        let en = Locale.Language(identifier: "en")
        let ru = Locale.Language(identifier: "ru")
        var simulatedPercent = 0
        translationStatusPollingTask = Task { [weak self] in
            guard let self else { return }
            let availability = LanguageAvailability()
            while !Task.isCancelled {
                let status = await availability.status(from: en, to: ru)
                let done = await MainActor.run { () -> Bool in
                    if status == .installed {
                        self.translationStatusLabel.text = "Перевод: 100%"
                        self.translationStatusPollingTask?.cancel()
                        self.translationStatusPollingTask = nil
                        UIView.animate(withDuration: 0.3, delay: 2, options: [], animations: {
                            self.translationStatusLabel.alpha = 0
                        }) { _ in
                            self.translationStatusLabel.isHidden = true
                        }
                        return true
                    }
                    self.translationStatusLabel.text = "Перевод: \(min(simulatedPercent, 95))%"
                    self.translationStatusLabel.isHidden = false
                    self.translationStatusLabel.alpha = 1
                    simulatedPercent = min(simulatedPercent + 5, 95)
                    return false
                }
                if done { break }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func makePriceLabel() -> UILabel {
        let l = UILabel()
        l.font = .systemFont(ofSize: 18, weight: .semibold)
        l.textColor = .black
        l.backgroundColor = .white
        l.textAlignment = .center
        l.numberOfLines = 2
        l.layer.cornerRadius = 6
        l.clipsToBounds = true
        l.isHidden = true
        return l
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        cameraManager.updatePreviewFrame(previewContainer.bounds)
        layoutCaptureFrame()
        cameraManager.setVideoOrientation(interfaceOrientation: view.window?.windowScene?.interfaceOrientation)
    }

    /// Рамка зоны съёмки: по константе с боков и сверху (frameTopInset), снизу — выше лейбла «Наведите на меню».
    private func layoutCaptureFrame() {
        let inset = AppConstants.Capture.frameInset
        let topInset = AppConstants.Capture.frameTopInset
        let b = previewContainer.bounds
        let hintFrameInPreview = previewContainer.convert(hintLabel.bounds, from: hintLabel)
        let spacingAboveLabel: CGFloat = 8
        let frameBottomY = hintFrameInPreview.minY - spacingAboveLabel
        let height = max(0, frameBottomY - topInset)
        captureFrameView.frame = CGRect(
            x: inset,
            y: topInset,
            width: b.width - 2 * inset,
            height: height
        )
    }

    private func showCameraDenied() {
        hintLabel.text = "Доступ к камере запрещён. Включите в Настройки."
    }

    private func showCameraUnavailable() {
        hintLabel.text = "Камера недоступна"
    }

    @objc private func captureTapped() {
        guard cameraManager.isCaptureAvailable else { return }
        captureButton.isEnabled = false
        cameraManager.capturePhoto { [weak self] result in
            guard let self else { return }
            self.captureButton.isEnabled = true
            switch result {
            case .success(let image):
                self.processCapturedImage(image)
            case .failure:
                break
            }
        }
    }

    @objc private func previewTapped(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended else { return }
        let pointInView = gesture.location(in: previewContainer)
        guard let normalized = cameraManager.normalizedDevicePoint(
            for: pointInView,
            in: previewContainer,
            interfaceOrientation: view.window?.windowScene?.interfaceOrientation
        ) else { return }
        showFocusIndicator(at: pointInView)
        cameraManager.setFocusAndExposure(normalizedPoint: normalized)
    }

    private func showFocusIndicator(at point: CGPoint) {
        let size: CGFloat = 60
        let rect = CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)
        let outline = UIView(frame: rect)
        outline.layer.borderColor = UIColor.white.cgColor
        outline.layer.borderWidth = 2
        outline.backgroundColor = .clear
        outline.isUserInteractionEnabled = false
        previewContainer.addSubview(outline)
        UIView.animate(withDuration: 0.2, animations: {
            outline.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        }) { _ in
            UIView.animate(withDuration: 0.2, delay: 0.3, options: [], animations: {
                outline.alpha = 0
            }) { _ in
                outline.removeFromSuperview()
            }
        }
    }

    @objc private func displayModeChanged() {
        if let mode = DisplayMode(rawValue: displayModeSegment.selectedSegmentIndex) {
            displayMode = mode
        }
    }

    @objc private func retakeTapped() {
        viewModel.resetOverlayState()
        resultImageView.image = nil
        applyScreenMode(.camera)
    }

    /// Применяет режим экрана: видимость результата, кнопок и индикатора. Превью не скрываем — его перекрывает resultContainer.
    private func applyScreenMode(_ mode: ScreenMode) {
        switch mode {
        case .camera:
            resultContainer.isHidden = true
            captureButton.isHidden = false
            captureButton.isEnabled = true
            displayModeSegment.isHidden = false
            hintLabel.isHidden = false
            retakeButton.isHidden = true
            activityIndicator.stopAnimating()
            for label in resultPriceLabels { label.isHidden = true }
        case .result(loading: let loading):
            resultContainer.isHidden = false
            captureButton.isHidden = true
            displayModeSegment.isHidden = true
            retakeButton.isHidden = loading
            hintLabel.isHidden = true
            if loading {
                activityIndicator.startAnimating()
            } else {
                activityIndicator.stopAnimating()
                captureButton.isEnabled = true
            }
        }
    }

    /// Запрос курса с таймаутом; при зависании API возвращает nil для всех сумм (показывается «… ₽»).
    private static func convertZarToRubWithTimeout(
        viewModel: PriceViewModelProtocol,
        zarAmounts: [Double],
        timeoutSeconds: UInt64
    ) async -> [Double?] {
        await withTaskGroup(of: [Double?].self) { group in
            group.addTask {
                let (_, rubs) = await viewModel.convertZarToRub(zarAmounts: zarAmounts)
                return rubs
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
                return [Double?](repeating: nil, count: zarAmounts.count)
            }
            let first = await group.next() ?? [Double?](repeating: nil, count: zarAmounts.count)
            group.cancelAll()
            return first
        }
    }

    /// Переводит тексты с таймаутом; при зависании (например в симуляторе) возвращает исходные тексты.
    private static func translateWithTimeout(
        service: TranslationServiceProtocol,
        texts: [String],
        timeoutSeconds: UInt64
    ) async -> [String] {
        await withTaskGroup(of: [String].self) { group in
            group.addTask {
                await service.translate(texts: texts, sourceLanguage: "en", targetLanguage: "ru")
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
                return texts
            }
            let first = await group.next() ?? texts
            group.cancelAll()
            return first
        }
    }

    private func processCapturedImage(_ image: UIImage) {
        let imageToShow = ImageGeometry.cropImage(image, toFrame: captureFrameView.frame, inContainerSize: previewContainer.bounds.size)
        resultImageView.image = imageToShow
        applyScreenMode(.result(loading: true))

        Task { [weak self] in
            guard let self else { return }
            do {
                let detected = try await textRecognizer.recognizePrices(
                    in: imageToShow,
                    extractPrice: { [weak self] text in self?.viewModel.extractZarPrice(from: text) },
                    maxCount: AppConstants.Capture.maxPriceLabels
                )
                let zarAmounts = detected.map(\.zar)
                let rubs = await Self.convertZarToRubWithTimeout(
                    viewModel: self.viewModel,
                    zarAmounts: zarAmounts,
                    timeoutSeconds: 15
                )
                let translations: [String]
                if self.displayMode == .textAndPrice {
                    let sourceTexts = detected.map(\.sourceText)
                    translations = await Self.translateWithTimeout(
                        service: self.translationService,
                        texts: sourceTexts,
                        timeoutSeconds: 12
                    )
                } else {
                    translations = []
                }
                await MainActor.run {
                    self.showResult(image: imageToShow, detected: detected, rubs: rubs, translations: translations)
                }
            } catch {
                await MainActor.run {
                    self.finishProcessingWithError()
                }
            }
        }
    }

    @MainActor
    private func showResult(image: UIImage, detected: [DetectedPrice], rubs: [Double?], translations: [String]) {
        applyScreenMode(.result(loading: false))

        resultContainer.layoutIfNeeded()
        let imageSize = image.size
        let imageViewSize = resultImageView.bounds.size

        let items: [(zar: Double, rub: Double?, viewRect: CGRect)] = zip(detected, rubs).map { d, rub in
            let viewRect = ImageGeometry.visionRectToViewRect(d.boundingBox, imageViewSize: imageViewSize, imageSize: imageSize)
            return (d.zar, rub, viewRect)
        }
        let smoothed = viewModel.computeSmoothedOverlays(items: items, pad: AppConstants.UI.labelPadding)
        let bounds = resultOverlayContainer.bounds
        let showTextAndPrice = (displayMode == .textAndPrice)
        for (i, item) in smoothed.enumerated() {
            let label = resultPriceLabels[i]
            label.numberOfLines = showTextAndPrice ? 2 : 1
            if showTextAndPrice {
                let displayText = i < translations.count && !translations[i].isEmpty ? translations[i] : detected[i].sourceText
                if let rub = item.rub {
                    label.text = "\(displayText)\n\(Int(rub.rounded())) ₽"
                } else {
                    label.text = "\(displayText)\n… ₽"
                }
            } else {
                if let rub = item.rub {
                    label.text = " \(Int(rub.rounded())) ₽ "
                } else {
                    label.text = " … ₽ "
                }
            }
            label.sizeToFit()
            let contentWidth = label.frame.width
            let contentHeight = label.frame.height
            var frame = label.frame
            frame.size.width = contentWidth + 12
            frame.size.height = contentHeight + 8
            frame.origin.x = item.origin.x - contentWidth / 2
            frame.origin.y = item.origin.y - contentHeight / 2
            if frame.maxX > bounds.width { frame.origin.x = bounds.width - frame.width }
            if frame.minX < 0 { frame.origin.x = 0 }
            if frame.maxY > bounds.height { frame.origin.y = bounds.height - frame.height }
            if frame.minY < 0 { frame.origin.y = 0 }
            label.frame = frame
            label.isHidden = false
        }
    }

    private func finishProcessingWithError() {
        applyScreenMode(.result(loading: false))
    }
}
