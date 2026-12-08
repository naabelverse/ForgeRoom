import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Saves [bytes] as a file through the browser's download.
void downloadBytes(String filename, Uint8List bytes, {String mime = 'application/octet-stream'}) {
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mime),
  );
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..click();
  web.URL.revokeObjectURL(url);
}

/// Saves [text] as a file through the browser's download.
void downloadText(String filename, String text, {String mime = 'text/csv'}) =>
    downloadBytes(filename, Uint8List.fromList(utf8.encode(text)), mime: '$mime;charset=utf-8');
