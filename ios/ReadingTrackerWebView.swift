import SwiftUI
import UIKit
import WebKit
import AVFoundation
import Vision

struct ReadingTrackerWebView: UIViewRepresentable {
    let onLoaded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoaded: onLoaded)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.userContentController.addUserScript(WKUserScript(
            source: "document.documentElement.classList.add('native-app');",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        configuration.userContentController.add(context.coordinator, name: "barcodeScanner")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor

        guard
            let fileURL = Bundle.main.url(forResource: "reading_tracker", withExtension: "html"),
            let resourceURL = Bundle.main.resourceURL
        else {
            webView.loadHTMLString(
                "<h1>Reading tracker could not be loaded.</h1>",
                baseURL: nil
            )
            return webView
        }

        // The library now loads from Supabase inside the page. Do not delay the
        // entire interface while waiting for the legacy Google Sheet request.
        // A real file URL keeps reload/back navigation on the bundled page.
        // Loading an HTML string with a directory base makes reload navigate
        // to the directory, breaking the offline-to-sign-in transition.
        webView.loadFileURL(fileURL, allowingReadAccessTo: resourceURL)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let onLoaded: () -> Void
        private weak var webView: WKWebView?

        init(onLoaded: @escaping () -> Void) {
            self.onLoaded = onLoaded
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            self.webView = webView
            onLoaded()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "barcodeScanner" else { return }
            DispatchQueue.main.async { [weak self] in
                self?.presentBarcodeScanner()
            }
        }

        private func presentBarcodeScanner() {
            let showScanner = { [weak self] in
                guard let self, let presenter = self.webView?.topMostViewController else { return }
                let scanner = ISBNBarcodeScannerViewController { [weak self] result in
                    switch result {
                    case .success(let code):
                        self?.sendBarcodeResult(code)
                    case .failure(let error):
                        self?.sendBarcodeError(error.localizedDescription)
                    }
                }
                scanner.modalPresentationStyle = .fullScreen
                presenter.present(scanner, animated: true)
            }

            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                showScanner()
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    DispatchQueue.main.async {
                        if granted { showScanner() }
                        else { self.sendBarcodeError("Camera access was not allowed. Enter the ISBN instead.") }
                    }
                }
            default:
                sendBarcodeError("Camera access is off for My Reading Tracker. Enable it in iPad Settings, then try again.")
            }
        }

        private func sendBarcodeResult(_ code: String) {
            sendToPage(function: "readingTrackerBarcodeScanned", value: code)
        }

        private func sendBarcodeError(_ message: String) {
            sendToPage(function: "readingTrackerBarcodeScanFailed", value: message)
        }

        private func sendToPage(function: String, value: String) {
            guard let data = try? JSONSerialization.data(withJSONObject: [value]),
                  let argument = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.\(function) && window.\(function)(\(argument));")
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            if navigationAction.targetFrame == nil, ["http", "https"].contains(url.scheme) {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                UIApplication.shared.open(url)
            }
            return nil
        }
    }
}

private extension UIView {
    var topMostViewController: UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController {
                var top = controller
                while let presented = top.presentedViewController { top = presented }
                return top
            }
            responder = current.next
        }
        return nil
    }
}

