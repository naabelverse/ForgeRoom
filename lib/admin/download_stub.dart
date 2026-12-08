import 'dart:typed_data';

/// Downloads only exist in the browser build; elsewhere (tests) these are no-ops.
void downloadBytes(String filename, Uint8List bytes, {String mime = 'application/octet-stream'}) {}

void downloadText(String filename, String text, {String mime = 'text/csv'}) {}
