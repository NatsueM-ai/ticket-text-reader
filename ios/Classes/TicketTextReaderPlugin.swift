import CoreGraphics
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

/// Shrinks a photo on the device and rebuilds it as a JPEG from its pixels only.
/// Location, date, camera and every other metadata block of the original are
/// never copied. It has no Flutter dependency, so it can be checked on a Mac.
public enum PhotoShrinker {
    public enum Failure: Error {
        case unreadableImage
        case encodeFailed
    }

    /// Returns a JPEG whose long edge is at most `maxEdge` pixels (never enlarged),
    /// turned upright, with transparent parts painted white.
    public static func shrink(_ data: Data, maxEdge: Int, quality: Double) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else {
            throw Failure.unreadableImage
        }
        // Decodes straight at the smaller size and applies the orientation tag.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxEdge),
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let scaled = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw Failure.unreadableImage
        }

        // Redraws the pixels onto white in a plain 8-bit RGB canvas.
        let width = scaled.width
        let height = scaled.height
        func canvas(_ space: CGColorSpace) -> CGContext? {
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        }
        var context: CGContext?
        if let own = scaled.colorSpace, own.model == .rgb {
            context = canvas(own)
        }
        if context == nil, let srgb = CGColorSpace(name: CGColorSpace.sRGB) {
            context = canvas(srgb)
        }
        guard let context = context else {
            throw Failure.encodeFailed
        }
        let area = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(area)
        context.interpolationQuality = .high
        context.draw(scaled, in: area)
        guard let clean = context.makeImage() else {
            throw Failure.encodeFailed
        }

        // Writes only the pixels and the compression quality: no metadata.
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, "public.jpeg" as CFString, 1, nil
        ) else {
            throw Failure.encodeFailed
        }
        let quality = min(max(quality, 0.1), 1.0)
        CGImageDestinationAddImage(
            destination,
            clean,
            [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination), output.length > 0 else {
            throw Failure.encodeFailed
        }
        return output as Data
    }
}

#if canImport(Flutter)
public class TicketTextReaderPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ticket_text_reader", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(TicketTextReaderPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "readLines":
            readLines(call, result: result)
        case "shrinkPhoto":
            shrinkPhoto(call, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func readLines(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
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

    private func shrinkPhoto(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let arguments = call.arguments as? [String: Any],
              let image = arguments["image"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "invalid_image", message: nil, details: nil))
            return
        }
        let maxEdge = (arguments["maxEdge"] as? NSNumber)?.intValue ?? 2048
        let quality = (arguments["quality"] as? NSNumber)?.doubleValue ?? 0.7
        let data = image.data
        DispatchQueue.global(qos: .userInitiated).async {
            let reply: Any
            do {
                let jpeg = try PhotoShrinker.shrink(data, maxEdge: maxEdge, quality: quality)
                reply = FlutterStandardTypedData(bytes: jpeg)
            } catch PhotoShrinker.Failure.unreadableImage {
                reply = FlutterError(code: "invalid_image", message: nil, details: nil)
            } catch {
                reply = FlutterError(code: "shrink_failed", message: nil, details: nil)
            }
            DispatchQueue.main.async { result(reply) }
        }
    }
}
#endif