private final class ISBNBarcodeScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let textRecognitionQueue = DispatchQueue(label: "reading-tracker.isbn-text-recognition", qos: .userInitiated)
    private var lastTextRecognition = Date.distantPast
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let scanGuide = UIView()
    private var didFinish = false
    private let completion: (Result<String, Error>) -> Void

    init(completion: @escaping (Result<String, Error>) -> Void) {
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureScanner()
        configureScanGuide()
        let cancel = UIButton(type: .system)
        cancel.setTitle("Cancel", for: .normal)
        cancel.setTitleColor(.white, for: .normal)
        cancel.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        cancel.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        cancel.layer.cornerRadius = 18
        cancel.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        cancel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cancel)
        NSLayoutConstraint.activate([
            cancel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            cancel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            cancel.widthAnchor.constraint(greaterThanOrEqualToConstant: 84),
            cancel.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !session.isRunning { DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() } }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    private func configureScanner() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            finish(.failure(ScannerError.cameraUnavailable))
            return
        }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            finish(.failure(ScannerError.cameraUnavailable))
            return
        }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.ean13, .ean8, .upce, .code128]
        let videoOutput = AVCaptureVideoDataOutput()
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: textRecognitionQueue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(layer, at: 0)
        previewLayer = layer
    }

    private func configureScanGuide() {
        scanGuide.translatesAutoresizingMaskIntoConstraints = false
        scanGuide.isUserInteractionEnabled = false
        scanGuide.layer.borderWidth = 3
        scanGuide.layer.borderColor = UIColor.systemOrange.cgColor
        scanGuide.layer.cornerRadius = 8
        scanGuide.layer.shadowColor = UIColor.black.cgColor
        scanGuide.layer.shadowOpacity = 0.55
        scanGuide.layer.shadowRadius = 5
        scanGuide.layer.shadowOffset = .zero
        view.addSubview(scanGuide)

        let guideLabel = UILabel()
        guideLabel.translatesAutoresizingMaskIntoConstraints = false
        guideLabel.text = "Line up the ISBN text or barcode here"
        guideLabel.textColor = .white
        guideLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        guideLabel.textAlignment = .center
        guideLabel.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        guideLabel.layer.cornerRadius = 6
        guideLabel.layer.masksToBounds = true
        guideLabel.isUserInteractionEnabled = false
        view.addSubview(guideLabel)

        NSLayoutConstraint.activate([
            scanGuide.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            scanGuide.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            scanGuide.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.76),
            scanGuide.heightAnchor.constraint(equalTo: scanGuide.widthAnchor, multiplier: 0.28),
            guideLabel.topAnchor.constraint(equalTo: scanGuide.bottomAnchor, constant: 12),
            guideLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            guideLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            guideLabel.heightAnchor.constraint(equalToConstant: 32)
        ])
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let code = metadataObjects.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first else { return }
        let isbn = code.replacingOccurrences(of: "[^0-9Xx]", with: "", options: .regularExpression)
        guard isbn.count == 10 || isbn.count == 13 else { return }
        finish(.success(isbn))
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !didFinish, Date().timeIntervalSince(lastTextRecognition) > 0.45,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastTextRecognition = Date()
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right).perform([request])
            let recognizedLines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            for index in recognizedLines.indices where recognizedLines[index].range(of: "ISBN", options: .caseInsensitive) != nil {
                let labelAndNeighbors = recognizedLines[index...].prefix(3).joined(separator: " ")
                guard let isbn = Self.isbnFromRecognizedText(labelAndNeighbors) else { continue }
                DispatchQueue.main.async { [weak self] in self?.finish(.success(isbn)) }
                return
            }
        } catch { }
    }

    private static func isbnFromRecognizedText(_ text: String) -> String? {
        let pattern = #"(?i)ISBN(?:\s*[- ]?\s*10)?[^0-9X]{0,24}([0-9X](?:[\s-]*[0-9X]){9,12})"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        let value = String(text[range]).replacingOccurrences(of: "[^0-9Xx]", with: "", options: .regularExpression).uppercased()
        guard value.count == 10 || value.count == 13 else { return nil }
        return value
    }

    @objc private func cancelTapped() {
        finish(.failure(ScannerError.cancelled))
    }

    private func finish(_ result: Result<String, Error>) {
        guard !didFinish else { return }
        didFinish = true
        if session.isRunning { session.stopRunning() }
        dismiss(animated: true) { [completion] in completion(result) }
    }

    private enum ScannerError: LocalizedError {
        case cameraUnavailable
        case cancelled

        var errorDescription: String? {
            switch self {
            case .cameraUnavailable: return "The camera is unavailable on this device. Enter the ISBN instead."
            case .cancelled: return "Barcode scanning was cancelled."
            }
        }
    }
}
