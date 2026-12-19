# ticket_text_reader

A small Flutter plugin for iOS that:

- reads printed text (Japanese and English) from a photo, using Apple Vision;
- shrinks a photo and rebuilds it as a JPEG without any metadata, using Apple ImageIO.

Everything runs on the device only. The image is not saved and not sent anywhere.

- iOS 16 or later reads Japanese. Older iOS versions return an `unsupported_system` error.
- Only iOS is supported. On other platforms the calls throw `MissingPluginException`.

## Read text

```dart
import 'package:ticket_text_reader/ticket_text_reader.dart';

final lines = await TicketTextReader.readLines(imageBytes);
for (final line in lines) {
  print('${line['text']} (y: ${line['y']}, height: ${line['height']})');
}
```

Each line has `text`, `confidence` (0 to 1) and its box `x`, `y`, `width`, `height`, as fractions of the upright image with the origin at the top left.

## Shrink a photo

```dart
final jpeg = await TicketTextReader.shrinkPhoto(imageBytes, maxEdge: 2048, quality: 0.7);
```

The result's long edge is at most `maxEdge` pixels (small photos are not enlarged). The photo is turned upright, transparent parts become white, and no metadata of the original is copied: no location, date, camera or orientation details.

## License

MIT
