import Flutter
import UIKit
import Vision

/// `recognizeText({path})` → `{text, blocks: [{text, left, top, width, height}]}` (SRS OC-3).
/// Runs on the device with Apple Vision, so no internet is needed.
final class OcrPlugin: NSObject, FlutterPlugin {
  static let channelName = "ai_assistant/ocr"

  /// Arabic is read only by the `.accurate` level, and only where the OS
  /// ships it (not on iOS 16). We ask at run time and use what's there.
  private static let wantedLanguages = ["ar-SA", "en-US"]

  private let queue = DispatchQueue(label: "ai_assistant.ocr", qos: .userInitiated)

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(OcrPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "recognizeText" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
          let path = args["path"] as? String, !path.isEmpty else {
      result(FlutterError(code: "bad_args", message: "Missing path", details: nil))
      return
    }
    queue.async {
      let reply = Self.recognize(path: path)
      DispatchQueue.main.async { result(reply) }
    }
  }

  /// Returns the map for Flutter, or a `FlutterError`.
  private static func recognize(path: String) -> Any {
    guard let image = UIImage(contentsOfFile: path), let cgImage = image.cgImage else {
      return FlutterError(code: "no_file", message: "Can't open the image", details: nil)
    }
    let orientation = CGImagePropertyOrientation(image.imageOrientation)

    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    let supported = (try? request.supportedRecognitionLanguages()) ?? []
    let languages = wantedLanguages.filter(supported.contains)
    if !languages.isEmpty {
      request.recognitionLanguages = languages
    }

    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
    do {
      try handler.perform([request])
    } catch {
      return FlutterError(code: "failed", message: "Recognition failed", details: nil)
    }

    // Vision's boxes are 0...1 from the bottom-left of the upright image.
    let size = orientation.isSideways
      ? CGSize(width: cgImage.height, height: cgImage.width)
      : CGSize(width: cgImage.width, height: cgImage.height)

    var lines: [String] = []
    var blocks: [[String: Any]] = []
    for observation in request.results ?? [] {
      guard let text = observation.topCandidates(1).first?.string else { continue }
      lines.append(text)
      let box = observation.boundingBox
      blocks.append([
        "text": text,
        "left": Int(box.minX * size.width),
        "top": Int((1 - box.maxY) * size.height),
        "width": Int(box.width * size.width),
        "height": Int(box.height * size.height),
      ])
    }
    return ["text": lines.joined(separator: "\n"), "blocks": blocks]
  }
}

private extension CGImagePropertyOrientation {
  init(_ orientation: UIImage.Orientation) {
    switch orientation {
    case .up: self = .up
    case .down: self = .down
    case .left: self = .left
    case .right: self = .right
    case .upMirrored: self = .upMirrored
    case .downMirrored: self = .downMirrored
    case .leftMirrored: self = .leftMirrored
    case .rightMirrored: self = .rightMirrored
    @unknown default: self = .up
    }
  }

  var isSideways: Bool {
    switch self {
    case .left, .right, .leftMirrored, .rightMirrored: return true
    default: return false
    }
  }
}
