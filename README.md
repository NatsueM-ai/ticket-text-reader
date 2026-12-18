# ticket_text_reader

A small Flutter plugin that reads printed text (Japanese and English) from a photo on iOS, using Apple Vision.

- Runs on the device only. The image is not saved and not sent anywhere.
- iOS 16 or later reads Japanese. Older iOS versions return an `unsupported_system` error.
- Only iOS is supported. On other platforms the call throws `MissingPluginException`.

## Use

```dart
import 'package:ticket_text_reader/ticket_text_reader.dart';

final lines = await TicketTextReader.readLines(imageBytes);
for (final line in lines) {
  print('${line['text']} (y: ${line['y']}, height: ${line['height']})');
}
```

Each line has `text`, `confidence` (0 to 1) and its box `x`, `y`, `width`, `height`, as fractions of the upright image with the origin at the top left.

## License

MIT
