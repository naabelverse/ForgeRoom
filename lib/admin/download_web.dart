import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Saves [text] as a file through the browser's download.
void downloadText(String filename, String text, {String mime = 'text/csv'}) {
  final blob = web.Blob(
    <JSAny>[utf8.encode(text).toJS].toJS,
    web.BlobPropertyBag(type: '$mime;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..click();
  web.URL.revokeObjectURL(url);
}
