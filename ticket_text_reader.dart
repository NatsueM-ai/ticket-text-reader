import 'package:flutter/services.dart';

/// Reads printed text from a photo with Apple Vision (iOS 16 or later).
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
}
