import 'package:flutter/services.dart';

/// Reads printed text from a photo with Apple Vision (iOS 16 or later),
/// and shrinks photos with Apple ImageIO.
///
/// Runs on the device only. The image is not saved and not sent anywhere.
class TicketTextReader {
  static const MethodChannel _channel = MethodChannel('ticket_text_reader');

  /// Returns one map per recognised line:
  /// `text`, `confidence` (0..1) and the line's box as `x`, `y`, `width`,
  /// `height` in fractions of the upright image (origin at the top left).
  ///
  /// Throws a [PlatformException] when the image can't be read
  /// (`invalid_image`, `read_failed`) or the system is older than iOS 16
  /// (`unsupported_system`), and a [MissingPluginException] on other platforms.
  static Future<List<Map<String, dynamic>>> readLines(
    Uint8List imageBytes,
  ) async {
    final result = await _channel.invokeMethod<List<dynamic>>(
      'readLines',
      {'image': imageBytes},
    );
    return (result ?? const [])
        .map((line) => Map<String, dynamic>.from(line as Map))
        .toList();
  }

  /// Returns the photo as a new JPEG: long edge at most [maxEdge] pixels
  /// (never enlarged), turned upright, transparent parts white, and without
  /// any metadata of the original (no location, date or camera details).
  /// [quality] is Apple's JPEG quality, from 0.1 to 1.0.
  ///
  /// Throws a [PlatformException] when the image can't be read
  /// (`invalid_image`) or encoded (`shrink_failed`), and a
  /// [MissingPluginException] on platforms other than iOS.
  static Future<Uint8List> shrinkPhoto(
    Uint8List imageBytes, {
    int maxEdge = 2048,
    double quality = 0.7,
  }) async {
    final result = await _channel.invokeMethod<Uint8List>(
      'shrinkPhoto',
      {'image': imageBytes, 'maxEdge': maxEdge, 'quality': quality},
    );
    if (result == null || result.isEmpty) {
      throw PlatformException(code: 'shrink_failed');
    }
    return result;
  }
}
