import Foundation
import ImageIO
import Vision
#if canImport(Flutter)
import Flutter
#endif

/// Reads printed text from an image with Apple Vision, on the device.
/// It has no Flutter dependency, so the same code can be checked on a Mac.
public enum TicketTextRecognizer {
    public enum Failure: Error {
        case unreadableImage
        case unsupportedSystem
    }

    /// One dictionary per line: text, confidence, and the line's box
    /// (x, y, width, height) in fractions of the upright image, origin top left.
    public static func readLines(from data: Data) throws -> [[String: Any]] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw Failure.unreadableImage
        }
        var orientation = CGImagePropertyOrientation.up
        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let raw = properties[kCGImagePropertyOrientation] as? UInt32,
           let value = CGImagePropertyOrientation(rawValue: raw) {
            orientation = value
        }
        guard #available(iOS 16.0, macOS 13.0, *) else {
            throw Failure.unsupportedSystem
        }
        let request = VNRecognizeTextRequest()
        request.revision = VNRecognizeTextRequestRevision3
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ja-JP", "en-US"]
        request.usesLanguageCorrection = false

        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        try handler.perform([request])

        return (request.results ?? []).compactMap { observation in
            guard let best = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            return [
                "text": best.string,
                "confidence": Double(best.confidence),
                "x": Double(box.minX),
                "y": Double(1 - box.maxY),
                "width": Double(box.width),
                "height": Double(box.height),
            ]
        }
    }
}

#if canImport(Flutter)
public class TicketTextReaderPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ticket_text_reader", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(TicketTextReaderPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard call.method == "readLines" else {
            result(FlutterMethodNotImplemented)
            return
        }
        guard let arguments = call.arguments as? [String: Any],
              let image = arguments["image"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "invalid_image", message: nil, details: nil))
            return
        }
        let data = image.data
        DispatchQueue.global(qos: .userInitiated).async {
            let reply: Any
            do {
                reply = try TicketTextRecognizer.readLines(from: data)
            } catch TicketTextRecognizer.Failure.unsupportedSystem {
                reply = FlutterError(code: "unsupported_system", message: nil, details: nil)
            } catch TicketTextRecognizer.Failure.unreadableImage {
                reply = FlutterError(code: "invalid_image", message: nil, details: nil)
            } catch {
                reply = FlutterError(code: "read_failed", message: nil, details: nil)
            }
            DispatchQueue.main.async { result(reply) }
        }
    }
}
#endif
